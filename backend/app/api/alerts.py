"""
Alerts feed route — CLAUDE.md §9.

    GET /api/v1/alerts?system_id=...   every agent's alerts, newest first

Routes only: read, map, shape. Mirrors app/api/performance.py.
"""

import logging
import uuid

from fastapi import APIRouter
from fastapi.responses import JSONResponse

from app.schemas.alerts import (
    AgentType,
    AlertModel,
    AlertRecommendationCode,
    AlertSeverity,
    ErrorDetail,
    ErrorResponse,
)
from app.services.db_service import db

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1/alerts", tags=["alerts"])


def _error(code: str, message: str, status_code: int) -> JSONResponse:
    body = ErrorResponse(error=ErrorDetail(code=code, message=message, request_id=str(uuid.uuid4())))
    return JSONResponse(status_code=status_code, content=body.model_dump())


def _coerce_enum(enum_cls, value, fallback):
    """Parse a stored string into `enum_cls`, falling back rather than raising.

    Deliberately permissive, matching how every Dart enum in
    `lib/data/models/enums.dart` parses: a value this backend does not
    recognise must not take down a feed that is mostly readable. An alert with
    an odd severity is still worth showing; a 503 instead of the list is not.
    """
    if isinstance(value, str):
        try:
            return enum_cls(value)
        except ValueError:
            logger.debug("Unrecognised %s value in alerts row: %r", enum_cls.__name__, value)
    return fallback


def from_stored_row(row: dict) -> AlertModel | None:
    """Map one `alerts` document onto the published response shape.

    The identifier is the one real translation here: the collection stores it
    as `alert_id`, while the client reads `id` (see
    `lib/data/models/alert.dart`). Doing it at this boundary keeps both the
    seeded Firestore schema and the shipped Dart model untouched.

    Rows are parsed leniently for the reason spelled out in `_coerce_enum` —
    seeded documents predate parts of this contract, and the only field with
    no sensible default is the id, whose absence is already filtered upstream
    in `db_service.get_alerts`.
    """
    alert_id = row.get("alert_id") or row.get("id")
    if not alert_id:
        return None

    try:
        return AlertModel(
            id=str(alert_id),
            agent_type=_coerce_enum(AgentType, row.get("agent_type"), AgentType.unknown),
            severity=_coerce_enum(AlertSeverity, row.get("severity"), AlertSeverity.info),
            recommendation_code=_coerce_enum(
                AlertRecommendationCode,
                row.get("recommendation_code"),
                AlertRecommendationCode.UNKNOWN,
            ),
            created_at=row.get("created_at") or row.get("timestamp"),
            title=row.get("title"),
            message=row.get("message"),
            is_read=bool(row.get("is_read", False)),
        )
    except Exception:
        logger.debug("Skipping unparseable alerts row: %s", alert_id)
        return None


async def list_alerts_for_system(system_id: str, limit: int = 50) -> list[AlertModel]:
    """Shared body, so the dashboard rollup serves the same rows this endpoint
    does instead of a second, subtly different read."""
    rows = await db.get_alerts(system_id, limit=limit)
    parsed = [model for row in rows if (model := from_stored_row(row)) is not None]
    return parsed


@router.get("", response_model=list[AlertModel])
async def get_alerts(system_id: str, limit: int = 50):
    """A system with no alerts returns `[]` — an empty feed is a real, and
    good, state, not an error."""
    try:
        return await list_alerts_for_system(system_id, limit=limit)
    except Exception:
        logger.exception("Could not read alerts for %s", system_id)
        return _error(
            code="ALERTS_UNAVAILABLE",
            message="Alerts are temporarily unavailable.",
            status_code=503,
        )
