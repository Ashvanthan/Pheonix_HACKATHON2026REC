"""
Forecast & Optimization Agent (Agent 3) schemas.

These field names, types and enum values are the published contract
(CLAUDE.md §10 "Forecast response", §11 enums) and are consumed verbatim by
`lib/data/models/forecast_result.dart`. Do not rename fields or change units.
"""

from datetime import date as date_type
from datetime import datetime
from enum import Enum
from typing import Optional

from pydantic import BaseModel, Field


class ForecastSeverity(str, Enum):
    """`forecast.severity` — CLAUDE.md §11."""

    info = "info"
    warning = "warning"
    critical = "critical"


class ForecastRecommendationCode(str, Enum):
    """Recommendation codes this agent can emit.

    Deliberately a separate enum from `performance.RecommendationCode` rather
    than a shared one: the Performance Agent's copy omits
    `REDUCE_USAGE_AND_PREPARE_BACKUP`, which CLAUDE.md §10's forecast example
    and the Dart `RecommendationCode` enum both require. Widening the
    performance enum would change a published contract that is already in
    service, so Agent 3 declares the values it actually uses. The wire strings
    are identical where they overlap, so a client parses either the same way.
    """

    MONITOR = "MONITOR"
    REDUCE_USAGE = "REDUCE_USAGE"
    PREPARE_BACKUP = "PREPARE_BACKUP"
    REDUCE_USAGE_AND_PREPARE_BACKUP = "REDUCE_USAGE_AND_PREPARE_BACKUP"


class DailyForecastModel(BaseModel):
    """One row of `daily_forecast[]` — mirrors Dart `DailyForecast`."""

    date: date_type
    predicted_generation_kwh: float
    cloud_cover_pct: float = Field(..., description="Mean daytime cloud cover, 0-100")
    ghi_wm2: float = Field(..., description="Mean daytime GHI, W/m^2")


class ForecastResponse(BaseModel):
    """Stable response contract (CLAUDE.md §10).

    `shortfall_kwh` is consumption minus generation and is allowed to be
    negative — the Dart `surplusKwh` getter reads a negative value as surplus,
    so clamping it at zero here would silently destroy that signal.
    """

    agent_type: str = "forecast"
    severity: ForecastSeverity
    predicted_generation_kwh: float
    historical_consumption_kwh: float
    shortfall_kwh: float
    battery_capacity_kwh: float
    forecast_period_days: int
    daily_forecast: list[DailyForecastModel] = Field(default_factory=list)
    recommendation_code: ForecastRecommendationCode
    model_version: str = "forecast-pvlib-v1"

    # ── Additive fields (optional; older clients ignore unknown keys) ─────
    generated_at: Optional[datetime] = None
    consumption_basis: Optional[str] = Field(
        default=None,
        description=(
            "How historical_consumption_kwh was derived: 'agent_reports' when "
            "measured rows backed it, 'capacity_estimate' when the system has "
            "no reports and a documented fallback was used. Display/debug only."
        ),
    )


class ErrorDetail(BaseModel):
    code: str
    message: str
    request_id: str


class ErrorResponse(BaseModel):
    error: ErrorDetail
