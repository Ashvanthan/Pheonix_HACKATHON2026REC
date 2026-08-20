"""
Agent 3 routes — CLAUDE.md §9.

    GET /api/v1/forecast/7day     produce (and persist) a fresh 7-day forecast
    GET /api/v1/forecast/history  previously produced forecasts, newest first
"""

import logging
import uuid

from fastapi import APIRouter
from fastapi.responses import JSONResponse

from app.agents import forecast_agent
from app.schemas.forecast import (
    DailyForecastModel,
    ErrorDetail,
    ErrorResponse,
    ForecastResponse,
)
from app.services.db_service import db

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1/forecast", tags=["forecast"])


def _error(code: str, message: str, status_code: int) -> JSONResponse:
    body = ErrorResponse(error=ErrorDetail(code=code, message=message, request_id=str(uuid.uuid4())))
    return JSONResponse(status_code=status_code, content=body.model_dump())


@router.get("/7day", response_model=ForecastResponse)
async def seven_day_forecast(system_id: str):
    """A live forecast, computed on request.

    Not served from the last stored row: a forecast produced yesterday is
    describing a week that has already started, and Open-Meteo's own numbers
    have moved since. The result is persisted afterwards so /history has a
    trail, but the response is always current.
    """
    try:
        result = await forecast_agent.run(system_id)
    except forecast_agent.UnknownSystemError:
        return _error(
            code="UNKNOWN_SYSTEM",
            message=f"System '{system_id}' is not known to this backend.",
            status_code=404,
        )
    except forecast_agent.ForecastAgentError as exc:
        logger.warning("Forecast unavailable for %s: %s", system_id, exc)
        return _error(
            code="WEATHER_SERVICE_UNAVAILABLE",
            message="Weather data is temporarily unavailable.",
            status_code=503,
        )
    except Exception:
        logger.exception("Forecast agent failed for %s", system_id)
        return _error(
            code="FORECAST_AGENT_ERROR",
            message="Could not complete the generation forecast.",
            status_code=503,
        )

    try:
        await db.save_forecast(system_id, _to_stored_row(system_id, result))
    except Exception:
        # A persistence failure must not deny the user a forecast that was
        # already computed correctly.
        logger.exception("Could not persist forecast for %s", system_id)

    return result


@router.get("/history", response_model=list[ForecastResponse])
async def forecast_history(system_id: str, limit: int = 50):
    try:
        rows = await db.get_forecast_history(system_id, limit=limit)
    except Exception:
        logger.exception("Could not read forecast history for %s", system_id)
        return []

    results: list[ForecastResponse] = []
    for row in rows:
        parsed = _from_stored_row(row)
        if parsed is not None:
            results.append(parsed)
    return results


def _to_stored_row(system_id: str, result: ForecastResponse) -> dict:
    """Map the response onto the seeded `energy_forecasts` document shape.

    The seeded schema is {forecast_id, system_id, user_id, forecast_date,
    predicted_generation_kwh, historical_consumption_kwh, shortfall_kwh,
    battery_capacity_kwh, severity, recommendation_code, model_version} — it
    has no `daily_forecast`. That field is stored ADDITIVELY here rather than
    recomputed on read: recomputing would mean re-querying Open-Meteo for a
    week that has since passed, which no longer returns the forecast that was
    actually issued, so /history would show revised numbers and quietly
    rewrite the record. Existing readers of the collection are unaffected —
    they ignore the extra key.
    """
    payload = result.model_dump(mode="json")
    payload["forecast_id"] = str(uuid.uuid4())
    payload["forecast_date"] = payload.get("generated_at")
    return payload


def _from_stored_row(row: dict) -> ForecastResponse | None:
    """Parse one stored row, tolerating the seeded documents.

    Rows seeded before this agent existed carry no `daily_forecast`,
    `agent_type` or `generated_at`, and may carry unrelated keys (`user_id`,
    `forecast_id`). Reading them strictly would make /history fail entirely on
    a collection that already has real data in it — the same trap
    `get_ledger_entries` fell into. Unknown keys are dropped and a missing
    daily breakdown becomes an empty list, which the Flutter screen already
    renders (see forecast_screen.dart's empty-state branch).
    """
    allowed = set(ForecastResponse.model_fields.keys())
    data = {k: v for k, v in row.items() if k in allowed}

    daily = []
    for entry in row.get("daily_forecast") or []:
        if not isinstance(entry, dict):
            continue
        try:
            daily.append(DailyForecastModel(**entry))
        except Exception:
            continue
    data["daily_forecast"] = daily

    if data.get("forecast_period_days") is None:
        data["forecast_period_days"] = len(daily) or 7

    try:
        return ForecastResponse(**data)
    except Exception:
        logger.debug("Skipping unparseable energy_forecasts row: %s", row.get("forecast_id"))
        return None
