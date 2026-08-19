"""
The 30-minute cadence that drives the Performance Agent.

An asyncio task inside the FastAPI process, not an external cron. That choice
buys three things: the agent starts and stops with the API, the in-memory
telemetry trail it reasons over is the same object the request handlers read,
and there is no second thing to deploy or forget to start.

On startup it back-fills history (see `simulator_service.warmup`). Without
that, the first half-hour of a fresh process cannot tell a constant loss from
a brief one, and every reading would come back "unknown" until enough real
ticks had accumulated.
"""

from __future__ import annotations

import asyncio
import logging
from datetime import datetime, timezone

from app.core.config import settings
from app.schemas.performance import PerformanceAnalyzeRequest
from app.services import simulator_service
from app.services.db_service import db
from app.services.simulator_service import SystemProfile

logger = logging.getLogger(__name__)

# The registry of systems the agent monitors. One entry today; adding a second
# rooftop is appending to this list, and the scheduler handles the rest.
MONITORED_SYSTEMS: list[SystemProfile] = [
    SystemProfile(
        system_id="sys_7c21",
        capacity_kw=5.0,
        latitude=11.0168,
        longitude=76.9558,
        tariff_inr=6.5,
    )
]

_task: asyncio.Task | None = None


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
    sample = sim.tick()

    # Persist the raw reading first, so the trail is complete even if the
    # diagnosis below fails.
    await db.save_telemetry(profile.system_id, _telemetry_row(sample))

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


def _telemetry_row(sample: dict) -> dict:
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
        # Filled in by run_once once the agent has spoken.
        "performance_ratio": None,
        "cause": None,
        "ground_truth": sample.get("_ground_truth"),
    }


async def bootstrap_history(profile: SystemProfile, days: int = 14) -> None:
    """Back-fill the telemetry trail so the agent has a past on first run."""
    existing = await db.get_telemetry(profile.system_id, limit=1)
    if existing:
        return

    logger.info("Back-filling %d days of history for %s", days, profile.system_id)
    for sample in simulator_service.warmup(profile, days=days):
        row = _telemetry_row(sample)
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
