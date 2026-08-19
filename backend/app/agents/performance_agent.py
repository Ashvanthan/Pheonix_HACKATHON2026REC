"""
Agent 1 — Performance Agent.

    PV telemetry + weather
            v
    Expected power / Performance Ratio    <- deterministic (pvlib)
            v
    Rule engine: status + cause           <- diagnosis_service
      bad weather? -> weather
      constant loss? -> soiling (dust)
      brief, time-locked loss? -> shading
      no output / half output -> fault
      pinned at inverter ceiling -> clipping
            v
    LLM second opinion                    <- may adjust confidence, not physics
            v
    Energy loss + INR loss                <- deterministic Python
            v
    Loss breakdown + tomorrow's outlook   <- analytics_service
            v
    Recommendation + performance score    <- rule engine

The published response fields are unchanged from v1. Everything new is
additive and optional, so the Flutter client parses this exactly as before.
"""

import logging
from datetime import datetime, timedelta, timezone

from app.core.config import settings
from app.schemas.performance import (
    LossComponentModel,
    PerformanceAnalyzeRequest,
    PerformanceCause,
    PerformanceResponse,
    PerformanceStatus,
    PredictionModel,
    RecommendationCode,
)
from app.services import (
    analytics_service,
    diagnosis_service,
    llm_service,
    solar_service,
    weather_service,
)
from app.services.diagnosis_service import Reading

logger = logging.getLogger(__name__)

# Cause -> recommendation code (rule engine, per contract's shared codes)
CAUSE_TO_RECOMMENDATION = {
    PerformanceCause.normal: RecommendationCode.MONITOR,
    PerformanceCause.weather: RecommendationCode.MONITOR,
    PerformanceCause.soiling: RecommendationCode.CLEAN_PANELS,
    PerformanceCause.shading: RecommendationCode.CHECK_SHADING,
    PerformanceCause.clipping: RecommendationCode.MONITOR,
    PerformanceCause.fault: RecommendationCode.CHECK_INVERTER,
    PerformanceCause.unknown: RecommendationCode.MONITOR,
}

# Verdicts the LLM is not permitted to overturn. "The sun is up and the system
# is exporting nothing" is a measurement, not an interpretation — allowing a
# language model to downgrade it to "soiling" would hide a dead inverter.
LLM_CANNOT_OVERRIDE = {PerformanceStatus.critical}


async def _resolve_weather(request: PerformanceAnalyzeRequest) -> dict:
    """Use weather supplied in the request; otherwise fetch from Open-Meteo."""
    if request.ghi_wm2 is not None and request.ambient_temp_c is not None:
        return {
            "ghi_wm2": request.ghi_wm2,
            "cloud_cover_pct": request.cloud_cover_pct,
            "ambient_temp_c": request.ambient_temp_c,
        }
    try:
        weather = await weather_service.get_current_weather(request.latitude, request.longitude)
    except weather_service.WeatherServiceError:
        logger.warning("Weather fetch failed; proceeding with clear-sky estimate.")
        weather = {"ghi_wm2": None, "cloud_cover_pct": None, "ambient_temp_c": None}
    return {
        "ghi_wm2": request.ghi_wm2 if request.ghi_wm2 is not None else weather["ghi_wm2"],
        "cloud_cover_pct": request.cloud_cover_pct
        if request.cloud_cover_pct is not None
        else weather["cloud_cover_pct"],
        "ambient_temp_c": request.ambient_temp_c
        if request.ambient_temp_c is not None
        else weather["ambient_temp_c"],
    }


def _calculate_losses(
    actual_kw: float, expected_kw: float, period_hours: float = 1.0
) -> tuple[float, float]:
    """Deterministic loss calc. Assumes the reading represents `period_hours`
    of generation (default: treat as an instantaneous 1-hour-equivalent
    sample, matching the /performance/current single-reading use case)."""
    loss_kw = max(expected_kw - actual_kw, 0.0)
    energy_loss_kwh = round(loss_kw * period_hours, 3)
    financial_loss_inr = round(energy_loss_kwh * settings.default_tariff_inr, 2)
    return energy_loss_kwh, financial_loss_inr


def _history_to_readings(history: list[dict]) -> list[Reading]:
    """Adapt stored telemetry into the diagnosis engine's view."""
    readings: list[Reading] = []
    for row in history:
        ts = row.get("timestamp")
        if isinstance(ts, str):
            ts = datetime.fromisoformat(ts)
        if ts is None:
            continue
        readings.append(
            Reading(
                timestamp=ts,
                performance_ratio=float(row.get("performance_ratio") or 0.0),
                ghi_wm2=float(row.get("ghi_wm2") or 0.0),
                cloud_cover_pct=float(row.get("cloud_cover_pct") or 0.0),
                actual_power_kw=float(row.get("actual_power_kw") or 0.0),
            )
        )
    readings.sort(key=lambda r: r.timestamp)
    return readings


async def analyze(
    request: PerformanceAnalyzeRequest,
    *,
    history: list[dict] | None = None,
    diagnosed_causes: list[str] | None = None,
    inverter_ac_limit_kw: float | None = None,
) -> PerformanceResponse:
    """Diagnose one reading.

    `history` is prior telemetry for the same system, newest last. It is what
    makes the constant-versus-brief distinction possible; without it the agent
    can still classify weather and hardware but cannot separate dust from shade.
    """
    timestamp = request.timestamp or datetime.now(timezone.utc)
    weather = await _resolve_weather(request)

    expected_kw = solar_service.expected_ac_power_kw(
        timestamp=timestamp,
        latitude=request.latitude,
        longitude=request.longitude,
        system_capacity_kw=request.system_capacity_kw,
        tilt_deg=request.tilt_deg,
        azimuth_deg=request.azimuth_deg,
        ghi_wm2=weather["ghi_wm2"],
        ambient_temp_c=weather["ambient_temp_c"],
    )
    pr = solar_service.performance_ratio(request.actual_ac_power_kw, expected_kw)

    readings = _history_to_readings(history or [])

    # ── Deterministic verdict ───────────────────────────────────────────
    diagnosis = diagnosis_service.diagnose(
        performance_ratio=pr,
        actual_power_kw=request.actual_ac_power_kw,
        expected_power_kw=expected_kw,
        ghi_wm2=weather["ghi_wm2"],
        cloud_cover_pct=weather["cloud_cover_pct"],
        inverter_ac_limit_kw=inverter_ac_limit_kw,
        history=readings,
    )
    status = diagnosis.status
    cause = diagnosis.cause
    confidence = diagnosis.confidence
    reasoning = diagnosis.reasoning

    features = {
        "actual_ac_power_kw": request.actual_ac_power_kw,
        "expected_ac_power_kw": expected_kw,
        "performance_ratio": pr,
        "dc_power_kw": request.dc_power_kw,
        "voltage_v": request.voltage_v,
        "current_a": request.current_a,
        "module_temp_c": request.module_temp_c,
        "ambient_temp_c": weather["ambient_temp_c"],
        "ghi_wm2": weather["ghi_wm2"],
        "cloud_cover_pct": weather["cloud_cover_pct"],
        "hour_of_day": timestamp.hour,
        "day_of_week": timestamp.weekday(),
        "recent_performance_ratios": [round(r.performance_ratio, 3) for r in readings[-12:]],
        "loss_persistence": round(diagnosis_service._loss_persistence(readings), 2),
    }

    # ── LLM second opinion ──────────────────────────────────────────────
    try:
        review = await llm_service.review_diagnosis(
            features=features,
            rule_cause=cause.value,
            rule_status=status.value,
            reasoning=reasoning,
        )
        confidence = max(0.0, min(1.0, confidence + review["confidence_adjustment"]))

        alternative = review.get("alternative_cause")
        if (
            not review["agrees"]
            and alternative
            and status not in LLM_CANNOT_OVERRIDE
        ):
            logger.info(
                "LLM revised cause %s -> %s: %s", cause.value, alternative, review["note"]
            )
            cause = PerformanceCause(alternative)
            # A revised cause is inherently less certain than one the rules and
            # the model agreed on.
            confidence = min(confidence, 0.7)
            if review["note"]:
                reasoning = f"{reasoning} {review['note']}"
        elif review["note"]:
            reasoning = f"{reasoning} {review['note']}"
    except llm_service.LLMServiceError:
        logger.warning("LLM review unavailable; keeping the deterministic diagnosis.")

    energy_loss_kwh, financial_loss_inr = _calculate_losses(
        request.actual_ac_power_kw, expected_kw
    )
    recommendation_code = CAUSE_TO_RECOMMENDATION.get(cause, RecommendationCode.MONITOR)

    ghi = weather["ghi_wm2"]
    is_daylight = ghi is None or ghi >= diagnosis_service.GHI_DIAGNOSTIC_FLOOR
    score = diagnosis_service.performance_score(
        performance_ratio=pr,
        cause=cause,
        history=readings,
        is_daylight=is_daylight,
    )

    # ── Loss breakdown (today) ──────────────────────────────────────────
    causes = [PerformanceCause(c) for c in (diagnosed_causes or [])]
    today_start = timestamp.replace(hour=0, minute=0, second=0, microsecond=0)
    today_pairs = [
        (r, causes[i] if i < len(causes) else PerformanceCause.unknown)
        for i, r in enumerate(readings)
        if r.timestamp >= today_start
    ]
    breakdown = analytics_service.attribute_losses(
        samples=today_pairs, tariff_inr=settings.default_tariff_inr
    )

    # ── Tomorrow's outlook ──────────────────────────────────────────────
    forecast_cloud = None
    try:
        forecast_cloud = await weather_service.get_tomorrow_cloud_cover(
            request.latitude, request.longitude
        )
    except Exception:
        logger.debug("Tomorrow's cloud forecast unavailable; using persistence only.")

    prediction = analytics_service.predict_tomorrow(
        history=readings,
        diagnosed_causes=causes or [cause],
        forecast_cloud_pct=forecast_cloud,
        capacity_kw=request.system_capacity_kw,
        tariff_inr=settings.default_tariff_inr,
    )

    # ── Prose ───────────────────────────────────────────────────────────
    try:
        explanation = await llm_service.write_explanation(
            {
                "status": status.value,
                "cause": cause.value,
                "reasoning": reasoning,
                "actual_power_kw": request.actual_ac_power_kw,
                "expected_power_kw": expected_kw,
                "energy_loss_kwh": energy_loss_kwh,
                "financial_loss_inr": financial_loss_inr,
                "performance_score": score,
                "tomorrow": prediction.advice,
            }
        )
    except llm_service.LLMServiceError:
        explanation = llm_service.fallback_explanation(
            cause=cause.value,
            reasoning=reasoning,
            energy_loss_kwh=energy_loss_kwh,
            financial_loss_inr=financial_loss_inr,
        )

    return PerformanceResponse(
        status=status,
        cause=cause,
        confidence=round(confidence, 3),
        performance_score=score,
        actual_power_kw=request.actual_ac_power_kw,
        expected_power_kw=expected_kw,
        performance_ratio=pr,
        energy_loss_kwh=energy_loss_kwh,
        financial_loss_inr=financial_loss_inr,
        recommendation_code=recommendation_code,
        timestamp=timestamp,
        explanation=explanation,
        loss_breakdown=[
            LossComponentModel(
                cause=c.cause,
                energy_kwh=c.energy_kwh,
                financial_inr=c.financial_inr,
                share_pct=c.share_pct,
                recoverable=c.recoverable,
            )
            for c in breakdown
        ],
        prediction=PredictionModel(
            expected_generation_kwh=prediction.expected_generation_kwh,
            expected_loss_kwh=prediction.expected_loss_kwh,
            risk_cause=prediction.risk_cause,
            risk_level=prediction.risk_level,
            preventable=prediction.preventable,
            advice=prediction.advice,
        ),
    )
