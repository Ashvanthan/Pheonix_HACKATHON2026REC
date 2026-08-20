"""
Dashboard rollup route — CLAUDE.md §9.

    GET /api/v1/dashboard?system_id=...   every agent's headline, in one call

This composes the three agents' existing entry points; it re-implements none
of their logic. `performance` is the stored latest verdict, `forecast` calls
Agent 3's `run()`, `advocate` calls Agent 2's `current_from_ledger()`, and
`alerts` reuses the alerts endpoint's own reader — so the dashboard can never
disagree with the screen a user drills into.

Serving the envelope here rather than composing it on the client is what
CLAUDE.md §9 actually specifies, and turns four mobile round-trips into one.
The per-section degradation the Flutter repository previously did by hand
moves here with it: each section is wrapped independently, and one agent being
down yields `null` for that section, never a 503 for the whole dashboard. Only
a genuinely unknown system is an error, because in that case there is no
dashboard to render at all.
"""

import logging
import uuid
from typing import Optional

from fastapi import APIRouter
from fastapi.responses import JSONResponse

from app.agents import advocate_agent, forecast_agent
from app.api.alerts import list_alerts_for_system
from app.schemas.alerts import AlertModel
from app.schemas.dashboard import (
    DashboardResponse,
    ErrorDetail,
    ErrorResponse,
    SolarSystemModel,
)
from app.services import analytics_service
from app.services.db_service import db

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1/dashboard", tags=["dashboard"])


def _error(code: str, message: str, status_code: int) -> JSONResponse:
    body = ErrorResponse(error=ErrorDetail(code=code, message=message, request_id=str(uuid.uuid4())))
    return JSONResponse(status_code=status_code, content=body.model_dump())


def system_from_row(row: dict) -> Optional[SolarSystemModel]:
    """Map a `solar_systems` document onto the client's expected field names.

    The stored schema and the Dart model disagree on two names
    (`system_capacity_kw` -> `capacity_kw`, `tariff_inr_per_kwh` ->
    `tariff_inr`); translating here leaves both the seeded collection and the
    shipped model alone. `name` and `location_label` have no stored
    counterparts, so they are left null rather than filled with an invented
    label — the UI already handles their absence.
    """
    if not isinstance(row, dict):
        return None

    capacity = row.get("system_capacity_kw", row.get("capacity_kw"))
    if capacity is None:
        return None

    try:
        return SolarSystemModel(
            id=row.get("system_id") or row.get("id"),
            name=row.get("name"),
            capacity_kw=float(capacity),
            inverter_model=row.get("inverter_model"),
            battery_capacity_kwh=row.get("battery_capacity_kwh"),
            location_label=row.get("location_label") or row.get("location"),
            tariff_inr=row.get("tariff_inr_per_kwh", row.get("tariff_inr")),
        )
    except (TypeError, ValueError):
        logger.debug("Unparseable solar_systems row for %s", row.get("system_id"))
        return None


@router.get("", response_model=DashboardResponse)
async def get_dashboard(system_id: str):
    profile_row = None
    try:
        profile_row = await db.get_system_profile(system_id)
    except Exception:
        # A store failure is not the same as an unknown system — fall through
        # and let the individual sections report what they can.
        logger.exception("Could not read the system profile for %s", system_id)

    system = system_from_row(profile_row) if profile_row else None

    performance = None
    try:
        performance = await db.get_latest_performance(system_id)
    except Exception:
        logger.exception("Dashboard: performance section unavailable for %s", system_id)

    forecast = None
    try:
        forecast = await forecast_agent.run(system_id)
    except Exception:
        # Includes UnknownSystemError and the weather provider being down.
        logger.warning("Dashboard: forecast section unavailable for %s", system_id, exc_info=True)

    advocate = None
    try:
        advocate = await advocate_agent.current_from_ledger(system_id)
    except Exception:
        logger.exception("Dashboard: advocate section unavailable for %s", system_id)

    alerts: list[AlertModel] = []
    try:
        alerts = await list_alerts_for_system(system_id)
    except Exception:
        logger.exception("Dashboard: alerts section unavailable for %s", system_id)

    today_kwh = None
    try:
        rows = await db.get_telemetry(system_id)
        today_kwh = analytics_service.today_energy_kwh(rows)
    except Exception:
        logger.exception("Dashboard: today's energy unavailable for %s", system_id)

    # A system nothing at all could be found for is a 404, not an envelope of
    # nulls: the client cannot render a dashboard for a system that does not
    # exist, and a 200 full of blanks would present that as an empty account.
    if (
        system is None
        and performance is None
        and forecast is None
        and advocate is None
        and not alerts
    ):
        return _error(
            code="UNKNOWN_SYSTEM",
            message=f"System '{system_id}' is not known to this backend.",
            status_code=404,
        )

    return DashboardResponse(
        system=system,
        performance=performance,
        forecast=forecast,
        advocate=advocate,
        alerts=alerts,
        # Reuses the figure the performance verdict already carries rather
        # than issuing a second telemetry query for the same number.
        current_power_kw=performance.actual_power_kw if performance else None,
        today_energy_kwh=today_kwh,
        generated_at=performance.timestamp if performance else None,
    )
