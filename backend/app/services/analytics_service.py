"""
Energy-loss attribution, next-day prediction and period reports.

Three questions the owner actually asks, none of which the instantaneous
diagnosis answers on its own:

  * "Why did I lose the energy?"      -> attribute_losses()
  * "Will I lose energy tomorrow?"    -> predict_tomorrow()
  * "How is my system doing overall?" -> build_report()
  * "How much have I made today?"     -> today_energy_kwh()

All three are deterministic. The LLM writes prose *about* these numbers
elsewhere; it never produces them, because an owner deciding whether to pay
for a panel clean needs a figure that was computed, not generated.
"""

from __future__ import annotations

import statistics
from collections import defaultdict
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Sequence

from app.schemas.performance import PerformanceCause
from app.services.diagnosis_service import (
    GHI_DIAGNOSTIC_FLOOR,
    PR_WARNING,
    Reading,
)


@dataclass
class LossComponent:
    cause: PerformanceCause
    energy_kwh: float
    financial_inr: float
    share_pct: float
    recoverable: bool


# Losses the owner can act on. Weather and clipping are not faults: no amount
# of cleaning recovers a cloudy afternoon, and clipping is the inverter doing
# its job. Marking them recoverable would inflate the "worth fixing" figure
# and push people toward spending money that changes nothing.
RECOVERABLE = {
    PerformanceCause.soiling,
    PerformanceCause.shading,
    PerformanceCause.fault,
}


def attribute_losses(
    *,
    samples: Sequence[tuple[Reading, PerformanceCause]],
    tariff_inr: float,
    interval_hours: float = 0.5,
) -> list[LossComponent]:
    """Split total lost energy across the causes that produced it.

    Each sample carries the cause diagnosed at that moment, so the breakdown
    is the sum of what actually happened rather than a re-derivation from
    averages — which would smear a two-hour shadow across the whole day.
    """
    totals: dict[PerformanceCause, float] = defaultdict(float)

    for reading, cause in samples:
        if reading.ghi_wm2 < GHI_DIAGNOSTIC_FLOOR:
            continue
        # Expected output implied by the ratio, then the gap beneath it.
        if reading.performance_ratio <= 0:
            continue

        # A reading diagnosed as healthy contributes no loss, even though its
        # ratio is never exactly 1.0. Ordinary modelling scatter is not energy
        # the owner lost, and listing "normal" as a cause on a loss breakdown
        # is incoherent — there is nothing there to explain or recover.
        if cause == PerformanceCause.normal:
            continue

        expected = reading.actual_power_kw / max(reading.performance_ratio, 0.01)
        lost_kw = max(expected - reading.actual_power_kw, 0.0)
        totals[cause] += lost_kw * interval_hours

    grand_total = sum(totals.values())
    if grand_total <= 0:
        return []

    components = [
        LossComponent(
            cause=cause,
            energy_kwh=round(kwh, 2),
            financial_inr=round(kwh * tariff_inr, 2),
            share_pct=round(kwh / grand_total * 100, 1),
            recoverable=cause in RECOVERABLE,
        )
        for cause, kwh in totals.items()
        if kwh > 0.001
    ]
    components.sort(key=lambda c: c.energy_kwh, reverse=True)
    return components


@dataclass
class Prediction:
    expected_generation_kwh: float
    expected_loss_kwh: float
    risk_cause: PerformanceCause
    risk_level: str  # "low" | "medium" | "high"
    preventable: bool
    advice: str


def predict_tomorrow(
    *,
    history: Sequence[Reading],
    diagnosed_causes: Sequence[PerformanceCause],
    forecast_cloud_pct: float | None,
    capacity_kw: float,
    tariff_inr: float,
) -> Prediction:
    """Will the owner lose energy tomorrow, and can they stop it?

    Persistence forecasting: the dominant condition today is the best available
    predictor of tomorrow, because the processes involved (dust on glass, a
    tree that has not moved, an inverter still faulted) do not reset overnight.
    Weather is the one input that genuinely changes, so it comes from the
    forecast rather than from history.
    """
    daylight = [r for r in history if r.ghi_wm2 >= GHI_DIAGNOSTIC_FLOOR]

    # Baseline: what a clean, healthy system would make tomorrow.
    if daylight:
        typical_pr = statistics.fmean(min(r.performance_ratio, 1.0) for r in daylight)
        daily_expected = statistics.fmean(
            r.actual_power_kw / max(r.performance_ratio, 0.01) for r in daylight
        ) * len(daylight) * 0.5
    else:
        typical_pr = 1.0
        daily_expected = capacity_kw * 4.5  # ~4.5 peak-sun-hours, Indian rooftop

    # Cloud tomorrow scales the ceiling down before any fault is applied.
    if forecast_cloud_pct is not None:
        weather_factor = 1 - 0.75 * (forecast_cloud_pct / 100.0) ** 1.5
    else:
        weather_factor = 1.0

    # The persistent fault, if any, carries forward.
    persistent = _dominant_persistent_cause(diagnosed_causes)

    expected_generation = daily_expected * weather_factor * typical_pr
    clean_potential = daily_expected * weather_factor
    expected_loss = max(clean_potential - expected_generation, 0.0)

    risk_level = "low"
    if expected_loss > clean_potential * 0.25:
        risk_level = "high"
    elif expected_loss > clean_potential * 0.10:
        risk_level = "medium"

    preventable = persistent in RECOVERABLE
    advice = _advice_for(persistent, expected_loss, tariff_inr, forecast_cloud_pct)

    return Prediction(
        expected_generation_kwh=round(expected_generation, 2),
        expected_loss_kwh=round(expected_loss, 2),
        risk_cause=persistent,
        risk_level=risk_level,
        preventable=preventable,
        advice=advice,
    )


def _dominant_persistent_cause(
    causes: Sequence[PerformanceCause],
) -> PerformanceCause:
    """The cause most likely to still be true tomorrow.

    Weather is excluded from the vote: today's cloud says nothing about
    tomorrow's, and the forecast is a better source for that.
    """
    carry_forward = [
        c
        for c in causes
        if c
        not in (
            PerformanceCause.weather,
            PerformanceCause.normal,
            PerformanceCause.clipping,
        )
    ]
    if not carry_forward:
        return PerformanceCause.normal

    counts: dict[PerformanceCause, int] = defaultdict(int)
    for c in carry_forward:
        counts[c] += 1

    # Only call it persistent if it dominated a meaningful share of the day.
    dominant, hits = max(counts.items(), key=lambda kv: kv[1])
    if hits < max(2, len(causes) * 0.2):
        return PerformanceCause.normal
    return dominant


def _advice_for(
    cause: PerformanceCause,
    expected_loss_kwh: float,
    tariff_inr: float,
    forecast_cloud_pct: float | None,
) -> str:
    money = expected_loss_kwh * tariff_inr

    if cause == PerformanceCause.soiling:
        return (
            f"Dust is holding output down and will cost about {expected_loss_kwh:.1f} kWh "
            f"(around Rs {money:.0f}) again tomorrow. Washing the panels early in the "
            "morning recovers most of it the same day."
        )
    if cause == PerformanceCause.shading:
        return (
            "A shadow falls across the array at the same time each afternoon. Trimming "
            "or moving whatever casts it is the only fix; cleaning will not help."
        )
    if cause == PerformanceCause.fault:
        return (
            f"The system is still showing a hardware fault, which is likely to cost "
            f"another {expected_loss_kwh:.1f} kWh tomorrow. This needs an electrician "
            "rather than maintenance."
        )
    if forecast_cloud_pct is not None and forecast_cloud_pct >= 55:
        return (
            f"Heavy cloud is forecast, so expect lower output tomorrow. Nothing is wrong "
            "with the system and there is no action worth taking."
        )
    return "No recoverable loss is expected tomorrow. Output should track the weather."


@dataclass
class PeriodReport:
    period: str
    start: datetime
    end: datetime
    total_generation_kwh: float
    total_loss_kwh: float
    recoverable_loss_kwh: float
    financial_loss_inr: float
    average_performance_score: int
    best_day: str | None
    worst_day: str | None
    dominant_cause: PerformanceCause
    breakdown: list[LossComponent]


def build_report(
    *,
    period: str,
    samples: Sequence[tuple[Reading, PerformanceCause]],
    scores: Sequence[int],
    tariff_inr: float,
    interval_hours: float = 0.5,
) -> PeriodReport:
    """Weekly or monthly summary: how did the system do over the window."""
    if not samples:
        now = datetime.now(timezone.utc)
        return PeriodReport(
            period=period,
            start=now,
            end=now,
            total_generation_kwh=0.0,
            total_loss_kwh=0.0,
            recoverable_loss_kwh=0.0,
            financial_loss_inr=0.0,
            average_performance_score=0,
            best_day=None,
            worst_day=None,
            dominant_cause=PerformanceCause.normal,
            breakdown=[],
        )

    readings = [r for r, _ in samples]
    generation = sum(r.actual_power_kw * interval_hours for r in readings)

    breakdown = attribute_losses(
        samples=samples, tariff_inr=tariff_inr, interval_hours=interval_hours
    )
    total_loss = sum(c.energy_kwh for c in breakdown)
    recoverable = sum(c.energy_kwh for c in breakdown if c.recoverable)

    # Per-day generation, to name the best and worst days.
    by_day: dict[str, float] = defaultdict(float)
    for r in readings:
        by_day[r.timestamp.date().isoformat()] += r.actual_power_kw * interval_hours

    best = max(by_day.items(), key=lambda kv: kv[1])[0] if by_day else None
    worst = min(by_day.items(), key=lambda kv: kv[1])[0] if by_day else None

    dominant = breakdown[0].cause if breakdown else PerformanceCause.normal

    return PeriodReport(
        period=period,
        start=min(r.timestamp for r in readings),
        end=max(r.timestamp for r in readings),
        total_generation_kwh=round(generation, 2),
        total_loss_kwh=round(total_loss, 2),
        recoverable_loss_kwh=round(recoverable, 2),
        financial_loss_inr=round(sum(c.financial_inr for c in breakdown), 2),
        average_performance_score=round(statistics.fmean(scores)) if scores else 0,
        best_day=best,
        worst_day=worst,
        dominant_cause=dominant,
        breakdown=breakdown,
    )


# IST is UTC+5:30. "Today" on a dashboard means the user's local day, not the
# UTC one — at 02:00 IST those differ, and integrating from UTC midnight would
# quietly fold the previous evening's generation into this morning's figure.
_IST_OFFSET = timedelta(hours=5, minutes=30)


def today_energy_kwh(
    rows: Sequence[dict],
    *,
    now: datetime | None = None,
    interval_hours: float = 0.5,
) -> float:
    """Energy generated since local midnight today, in kWh.

    Integrates stored `pv_readings` rectangularly at the half-hourly logging
    cadence, the same convention `attribute_losses` and `build_report` use.

    Row shapes are normalised through `rows_to_readings`, so both the
    `actual_power_kw` this backend writes and the `ac_power_kw` the seeded
    Firestore documents carry are read correctly — the field-name split that
    once made every seeded reading integrate to zero.

    Returns 0.0, never None, when nothing has been logged yet: a system that
    has generated nothing today has generated 0.0 kWh, and a null here would
    render as an empty tile rather than an honest zero.

    On `demo_force_daylight`: the scheduler pins simulated ticks to an instant
    that reads as local noon *of the current local date* (see
    `scheduler_service._demo_tick_timestamp`), so those rows land inside
    today's window normally and need no special handling. What they do NOT do
    is span a real morning — a process started ten minutes ago has only the
    handful of ticks it has actually taken. Multiplying those by the half-hour
    interval would claim a full half-hour of output for each, so the result is
    additionally capped at what the elapsed local day could physically have
    produced at the observed average power. Without that, a demo opened at
    09:00 could report more energy than the sun had yet delivered.
    """
    from app.services.diagnosis_service import rows_to_readings

    now_utc = now or datetime.now(timezone.utc)
    if now_utc.tzinfo is None:
        now_utc = now_utc.replace(tzinfo=timezone.utc)

    local_now = now_utc + _IST_OFFSET
    local_midnight = local_now.replace(hour=0, minute=0, second=0, microsecond=0)
    window_start = local_midnight - _IST_OFFSET

    readings = [r for r in rows_to_readings(rows) if r.timestamp >= window_start]
    if not readings:
        return 0.0

    energy = sum(max(r.actual_power_kw, 0.0) for r in readings) * interval_hours

    # The physical ceiling described above: average observed power over the
    # hours of local day that have actually elapsed.
    elapsed_hours = max((local_now - local_midnight).total_seconds() / 3600.0, 0.0)
    if elapsed_hours > 0:
        mean_kw = statistics.fmean(max(r.actual_power_kw, 0.0) for r in readings)
        energy = min(energy, mean_kw * elapsed_hours)

    return round(energy, 2)
