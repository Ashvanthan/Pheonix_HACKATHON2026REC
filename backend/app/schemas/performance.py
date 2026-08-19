"""
Performance Agent schemas.

These field names, types and enum values are the published contract
(Integration Contract §6, §11, §12). Do not rename fields or silently
change units — frontend depends on this shape verbatim.
"""

from datetime import datetime
from enum import Enum
from typing import Optional

from pydantic import BaseModel, Field


class PerformanceStatus(str, Enum):
    normal = "normal"
    warning = "warning"
    critical = "critical"


class PerformanceCause(str, Enum):
    normal = "normal"
    weather = "weather"
    soiling = "soiling"
    shading = "shading"
    clipping = "clipping"
    fault = "fault"
    unknown = "unknown"


class RecommendationCode(str, Enum):
    CLEAN_PANELS = "CLEAN_PANELS"
    CHECK_SHADING = "CHECK_SHADING"
    CHECK_INVERTER = "CHECK_INVERTER"
    MONITOR = "MONITOR"
    PREPARE_BACKUP = "PREPARE_BACKUP"
    REDUCE_USAGE = "REDUCE_USAGE"
    REVIEW_BILL = "REVIEW_BILL"


class PerformanceAnalyzeRequest(BaseModel):
    """Raw telemetry + context submitted for analysis (POST /performance/analyze)."""

    system_id: str
    timestamp: Optional[datetime] = None

    # Telemetry
    actual_ac_power_kw: float = Field(..., description="Measured AC output, kW")
    dc_power_kw: Optional[float] = None
    voltage_v: Optional[float] = None
    current_a: Optional[float] = None
    module_temp_c: Optional[float] = None

    # System profile
    system_capacity_kw: float = Field(..., description="Rated DC/AC capacity, kW")
    latitude: float
    longitude: float
    tilt_deg: float = 20.0
    azimuth_deg: float = 180.0

    # Weather (if omitted, backend fetches from Open-Meteo)
    ghi_wm2: Optional[float] = None
    cloud_cover_pct: Optional[float] = None
    ambient_temp_c: Optional[float] = None

    # Optional short history for pattern context (used by the LLM diagnosis step)
    recent_performance_ratios: Optional[list[float]] = Field(
        default=None, description="Last few PR readings, most recent last"
    )


class LossComponentModel(BaseModel):
    """One line of the energy-loss breakdown: why energy was lost."""

    cause: PerformanceCause
    energy_kwh: float
    financial_inr: float
    share_pct: float
    # False for weather and clipping — no action recovers those, and marking
    # them recoverable would overstate what a clean or a repair is worth.
    recoverable: bool


class PredictionModel(BaseModel):
    """Tomorrow's outlook: am I going to lose energy, and can I stop it?"""

    expected_generation_kwh: float
    expected_loss_kwh: float
    risk_cause: PerformanceCause
    risk_level: str = Field(..., description='"low" | "medium" | "high"')
    preventable: bool
    advice: str


class PerformanceResponse(BaseModel):
    """Stable response contract (Integration Contract §11).

    Fields above `explanation` are the published contract and must not change.
    Everything from `explanation` down is additive and optional: the Flutter
    client ignores JSON keys it does not know, so these enrich the payload
    without breaking the existing app.
    """

    agent_type: str = "performance"
    status: PerformanceStatus
    cause: PerformanceCause
    confidence: float = Field(..., ge=0.0, le=1.0)
    performance_score: int = Field(..., ge=0, le=100)
    actual_power_kw: float
    expected_power_kw: float
    performance_ratio: float
    energy_loss_kwh: float
    financial_loss_inr: float
    recommendation_code: RecommendationCode
    timestamp: datetime
    model_version: str = "performance-agent-v2"

    # ── Additive fields (optional; older clients ignore them) ───────────
    explanation: Optional[str] = Field(
        default=None,
        description="Plain-language reason for the verdict. Display only — never parsed.",
    )
    loss_breakdown: list[LossComponentModel] = Field(
        default_factory=list,
        description="Today's lost energy attributed across causes.",
    )
    prediction: Optional[PredictionModel] = Field(
        default=None, description="Tomorrow's expected generation and loss risk."
    )


class PeriodReportResponse(BaseModel):
    """Weekly or monthly summary — how the system performed over a window."""

    agent_type: str = "performance"
    period: str = Field(..., description='"week" | "month"')
    start: datetime
    end: datetime
    total_generation_kwh: float
    total_loss_kwh: float
    recoverable_loss_kwh: float
    financial_loss_inr: float
    average_performance_score: int = Field(..., ge=0, le=100)
    best_day: Optional[str] = None
    worst_day: Optional[str] = None
    dominant_cause: PerformanceCause
    breakdown: list[LossComponentModel] = Field(default_factory=list)
    summary: Optional[str] = Field(
        default=None, description="Plain-language narrative. Display only."
    )


class ErrorDetail(BaseModel):
    code: str
    message: str
    request_id: str


class ErrorResponse(BaseModel):
    error: ErrorDetail
