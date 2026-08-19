"""
Database abstraction for the Performance Agent.

Two implementations behind one interface:

  - InMemoryStore   -> no credentials needed, resets on restart. Used when
                       Firebase is not configured, and as the safe fallback
                       if Firestore initialization fails for any reason.
  - FirestoreStore  -> activates once FIREBASE_CREDENTIALS_PATH is set and
                       `firebase-admin` is installed. Nothing else in the
                       codebase needs to change — api/performance.py and
                       scheduler_service.py only ever talk to `db`.

Collection layout matches what is *actually* seeded in the project's
Firestore, not the nested-subcollection shape this module used before:

    solar_systems      flat docs, keyed by `system_id` field
    pv_readings        flat docs, keyed by `system_id` field, one per reading
    performance_results flat docs, keyed by `system_id` field, one per verdict

This was a real bug: the previous version wrote to
`performance_results/{system_id}/readings/{auto}`, a nested path that shares
no data with the flat `performance_results` collection the project already
had 500 real documents in. Every write would have landed in a second, empty
tree sitting next to the seeded one. Firestore also has no composite index for
`system_id + timestamp` here, so queries filter by `system_id` alone and sort
client-side rather than requesting an index that does not exist yet.
"""

from __future__ import annotations

import logging
from collections import defaultdict
from datetime import datetime
from typing import Any, Optional

from app.core.config import settings
from app.schemas.performance import PerformanceResponse

logger = logging.getLogger(__name__)

SYSTEMS_COLLECTION = "solar_systems"
RESULTS_COLLECTION = "performance_results"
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

    # ── System profiles ─────────────────────────────────────────────────
    # Physical installation facts (location, capacity, tariff) that the
    # simulator and the expected-power model both need. Real deployments have
    # these seeded already; only InMemoryStore invents a placeholder.

    async def get_system_profile(self, system_id: str) -> Optional[dict]:
        raise NotImplementedError

    async def list_system_ids(self) -> list[str]:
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

    async def get_system_profile(self, system_id: str) -> Optional[dict]:
        return None

    async def list_system_ids(self) -> list[str]:
        return list(self._telemetry.keys())


def _parse_timestamp(value: Any) -> datetime:
    """Firestore returns its own `DatetimeWithNanoseconds`; ISO strings arrive
    from documents this backend wrote itself. Sorting needs one common type."""
    if isinstance(value, datetime):
        return value
    if isinstance(value, str):
        try:
            return datetime.fromisoformat(value)
        except ValueError:
            pass
    return datetime.min


class FirestoreStore(DBStore):
    """
    Firestore-backed store, reading and writing the project's real schema.

    Requires `firebase-admin` (already in requirements.txt) and a service
    account JSON. Never point Flutter at these credentials — this class only
    runs inside the FastAPI backend.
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
        payload = result.model_dump(mode="json")
        payload["system_id"] = system_id
        self._db.collection(RESULTS_COLLECTION).add(payload)

    async def get_latest_performance(self, system_id: str) -> Optional[PerformanceResponse]:
        docs = [
            d.to_dict()
            for d in self._db.collection(RESULTS_COLLECTION)
            .where("system_id", "==", system_id)
            .stream()
        ]
        if not docs:
            return None
        docs.sort(key=lambda r: _parse_timestamp(r.get("timestamp")))
        return PerformanceResponse(**_strip_unknown_fields(docs[-1]))

    async def get_performance_history(
        self, system_id: str, limit: int = 50
    ) -> list[PerformanceResponse]:
        docs = [
            d.to_dict()
            for d in self._db.collection(RESULTS_COLLECTION)
            .where("system_id", "==", system_id)
            .stream()
        ]
        docs.sort(key=lambda r: _parse_timestamp(r.get("timestamp")), reverse=True)
        return [PerformanceResponse(**_strip_unknown_fields(d)) for d in docs[:limit]]

    async def save_telemetry(self, system_id: str, sample: dict) -> None:
        payload = dict(sample)
        payload["system_id"] = system_id
        self._db.collection(TELEMETRY_COLLECTION).add(payload)

    async def get_telemetry(self, system_id: str, limit: int = 2000) -> list[dict]:
        docs = [
            d.to_dict()
            for d in self._db.collection(TELEMETRY_COLLECTION)
            .where("system_id", "==", system_id)
            .stream()
        ]
        docs.sort(key=lambda r: _parse_timestamp(r.get("timestamp")))
        return docs[-limit:]

    async def get_system_profile(self, system_id: str) -> Optional[dict]:
        docs = list(
            self._db.collection(SYSTEMS_COLLECTION)
            .where("system_id", "==", system_id)
            .limit(1)
            .stream()
        )
        return docs[0].to_dict() if docs else None

    async def list_system_ids(self) -> list[str]:
        return [
            d.to_dict()["system_id"]
            for d in self._db.collection(SYSTEMS_COLLECTION).stream()
            if "system_id" in d.to_dict()
        ]


def _strip_unknown_fields(doc: dict) -> dict:
    """Drop any key `PerformanceResponse` does not declare.

    The seeded demo documents predate the v2 schema (no `explanation`,
    `loss_breakdown`, `prediction`) but also carry no *extra* fields Pydantic
    would reject — this exists as a defensive filter so a document with stray
    keys from a different schema version does not crash parsing.
    """
    allowed = set(PerformanceResponse.model_fields.keys())
    return {k: v for k, v in doc.items() if k in allowed}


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
