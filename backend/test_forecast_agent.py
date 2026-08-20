"""
Verification for the Forecast Agent's pure logic layers: daily generation
integration, the consumption baseline (including period-length scaling and
the no-reports fallback), shortfall math, severity thresholds and
recommendation selection.

Nothing here touches Open-Meteo or Firestore — hourly weather and
`agent_reports` rows are hand-constructed, so the suite stays fast,
deterministic and runnable offline. The physics itself
(`solar_service.expected_ac_power_kw`) is exercised for real; only its
inputs are synthetic.

Run with:  python -m unittest test_forecast_agent -v
"""

import unittest
from datetime import datetime, timedelta, timezone

from app.core.config import settings
from app.schemas.forecast import (
    DailyForecastModel,
    ForecastRecommendationCode,
    ForecastResponse,
    ForecastSeverity,
)
from app.services import forecast_service

PASS = 0
FAIL = 0


def check(label: str, condition: bool, detail: str = "") -> None:
    """Mirrors test_advocate_agent.py's helper so failures read the same way."""
    global PASS, FAIL
    if condition:
        PASS += 1
        print(f"  PASS  {label}")
    else:
        FAIL += 1
        print(f"  FAIL  {label}" + (f"  -- {detail}" if detail else ""))
    assert condition, detail or label


# Coimbatore — the same coordinates the scheduler's fallback system uses.
LAT, LON = 11.0168, 76.9558


def synthetic_day(day_offset: int, *, peak_ghi: float, cloud: float) -> list[dict]:
    """24 hourly rows with a crude bell-shaped irradiance curve.

    Not meant to be meteorologically exact — only to be daylight-shaped, so
    the integration has real night hours to skip and real daylight hours to
    accumulate.
    """
    base = datetime(2026, 3, 15, tzinfo=timezone.utc) + timedelta(days=day_offset)
    rows = []
    for hour in range(24):
        if 6 <= hour <= 18:
            # 0 at 6 and 18, peak at noon.
            shape = 1.0 - abs(hour - 12) / 6.0
            ghi = peak_ghi * shape
        else:
            ghi = 0.0
        rows.append(
            {
                "timestamp": base.replace(hour=hour),
                "ghi_wm2": round(ghi, 1),
                "cloud_cover_pct": cloud,
                "ambient_temp_c": 30.0,
            }
        )
    return rows


def synthetic_week(*, peak_ghi: float = 900.0, cloud: float = 20.0) -> list[dict]:
    rows: list[dict] = []
    for day in range(7):
        rows.extend(synthetic_day(day, peak_ghi=peak_ghi, cloud=cloud))
    return rows


class TestDailyGenerationIntegration(unittest.TestCase):
    def test_seven_days_produced(self):
        print("\n--- Daily kWh integration from synthetic hourly weather ---")
        days = forecast_service.daily_generation_forecast(
            synthetic_week(),
            latitude=LAT,
            longitude=LON,
            system_capacity_kw=5.0,
        )
        check("seven forecast days produced", len(days) == 7, f"got {len(days)}")
        check(
            "days are in chronological order",
            all(days[i].day < days[i + 1].day for i in range(len(days) - 1)),
        )

    def test_clear_day_generates_plausible_energy(self):
        days = forecast_service.daily_generation_forecast(
            synthetic_week(peak_ghi=900.0, cloud=10.0),
            latitude=LAT,
            longitude=LON,
            system_capacity_kw=5.0,
        )
        first = days[0]
        # A 5 kW array on a clear day plausibly makes roughly 15-30 kWh. The
        # bound is loose on purpose: this asserts the integration is in the
        # right order of magnitude, not that the physics equals a fixed number
        # (that belongs to solar_service's own calibration, which this must
        # not re-litigate).
        check(
            "clear day yields plausible kWh for a 5 kW array",
            5.0 < first.generation_kwh < 45.0,
            f"got {first.generation_kwh}",
        )
        check(
            "daytime mean GHI is reported and non-zero",
            first.ghi_wm2 > 0,
            f"got {first.ghi_wm2}",
        )
        check("cloud cover carried through", first.cloud_cover_pct == 10.0)

    def test_night_hours_excluded_from_means(self):
        """Night rows must not drag the daytime GHI/cloud means toward zero."""
        rows = synthetic_day(0, peak_ghi=800.0, cloud=50.0)
        days = forecast_service.daily_generation_forecast(
            rows, latitude=LAT, longitude=LON, system_capacity_kw=5.0
        )
        daylight = [r["ghi_wm2"] for r in rows if r["ghi_wm2"] >= forecast_service.DAYLIGHT_GHI_FLOOR_WM2]
        expected_mean = round(sum(daylight) / len(daylight), 1)
        check(
            "GHI mean uses daylight hours only",
            abs(days[0].ghi_wm2 - expected_mean) < 0.2,
            f"{days[0].ghi_wm2} vs {expected_mean}",
        )

    def test_dark_week_generates_nothing(self):
        """No irradiance must produce zero, never a fabricated fallback."""
        dark = [
            {"timestamp": r["timestamp"], "ghi_wm2": 0.0, "cloud_cover_pct": 100.0, "ambient_temp_c": 22.0}
            for r in synthetic_week()
        ]
        days = forecast_service.daily_generation_forecast(
            dark, latitude=LAT, longitude=LON, system_capacity_kw=5.0
        )
        check("zero irradiance yields zero generation", all(d.generation_kwh == 0.0 for d in days))

    def test_cloudier_week_generates_less(self):
        clear = forecast_service.total_generation_kwh(
            forecast_service.daily_generation_forecast(
                synthetic_week(peak_ghi=900.0),
                latitude=LAT,
                longitude=LON,
                system_capacity_kw=5.0,
            )
        )
        overcast = forecast_service.total_generation_kwh(
            forecast_service.daily_generation_forecast(
                synthetic_week(peak_ghi=250.0),
                latitude=LAT,
                longitude=LON,
                system_capacity_kw=5.0,
            )
        )
        check(
            "lower irradiance yields lower generation",
            overcast < clear,
            f"overcast {overcast} vs clear {clear}",
        )

    def test_total_matches_sum_of_days(self):
        days = forecast_service.daily_generation_forecast(
            synthetic_week(), latitude=LAT, longitude=LON, system_capacity_kw=5.0
        )
        total = forecast_service.total_generation_kwh(days)
        check(
            "weekly total equals the sum of the daily rows",
            abs(total - sum(d.generation_kwh for d in days)) < 0.01,
        )

    def test_horizon_truncates(self):
        days = forecast_service.daily_generation_forecast(
            synthetic_week(),
            latitude=LAT,
            longitude=LON,
            system_capacity_kw=5.0,
            horizon_days=3,
        )
        check("horizon_days truncates the output", len(days) == 3, f"got {len(days)}")

    def test_iso_string_timestamps_accepted(self):
        rows = [
            {**r, "timestamp": r["timestamp"].isoformat()}
            for r in synthetic_day(0, peak_ghi=800.0, cloud=30.0)
        ]
        days = forecast_service.daily_generation_forecast(
            rows, latitude=LAT, longitude=LON, system_capacity_kw=5.0
        )
        check("ISO-string timestamps parse", len(days) == 1 and days[0].generation_kwh > 0)


class TestConsumptionBaseline(unittest.TestCase):
    def test_weekly_row_used_directly(self):
        print("\n--- Consumption baseline from agent_reports ---")
        reports = [
            {
                "report_type": "weekly",
                "period_start": "2026-03-01T00:00:00+00:00",
                "period_end": "2026-03-08T00:00:00+00:00",
                "consumption_kwh": 70.0,
            }
        ]
        baseline = forecast_service.consumption_baseline_kwh(
            reports, system_capacity_kw=5.0, horizon_days=7
        )
        check(
            "a 7-day row maps to itself over a 7-day horizon",
            abs(baseline.kwh - 70.0) < 0.01,
            f"got {baseline.kwh}",
        )
        check("basis reported as measured", baseline.basis == "agent_reports")
        check("sample count recorded", baseline.sample_count == 1)

    def test_monthly_row_is_scaled_down(self):
        """A 30-day row must NOT be used raw as a 7-day baseline."""
        reports = [
            {
                "report_type": "monthly",
                "period_start": "2026-02-01T00:00:00+00:00",
                "period_end": "2026-03-03T00:00:00+00:00",  # 30 days
                "consumption_kwh": 300.0,
            }
        ]
        baseline = forecast_service.consumption_baseline_kwh(
            reports, system_capacity_kw=5.0, horizon_days=7
        )
        check(
            "a 30-day 300 kWh row becomes 70 kWh over 7 days",
            abs(baseline.kwh - 70.0) < 0.01,
            f"got {baseline.kwh}",
        )
        check(
            "the monthly figure is not passed through raw",
            baseline.kwh < 300.0,
        )

    def test_report_type_used_when_period_unreadable(self):
        reports = [{"report_type": "monthly", "consumption_kwh": 300.0}]
        baseline = forecast_service.consumption_baseline_kwh(
            reports, system_capacity_kw=5.0, horizon_days=7
        )
        check(
            "report_type supplies the span when dates are missing",
            abs(baseline.kwh - 70.0) < 0.01,
            f"got {baseline.kwh}",
        )

    def test_most_recent_rows_are_preferred_and_averaged(self):
        reports = [
            {
                "report_type": "weekly",
                "period_start": "2026-01-01T00:00:00+00:00",
                "period_end": "2026-01-08T00:00:00+00:00",
                "consumption_kwh": 200.0,  # stale outlier, must be excluded
            },
            {
                "report_type": "weekly",
                "period_start": "2026-03-01T00:00:00+00:00",
                "period_end": "2026-03-08T00:00:00+00:00",
                "consumption_kwh": 70.0,
            },
            {
                "report_type": "weekly",
                "period_start": "2026-03-08T00:00:00+00:00",
                "period_end": "2026-03-15T00:00:00+00:00",
                "consumption_kwh": 80.0,
            },
        ]
        baseline = forecast_service.consumption_baseline_kwh(
            reports, system_capacity_kw=5.0, horizon_days=7, samples=2
        )
        check(
            "the two newest rows average to 75 kWh",
            abs(baseline.kwh - 75.0) < 0.01,
            f"got {baseline.kwh}",
        )
        check("the stale 200 kWh row was not used", baseline.kwh < 100.0)
        check("sample count reflects the limit", baseline.sample_count == 2)

    def test_mixed_period_lengths_normalise_before_averaging(self):
        reports = [
            {  # 7 days, 70 kWh -> 10 kWh/day
                "report_type": "weekly",
                "period_start": "2026-03-08T00:00:00+00:00",
                "period_end": "2026-03-15T00:00:00+00:00",
                "consumption_kwh": 70.0,
            },
            {  # 30 days, 360 kWh -> 12 kWh/day
                "report_type": "monthly",
                "period_start": "2026-02-01T00:00:00+00:00",
                "period_end": "2026-03-03T00:00:00+00:00",
                "consumption_kwh": 360.0,
            },
        ]
        baseline = forecast_service.consumption_baseline_kwh(
            reports, system_capacity_kw=5.0, horizon_days=7, samples=2
        )
        # (10 + 12) / 2 = 11 kWh/day * 7 = 77 kWh
        check(
            "weekly and monthly rows normalise to a daily rate before averaging",
            abs(baseline.kwh - 77.0) < 0.01,
            f"got {baseline.kwh}",
        )

    def test_no_reports_falls_back_to_capacity_estimate(self):
        baseline = forecast_service.consumption_baseline_kwh(
            [], system_capacity_kw=5.0, horizon_days=7
        )
        expected = 5.0 * settings.forecast_fallback_consumption_kwh_per_kw_day * 7
        check(
            "empty reports use the documented capacity estimate",
            abs(baseline.kwh - expected) < 0.01,
            f"got {baseline.kwh}",
        )
        check(
            "the fallback labels itself an estimate, not a measurement",
            baseline.basis == "capacity_estimate",
        )
        check("fallback reports zero samples", baseline.sample_count == 0)

    def test_fallback_scales_with_capacity(self):
        small = forecast_service.consumption_baseline_kwh([], system_capacity_kw=3.0)
        large = forecast_service.consumption_baseline_kwh([], system_capacity_kw=10.0)
        check("the capacity fallback scales with system size", large.kwh > small.kwh)

    def test_malformed_rows_are_skipped_not_crashed(self):
        """Seeded rows of a different shape must not break the baseline."""
        reports = [
            {"legacy_field": 1},                                  # no consumption_kwh
            {"consumption_kwh": None, "report_type": "weekly"},   # null value
            {"consumption_kwh": "not-a-number", "report_type": "weekly"},
            {"consumption_kwh": 0.0, "report_type": "weekly"},    # zero
            {"consumption_kwh": 70.0},                            # no span at all
            {
                "report_type": "weekly",
                "period_start": "2026-03-01T00:00:00+00:00",
                "period_end": "2026-03-08T00:00:00+00:00",
                "consumption_kwh": 70.0,
            },
        ]
        baseline = forecast_service.consumption_baseline_kwh(
            reports, system_capacity_kw=5.0, horizon_days=7
        )
        check(
            "only the one well-formed row is used",
            abs(baseline.kwh - 70.0) < 0.01 and baseline.sample_count == 1,
            f"got {baseline.kwh} from {baseline.sample_count} samples",
        )

    def test_all_rows_malformed_falls_back(self):
        baseline = forecast_service.consumption_baseline_kwh(
            [{"junk": True}, {"consumption_kwh": None}],
            system_capacity_kw=5.0,
        )
        check(
            "unusable rows fall through to the estimate rather than zero",
            baseline.basis == "capacity_estimate" and baseline.kwh > 0,
        )

    def test_datetime_objects_accepted(self):
        """Firestore hands back datetime objects, not ISO strings."""
        reports = [
            {
                "report_type": "weekly",
                "period_start": datetime(2026, 3, 1, tzinfo=timezone.utc),
                "period_end": datetime(2026, 3, 8, tzinfo=timezone.utc),
                "consumption_kwh": 70.0,
            }
        ]
        baseline = forecast_service.consumption_baseline_kwh(
            reports, system_capacity_kw=5.0, horizon_days=7
        )
        check(
            "native datetime period boundaries parse",
            abs(baseline.kwh - 70.0) < 0.01,
            f"got {baseline.kwh}",
        )


class TestShortfall(unittest.TestCase):
    def test_shortage_is_positive(self):
        print("\n--- Shortfall math ---")
        check(
            "consumption above generation gives a positive shortfall",
            forecast_service.shortfall_kwh(75.0, 40.0) == 35.0,
        )

    def test_surplus_is_negative(self):
        """The Dart surplusKwh getter reads a negative shortfall as surplus."""
        gap = forecast_service.shortfall_kwh(40.0, 75.0)
        check("generation above consumption gives a negative shortfall", gap == -35.0)
        # Mirror of ForecastResult.surplusKwh in forecast_result.dart.
        surplus = -gap if gap < 0 else 0
        check("that negative value reads as a 35 kWh surplus", surplus == 35.0)
        check("hasShortfall would be false", not (gap > 0))

    def test_exact_balance_is_zero(self):
        check("balanced week gives zero shortfall", forecast_service.shortfall_kwh(50.0, 50.0) == 0.0)

    def test_coverage_fraction(self):
        check(
            "coverage is generation over consumption",
            abs(forecast_service.coverage_fraction(100.0, 40.0) - 0.4) < 1e-9,
        )
        check(
            "zero consumption counts as fully covered",
            forecast_service.coverage_fraction(0.0, 10.0) == 1.0,
        )


class TestSeverityThresholds(unittest.TestCase):
    """Boundaries are read from settings so a retune moves the test with it."""

    def test_surplus_is_info(self):
        print("\n--- Severity thresholds ---")
        check(
            "a surplus week is info",
            forecast_service.severity_for(50.0, 80.0) is ForecastSeverity.info,
        )

    def test_just_above_warning_boundary_is_info(self):
        consumption = 100.0
        generation = consumption * (settings.forecast_coverage_warning + 0.02)
        check(
            "coverage just above the warning threshold stays info",
            forecast_service.severity_for(consumption, generation) is ForecastSeverity.info,
        )

    def test_just_below_warning_boundary_is_warning(self):
        consumption = 100.0
        generation = consumption * (settings.forecast_coverage_warning - 0.02)
        check(
            "coverage just below the warning threshold is warning",
            forecast_service.severity_for(consumption, generation) is ForecastSeverity.warning,
        )

    def test_just_above_critical_boundary_is_warning(self):
        consumption = 100.0
        generation = consumption * (settings.forecast_coverage_critical + 0.02)
        check(
            "coverage just above the critical threshold is warning",
            forecast_service.severity_for(consumption, generation) is ForecastSeverity.warning,
        )

    def test_just_below_critical_boundary_is_critical(self):
        consumption = 100.0
        generation = consumption * (settings.forecast_coverage_critical - 0.02)
        check(
            "coverage just below the critical threshold is critical",
            forecast_service.severity_for(consumption, generation) is ForecastSeverity.critical,
        )

    def test_near_total_shortfall_is_critical(self):
        check(
            "almost no generation against real demand is critical",
            forecast_service.severity_for(100.0, 5.0) is ForecastSeverity.critical,
        )

    def test_battery_absorbs_a_small_gap(self):
        """A gap the battery fully covers is not an event worth alerting on."""
        without = forecast_service.severity_for(100.0, 86.0, battery_capacity_kwh=0.0)
        with_battery = forecast_service.severity_for(100.0, 86.0, battery_capacity_kwh=20.0)
        check("a 14 kWh gap with no storage is a warning", without is ForecastSeverity.warning)
        check(
            "the same gap under a 20 kWh battery is info",
            with_battery is ForecastSeverity.info,
        )

    def test_battery_cannot_rescue_a_large_gap(self):
        check(
            "a small battery does not downgrade a severe shortfall to info",
            forecast_service.severity_for(100.0, 10.0, battery_capacity_kwh=5.0)
            is ForecastSeverity.critical,
        )


class TestRecommendationSelection(unittest.TestCase):
    def test_info_monitors(self):
        print("\n--- Recommendation selection ---")
        check(
            "info recommends MONITOR",
            forecast_service.recommendation_for(ForecastSeverity.info)
            is ForecastRecommendationCode.MONITOR,
        )

    def test_warning_without_battery_reduces_usage(self):
        check(
            "warning with no storage recommends REDUCE_USAGE",
            forecast_service.recommendation_for(
                ForecastSeverity.warning, battery_capacity_kwh=0.0
            )
            is ForecastRecommendationCode.REDUCE_USAGE,
        )

    def test_warning_with_battery_also_prepares_backup(self):
        check(
            "warning with storage recommends REDUCE_USAGE_AND_PREPARE_BACKUP",
            forecast_service.recommendation_for(
                ForecastSeverity.warning, battery_capacity_kwh=5.0
            )
            is ForecastRecommendationCode.REDUCE_USAGE_AND_PREPARE_BACKUP,
        )

    def test_critical_always_prepares_backup(self):
        for battery in (0.0, 5.0):
            check(
                f"critical recommends REDUCE_USAGE_AND_PREPARE_BACKUP (battery={battery})",
                forecast_service.recommendation_for(
                    ForecastSeverity.critical, battery_capacity_kwh=battery
                )
                is ForecastRecommendationCode.REDUCE_USAGE_AND_PREPARE_BACKUP,
            )

    def test_every_code_is_in_the_dart_enum(self):
        """Every code this agent can emit must be a value the Flutter app knows.

        `RecommendationCode.fromWire` falls back to `unknown` rather than
        throwing, so a mismatch would not crash the app — it would silently
        render a raw code string to the user, which is worse than a test
        failure here.
        """
        dart_values = {
            "CLEAN_PANELS",
            "CHECK_SHADING",
            "CHECK_INVERTER",
            "MONITOR",
            "PREPARE_BACKUP",
            "REDUCE_USAGE",
            "REVIEW_BILL",
            "REDUCE_USAGE_AND_PREPARE_BACKUP",
        }
        emitted = {c.value for c in ForecastRecommendationCode}
        check(
            "all forecast recommendation codes exist in the Dart enum",
            emitted <= dart_values,
            f"unknown to Flutter: {emitted - dart_values}",
        )


class TestResponseContract(unittest.TestCase):
    """The serialised payload must match forecast_result.dart field for field."""

    def _sample(self) -> ForecastResponse:
        return ForecastResponse(
            severity=ForecastSeverity.warning,
            predicted_generation_kwh=40.0,
            historical_consumption_kwh=75.0,
            shortfall_kwh=35.0,
            battery_capacity_kwh=5.0,
            forecast_period_days=7,
            daily_forecast=[
                DailyForecastModel(
                    date=(datetime(2026, 3, 15) + timedelta(days=i)).date(),
                    predicted_generation_kwh=5.8,
                    cloud_cover_pct=60.0,
                    ghi_wm2=300.0,
                )
                for i in range(7)
            ],
            recommendation_code=ForecastRecommendationCode.REDUCE_USAGE_AND_PREPARE_BACKUP,
        )

    def test_required_dart_fields_present(self):
        print("\n--- Response contract (CLAUDE.md Section 10) ---")
        payload = self._sample().model_dump(mode="json")
        for field in (
            "agent_type",
            "severity",
            "predicted_generation_kwh",
            "historical_consumption_kwh",
            "shortfall_kwh",
            "battery_capacity_kwh",
            "forecast_period_days",
            "daily_forecast",
            "recommendation_code",
            "model_version",
        ):
            check(f"payload carries '{field}'", field in payload)

    def test_daily_rows_carry_dart_fields(self):
        payload = self._sample().model_dump(mode="json")
        row = payload["daily_forecast"][0]
        for field in ("date", "predicted_generation_kwh", "cloud_cover_pct", "ghi_wm2"):
            check(f"daily row carries '{field}'", field in row)
        check("agent_type is 'forecast'", payload["agent_type"] == "forecast")

    def test_negative_shortfall_survives_serialisation(self):
        payload = ForecastResponse(
            severity=ForecastSeverity.info,
            predicted_generation_kwh=80.0,
            historical_consumption_kwh=50.0,
            shortfall_kwh=forecast_service.shortfall_kwh(50.0, 80.0),
            battery_capacity_kwh=0.0,
            forecast_period_days=7,
            recommendation_code=ForecastRecommendationCode.MONITOR,
        ).model_dump(mode="json")
        check(
            "a surplus serialises as a negative shortfall, not a clamped zero",
            payload["shortfall_kwh"] == -30.0,
            f"got {payload['shortfall_kwh']}",
        )


class TestEndToEndPureChain(unittest.TestCase):
    """Weather in, verdict out — the whole pure pipeline with no I/O."""

    def test_clear_week_against_modest_demand_is_info(self):
        print("\n--- Pure end-to-end chain ---")
        days = forecast_service.daily_generation_forecast(
            synthetic_week(peak_ghi=900.0, cloud=10.0),
            latitude=LAT,
            longitude=LON,
            system_capacity_kw=5.0,
        )
        generation = forecast_service.total_generation_kwh(days)
        baseline = forecast_service.consumption_baseline_kwh(
            [
                {
                    "report_type": "weekly",
                    "period_start": "2026-03-01T00:00:00+00:00",
                    "period_end": "2026-03-08T00:00:00+00:00",
                    "consumption_kwh": 20.0,
                }
            ],
            system_capacity_kw=5.0,
        )
        gap = forecast_service.shortfall_kwh(baseline.kwh, generation)
        severity = forecast_service.severity_for(baseline.kwh, generation)
        check("a clear week easily covers 20 kWh of demand", gap < 0, f"gap {gap}")
        check("that week is info severity", severity is ForecastSeverity.info)
        check(
            "and recommends MONITOR",
            forecast_service.recommendation_for(severity)
            is ForecastRecommendationCode.MONITOR,
        )

    def test_dark_week_against_real_demand_is_critical(self):
        days = forecast_service.daily_generation_forecast(
            synthetic_week(peak_ghi=60.0, cloud=98.0),
            latitude=LAT,
            longitude=LON,
            system_capacity_kw=5.0,
        )
        generation = forecast_service.total_generation_kwh(days)
        baseline = forecast_service.consumption_baseline_kwh(
            [
                {
                    "report_type": "monthly",
                    "period_start": "2026-02-01T00:00:00+00:00",
                    "period_end": "2026-03-03T00:00:00+00:00",
                    "consumption_kwh": 600.0,  # 20 kWh/day -> 140 kWh/week
                }
            ],
            system_capacity_kw=5.0,
        )
        gap = forecast_service.shortfall_kwh(baseline.kwh, generation)
        severity = forecast_service.severity_for(baseline.kwh, generation)
        check("baseline scaled from the monthly row", abs(baseline.kwh - 140.0) < 0.01)
        check("a heavily overcast week falls short", gap > 0, f"gap {gap}")
        check("that week is critical", severity is ForecastSeverity.critical)
        check(
            "and recommends reducing usage plus backup",
            forecast_service.recommendation_for(severity)
            is ForecastRecommendationCode.REDUCE_USAGE_AND_PREPARE_BACKUP,
        )

    def test_totals_are_internally_consistent(self):
        days = forecast_service.daily_generation_forecast(
            synthetic_week(), latitude=LAT, longitude=LON, system_capacity_kw=5.0
        )
        generation = forecast_service.total_generation_kwh(days)
        consumption = 100.0
        gap = forecast_service.shortfall_kwh(consumption, generation)
        check(
            "shortfall equals consumption minus generation",
            abs(gap - (consumption - generation)) < 0.01,
        )
        check(
            "peak day never exceeds the weekly total",
            max(d.generation_kwh for d in days) <= generation + 0.01,
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
