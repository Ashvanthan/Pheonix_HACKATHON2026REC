"""
Dashboard rollup schema (CLAUDE.md §9 `/api/v1/dashboard`).

§10 pins the three agent payloads but not the envelope around them, so this
model composes those exact contracts under agent-named keys and mirrors
`lib/data/models/dashboard_summary.dart` field for field.

Every section is Optional on purpose. A dashboard is a rollup of several
independent agents, and one of them being unavailable is not a reason to blank
the whole screen — so a failing section serialises as null and the rest still
populate. That is the server-side counterpart of the per-section degradation
the Flutter repository used to do by hand.
"""

from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field

from app.schemas.advocate import AdvocateResponse
from app.schemas.alerts import AlertModel
from app.schemas.forecast import ForecastResponse
from app.schemas.performance import PerformanceResponse


class SolarSystemModel(BaseModel):
    """The installation profile, mirroring Dart `SolarSystem`.

    The stored `solar_systems` document uses different names for two of these
    (`system_capacity_kw`, `tariff_inr_per_kwh`); the mapping onto the names
    the client expects happens in api/dashboard.py, not by renaming the
    Firestore schema that other tooling already reads.
    """

    id: Optional[str] = None
    name: Optional[str] = None
    capacity_kw: float
    inverter_model: Optional[str] = None
    battery_capacity_kwh: Optional[float] = None
    location_label: Optional[str] = None
    tariff_inr: Optional[float] = None


class DashboardResponse(BaseModel):
    """`GET /api/v1/dashboard` — mirrors Dart `DashboardSummary`."""

    system: Optional[SolarSystemModel] = None
    performance: Optional[PerformanceResponse] = None
    forecast: Optional[ForecastResponse] = None
    advocate: Optional[AdvocateResponse] = None
    alerts: list[AlertModel] = Field(default_factory=list)

    current_power_kw: Optional[float] = Field(
        default=None, description="Instantaneous AC output in kW."
    )
    today_energy_kwh: Optional[float] = Field(
        default=None, description="Energy generated since local midnight today, kWh."
    )
    generated_at: Optional[datetime] = None


class ErrorDetail(BaseModel):
    code: str
    message: str
    request_id: str


class ErrorResponse(BaseModel):
    error: ErrorDetail
