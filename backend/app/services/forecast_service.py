"""
Agent 3 — pure forecast/optimization logic.

    7-day hourly weather (Open-Meteo)
            v
    per-hour expected AC power (pvlib, via solar_service)
            v
    integrate daylight hours -> daily kWh        <- daily_generation_forecast
            v
    weekly generation total
            v
    consumption baseline from agent_reports      <- consumption_baseline_kwh
            v
    shortfall = consumption - generation
            v
    severity + recommendation code               <- rule engine

Model choice — pvlib physics, NOT XGBoost, and here is why:

CLAUDE.md §7 names `XGBRegressor` as the generation model. That was written
as an architecture sketch before the data situation was known; on this repo
it cannot be honoured truthfully:

1. There is no trained artifact. §14 expects a `.joblib` regressor in
   MODEL_DIR and none exists — nothing in this repository has ever produced
   one.
2. There is no labelled training set to produce it from. Training a
   generation regressor needs paired (forecast weather -> observed daily
   kWh) history per installation. The only generation history here is
   `pv_readings`, which is itself synthesised by `simulator_service` from the
   *same* pvlib physics this module calls. A model fit on that would learn
   the physics baseline plus simulator noise, then present the result as a
   learned prediction — strictly worse than calling the physics directly, and
   dishonest about where the number came from.
3. The physics path is the calibrated one. `solar_service.expected_ac_power_kw`
   is the same baseline the Performance Agent's 93%-accurate diagnosis is
   measured against, including its `SYSTEM_LOSS_FACTOR` real-world derate. A
   forecast built on it is consistent with what the rest of the app already
   tells the user their system should make.

So: real forecast irradiance from Open-Meteo, real per-system geometry and
capacity, deterministic physics in between. When labelled per-system history
exists, `daily_generation_forecast` is the single seam a regressor would
replace — its inputs and output shape would not change.

Everything in this module is pure: no network, no Firestore. The agent
(`app/agents/forecast_agent.py`) does the I/O and hands the rows in.
"""

from __future__ import annotations

import logging
from collections import defaultdict
from dataclasses import dataclass
from datetime import date as date_type
from datetime import datetime
from typing import Any, Optional

from app.core.config import settings
from app.schemas.forecast import ForecastRecommendationCode, ForecastSeverity
from app.services import solar_service

logger = logging.getLogger(__name__)

# Below this irradiance a panel makes nothing worth counting, and the hour's
# cloud/GHI figures say nothing about the day's generation potential — they
# describe the dark. Used both to skip the physics call (it would return ~0)
# and to keep night hours out of the daily cloud/GHI means, for the same
# reason get_tomorrow_cloud_cover averages daylight only.
DAYLIGHT_GHI_FLOOR_WM2 = 5.0


@dataclass
class DailyGeneration:
    """One forecast day: integrated generation plus its daytime weather."""

    day: date_type
    generation_kwh: float
    cloud_cover_pct: float
    ghi_wm2: float


@dataclass
class ConsumptionBaseline:
    """A 7-day consumption figure and an honest label for where it came from."""

    kwh: float
    # "agent_reports" -> derived from measured rows.
    # "capacity_estimate" -> no reports existed; this is an assumption.
    basis: str
    sample_count: int = 0


# ── Generation ───────────────────────────────────────────────────────────


def daily_generation_forecast(
    hourly_weather: list[dict],
    *,
    latitude: float,
    longitude: float,
    system_capacity_kw: float,
    tilt_deg: float = 20.0,
    azimuth_deg: float = 180.0,
    horizon_days: Optional[int] = None,
) -> list[DailyGeneration]:
    """Integrate hourly expected AC power into daily kWh totals.

    Each row of `hourly_weather` is {timestamp, ghi_wm2, cloud_cover_pct,
    ambient_temp_c} as produced by `weather_service.get_weekly_hourly_forecast`.
    Open-Meteo's hourly series is a 1-hour step, so an hour's kW figure *is*
    that hour's kWh — summing the daylight hours of a calendar day gives that
    day's kWh with no extra scaling.

    Days are grouped by the timestamp's own calendar date. The weather client
    requests `timezone=auto`, so those are local dates at the installation,
    which is what a user reads on the forecast screen.
    """
    horizon = horizon_days or settings.forecast_horizon_days

    by_day: dict[date_type, list[dict]] = defaultdict(list)
    for row in hourly_weather:
        stamp = row.get("timestamp")
        if isinstance(stamp, str):
            try:
                stamp = datetime.fromisoformat(stamp)
            except ValueError:
                continue
        if not isinstance(stamp, datetime):
            continue
        by_day[stamp.date()].append({**row, "timestamp": stamp})

    days: list[DailyGeneration] = []
    for day in sorted(by_day)[:horizon]:
        rows = by_day[day]
        generation_kwh = 0.0
        daylight_ghi: list[float] = []
        daylight_cloud: list[float] = []

        for row in rows:
            ghi = row.get("ghi_wm2")
            ghi_value = float(ghi) if ghi is not None else 0.0
            if ghi_value < DAYLIGHT_GHI_FLOOR_WM2:
                continue

            daylight_ghi.append(ghi_value)
            cloud = row.get("cloud_cover_pct")
            if cloud is not None:
                daylight_cloud.append(float(cloud))

            # kW over a 1-hour step == kWh for that hour.
            generation_kwh += solar_service.expected_ac_power_kw(
                timestamp=row["timestamp"],
                latitude=latitude,
                longitude=longitude,
                system_capacity_kw=system_capacity_kw,
                tilt_deg=tilt_deg,
                azimuth_deg=azimuth_deg,
                ghi_wm2=ghi_value,
                ambient_temp_c=row.get("ambient_temp_c"),
            )

        days.append(
            DailyGeneration(
                day=day,
                generation_kwh=round(generation_kwh, 2),
                # A day with no daylight rows at all (a truncated series, not a
                # real polar night at Indian latitudes) reports zeros rather
                # than inventing a plausible-looking sky.
                cloud_cover_pct=round(sum(daylight_cloud) / len(daylight_cloud), 1)
                if daylight_cloud
                else 0.0,
                ghi_wm2=round(sum(daylight_ghi) / len(daylight_ghi), 1)
                if daylight_ghi
                else 0.0,
            )
        )

    return days


def total_generation_kwh(days: list[DailyGeneration]) -> float:
    return round(sum(d.generation_kwh for d in days), 2)


# ── Consumption ──────────────────────────────────────────────────────────


def _coerce_date(value: Any) -> Optional[datetime]:
    if isinstance(value, datetime):
        return value
    if isinstance(value, str):
        try:
            return datetime.fromisoformat(value.replace("Z", "+00:00"))
        except ValueError:
            return None
    # Firestore's DatetimeWithNanoseconds subclasses datetime, so it is caught
    # above; anything else (a date, a number) is not a period boundary we can
    # measure a span from.
    return None


def _period_days(row: dict) -> Optional[float]:
    """Length of a report row's period in days, or None if unreadable."""
    start = _coerce_date(row.get("period_start"))
    end = _coerce_date(row.get("period_end"))
    if start is None or end is None:
        return None
    if start.tzinfo is None and end.tzinfo is not None:
        start = start.replace(tzinfo=end.tzinfo)
    elif end.tzinfo is None and start.tzinfo is not None:
        end = end.replace(tzinfo=start.tzinfo)
    span = (end - start).total_seconds() / 86400.0
    return span if span > 0 else None


# A report row whose stated period is neither of these and unreadable falls
# back to its report_type. Only these two types are emitted today.
_REPORT_TYPE_DAYS = {"weekly": 7.0, "monthly": 30.0, "week": 7.0, "month": 30.0}


def consumption_baseline_kwh(
    reports: list[dict],
    *,
    system_capacity_kw: float,
    horizon_days: Optional[int] = None,
    samples: Optional[int] = None,
) -> ConsumptionBaseline:
    """A horizon-length consumption figure derived from `agent_reports`.

    Each row carries `consumption_kwh` for its own period, which may be a week
    or a month. Using a monthly row's raw kWh as a 7-day baseline would
    overstate demand roughly fourfold and manufacture a shortage out of a
    perfectly healthy week — so every row is normalised to a daily rate using
    its *actual* period length (`period_start` -> `period_end`), then scaled
    back up to the horizon.

    Rows are taken newest first, up to `samples` of them, and averaged: a
    single period is noisy (a holiday, a heatwave), while reaching much
    further back stops reflecting how the household currently lives.

    FALLBACK — when a system has NO usable reports, there is no measurement to
    derive anything from. Rather than return zero (which would render as
    "your generation covers everything", a confident falsehood), this returns
    a capacity-scaled ESTIMATE and labels it `basis="capacity_estimate"`. The
    caller surfaces that label so an assumption is never displayed as a
    reading.
    """
    horizon = horizon_days or settings.forecast_horizon_days
    sample_limit = samples or settings.forecast_consumption_report_samples

    usable: list[tuple[Optional[datetime], float]] = []
    for row in reports:
        if not isinstance(row, dict):
            continue
        raw = row.get("consumption_kwh")
        try:
            consumption = float(raw)
        except (TypeError, ValueError):
            # Seeded rows predating this field, or a differently shaped
            # document sharing the collection. Skip rather than crash — the
            # same defensiveness get_ledger_entries needed.
            continue
        if consumption <= 0:
            continue

        span = _period_days(row)
        if span is None:
            span = _REPORT_TYPE_DAYS.get(str(row.get("report_type") or "").lower())
        if span is None or span <= 0:
            continue

        usable.append((_coerce_date(row.get("period_end")), consumption / span))

    if usable:
        # Newest first. Rows with no readable period_end sort last rather than
        # crashing the comparison against ones that have it.
        usable.sort(
            key=lambda pair: (
                pair[0].replace(tzinfo=None) if pair[0] else datetime.min
            ),
            reverse=True,
        )
        chosen = usable[:sample_limit]
        daily_rate = sum(rate for _, rate in chosen) / len(chosen)
        return ConsumptionBaseline(
            kwh=round(daily_rate * horizon, 2),
            basis="agent_reports",
            sample_count=len(chosen),
        )

    estimate = (
        system_capacity_kw
        * settings.forecast_fallback_consumption_kwh_per_kw_day
        * horizon
    )
    logger.info(
        "No usable agent_reports rows — falling back to a capacity-based "
        "consumption estimate (%.1f kWh over %d days).",
        estimate,
        horizon,
    )
    return ConsumptionBaseline(
        kwh=round(estimate, 2), basis="capacity_estimate", sample_count=0
    )


# ── Shortfall, severity, recommendation ──────────────────────────────────


def shortfall_kwh(consumption_kwh: float, generation_kwh: float) -> float:
    """Consumption minus generation.

    Intentionally *not* clamped at zero: the Dart client reads a negative
    value as surplus (`ForecastResult.surplusKwh`), so clamping would throw
    away the only signal that a week is comfortably covered.
    """
    return round(consumption_kwh - generation_kwh, 2)


def coverage_fraction(consumption_kwh: float, generation_kwh: float) -> float:
    """Share of the week's demand the forecast generation covers."""
    if consumption_kwh <= 0:
        # No demand to fall short of. Fully covered by definition.
        return 1.0
    return generation_kwh / consumption_kwh


def severity_for(
    consumption_kwh: float,
    generation_kwh: float,
    *,
    battery_capacity_kwh: float = 0.0,
) -> ForecastSeverity:
    """Rule engine: how much does this shortage actually matter?

    A battery offsets the gap it can physically cover, so a 4 kWh shortfall on
    a system with a 5 kWh battery is not the same event as the same shortfall
    with no storage. The battery is credited against the shortfall before the
    coverage thresholds are applied — otherwise the severity would ignore the
    hardware that exists precisely to absorb this.
    """
    gap = shortfall_kwh(consumption_kwh, generation_kwh)
    if gap <= 0:
        return ForecastSeverity.info

    offset_gap = max(gap - max(battery_capacity_kwh, 0.0), 0.0)
    if offset_gap <= 0:
        return ForecastSeverity.info

    effective_generation = consumption_kwh - offset_gap
    coverage = coverage_fraction(consumption_kwh, effective_generation)

    if coverage < settings.forecast_coverage_critical:
        return ForecastSeverity.critical
    if coverage < settings.forecast_coverage_warning:
        return ForecastSeverity.warning
    return ForecastSeverity.info


def recommendation_for(
    severity: ForecastSeverity, *, battery_capacity_kwh: float = 0.0
) -> ForecastRecommendationCode:
    """Rule engine: what should the user actually do about it?

    CLAUDE.md §7's optimization row lists battery / self-consumption / grid /
    load-reduction actions. The contract's vocabulary expresses those as:

      info      -> MONITOR                          (nothing to change)
      warning   -> REDUCE_USAGE                     (shift load, self-consume)
      critical  -> REDUCE_USAGE_AND_PREPARE_BACKUP  (and charge/arrange backup)

    A critical week on a system with no battery gets PREPARE_BACKUP folded in
    all the same — "prepare backup" there means arranging one, which is
    exactly the advice someone facing a >50% shortfall needs.
    """
    if severity is ForecastSeverity.critical:
        return ForecastRecommendationCode.REDUCE_USAGE_AND_PREPARE_BACKUP
    if severity is ForecastSeverity.warning:
        # With storage available the useful action is to make sure it is
        # charged going into the shortfall, not merely to use less.
        if battery_capacity_kwh > 0:
            return ForecastRecommendationCode.REDUCE_USAGE_AND_PREPARE_BACKUP
        return ForecastRecommendationCode.REDUCE_USAGE
    return ForecastRecommendationCode.MONITOR
