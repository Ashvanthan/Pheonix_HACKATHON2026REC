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
from datetime import datetime, timezone
from typing import Any, Optional

from app.core.config import settings
from app.schemas.performance import PerformanceResponse

logger = logging.getLogger(__name__)

SYSTEMS_COLLECTION = "solar_systems"
RESULTS_COLLECTION = "performance_results"
TELEMETRY_COLLECTION = "pv_readings"

# Advocate Agent (Agent 2) — flat collections, same pattern as above, filtered
# by a `system_id` field rather than nested subcollections. Names match
# CLAUDE.md §8's table exactly; both already exist (empty) in the project's
# real Firestore per test_firebase.py.
LEDGER_COLLECTION = "billing_records"
ADVOCATE_RESULTS_COLLECTION = "advocate_results"

# Forecast Agent (Agent 3). Both already exist and are seeded in the project's
# real Firestore; names match CLAUDE.md §8. `agent_reports` is read-only here
# (the consumption baseline's source); `energy_forecasts` is written.
FORECASTS_COLLECTION = "energy_forecasts"
REPORTS_COLLECTION = "agent_reports"

# The cross-agent alerts feed (CLAUDE.md §8). Read-only here — rows are seeded
# and, in a fuller deployment, written by whichever agent raised the alert.
ALERTS_COLLECTION = "alerts"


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

    # ── Advocate Agent: ledger + petitions ──────────────────────────────
    # A "ledger row" is one billing cycle: meter reading, billed credit,
    # forensic verdict. Keyed by (system_id, period_label) so a repeat
    # ingestion for the same cycle updates the same row rather than
    # duplicating it — mirrors MockSolarRepository._auditState's behaviour.

    async def get_ledger_entries(self, system_id: str) -> list[dict]:
        raise NotImplementedError

    async def upsert_ledger_entry(self, system_id: str, row: dict) -> None:
        raise NotImplementedError

    async def save_petition(self, system_id: str, petition: dict) -> None:
        raise NotImplementedError

    async def get_petition(self, system_id: str, petition_id: str) -> Optional[dict]:
        raise NotImplementedError

    async def get_latest_petition(self, system_id: str) -> Optional[dict]:
        raise NotImplementedError

    # ── Forecast Agent: reports (read) + forecasts (write) ───────────────
    # `agent_reports` rows carry a period's measured generation/consumption
    # and are the only measured demand signal in the project — the Forecast
    # Agent's consumption baseline is derived from them. `energy_forecasts`
    # stores each produced forecast.

    async def get_agent_reports(self, system_id: str, limit: int = 12) -> list[dict]:
        raise NotImplementedError

    async def save_forecast(self, system_id: str, forecast: dict) -> None:
        raise NotImplementedError

    async def get_latest_forecast(self, system_id: str) -> Optional[dict]:
        raise NotImplementedError

    async def get_forecast_history(self, system_id: str, limit: int = 50) -> list[dict]:
        raise NotImplementedError

    # ── Alerts feed ──────────────────────────────────────────────────────
    # Rows from all three agents in one collection, newest first. Sorted in
    # Python rather than with an `order_by` for the same reason every other
    # query in this module is: Firestore has no composite index for
    # `system_id + created_at`, and asking for one that does not exist makes
    # the query fail outright rather than merely run unsorted.

    async def get_alerts(self, system_id: str, limit: int = 50) -> list[dict]:
        raise NotImplementedError


class InMemoryStore(DBStore):
    """Default store until Firebase credentials are provided. Not persistent."""

    # Roughly six weeks of half-hourly daylight samples. Enough for a monthly
    # report, bounded so a long-running process cannot grow without limit.
    MAX_TELEMETRY = 4000

    def __init__(self) -> None:
        self._data: dict[str, list[PerformanceResponse]] = defaultdict(list)
        self._telemetry: dict[str, list[dict]] = defaultdict(list)
        self._ledger: dict[str, list[dict]] = defaultdict(list)
        self._petitions: dict[str, list[dict]] = defaultdict(list)
        self._forecasts: dict[str, list[dict]] = defaultdict(list)
        self._reports: dict[str, list[dict]] = defaultdict(list)
        self._alerts: dict[str, list[dict]] = defaultdict(list)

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

    async def get_ledger_entries(self, system_id: str) -> list[dict]:
        return list(self._ledger.get(system_id, []))

    async def upsert_ledger_entry(self, system_id: str, row: dict) -> None:
        rows = self._ledger[system_id]
        index = next(
            (i for i, r in enumerate(rows) if r.get("period_label") == row.get("period_label")),
            None,
        )
        if index is not None:
            rows[index] = row
        else:
            rows.append(row)

    async def save_petition(self, system_id: str, petition: dict) -> None:
        petitions = self._petitions[system_id]
        index = next((i for i, p in enumerate(petitions) if p.get("id") == petition.get("id")), None)
        if index is not None:
            petitions[index] = petition
        else:
            petitions.append(petition)

    async def get_petition(self, system_id: str, petition_id: str) -> Optional[dict]:
        return next(
            (p for p in self._petitions.get(system_id, []) if p.get("id") == petition_id), None
        )

    async def get_latest_petition(self, system_id: str) -> Optional[dict]:
        petitions = self._petitions.get(system_id, [])
        return petitions[-1] if petitions else None

    async def get_agent_reports(self, system_id: str, limit: int = 12) -> list[dict]:
        # Empty in memory: this store never runs the report writer. The
        # Forecast Agent's documented capacity-based fallback covers it.
        return list(self._reports.get(system_id, []))[-limit:]

    async def save_forecast(self, system_id: str, forecast: dict) -> None:
        payload = dict(forecast)
        payload["system_id"] = system_id
        self._forecasts[system_id].append(payload)

    async def get_latest_forecast(self, system_id: str) -> Optional[dict]:
        rows = self._forecasts.get(system_id)
        return rows[-1] if rows else None

    async def get_forecast_history(self, system_id: str, limit: int = 50) -> list[dict]:
        return list(reversed(self._forecasts.get(system_id, [])))[:limit]

    async def get_alerts(self, system_id: str, limit: int = 50) -> list[dict]:
        # Sorted the same way FirestoreStore sorts, rather than relying on
        # insertion order, so a test that seeds rows out of order gets the
        # same newest-first guarantee the real store gives.
        rows = list(self._alerts.get(system_id, []))
        rows.sort(key=lambda r: _sort_key_utc(r.get("created_at")), reverse=True)
        return rows[:limit]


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


def _sort_key_utc(value: Any) -> datetime:
    """`_parse_timestamp`, but always comparable against its own results.

    Python refuses to order a naive datetime against an aware one, and the
    alerts collection makes that collision reachable: Firestore hands back
    tz-aware `DatetimeWithNanoseconds` for `created_at`, while a seeded row
    that predates the field falls through to the naive `datetime.min`
    sentinel. Sorting the mixed list would raise TypeError part-way through
    and take the whole feed down over one incomplete row. Naive values are
    read as UTC — every timestamp this project writes is UTC — so the two
    shapes become comparable instead.
    """
    stamp = _parse_timestamp(value)
    if stamp.tzinfo is None:
        return stamp.replace(tzinfo=timezone.utc)
    return stamp.astimezone(timezone.utc)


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

    # ── Advocate Agent ───────────────────────────────────────────────────
    # Ledger rows live in `billing_records`, one flat doc per (system_id,
    # period_label) — upsert by re-finding and overwriting the doc id rather
    # than always .add()-ing, so a repeat ingestion for the same cycle
    # updates in place instead of duplicating the row. Petitions live in
    # `advocate_results` alongside the simple /advocate/analyze verdicts,
    # distinguished by a `record_type` field, since CLAUDE.md §8 does not
    # define a separate petitions table.

    async def get_ledger_entries(self, system_id: str) -> list[dict]:
        docs = self._db.collection(LEDGER_COLLECTION).where("system_id", "==", system_id).stream()
        # `billing_records` also holds an older, unrelated seeded schema (flat
        # bill uploads keyed by `billing_id`, fields like `exported_kwh` /
        # `bill_amount_inr` — no `id`/`period_label`/`meter_export_kwh`) that
        # predates the ledger feature. Only rows this backend's own
        # commit_ledger_entry() wrote carry `id` and `period_label`; anything
        # missing either is a different record type and must not be read as
        # a ledger row.
        return [
            data
            for d in docs
            if "id" in (data := d.to_dict()) and "period_label" in data
        ]

    async def upsert_ledger_entry(self, system_id: str, row: dict) -> None:
        payload = dict(row)
        payload["system_id"] = system_id
        existing = list(
            self._db.collection(LEDGER_COLLECTION)
            .where("system_id", "==", system_id)
            .where("period_label", "==", row.get("period_label"))
            .limit(1)
            .stream()
        )
        if existing:
            self._db.collection(LEDGER_COLLECTION).document(existing[0].id).set(payload)
        else:
            self._db.collection(LEDGER_COLLECTION).add(payload)

    async def save_petition(self, system_id: str, petition: dict) -> None:
        payload = dict(petition)
        payload["system_id"] = system_id
        payload["record_type"] = "petition"
        existing = list(
            self._db.collection(ADVOCATE_RESULTS_COLLECTION)
            .where("system_id", "==", system_id)
            .where("record_type", "==", "petition")
            .where("id", "==", petition.get("id"))
            .limit(1)
            .stream()
        )
        if existing:
            self._db.collection(ADVOCATE_RESULTS_COLLECTION).document(existing[0].id).set(payload)
        else:
            self._db.collection(ADVOCATE_RESULTS_COLLECTION).add(payload)

    async def get_petition(self, system_id: str, petition_id: str) -> Optional[dict]:
        docs = list(
            self._db.collection(ADVOCATE_RESULTS_COLLECTION)
            .where("system_id", "==", system_id)
            .where("record_type", "==", "petition")
            .where("id", "==", petition_id)
            .limit(1)
            .stream()
        )
        return docs[0].to_dict() if docs else None

    async def get_latest_petition(self, system_id: str) -> Optional[dict]:
        docs = [
            d.to_dict()
            for d in self._db.collection(ADVOCATE_RESULTS_COLLECTION)
            .where("system_id", "==", system_id)
            .where("record_type", "==", "petition")
            .stream()
        ]
        if not docs:
            return None
        docs.sort(key=lambda r: _parse_timestamp(r.get("generated_at")))
        return docs[-1]

    # ── Forecast Agent ───────────────────────────────────────────────────

    async def get_agent_reports(self, system_id: str, limit: int = 12) -> list[dict]:
        docs = [
            d.to_dict()
            for d in self._db.collection(REPORTS_COLLECTION)
            .where("system_id", "==", system_id)
            .stream()
        ]
        # Defensive, for the same reason get_ledger_entries is: a shared
        # collection can hold rows from an older schema. A report is only
        # usable to the consumption baseline if it actually carries
        # `consumption_kwh`; anything else is a different record and is
        # dropped rather than parsed into a zero that would read as
        # "this household used nothing".
        usable = [d for d in docs if isinstance(d, dict) and d.get("consumption_kwh") is not None]
        usable.sort(key=lambda r: _parse_timestamp(r.get("period_end")))
        return usable[-limit:]

    async def save_forecast(self, system_id: str, forecast: dict) -> None:
        payload = dict(forecast)
        payload["system_id"] = system_id
        self._db.collection(FORECASTS_COLLECTION).add(payload)

    async def get_latest_forecast(self, system_id: str) -> Optional[dict]:
        rows = await self.get_forecast_history(system_id, limit=1)
        return rows[0] if rows else None

    async def get_forecast_history(self, system_id: str, limit: int = 50) -> list[dict]:
        docs = [
            d.to_dict()
            for d in self._db.collection(FORECASTS_COLLECTION)
            .where("system_id", "==", system_id)
            .stream()
        ]
        # The seeded `energy_forecasts` rows predate this agent and lack
        # `daily_forecast` and `generated_at`; they are still valid forecasts
        # and are kept, with the reader (api/forecast.py) filling the missing
        # list with an empty one. Rows missing the core contract field are a
        # different record shape and are dropped.
        usable = [
            d
            for d in docs
            if isinstance(d, dict) and d.get("predicted_generation_kwh") is not None
        ]
        usable.sort(
            key=lambda r: _parse_timestamp(r.get("generated_at") or r.get("forecast_date")),
            reverse=True,
        )
        return usable[:limit]

    # ── Alerts feed ──────────────────────────────────────────────────────

    async def get_alerts(self, system_id: str, limit: int = 50) -> list[dict]:
        docs = [
            d.to_dict()
            for d in self._db.collection(ALERTS_COLLECTION)
            .where("system_id", "==", system_id)
            .stream()
        ]
        # Defensive for the same reason get_ledger_entries and
        # get_agent_reports are: a shared collection can hold rows from an
        # older or unrelated schema. A row is only usable as an alert if it
        # carries an identifier — everything else the response needs has a
        # documented default (severity/agent_type fall back to their
        # "unknown"-ish members, is_read to False), but an alert with no id
        # cannot be dismissed or deduplicated by the client, so it is
        # dropped rather than surfaced with a fabricated one.
        usable = [
            d
            for d in docs
            if isinstance(d, dict) and (d.get("alert_id") or d.get("id"))
        ]
        usable.sort(key=lambda r: _sort_key_utc(r.get("created_at")), reverse=True)
        return usable[:limit]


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
