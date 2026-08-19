"""
Agent 1 — Performance Agent.

Flow (per Integration Contract §6), with the LLM standing in for the
IsolationForest + RandomForestClassifier pair:

    PV telemetry + weather
            v
    Expected power / Performance Ratio      <- deterministic (pvlib)
            v
    LLM: normal / anomaly + likely cause     <- Nemotron via NVIDIA NIM
            v
    Energy loss + INR loss                   <- deterministic Python
            v
    Recommendation + performance score       <- rule engine (+ LLM score)
"""

import logging
from datetime import datetime, timezone

from app.core.config import settings
from app.schemas.performance import (
    PerformanceAnalyzeRequest,
    PerformanceCause,
    PerformanceResponse,
    PerformanceStatus,
    RecommendationCode,
)
from app.services import llm_service, solar_service, weather_service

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


async def analyze(request: PerformanceAnalyzeRequest) -> PerformanceResponse:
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
        "recent_performance_ratios": request.recent_performance_ratios,
    }

    try:
        diagnosis = await llm_service.diagnose_performance(features)
        status = PerformanceStatus(diagnosis["status"])
        cause = PerformanceCause(diagnosis["cause"])
        confidence = diagnosis["confidence"]
        performance_score = diagnosis["performance_score"]
    except llm_service.LLMServiceError:
        logger.exception("LLM diagnosis failed; falling back to a conservative unknown result.")
        status = PerformanceStatus.warning if pr < 0.85 else PerformanceStatus.normal
        cause = PerformanceCause.unknown if pr < 0.85 else PerformanceCause.normal
        confidence = 0.0
        performance_score = round(min(pr, 1.0) * 100)

    energy_loss_kwh, financial_loss_inr = _calculate_losses(
        request.actual_ac_power_kw, expected_kw
    )
    recommendation_code = CAUSE_TO_RECOMMENDATION.get(cause, RecommendationCode.MONITOR)

    return PerformanceResponse(
        status=status,
        cause=cause,
        confidence=confidence,
        performance_score=performance_score,
        actual_power_kw=request.actual_ac_power_kw,
        expected_power_kw=expected_kw,
        performance_ratio=pr,
        energy_loss_kwh=energy_loss_kwh,
        financial_loss_inr=financial_loss_inr,
        recommendation_code=recommendation_code,
        timestamp=timestamp,
    )
