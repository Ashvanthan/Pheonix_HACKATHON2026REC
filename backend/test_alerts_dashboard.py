"""
Verification for the alerts feed and the dashboard rollup.

Covers the two things that are easy to get quietly wrong here: the
`alert_id` -> `id` translation the Dart model depends on (a mismatch renders
as a feed of blank rows, not an error), and today's-energy integration over
the two different power field names the same collection can hold.

Nothing here touches Firestore or Open-Meteo. Store rows are hand-built and
the agents the dashboard calls are monkeypatched, so the suite stays fast,
deterministic and runnable offline.

Run with:  python -m unittest test_alerts_dashboard -v
"""

import asyncio
import unittest
from datetime import datetime, timedelta, timezone

from app.api import alerts as alerts_api
from app.api import dashboard as dashboard_api
from app.schemas.alerts import AgentType, AlertRecommendationCode, AlertSeverity
from app.services import analytics_service
from app.services.db_service import InMemoryStore

PASS = 0
FAIL = 0


def check(label: str, condition: bool, detail: str = "") -> None:
    """Mirrors test_forecast_agent.py's helper so failures read the same way."""
    global PASS, FAIL
    if condition:
        PASS += 1
        print(f"  PASS  {label}")
    else:
        FAIL += 1
        print(f"  FAIL  {label}" + (f"  -- {detail}" if detail else ""))
    assert condition, detail or label


def run(coro):
    return asyncio.run(coro)


# A row shaped exactly like the seeded Firestore documents.
def seeded_alert(
    alert_id: str,
    *,
    created_at: datetime,
    severity: str = "warning",
    agent_type: str = "performance",
    is_read: bool = False,
) -> dict:
    return {
        "alert_id": alert_id,
        "system_id": "system-002",
        "user_id": "demo-user-002",
        "agent_type": agent_type,
        "severity": severity,
        "recommendation_code": "CLEAN_PANELS",
        "title": "Solar performance reduced",
        "message": "SolarNexus generated a warning performance alert.",
        "is_read": is_read,
        "created_at": created_at,
    }


class AlertMappingTests(unittest.TestCase):
    def test_seeded_row_maps_onto_the_response(self):
        stamp = datetime(2026, 8, 19, 10, 15, tzinfo=timezone.utc)
        model = alerts_api.from_stored_row(seeded_alert("alert-002-01", created_at=stamp))

        check("seeded row parses", model is not None)
        check(
            "alert_id becomes id",
            model.id == "alert-002-01",
            f"got {model.id!r}",
        )
        check("agent_type parses", model.agent_type == AgentType.performance)
        check("severity parses", model.severity == AlertSeverity.warning)
        check(
            "recommendation_code parses",
            model.recommendation_code == AlertRecommendationCode.CLEAN_PANELS,
        )
        check("created_at preserved", model.created_at == stamp)
        check("title preserved", model.title == "Solar performance reduced")
        check("is_read preserved", model.is_read is False)

    def test_id_field_is_accepted_as_well_as_alert_id(self):
        """Rows this backend might write itself use `id`; both must work."""
        row = seeded_alert("x", created_at=datetime.now(timezone.utc))
        del row["alert_id"]
        row["id"] = "alert-from-id"
        model = alerts_api.from_stored_row(row)
        check("bare `id` row parses", model is not None and model.id == "alert-from-id")

    def test_row_without_any_identifier_is_dropped(self):
        row = seeded_alert("x", created_at=datetime.now(timezone.utc))
        del row["alert_id"]
        check("id-less row dropped", alerts_api.from_stored_row(row) is None)

    def test_seeded_row_missing_newer_fields_still_parses(self):
        """Defensive parsing, the trap get_ledger_entries fell into.

        A row predating parts of this contract must degrade to documented
        defaults rather than taking the whole feed down.
        """
        row = {"alert_id": "old-row", "system_id": "system-002"}
        model = alerts_api.from_stored_row(row)

        check("sparse row parses", model is not None)
        check("missing agent_type -> unknown", model.agent_type == AgentType.unknown)
        check("missing severity -> info", model.severity == AlertSeverity.info)
        check(
            "missing recommendation_code -> UNKNOWN",
            model.recommendation_code == AlertRecommendationCode.UNKNOWN,
        )
        check("missing created_at -> None", model.created_at is None)
        check("missing is_read -> False", model.is_read is False)

    def test_unrecognised_enum_values_fall_back_rather_than_raise(self):
        row = seeded_alert("weird", created_at=datetime.now(timezone.utc))
        row["severity"] = "catastrophic"
        row["agent_type"] = "nutrition"
        model = alerts_api.from_stored_row(row)

        check("unknown severity falls back", model.severity == AlertSeverity.info)
        check("unknown agent_type falls back", model.agent_type == AgentType.unknown)


class AlertOrderingTests(unittest.TestCase):
    def setUp(self):
        self.store = InMemoryStore()
        self.base = datetime(2026, 8, 19, 6, 0, tzinfo=timezone.utc)

    def test_newest_first(self):
        # Inserted oldest-last on purpose, so passing requires a real sort
        # rather than insertion order.
        rows = [
            seeded_alert("middle", created_at=self.base + timedelta(hours=2)),
            seeded_alert("newest", created_at=self.base + timedelta(hours=5)),
            seeded_alert("oldest", created_at=self.base),
        ]
        self.store._alerts["system-002"] = rows

        got = run(self.store.get_alerts("system-002"))
        check(
            "alerts sorted newest first",
            [r["alert_id"] for r in got] == ["newest", "middle", "oldest"],
            str([r["alert_id"] for r in got]),
        )

    def test_mixed_aware_and_missing_timestamps_do_not_crash_the_sort(self):
        """A tz-aware Firestore stamp and a row with no `created_at` at all
        must stay comparable — Python refuses to order naive against aware."""
        rows = [
            seeded_alert("has-stamp", created_at=self.base),
            {"alert_id": "no-stamp", "system_id": "system-002"},
        ]
        self.store._alerts["system-002"] = rows

        got = run(self.store.get_alerts("system-002"))
        check("mixed timestamp sort survives", len(got) == 2)
        check(
            "stamped row sorts ahead of the undated one",
            got[0]["alert_id"] == "has-stamp",
        )

    def test_empty_feed_returns_empty_list(self):
        got = run(self.store.get_alerts("system-with-nothing"))
        check("no alerts -> []", got == [])

    def test_limit_is_applied(self):
        self.store._alerts["system-002"] = [
            seeded_alert(f"a{i}", created_at=self.base + timedelta(hours=i))
            for i in range(10)
        ]
        got = run(self.store.get_alerts("system-002", limit=3))
        check("limit honoured", len(got) == 3)
        check("limit keeps the newest", got[0]["alert_id"] == "a9")


class TodayEnergyTests(unittest.TestCase):
    """`today_energy_kwh` integrates half-hourly readings since local midnight."""

    def setUp(self):
        # 14:00 IST on 19 Aug 2026 == 08:30 UTC.
        self.now = datetime(2026, 8, 19, 8, 30, tzinfo=timezone.utc)
        # Local midnight for that instant, expressed in UTC.
        self.local_midnight_utc = datetime(2026, 8, 18, 18, 30, tzinfo=timezone.utc)

    def rows_at(self, count: int, *, power_key: str, kw: float, start_offset_h: float = 1.0):
        start = self.local_midnight_utc + timedelta(hours=start_offset_h)
        return [
            {
                "timestamp": (start + timedelta(minutes=30 * i)).isoformat(),
                power_key: kw,
                "ghi_wm2": 700.0,
                "system_capacity_kw": 5.0,
            }
            for i in range(count)
        ]

    def test_no_readings_returns_zero_not_none(self):
        got = analytics_service.today_energy_kwh([], now=self.now)
        check("empty telemetry -> 0.0", got == 0.0, f"got {got!r}")
        check("empty telemetry is not None", got is not None)

    def test_backend_written_rows_integrate(self):
        # 6 readings x 2 kW x 0.5 h = 6.0 kWh, well under the elapsed-day cap.
        rows = self.rows_at(6, power_key="actual_power_kw", kw=2.0)
        got = analytics_service.today_energy_kwh(rows, now=self.now)
        check("actual_power_kw integrates to 6.0 kWh", got == 6.0, f"got {got}")

    def test_seeded_rows_using_ac_power_kw_also_integrate(self):
        """The field-name split that once made seeded readings read as zero."""
        rows = self.rows_at(6, power_key="ac_power_kw", kw=2.0)
        got = analytics_service.today_energy_kwh(rows, now=self.now)
        check("ac_power_kw integrates to 6.0 kWh", got == 6.0, f"got {got}")

    def test_yesterdays_readings_are_excluded(self):
        yesterday = [
            {
                "timestamp": (self.local_midnight_utc - timedelta(hours=3 + i)).isoformat(),
                "ac_power_kw": 4.0,
                "ghi_wm2": 700.0,
                "system_capacity_kw": 5.0,
            }
            for i in range(6)
        ]
        today = self.rows_at(4, power_key="ac_power_kw", kw=2.0)
        got = analytics_service.today_energy_kwh(yesterday + today, now=self.now)
        check("only today counts (4 x 2kW x 0.5h)", got == 4.0, f"got {got}")

    def test_demo_forced_ticks_cannot_exceed_the_elapsed_day(self):
        """demo_force_daylight pins ticks near local noon of the current date.

        A process running ten minutes has only a few such ticks; charging each
        a full half-hour would claim more energy than the day has produced.
        The elapsed-day cap is what prevents that.
        """
        # 06:00 IST == 00:30 UTC: only six local hours have elapsed.
        early = datetime(2026, 8, 19, 0, 30, tzinfo=timezone.utc)
        # 40 ticks at 5 kW would naively integrate to 100 kWh.
        rows = self.rows_at(40, power_key="actual_power_kw", kw=5.0, start_offset_h=0.5)
        got = analytics_service.today_energy_kwh(rows, now=early)
        check(
            "capped at mean power x elapsed local hours (5 kW x 6 h)",
            got <= 30.0,
            f"got {got}",
        )
        check("cap still returns a real figure", got > 0.0)

    def test_negative_power_does_not_subtract(self):
        rows = self.rows_at(2, power_key="actual_power_kw", kw=-3.0)
        got = analytics_service.today_energy_kwh(rows, now=self.now)
        check("negative readings floor at zero", got == 0.0, f"got {got}")


class DashboardCompositionTests(unittest.TestCase):
    """One failing section must not take the others down."""

    def setUp(self):
        self.store = InMemoryStore()
        self.store._alerts["system-002"] = [
            seeded_alert("alert-002-01", created_at=datetime(2026, 8, 19, tzinfo=timezone.utc))
        ]

        self._saved = {
            "db": dashboard_api.db,
            "alerts_db": alerts_api.db,
            "forecast": dashboard_api.forecast_agent.run,
            "advocate": dashboard_api.advocate_agent.current_from_ledger,
        }
        dashboard_api.db = self.store
        alerts_api.db = self.store

    def tearDown(self):
        dashboard_api.db = self._saved["db"]
        alerts_api.db = self._saved["alerts_db"]
        dashboard_api.forecast_agent.run = self._saved["forecast"]
        dashboard_api.advocate_agent.current_from_ledger = self._saved["advocate"]

    def test_failing_forecast_yields_null_section_and_keeps_the_rest(self):
        async def boom(system_id):
            raise RuntimeError("Open-Meteo unavailable")

        async def no_billing(system_id):
            return None

        dashboard_api.forecast_agent.run = boom
        dashboard_api.advocate_agent.current_from_ledger = no_billing

        result = run(dashboard_api.get_dashboard("system-002"))

        check("dashboard still returned", hasattr(result, "alerts"))
        check("failing forecast -> null section", result.forecast is None)
        check(
            "alerts section still populated",
            len(result.alerts) == 1 and result.alerts[0].id == "alert-002-01",
        )

    def test_unknown_system_is_a_404_not_an_envelope_of_nulls(self):
        async def boom(system_id):
            raise RuntimeError("unknown")

        async def no_billing(system_id):
            return None

        dashboard_api.forecast_agent.run = boom
        dashboard_api.advocate_agent.current_from_ledger = no_billing

        result = run(dashboard_api.get_dashboard("system-does-not-exist"))
        check("unknown system -> 404", getattr(result, "status_code", None) == 404)


class SystemProfileMappingTests(unittest.TestCase):
    def test_stored_field_names_map_onto_the_client_names(self):
        row = {
            "system_id": "system-002",
            "user_id": "demo-user-002",
            "system_capacity_kw": 5.5,
            "inverter_capacity_kw": 5.0,
            "inverter_model": "Growatt MIN 5000TL-X",
            "battery_capacity_kwh": 4.8,
            "latitude": 11.0168,
            "longitude": 76.9558,
            "tariff_inr_per_kwh": 6.5,
        }
        model = dashboard_api.system_from_row(row)

        check("profile parses", model is not None)
        check("system_capacity_kw -> capacity_kw", model.capacity_kw == 5.5)
        check("tariff_inr_per_kwh -> tariff_inr", model.tariff_inr == 6.5)
        check("system_id -> id", model.id == "system-002")
        check("inverter_model preserved", model.inverter_model == "Growatt MIN 5000TL-X")
        check("battery_capacity_kwh preserved", model.battery_capacity_kwh == 4.8)
        check(
            "no invented location label",
            model.location_label is None,
        )

    def test_profile_without_capacity_is_dropped_rather_than_faked(self):
        check(
            "capacity-less profile dropped",
            dashboard_api.system_from_row({"system_id": "x"}) is None,
        )


if __name__ == "__main__":
    unittest.main(verbosity=2, exit=False)
    print(f"\n{PASS} passed, {FAIL} failed")
