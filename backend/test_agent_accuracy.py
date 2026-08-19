"""
Agreement check: does the agent recover the fault the simulator injected?

This is the end-to-end measure. The simulator knows the truth and keeps it
private; the agent sees only telemetry. Where they disagree, one of the two is
wrong, and the disagreement is worth reading rather than just scoring.

Run with:  python test_agent_accuracy.py
"""

import asyncio
from collections import defaultdict
from datetime import datetime, timedelta, timezone

from app.schemas.performance import PerformanceCause
from app.services import diagnosis_service, solar_service
from app.services.diagnosis_service import Reading
from app.services.simulator_service import SystemProfile, TelemetrySimulator

# Simulator label -> the contract cause a correct diagnosis would report.
EXPECTED = {
    "healthy": {PerformanceCause.normal, PerformanceCause.clipping},
    "soiling": {PerformanceCause.soiling},
    "shading": {PerformanceCause.shading},
    "cloud": {PerformanceCause.weather, PerformanceCause.normal},
    "clipping": {PerformanceCause.clipping, PerformanceCause.normal},
    "inverter_fault": {PerformanceCause.fault},
    "string_outage": {PerformanceCause.fault},
    "degradation": {PerformanceCause.normal},
}


async def main() -> int:
    profile = SystemProfile(system_id="accuracy", capacity_kw=5.0)
    sim = TelemetrySimulator(profile, seed=42)

    start = datetime(2026, 2, 1, 0, 0, tzinfo=timezone.utc)
    cursor = start
    history: list[Reading] = []
    results: list[tuple[str, PerformanceCause]] = []

    # 30 days of half-hourly ticks.
    while cursor < start + timedelta(days=30):
        sample = sim.tick(cursor)
        cursor += timedelta(minutes=30)

        ghi = sample["ghi_wm2"]
        expected = solar_service.expected_ac_power_kw(
            timestamp=sample["timestamp"],
            latitude=profile.latitude,
            longitude=profile.longitude,
            system_capacity_kw=profile.capacity_kw,
            tilt_deg=profile.tilt_deg,
            azimuth_deg=profile.azimuth_deg,
            ghi_wm2=ghi,
            ambient_temp_c=sample["ambient_temp_c"],
        )
        pr = solar_service.performance_ratio(sample["actual_ac_power_kw"], expected)

        reading = Reading(
            timestamp=sample["timestamp"],
            performance_ratio=pr,
            ghi_wm2=ghi,
            cloud_cover_pct=sample["cloud_cover_pct"],
            actual_power_kw=sample["actual_ac_power_kw"],
        )
        history.append(reading)

        # Only score daylight readings; the agent deliberately declines to
        # diagnose in the dark, so those carry no signal either way.
        if ghi < diagnosis_service.GHI_DIAGNOSTIC_FLOOR:
            continue

        d = diagnosis_service.diagnose(
            performance_ratio=pr,
            actual_power_kw=sample["actual_ac_power_kw"],
            expected_power_kw=expected,
            ghi_wm2=ghi,
            cloud_cover_pct=sample["cloud_cover_pct"],
            inverter_ac_limit_kw=profile.inverter_ac_limit_kw,
            history=history[-96:],
        )
        results.append((sample["_ground_truth"], d.cause))

    # ── Score ───────────────────────────────────────────────────────────
    by_truth: dict[str, list[PerformanceCause]] = defaultdict(list)
    for truth, cause in results:
        by_truth[truth].append(cause)

    print(f"\nScored {len(results)} daylight readings over 30 simulated days.\n")
    print(f"{'ground truth':16s} {'n':>5s}  {'agree':>6s}   most common diagnoses")
    print("-" * 72)

    total_hits = 0
    for truth, causes in sorted(by_truth.items(), key=lambda kv: -len(kv[1])):
        accepted = EXPECTED.get(truth, set())
        hits = sum(1 for c in causes if c in accepted)
        total_hits += hits

        counts: dict[PerformanceCause, int] = defaultdict(int)
        for c in causes:
            counts[c] += 1
        top = sorted(counts.items(), key=lambda kv: -kv[1])[:3]
        summary = ", ".join(f"{c.value} x{n}" for c, n in top)

        print(f"{truth:16s} {len(causes):5d}  {hits / len(causes):5.0%}   {summary}")

    overall = total_hits / len(results) if results else 0
    print("-" * 72)
    print(f"{'OVERALL':16s} {len(results):5d}  {overall:5.0%}\n")

    # A dead inverter must never be missed: that is the one failure with a
    # safety and revenue cost that compounds until someone is told.
    critical = by_truth.get("inverter_fault", [])
    if critical:
        caught = sum(1 for c in critical if c == PerformanceCause.fault)
        rate = caught / len(critical)
        print(f"inverter-fault recall: {rate:.0%} ({caught}/{len(critical)})")
        if rate < 0.9:
            print("  ^ TOO LOW — a dead inverter is going unreported.")
            return 1

    if overall < 0.70:
        print("Overall agreement below 70% — the rules need review.")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))
