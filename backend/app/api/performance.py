import logging
import uuid
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter
from fastapi.responses import JSONResponse

from app.agents import performance_agent
from app.core.config import settings
from app.schemas.performance import (
    ErrorDetail,
    ErrorResponse,
    LossComponentModel,
    PerformanceAnalyzeRequest,
    PerformanceCause,
    PeriodReportResponse,
    PerformanceResponse,
)
from app.services import analytics_service, llm_service, scheduler_service
from app.services.db_service import db
from app.services.diagnosis_service import Reading, rows_to_readings

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1/performance", tags=["performance"])


def _error(code: str, message: str, status_code: int) -> JSONResponse:
    body = ErrorResponse(error=ErrorDetail(code=code, message=message, request_id=str(uuid.uuid4())))
    return JSONResponse(status_code=status_code, content=body.model_dump())


def _inverter_limit(system_id: str) -> float | None:
    """The AC ceiling for a monitored system, so clipping can be recognised."""
    for profile in scheduler_service.MONITORED_SYSTEMS:
        if profile.system_id == system_id:
            return profile.inverter_ac_limit_kw
    return None


def _tariff(system_id: str) -> float:
    for profile in scheduler_service.MONITORED_SYSTEMS:
        if profile.system_id == system_id:
            return profile.tariff_inr
    return settings.default_tariff_inr


@router.get("/systems")
async def list_monitored_systems():
    """The system IDs the scheduler is actually running right now.

    Exists so a client never has to hardcode a system_id and hope it matches
    whatever the scheduler loaded from Firestore this time — that registry is
    capped and reloaded from real data at startup (see
    scheduler_service.load_monitored_systems), so a fixed placeholder id on
    the client side will drift the moment the underlying data changes.
    """
    return {
        "system_ids": [p.system_id for p in scheduler_service.MONITORED_SYSTEMS],
    }


@router.post("/analyze", response_model=PerformanceResponse)
async def analyze_performance(request: PerformanceAnalyzeRequest):
    try:
        # Supply the stored trail so a manually submitted reading is diagnosed
        # against the same history the scheduled runs use — otherwise the
        # constant-versus-brief distinction is unavailable here.
        history = await db.get_telemetry(request.system_id)
        causes = [row.get("cause") for row in history if row.get("cause")]

        result = await performance_agent.analyze(
            request,
            history=history,
            diagnosed_causes=causes,
            inverter_ac_limit_kw=_inverter_limit(request.system_id),
        )
    except Exception:
        logger.exception("Performance analysis failed")
        return _error(
            code="PERFORMANCE_AGENT_ERROR",
            message="Could not complete performance analysis.",
            status_code=503,
        )

    await db.save_performance_result(request.system_id, result)
    return result


@router.get("/current", response_model=PerformanceResponse)
async def get_current_performance(system_id: str):
    result = await db.get_latest_performance(system_id)
    if result is None:
        return _error(
            code="NO_PERFORMANCE_DATA",
            message=f"No performance results found for system '{system_id}'.",
            status_code=404,
        )
    return result


@router.get("/history", response_model=list[PerformanceResponse])
async def get_performance_history(system_id: str, limit: int = 50):
    return await db.get_performance_history(system_id, limit=limit)


async def _build_period_report(system_id: str, period: str, days: int):
    """Shared body for the weekly and monthly reports."""
    cutoff = datetime.now(timezone.utc) - timedelta(days=days)
    rows = await db.get_telemetry(system_id, limit=4000)
    readings = rows_to_readings(rows)

    # Index rows by timestamp to recover each reading's diagnosed cause — the
    # cause lives on the stored row, not on the Reading dataclass, since only
    # this backend's own diagnosis writes it (seeded rows have none).
    cause_by_ts: dict = {}
    for row in rows:
        stamp = row.get("timestamp")
        if isinstance(stamp, str):
            try:
                stamp = datetime.fromisoformat(stamp)
            except ValueError:
                continue
        try:
            cause_by_ts[stamp] = PerformanceCause(row.get("cause") or "unknown")
        except ValueError:
            cause_by_ts[stamp] = PerformanceCause.unknown

    samples: list[tuple[Reading, PerformanceCause]] = [
        (r, cause_by_ts.get(r.timestamp, PerformanceCause.unknown))
        for r in readings
        if r.timestamp >= cutoff
    ]

    scores = [
        int(row["performance_score"])
        for row in rows
        if row.get("performance_score") is not None
    ]

    report = analytics_service.build_report(
        period=period,
        samples=samples,
        scores=scores,
        tariff_inr=_tariff(system_id),
    )

    try:
        summary = await llm_service.write_report_summary(
            {
                "period": report.period,
                "total_generation_kwh": report.total_generation_kwh,
                "total_loss_kwh": report.total_loss_kwh,
                "recoverable_loss_kwh": report.recoverable_loss_kwh,
                "financial_loss_inr": report.financial_loss_inr,
                "average_performance_score": report.average_performance_score,
                "dominant_cause": report.dominant_cause.value,
                "breakdown": [
                    {
                        "cause": c.cause.value,
                        "energy_kwh": c.energy_kwh,
                        "recoverable": c.recoverable,
                    }
                    for c in report.breakdown
                ],
            }
        )
    except llm_service.LLMServiceError:
        summary = llm_service.fallback_report_summary(
            period=report.period,
            generation_kwh=report.total_generation_kwh,
            loss_kwh=report.total_loss_kwh,
            recoverable_kwh=report.recoverable_loss_kwh,
            financial_loss_inr=report.financial_loss_inr,
            dominant_cause=report.dominant_cause.value,
        )

    return PeriodReportResponse(
        period=report.period,
        start=report.start,
        end=report.end,
        total_generation_kwh=report.total_generation_kwh,
        total_loss_kwh=report.total_loss_kwh,
        recoverable_loss_kwh=report.recoverable_loss_kwh,
        financial_loss_inr=report.financial_loss_inr,
        average_performance_score=report.average_performance_score,
        best_day=report.best_day,
        worst_day=report.worst_day,
        dominant_cause=report.dominant_cause,
        breakdown=[
            LossComponentModel(
                cause=c.cause,
                energy_kwh=c.energy_kwh,
                financial_inr=c.financial_inr,
                share_pct=c.share_pct,
                recoverable=c.recoverable,
            )
            for c in report.breakdown
        ],
        summary=summary,
    )


@router.get("/report/weekly", response_model=PeriodReportResponse)
async def weekly_report(system_id: str):
    return await _build_period_report(system_id, "week", days=7)


@router.get("/report/monthly", response_model=PeriodReportResponse)
async def monthly_report(system_id: str):
    return await _build_period_report(system_id, "month", days=30)


@router.post("/run-now", response_model=PerformanceResponse)
async def run_now(system_id: str):
    """Force an immediate agent tick instead of waiting for the schedule.

    Exists for demos and debugging — the half-hourly loop is the normal path.
    """
    profile = next(
        (p for p in scheduler_service.MONITORED_SYSTEMS if p.system_id == system_id),
        None,
    )
    if profile is None:
        return _error(
            code="UNKNOWN_SYSTEM",
            message=f"System '{system_id}' is not monitored.",
            status_code=404,
        )

    try:
        await scheduler_service.run_once(profile)
    except Exception:
        logger.exception("Manual agent run failed")
        return _error(
            code="PERFORMANCE_AGENT_ERROR",
            message="Could not complete performance analysis.",
            status_code=503,
        )

    return await db.get_latest_performance(system_id)
