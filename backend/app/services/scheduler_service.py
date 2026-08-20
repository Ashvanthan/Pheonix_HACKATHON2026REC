"""
The 30-minute cadence that drives the Performance Agent.

An asyncio task inside the FastAPI process, not an external cron. That choice
buys three things: the agent starts and stops with the API, the telemetry
trail it reasons over is the same store the request handlers read, and there
is no second thing to deploy or forget to start.

On startup it back-fills history (see `simulator_service.warmup`). Without
that, the first half-hour of a fresh process cannot tell a constant loss from
a brief one, and every reading would come back "unknown" until enough real
ticks had accumulated.

System registry: the monitored systems are loaded from Firestore's
`solar_systems` collection at startup — real installations, with their real
location and capacity, seeded there ahead of this backend existing. Actual
power still comes from the synthetic simulator (there is no live inverter
feed to read), but it now runs against each real system's own profile instead
of one fabricated placeholder, and expected power is computed from that same
real location and capacity rather than invented coordinates.
"""

from __future__ import annotations

import asyncio
import logging
from datetime import datetime, time, timedelta, timezone

from app.core.config import settings
from app.schemas.performance import PerformanceAnalyzeRequest
from app.services import simulator_service
from app.services.db_service import db
from app.services.simulator_service import SystemProfile

logger = logging.getLogger(__name__)

# IST is UTC+5:30. The simulator's own solar-elevation model reads the
# timestamp as UTC and adds this offset internally (see
# TelemetrySimulator._clear_sky_ghi), so anchoring "midday" here means
# anchoring the UTC instant that maps to 12:00 IST.
_IST_OFFSET = timedelta(hours=5, minutes=30)
_DEMO_LOCAL_NOON = time(hour=12)

# The window of real time this process has been running is folded into a
# single simulated day, centred on local noon, so every tick still gets a
# distinct, increasing timestamp (needed for the history chart and for the
# soiling/shading trend logic) instead of every tick landing on the exact
# same instant.
_demo_clock_started: datetime | None = None


def _demo_tick_timestamp() -> datetime:
    """A UTC instant that always reads as full daylight IST to the simulator.

    Real-world wall-clock time is irrelevant to a hackathon demo — a jury
    opening the app at 9pm should still see live daylight generation, not a
    truthful-but-unhelpful bank of zeros. Elapsed process time is added on
    top of a fixed local-noon anchor, so successive ticks still move forward
    in time (distinct history points, plausible soiling/cloud drift) while
    staying pinned within the plateau of the daylight curve.
    """
    global _demo_clock_started
    now_utc = datetime.now(timezone.utc)
    if _demo_clock_started is None:
        _demo_clock_started = now_utc

    local_now = now_utc + _IST_OFFSET
    local_noon = datetime.combine(local_now.date(), _DEMO_LOCAL_NOON, tzinfo=timezone.utc)
    elapsed = now_utc - _demo_clock_started
    return local_noon - _IST_OFFSET + elapsed

# Populated by `load_monitored_systems()` at startup. Left as a module-level
# list rather than a function return value because api/performance.py looks
# systems up by id from several handlers, and passing the registry through
# every call site would be more disruptive than reading a shared list.
MONITORED_SYSTEMS: list[SystemProfile] = []

# Used only if Firestore has no solar_systems documents (a fresh project, or
# Firestore unreachable) — the agent must still come up with something to run.
_FALLBACK_SYSTEM = SystemProfile(
    system_id="sys_7c21",
    capacity_kw=5.0,
    latitude=11.0168,
    longitude=76.9558,
    tariff_inr=6.5,
)

# Cap on how many real systems get a live half-hourly slot. Firestore has 50+
# seeded demo systems; running the schedule against all of them would mean 50
# LLM review calls and 50 weather lookups every 30 minutes for a hackathon
# demo that only ever looks at one or two at a time.
_MAX_MONITORED = 3

_task: asyncio.Task | None = None


def _profile_from_firestore(doc: dict) -> SystemProfile | None:
    """Map a `solar_systems` document onto the simulator's profile shape.

    Firestore has no tilt/azimuth/shading fields — those are simulator-only
    concerns for a fixture that does not exist yet, so they keep the
    dataclass defaults. Everything the physics model and the tariff
    calculation actually depend on comes from the real document.
    """
    system_id = doc.get("system_id")
    if not system_id:
        return None

    commissioned = doc.get("installation_date")
    kwargs: dict = {
        "system_id": system_id,
        "capacity_kw": float(doc.get("system_capacity_kw") or 5.0),
        "latitude": float(doc.get("latitude") or _FALLBACK_SYSTEM.latitude),
        "longitude": float(doc.get("longitude") or _FALLBACK_SYSTEM.longitude),
        "tariff_inr": float(doc.get("tariff_inr_per_kwh") or settings.default_tariff_inr),
        "inverter_ac_limit_kw": float(
            doc.get("inverter_capacity_kw") or _FALLBACK_SYSTEM.inverter_ac_limit_kw
        ),
    }
    if isinstance(commissioned, datetime):
        kwargs["commissioned_on"] = commissioned
    return SystemProfile(**kwargs)


async def load_monitored_systems() -> None:
    """Populate [MONITORED_SYSTEMS] from Firestore, falling back if empty.

    Called once from `start()`. Idempotent — calling it again re-reads the
    registry, which is harmless since it only ever replaces the list contents.
    """
    global MONITORED_SYSTEMS

    try:
        system_ids = await db.list_system_ids()
    except Exception:
        logger.exception("Could not list solar_systems from the store.")
        system_ids = []

    profiles: list[SystemProfile] = []
    for system_id in system_ids[:_MAX_MONITORED]:
        try:
            doc = await db.get_system_profile(system_id)
        except Exception:
            logger.exception("Could not load profile for %s", system_id)
            continue
        if not doc:
            continue
        profile = _profile_from_firestore(doc)
        if profile:
            profiles.append(profile)

    if not profiles:
        logger.warning(
            "No system profiles found in the store; monitoring the built-in "
            "fallback system '%s' instead.",
            _FALLBACK_SYSTEM.system_id,
        )
        profiles = [_FALLBACK_SYSTEM]

    MONITORED_SYSTEMS = profiles
    logger.info(
        "Monitoring %d system(s): %s",
        len(MONITORED_SYSTEMS),
        ", ".join(p.system_id for p in MONITORED_SYSTEMS),
    )


def _sample_to_request(sample: dict) -> PerformanceAnalyzeRequest:
    """Telemetry -> the agent's input contract, dropping simulator internals."""
    payload = {k: v for k, v in sample.items() if not k.startswith("_")}
    return PerformanceAnalyzeRequest(**payload)


async def run_once(profile: SystemProfile) -> None:
    """One tick: read the meter, diagnose, persist.

    Imported inside the function to avoid a circular import at module load —
    the agent imports services, and this module imports the agent.
    """
    from app.agents import performance_agent

    sim = simulator_service.get_simulator(profile)
    tick_ts = _demo_tick_timestamp() if settings.demo_force_daylight else None
    sample = sim.tick(tick_ts)

    # Persist the raw reading first, so the trail is complete even if the
    # diagnosis below fails.
    await db.save_telemetry(profile.system_id, _telemetry_row(sample, profile))

    history = await db.get_telemetry(profile.system_id)
    causes = [row.get("cause") for row in history if row.get("cause")]

    result = await performance_agent.analyze(
        _sample_to_request(sample),
        history=history,
        diagnosed_causes=causes,
        inverter_ac_limit_kw=profile.inverter_ac_limit_kw,
    )
    await db.save_performance_result(profile.system_id, result)

    # Write the verdict back onto the reading that produced it, so the loss
    # breakdown can attribute each half-hour to the cause diagnosed at the time
    # rather than re-deriving it from an average.
    history_tail = await db.get_telemetry(profile.system_id, limit=1)
    if history_tail:
        history_tail[-1]["cause"] = result.cause.value
        history_tail[-1]["performance_ratio"] = result.performance_ratio
        history_tail[-1]["performance_score"] = result.performance_score

    logger.info(
        "[%s] %s / %s  PR=%.2f  score=%d  loss=%.2f kWh",
        profile.system_id,
        result.status.value,
        result.cause.value,
        result.performance_ratio,
        result.performance_score,
        result.energy_loss_kwh,
    )


def _telemetry_row(sample: dict, profile: SystemProfile) -> dict:
    """The subset of a sample worth storing, with the ground-truth label kept
    out of the agent's reach but retained for offline scoring."""
    return {
        "timestamp": sample["timestamp"].isoformat()
        if isinstance(sample["timestamp"], datetime)
        else sample["timestamp"],
        "actual_power_kw": sample["actual_ac_power_kw"],
        "dc_power_kw": sample.get("dc_power_kw"),
        "voltage_v": sample.get("voltage_v"),
        "current_a": sample.get("current_a"),
        "module_temp_c": sample.get("module_temp_c"),
        "ghi_wm2": sample.get("ghi_wm2"),
        "cloud_cover_pct": sample.get("cloud_cover_pct"),
        "ambient_temp_c": sample.get("ambient_temp_c"),
        # Carried on every row so a coarse performance ratio can be reconstructed
        # for readings that arrive without one (see
        # performance_agent._history_to_readings).
        "system_capacity_kw": profile.capacity_kw,
        # Filled in by run_once once the agent has spoken.
        "performance_ratio": None,
        "cause": None,
        "ground_truth": sample.get("_ground_truth"),
    }



# Below this many stored readings, back-fill runs regardless of whether the
# system has *any* history. A real Firestore system seeded ahead of this
# backend typically has a handful of sparse, irregular readings (10 readings
# over two weeks was the actual seeded shape found for several systems) —
# nowhere near enough for the constant-versus-brief distinction the diagnosis
# rules depend on, which wants dense half-hourly coverage of at least a day.
_MIN_HISTORY_FOR_DIAGNOSIS = 40


async def bootstrap_history(profile: SystemProfile, days: int = 14) -> None:
    """Back-fill the telemetry trail so the agent has a past on first run."""
    existing = await db.get_telemetry(profile.system_id, limit=_MIN_HISTORY_FOR_DIAGNOSIS)
    if len(existing) >= _MIN_HISTORY_FOR_DIAGNOSIS:
        return

    logger.info(
        "Only %d stored readings for %s — back-filling %d days",
        len(existing),
        profile.system_id,
        days,
    )
    for sample in simulator_service.warmup(profile, days=days):
        row = _telemetry_row(sample, profile)
        # Warm-up rows carry the simulator's own label as the cause. They are
        # scaffolding for trend detection, not agent output, and they are
        # replaced by real diagnoses as live ticks accumulate.
        row["cause"] = _label_to_cause(sample.get("_ground_truth"))
        row["performance_ratio"] = _implied_ratio(sample, profile)
        await db.save_telemetry(profile.system_id, row)


def _label_to_cause(label: str | None) -> str:
    """Map a simulator fault label onto the contract's cause vocabulary."""
    return {
        "healthy": "normal",
        "soiling": "soiling",
        "shading": "shading",
        "cloud": "weather",
        "clipping": "clipping",
        "inverter_fault": "fault",
        "string_outage": "fault",
        "degradation": "normal",
    }.get(label or "", "unknown")


def _implied_ratio(sample: dict, profile: SystemProfile) -> float:
    """Approximate PR for a back-filled row.

    Uses the simulator's own irradiance rather than a pvlib call: back-filling
    two weeks would otherwise mean ~700 pvlib evaluations at startup, which is
    slow enough to delay the API coming up for no diagnostic benefit — these
    rows exist to establish a trend shape, not to be re-audited.
    """
    ghi = sample.get("ghi_wm2") or 0.0
    if ghi <= 0:
        return 0.0
    expected = profile.capacity_kw * (ghi / 1000.0)
    if expected <= 0:
        return 0.0
    return round(min(sample["actual_ac_power_kw"] / expected, 1.5), 4)


async def _loop(interval_minutes: int) -> None:
    interval = interval_minutes * 60
    while True:
        for profile in MONITORED_SYSTEMS:
            try:
                await run_once(profile)
            except Exception:
                # One system failing must not stop the schedule for the others,
                # nor kill the loop for good.
                logger.exception("Scheduled run failed for %s", profile.system_id)
        await asyncio.sleep(interval)


async def start() -> None:
    """Called from the FastAPI lifespan hook."""
    global _task
    if _task is not None:
        return

    await load_monitored_systems()

    for profile in MONITORED_SYSTEMS:
        try:
            await bootstrap_history(profile)
        except Exception:
            logger.exception("History back-fill failed for %s", profile.system_id)

    _task = asyncio.create_task(_loop(settings.agent_interval_minutes))
    logger.info(
        "Performance Agent scheduled every %d minutes for %d system(s)",
        settings.agent_interval_minutes,
        len(MONITORED_SYSTEMS),
    )


async def stop() -> None:
    global _task
    if _task is None:
        return
    _task.cancel()
    try:
        await _task
    except asyncio.CancelledError:
        pass
    _task = None
