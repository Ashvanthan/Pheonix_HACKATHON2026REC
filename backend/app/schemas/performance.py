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


class PerformanceResponse(BaseModel):
    """Stable response contract (Integration Contract §11)."""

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
    model_version: str = "llm-performance-agent-v1"


class ErrorDetail(BaseModel):
    code: str
    message: str
    request_id: str


class ErrorResponse(BaseModel):
    error: ErrorDetail
