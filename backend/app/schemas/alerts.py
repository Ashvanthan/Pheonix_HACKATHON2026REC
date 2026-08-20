"""
Alerts feed schemas (CLAUDE.md §9 `/api/v1/alerts`).

Field names here are the published contract and are consumed verbatim by
`lib/data/models/alert.dart`. Note `id`: the seeded Firestore documents store
the identifier as `alert_id`, but the Dart parser reads `json['id']`, so the
mapping happens at the API boundary (see api/alerts.py `_from_stored_row`)
rather than by renaming either side.

The enums repeat values that also appear in `schemas/performance.py` and
`schemas/forecast.py` rather than importing from either. That is deliberate,
for the same reason `ForecastRecommendationCode` is its own enum: the alerts
feed carries rows from all three agents, so it needs the *union* of the
severity and recommendation vocabularies, which neither agent's own enum
holds. Widening an agent's enum to serve this endpoint would change a
contract that is already in service. The wire strings are identical where
they overlap, so a client parses either the same way.
"""

from datetime import datetime
from enum import Enum
from typing import Optional

from pydantic import BaseModel


class AlertSeverity(str, Enum):
    """Widest of the severity vocabularies — mirrors Dart `AlertSeverity`."""

    info = "info"
    warning = "warning"
    critical = "critical"


class AgentType(str, Enum):
    """Which agent raised the alert. Decides which screen it links to."""

    performance = "performance"
    forecast = "forecast"
    advocate = "advocate"
    unknown = "unknown"


class AlertRecommendationCode(str, Enum):
    """Union of every code any agent can attach to an alert (CLAUDE.md §11,
    plus the forecast agent's compound code)."""

    CLEAN_PANELS = "CLEAN_PANELS"
    CHECK_SHADING = "CHECK_SHADING"
    CHECK_INVERTER = "CHECK_INVERTER"
    MONITOR = "MONITOR"
    PREPARE_BACKUP = "PREPARE_BACKUP"
    REDUCE_USAGE = "REDUCE_USAGE"
    REVIEW_BILL = "REVIEW_BILL"
    REDUCE_USAGE_AND_PREPARE_BACKUP = "REDUCE_USAGE_AND_PREPARE_BACKUP"
    UNKNOWN = "UNKNOWN"


class AlertModel(BaseModel):
    """One row of `GET /api/v1/alerts` — mirrors Dart `Alert`."""

    id: str
    agent_type: AgentType
    severity: AlertSeverity
    recommendation_code: AlertRecommendationCode
    created_at: Optional[datetime] = None
    title: Optional[str] = None
    message: Optional[str] = None
    is_read: bool = False


class ErrorDetail(BaseModel):
    code: str
    message: str
    request_id: str


class ErrorResponse(BaseModel):
    error: ErrorDetail
