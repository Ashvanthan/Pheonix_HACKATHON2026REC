"""
Deterministic cause diagnosis for the Performance Agent.

This is the decision procedure the agent was specified with:

    abnormal reading?
        -> was the weather bad at the time?          -> weather
        -> is the loss constant across the window?   -> soiling (dust)
        -> was the loss short-lived?                 -> shading

plus the failure modes that a rooftop system exhibits which that tree does
not name but which a diagnosis must not misattribute: inverter trips, string
outages, clipping and irreversible age degradation.

Why rules rather than the LLM: the ordering above is a *specification*, not a
preference. A model that is unreachable, rate-limited or in a bad mood must
not change what "dust" means. The LLM still runs (see llm_service) but as a
second opinion layered on top — it can raise confidence or add narrative, and
it is ignored when it contradicts physics.

Every threshold here is stated once, named, and explained.
"""

from __future__ import annotations

import statistics
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Optional, Sequence

from app.schemas.performance import PerformanceCause, PerformanceStatus

# ── Thresholds ──────────────────────────────────────────────────────────
# A system rarely delivers exactly its modelled expectation; below this the
# reading is treated as normal scatter, not a fault.
PR_HEALTHY = 0.92

# Under this the system is meaningfully underperforming.
PR_WARNING = 0.85

# Under this something is materially wrong, not just dusty.
PR_CRITICAL = 0.60

# Cloud cover above which weather alone plausibly explains a shortfall.
CLOUD_HEAVY_PCT = 55.0

# Irradiance under which no diagnosis is attempted: at dawn, dusk and night
# the ratio of two small numbers is noise, and a "fault" raised here would be
# a false alarm every single evening.
GHI_DIAGNOSTIC_FLOOR = 80.0

# A loss present in at least this fraction of recent daylight readings is
# "constant" — the signature of soiling rather than a passing shadow.
SOILING_PERSISTENCE = 0.7

# A loss present in at most this fraction is "brief" — shading.
SHADING_PERSISTENCE = 0.45

# Width of the daily window a shadow is expected to occupy.
SHADING_WINDOW_HOURS = 3.0

# Share of underperforming readings that must fall inside that window for the
# loss to count as time-locked. Not 1.0: an unrelated dip elsewhere in the day
# should not veto an otherwise clear shading pattern.
SHADING_CLUSTER_SHARE = 0.6

# Spread below which a series is judged flat (soiling is steady; cloud is not).
#
# Not as tight as it first looks: even a uniformly dirty array shows real
# scatter across a day from low-angle morning and evening readings, passing
# thin cloud and measurement noise. Field series for steady soiling typically
# sit around 0.05-0.10 standard deviation, so a stricter bound here would
# reject genuine dust and push it into the "unexplained fault" branch — which
# sends someone to inspect an inverter that is working perfectly.
SOILING_STABILITY = 0.12

# Spread above which a series is genuinely erratic. Between this and
# SOILING_STABILITY the evidence is inconclusive rather than faulty.
ERRATIC_SPREAD = 0.20

# AC output this close to the inverter ceiling while irradiance is still
# climbing is clipping, not a fault.
CLIPPING_MARGIN = 0.97


@dataclass
class Reading:
    """One historical sample the diagnosis reasons over."""

    timestamp: datetime
    performance_ratio: float
    ghi_wm2: float
    cloud_cover_pct: float
    actual_power_kw: float


def rows_to_readings(history: Sequence[dict]) -> list[Reading]:
    """Adapt stored telemetry rows into [Reading]s, oldest first.

    The single place this mapping happens — it used to be duplicated between
    the agent and the report endpoint, and the two copies disagreed on which
    field name held actual power, which meant every seeded Firestore reading
    was silently read as zero output in one of the two call sites.

    Two shapes of row can appear in the same trail: rows this backend wrote
    itself (`actual_power_kw`, `performance_ratio` already computed) and rows
    seeded directly into Firestore's `pv_readings` ahead of this backend
    existing (`ac_power_kw`, no `performance_ratio` at all — that field lives
    only in `performance_results`). Both are accepted, and a row with no
    `performance_ratio` gets a coarse one computed from its own irradiance and
    capacity rather than defaulting to 0.0, which would read as total loss.
    """
    readings: list[Reading] = []
    for row in history:
        ts = row.get("timestamp")
        if isinstance(ts, str):
            try:
                ts = datetime.fromisoformat(ts)
            except ValueError:
                continue
        if ts is None:
            continue

        actual_kw = row.get("actual_power_kw")
        if actual_kw is None:
            actual_kw = row.get("ac_power_kw")
        actual_kw = float(actual_kw or 0.0)

        ratio = row.get("performance_ratio")
        if ratio is None:
            ghi = float(row.get("ghi_wm2") or 0.0)
            capacity = float(row.get("system_capacity_kw") or 0.0)
            if ghi > 0 and capacity > 0:
                # Irradiance-fraction estimate, no temperature or spectral
                # correction — good enough for the trend the diagnosis engine
                # reads (persistence and clustering), and far better than
                # silently treating a real reading as a total loss.
                ratio = min(actual_kw / (capacity * ghi / 1000.0), 1.5)
            else:
                ratio = 0.0

        readings.append(
            Reading(
                timestamp=ts,
                performance_ratio=float(ratio),
                ghi_wm2=float(row.get("ghi_wm2") or 0.0),
                cloud_cover_pct=float(row.get("cloud_cover_pct") or 0.0),
                actual_power_kw=actual_kw,
            )
        )
    readings.sort(key=lambda r: r.timestamp)
    return readings


@dataclass
class Diagnosis:
    status: PerformanceStatus
    cause: PerformanceCause
    confidence: float
    reasoning: str


def _daylight(readings: Sequence[Reading]) -> list[Reading]:
    """Only samples with enough sun to be diagnostic."""
    return [r for r in readings if r.ghi_wm2 >= GHI_DIAGNOSTIC_FLOOR]


def _loss_persistence(readings: Sequence[Reading]) -> float:
    """Fraction of recent daylight readings that were underperforming.

    This single number is what separates dust from shade: dust is present in
    almost every reading, a shadow in only the handful of readings during
    which it falls across the array.
    """
    window = _daylight(readings)
    if not window:
        return 0.0
    below = sum(1 for r in window if r.performance_ratio < PR_WARNING)
    return below / len(window)


def _is_time_localized(readings: Sequence[Reading]) -> bool:
    """True when the underperforming readings cluster in a narrow band of the
    *daily* cycle.

    A fixed obstruction casts its shadow at the same clock time every day, so
    the test has to compare time-of-day across days rather than elapsed time.
    Measuring the raw span would put 16:00 Monday and 16:00 Tuesday 24 hours
    apart and conclude the loss was scattered, when it is in fact the clearest
    possible signature of shading.

    Hours are treated as points on a circle so a window straddling midnight is
    not torn in half — irrelevant for a solar shadow, but it keeps the measure
    honest rather than accidentally correct.
    """
    bad = [r for r in _daylight(readings) if r.performance_ratio < PR_WARNING]
    if len(bad) < 2:
        return False

    hours = sorted(r.timestamp.hour + r.timestamp.minute / 60 for r in bad)

    # Ask whether the bad readings *concentrate* in a narrow band, not whether
    # every last one falls inside it. Requiring unanimity makes the test brittle:
    # a single unrelated dip from passing cloud, hours away from the shadow,
    # would otherwise veto a shading verdict that the rest of the evidence
    # supports. A clear majority inside a 3-hour window is the real signature.
    best = 0
    for anchor in hours:
        inside = sum(1 for h in hours if anchor <= h <= anchor + SHADING_WINDOW_HOURS)
        best = max(best, inside)

    return best / len(hours) >= SHADING_CLUSTER_SHARE


def _spread(readings: Sequence[Reading]) -> float:
    """Standard deviation of the performance ratio across daylight readings."""
    ratios = [r.performance_ratio for r in _daylight(readings)]
    if len(ratios) < 3:
        return 0.0
    return statistics.pstdev(ratios)


def _is_stable(readings: Sequence[Reading]) -> bool:
    """True when the performance ratio is flat rather than fluctuating.

    Cloud makes output jump around; dust suppresses it evenly. Two systems can
    show the same average loss and still be told apart by this.
    """
    if len(_daylight(readings)) < 3:
        return False
    return _spread(readings) < SOILING_STABILITY


def _weather_explains(
    cloud_cover_pct: Optional[float], recent: Sequence[Reading]
) -> bool:
    """Step 1 of the specified tree: was the weather bad at the time?"""
    if cloud_cover_pct is not None and cloud_cover_pct >= CLOUD_HEAVY_PCT:
        return True
    # Also accept a heavily clouded recent window, since a shortfall can lag
    # the sky clearing by a few minutes.
    window = _daylight(recent)
    if not window:
        return False
    avg_cloud = statistics.fmean(r.cloud_cover_pct for r in window)
    return avg_cloud >= CLOUD_HEAVY_PCT


def _status_for(pr: float) -> PerformanceStatus:
    if pr >= PR_WARNING:
        return PerformanceStatus.normal
    if pr >= PR_CRITICAL:
        return PerformanceStatus.warning
    return PerformanceStatus.critical


def diagnose(
    *,
    performance_ratio: float,
    actual_power_kw: float,
    expected_power_kw: float,
    ghi_wm2: Optional[float],
    cloud_cover_pct: Optional[float],
    inverter_ac_limit_kw: Optional[float],
    history: Sequence[Reading],
) -> Diagnosis:
    """Classify the current reading. Pure function, no I/O.

    The branch order is the specification's order, with hardware checks first
    because a dead inverter must never be reported as dust.
    """
    recent = list(history)[-48:]  # about a day of half-hourly daylight samples

    # Night / near-dark: refuse to diagnose rather than invent a fault.
    if ghi_wm2 is not None and ghi_wm2 < GHI_DIAGNOSTIC_FLOOR:
        return Diagnosis(
            status=PerformanceStatus.normal,
            cause=PerformanceCause.normal,
            confidence=0.9,
            reasoning="Irradiance is below the diagnostic floor; no meaningful "
            "conclusion can be drawn from output at this light level.",
        )

    # ── Hardware first ──────────────────────────────────────────────────
    # Sun on the panels but no power at all: the inverter is down. This is the
    # one case where a "normal" verdict would be actively dangerous.
    if actual_power_kw <= 0.05 and expected_power_kw > 0.3:
        return Diagnosis(
            status=PerformanceStatus.critical,
            cause=PerformanceCause.fault,
            confidence=0.95,
            reasoning=(
                f"Expected about {expected_power_kw:.2f} kW from current irradiance "
                "but the system is exporting nothing. That pattern is an inverter "
                "trip or a disconnection, not a weather or soiling loss."
            ),
        )

    # Roughly half the expected output, sustained: a string has dropped out.
    if 0.40 <= performance_ratio <= 0.60 and _is_stable(recent) and len(_daylight(recent)) >= 4:
        return Diagnosis(
            status=PerformanceStatus.critical,
            cause=PerformanceCause.fault,
            confidence=0.78,
            reasoning=(
                "Output is holding at close to half of expectation across the "
                "recent window. A steady fractional loss of that size points to "
                "one string or MPPT input being offline rather than a surface loss."
            ),
        )

    # ── Clipping ────────────────────────────────────────────────────────
    # Output pinned at the inverter ceiling is the system working correctly at
    # its limit; reporting it as a fault would send someone onto the roof for
    # no reason.
    if (
        inverter_ac_limit_kw
        and actual_power_kw >= inverter_ac_limit_kw * CLIPPING_MARGIN
        and expected_power_kw > inverter_ac_limit_kw
    ):
        return Diagnosis(
            status=PerformanceStatus.normal,
            cause=PerformanceCause.clipping,
            confidence=0.88,
            reasoning=(
                f"AC output is sitting at the inverter's {inverter_ac_limit_kw:.1f} kW "
                "ceiling while the array could produce more. This is normal clipping "
                "on a bright day, not a loss to be fixed."
            ),
        )

    # ── Healthy ─────────────────────────────────────────────────────────
    if performance_ratio >= PR_HEALTHY:
        return Diagnosis(
            status=PerformanceStatus.normal,
            cause=PerformanceCause.normal,
            confidence=0.9,
            reasoning="Output is tracking the physics model within normal scatter.",
        )

    if performance_ratio >= PR_WARNING:
        return Diagnosis(
            status=PerformanceStatus.normal,
            cause=PerformanceCause.normal,
            confidence=0.7,
            reasoning="Slightly under the modelled expectation, within the range "
            "explained by measurement tolerance and soiling that does not yet "
            "warrant a clean.",
        )

    status = _status_for(performance_ratio)

    # ── Step 1: bad weather at the time? ────────────────────────────────
    if _weather_explains(cloud_cover_pct, recent):
        return Diagnosis(
            status=status,
            cause=PerformanceCause.weather,
            confidence=0.85,
            reasoning=(
                f"Cloud cover is {cloud_cover_pct:.0f}%. The shortfall matches what "
                "that sky would take off a healthy system, so there is nothing to "
                "repair — output should recover when it clears."
            )
            if cloud_cover_pct is not None
            else "Recent readings were taken under heavy cloud, which accounts for "
            "the shortfall.",
        )

    persistence = _loss_persistence(recent)

    # ── Step 2: constant loss -> dust ───────────────────────────────────
    if persistence >= SOILING_PERSISTENCE and _is_stable(recent):
        return Diagnosis(
            status=status,
            cause=PerformanceCause.soiling,
            confidence=0.86,
            reasoning=(
                f"The shortfall is present in {persistence:.0%} of recent daylight "
                "readings and holds steady through the day under clear skies. A loss "
                "that is constant rather than intermittent is surface soiling."
            ),
        )

    # ── Step 3: brief loss -> shading ───────────────────────────────────
    if persistence <= SHADING_PERSISTENCE and _is_time_localized(recent):
        return Diagnosis(
            status=status,
            cause=PerformanceCause.shading,
            confidence=0.82,
            reasoning=(
                "The loss appears only in a narrow window of the day and clears "
                "either side of it. That time-locked pattern is a shadow from a "
                "fixed obstruction, not a system fault."
            ),
        )

    # Persistent loss under clear skies, but the series is not flat.
    if persistence >= SOILING_PERSISTENCE:
        spread = _spread(recent)

        # Wildly erratic output is a hardware signature — a loose connection or
        # an inverter cycling in and out will swing far more than dust ever does.
        if spread >= ERRATIC_SPREAD:
            return Diagnosis(
                status=status,
                cause=PerformanceCause.fault,
                confidence=0.6,
                reasoning=(
                    "Output is consistently below expectation under clear skies and "
                    "swings sharply between readings. Dust and shade do not behave "
                    "that way, so the wiring and inverter need inspection."
                ),
            )

        # Otherwise it is a steady shortfall with ordinary daily scatter, which
        # is what soiling actually looks like in the field.
        return Diagnosis(
            status=status,
            cause=PerformanceCause.soiling,
            confidence=0.7,
            reasoning=(
                f"The shortfall is present in {persistence:.0%} of recent daylight "
                "readings under clear skies. A loss that stays with the system "
                "through the day is surface soiling."
            ),
        )

    return Diagnosis(
        status=status,
        cause=PerformanceCause.unknown,
        confidence=0.4,
        reasoning=(
            "Output is below expectation, but the recent pattern does not clearly "
            "match weather, soiling, shading or a hardware fault. More readings are "
            "needed before naming a cause."
        ),
    )


def performance_score(
    *,
    performance_ratio: float,
    cause: PerformanceCause,
    history: Sequence[Reading],
    is_daylight: bool = True,
) -> int:
    """0-100 health score: how well the system is doing overall.

    Deliberately not just `PR * 100`. Clipping is the system working perfectly
    at its design limit, and cloud is not the owner's fault — neither should
    read as a failing grade on the dashboard. What the score measures is how
    much of the *recoverable* output is being captured.
    """
    # After dark the instantaneous ratio is zero for the most ordinary reason
    # there is. Scoring it would drag a healthy system's number down every
    # evening, so the score holds at the day's standing instead.
    if not is_daylight:
        window = _daylight(history)
        if not window:
            return 100
        return max(
            0,
            min(100, round(statistics.fmean(min(r.performance_ratio, 1.0) for r in window) * 100)),
        )

    if cause == PerformanceCause.clipping:
        return 100
    if cause == PerformanceCause.weather:
        # Weather losses are unavoidable, so they cost far less than a fault.
        return max(0, min(100, round(88 + (performance_ratio - 1) * 20)))

    base = min(performance_ratio, 1.0) * 100

    # A system that has been underperforming for days is in worse health than
    # one having a single bad half-hour, even at the same instantaneous ratio.
    window = _daylight(history)
    if window:
        sustained = statistics.fmean(min(r.performance_ratio, 1.0) for r in window)
        base = 0.6 * base + 0.4 * sustained * 100

    if cause == PerformanceCause.fault:
        base -= 15  # an unresolved fault is a standing risk, not just today's loss

    return max(0, min(100, round(base)))
