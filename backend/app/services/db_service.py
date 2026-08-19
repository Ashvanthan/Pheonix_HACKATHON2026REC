"""
Database abstraction for the Performance Agent.

You said Firebase creds will be attached later, so this module exposes
a small interface (`save_performance_result`, `get_latest_performance`,
`get_performance_history`) with two implementations:

  - InMemoryStore   -> works right now, no credentials needed, resets on restart.
  - FirestoreStore  -> activates automatically once FIREBASE_CREDENTIALS_PATH
                       is set in .env. Nothing else in the codebase needs to
                       change — api/performance.py only ever talks to `db`.

Table/collection used: "performance_results" (matches the Integration
Contract's DB table name so the eventual Firestore schema lines up 1:1
with what the doc specifies).
"""

from __future__ import annotations

import logging
from collections import defaultdict
from typing import Optional

from app.core.config import settings
from app.schemas.performance import PerformanceResponse

logger = logging.getLogger(__name__)

COLLECTION = "performance_results"
# Matches the contract's `pv_readings` table: raw telemetry, kept separate
# from the agent's conclusions so each can be queried on its own terms.
TELEMETRY_COLLECTION = "pv_readings"


class DBStore:
    async def save_performance_result(self, system_id: str, result: PerformanceResponse) -> None:
        raise NotImplementedError

    async def get_latest_performance(self, system_id: str) -> Optional[PerformanceResponse]:
        raise NotImplementedError

    async def get_performance_history(
        self, system_id: str, limit: int = 50
    ) -> list[PerformanceResponse]:
        raise NotImplementedError

    # ── Telemetry trail ─────────────────────────────────────────────────
    # The diagnosis needs the raw readings, not just past verdicts: deciding
    # whether a loss is constant or brief means looking at the shape of the
    # series, which a list of conclusions no longer carries.

    async def save_telemetry(self, system_id: str, sample: dict) -> None:
        raise NotImplementedError

    async def get_telemetry(self, system_id: str, limit: int = 2000) -> list[dict]:
        raise NotImplementedError


class InMemoryStore(DBStore):
    """Default store until Firebase credentials are provided. Not persistent."""

    # Roughly six weeks of half-hourly daylight samples. Enough for a monthly
    # report, bounded so a long-running process cannot grow without limit.
    MAX_TELEMETRY = 4000

    def __init__(self) -> None:
        self._data: dict[str, list[PerformanceResponse]] = defaultdict(list)
        self._telemetry: dict[str, list[dict]] = defaultdict(list)

    async def save_performance_result(self, system_id: str, result: PerformanceResponse) -> None:
        self._data[system_id].append(result)

    async def get_latest_performance(self, system_id: str) -> Optional[PerformanceResponse]:
        history = self._data.get(system_id)
        return history[-1] if history else None

    async def get_performance_history(
        self, system_id: str, limit: int = 50
    ) -> list[PerformanceResponse]:
        return list(reversed(self._data.get(system_id, [])))[:limit]

    async def save_telemetry(self, system_id: str, sample: dict) -> None:
        trail = self._telemetry[system_id]
        trail.append(sample)
        if len(trail) > self.MAX_TELEMETRY:
            del trail[: len(trail) - self.MAX_TELEMETRY]

    async def get_telemetry(self, system_id: str, limit: int = 2000) -> list[dict]:
        return self._telemetry.get(system_id, [])[-limit:]


class FirestoreStore(DBStore):
    """
    Firestore-backed store. Activated once FIREBASE_CREDENTIALS_PATH is set.

    Requires `firebase-admin` (already in requirements.txt) and a service
    account JSON. Never point Flutter at these credentials — this class
    only runs inside the FastAPI backend.
    """

    def __init__(self) -> None:
        import firebase_admin
        from firebase_admin import credentials, firestore

        if not firebase_admin._apps:
            cred = credentials.Certificate(settings.firebase_credentials_path)
            firebase_admin.initialize_app(
                cred, {"projectId": settings.firebase_project_id} if settings.firebase_project_id else None
            )
        self._db = firestore.client()

    async def save_performance_result(self, system_id: str, result: PerformanceResponse) -> None:
        doc = self._db.collection(COLLECTION).document(system_id).collection("readings").document()
        doc.set(result.model_dump(mode="json"))

    async def get_latest_performance(self, system_id: str) -> Optional[PerformanceResponse]:
        docs = (
            self._db.collection(COLLECTION)
            .document(system_id)
            .collection("readings")
            .order_by("timestamp", direction="DESCENDING")
            .limit(1)
            .stream()
        )
        for d in docs:
            return PerformanceResponse(**d.to_dict())
        return None

    async def get_performance_history(
        self, system_id: str, limit: int = 50
    ) -> list[PerformanceResponse]:
        docs = (
            self._db.collection(COLLECTION)
            .document(system_id)
            .collection("readings")
            .order_by("timestamp", direction="DESCENDING")
            .limit(limit)
            .stream()
        )
        return [PerformanceResponse(**d.to_dict()) for d in docs]

    async def save_telemetry(self, system_id: str, sample: dict) -> None:
        doc = (
            self._db.collection(TELEMETRY_COLLECTION)
            .document(system_id)
            .collection("samples")
            .document()
        )
        doc.set(sample)

    async def get_telemetry(self, system_id: str, limit: int = 2000) -> list[dict]:
        docs = (
            self._db.collection(TELEMETRY_COLLECTION)
            .document(system_id)
            .collection("samples")
            .order_by("timestamp", direction="DESCENDING")
            .limit(limit)
            .stream()
        )
        # Stored newest-first; the diagnosis engine reads oldest-first.
        return list(reversed([d.to_dict() for d in docs]))


def _build_store() -> DBStore:
    if settings.firebase_credentials_path:
        try:
            logger.info("Firebase credentials found — using FirestoreStore.")
            return FirestoreStore()
        except Exception:
            logger.exception("Failed to initialize Firestore, falling back to in-memory store.")
    else:
        logger.info("No FIREBASE_CREDENTIALS_PATH set — using InMemoryStore (non-persistent).")
    return InMemoryStore()


db: DBStore = _build_store()
