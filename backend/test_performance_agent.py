"""
Verification for the Performance Agent's diagnostic rules.

The point of these checks is the specified decision tree:

    bad weather at the time      -> weather
    loss constant across the day -> soiling (dust)
    loss brief and time-locked   -> shading

plus the hardware cases that must never be misreported as either.

Run with:  python test_performance_agent.py
"""

from datetime import datetime, timedelta, timezone

from app.schemas.performance import PerformanceCause, PerformanceStatus
from app.services import analytics_service, diagnosis_service
from app.services.diagnosis_service import Reading
from app.services.simulator_service import SystemProfile, TelemetrySimulator

PASS = 0
FAIL = 0


def check(label: str, condition: bool, detail: str = "") -> None:
    global PASS, FAIL
    if condition:
        PASS += 1
        print(f"  PASS  {label}")
    else:
        FAIL += 1
        print(f"  FAIL  {label}" + (f"  -- {detail}" if detail else ""))


def _series(
    *, ratio: float, count: int, cloud: float = 15.0, ghi: float = 700.0,
    start_hour: int = 9, jitter: float = 0.0,
) -> list[Reading]:
    """A run of readings at a given performance ratio."""
    base = datetime(2026, 3, 10, start_hour, 0, tzinfo=timezone.utc)
    out = []
    for i in range(count):
        r = ratio + (jitter if i % 2 == 0 else -jitter)
        out.append(
            Reading(
                timestamp=base + timedelta(minutes=30 * i),
                performance_ratio=r,
                ghi_wm2=ghi,
                cloud_cover_pct=cloud,
                actual_power_kw=3.0 * r,
            )
        )
    return out


print("\n--- Step 1: bad weather is diagnosed as weather ---")
d = diagnosis_service.diagnose(
    performance_ratio=0.62,
    actual_power_kw=1.6,
    expected_power_kw=2.6,
    ghi_wm2=320,
    cloud_cover_pct=85,          # heavy cloud
    inverter_ac_limit_kw=4.2,
    history=_series(ratio=0.62, count=10, cloud=85),
)
check("heavy cloud -> weather", d.cause == PerformanceCause.weather, d.cause.value)
check("weather is not a fault", d.cause != PerformanceCause.fault)

print("\n--- Step 2: constant loss under clear skies is dust ---")
d = diagnosis_service.diagnose(
    performance_ratio=0.74,
    actual_power_kw=2.2,
    expected_power_kw=3.0,
    ghi_wm2=780,
    cloud_cover_pct=10,          # clear
    inverter_ac_limit_kw=4.2,
    history=_series(ratio=0.74, count=16, cloud=10),   # steady all day
)
check("constant clear-sky loss -> soiling", d.cause == PerformanceCause.soiling, d.cause.value)

print("\n--- Step 3: brief, time-locked loss is shading ---")
# Mostly healthy, with a short dip confined to a two-hour window.
history = _series(ratio=0.97, count=14, cloud=10, start_hour=8)
shadow_base = datetime(2026, 3, 10, 16, 0, tzinfo=timezone.utc)
for i in range(3):
    history.append(
        Reading(
            timestamp=shadow_base + timedelta(minutes=30 * i),
            performance_ratio=0.55,
            ghi_wm2=520,
            cloud_cover_pct=10,
            actual_power_kw=1.5,
        )
    )
d = diagnosis_service.diagnose(
    performance_ratio=0.55,
    actual_power_kw=1.5,
    expected_power_kw=2.7,
    ghi_wm2=520,
    cloud_cover_pct=10,
    inverter_ac_limit_kw=4.2,
    history=history,
)
check("brief time-locked loss -> shading", d.cause == PerformanceCause.shading, d.cause.value)

print("\n--- Hardware must never read as dust or weather ---")
d = diagnosis_service.diagnose(
    performance_ratio=0.0,
    actual_power_kw=0.0,          # sun up, nothing coming out
    expected_power_kw=3.4,
    ghi_wm2=820,
    cloud_cover_pct=5,
    inverter_ac_limit_kw=4.2,
    history=_series(ratio=0.0, count=6),
)
check("zero output in full sun -> fault", d.cause == PerformanceCause.fault, d.cause.value)
check("zero output -> critical", d.status == PerformanceStatus.critical, d.status.value)

d = diagnosis_service.diagnose(
    performance_ratio=0.50,
    actual_power_kw=1.5,
    expected_power_kw=3.0,
    ghi_wm2=800,
    cloud_cover_pct=8,
    inverter_ac_limit_kw=4.2,
    history=_series(ratio=0.50, count=10, cloud=8),
)
check("stable half output -> fault (string outage)", d.cause == PerformanceCause.fault, d.cause.value)

print("\n--- Steady dust with normal daily scatter is still dust ---")
# Real soiling series are not perfectly flat; low-angle mornings and thin cloud
# add spread. That must not be mistaken for a hardware fault.
d = diagnosis_service.diagnose(
    performance_ratio=0.78,
    actual_power_kw=2.3,
    expected_power_kw=2.95,
    ghi_wm2=690,
    cloud_cover_pct=12,
    inverter_ac_limit_kw=4.2,
    # Jitter kept small enough that every reading stays under the warning
    # line, so the loss is genuinely persistent rather than intermittent.
    history=_series(ratio=0.78, count=18, cloud=12, jitter=0.05),
)
check("persistent loss with ordinary scatter -> soiling",
      d.cause == PerformanceCause.soiling, d.cause.value)

print("\n--- Wildly erratic output is hardware, not dust ---")
d = diagnosis_service.diagnose(
    performance_ratio=0.55,
    actual_power_kw=1.65,
    expected_power_kw=3.0,
    ghi_wm2=700,
    cloud_cover_pct=10,
    inverter_ac_limit_kw=4.2,
    # Swings hard but never recovers above the warning line, so the loss is
    # persistent AND erratic — the signature of failing hardware.
    history=_series(ratio=0.55, count=18, cloud=10, jitter=0.25),
)
check("violent swings -> fault", d.cause == PerformanceCause.fault, d.cause.value)

print("\n--- Clipping is normal operation, not a loss ---")
d = diagnosis_service.diagnose(
    performance_ratio=0.80,
    actual_power_kw=4.2,          # pinned at the inverter ceiling
    expected_power_kw=5.2,
    ghi_wm2=980,
    cloud_cover_pct=3,
    inverter_ac_limit_kw=4.2,
    history=_series(ratio=0.80, count=8, cloud=3),
)
check("output at AC ceiling -> clipping", d.cause == PerformanceCause.clipping, d.cause.value)
check("clipping is not a warning", d.status == PerformanceStatus.normal, d.status.value)
check("clipping scores 100", diagnosis_service.performance_score(
    performance_ratio=0.80, cause=PerformanceCause.clipping, history=[]) == 100)

print("\n--- Night readings raise no false alarms ---")
d = diagnosis_service.diagnose(
    performance_ratio=0.0,
    actual_power_kw=0.0,
    expected_power_kw=0.0,
    ghi_wm2=5,                    # dark
    cloud_cover_pct=20,
    inverter_ac_limit_kw=4.2,
    history=[],
)
check("darkness -> normal, no fault", d.cause == PerformanceCause.normal, d.cause.value)

# A healthy system must not appear to collapse every evening just because the
# instantaneous ratio is zero after sunset.
night_score = diagnosis_service.performance_score(
    performance_ratio=0.0,
    cause=PerformanceCause.normal,
    history=_series(ratio=0.95, count=10),
    is_daylight=False,
)
check("night score reflects the day, not the dark", night_score >= 90, str(night_score))

print("\n--- Healthy system reads healthy ---")
d = diagnosis_service.diagnose(
    performance_ratio=0.96,
    actual_power_kw=3.4,
    expected_power_kw=3.55,
    ghi_wm2=760,
    cloud_cover_pct=12,
    inverter_ac_limit_kw=4.2,
    history=_series(ratio=0.96, count=10),
)
check("PR 0.96 -> normal", d.status == PerformanceStatus.normal and d.cause == PerformanceCause.normal)

print("\n--- Loss attribution splits by cause ---")
samples = [(r, PerformanceCause.soiling) for r in _series(ratio=0.75, count=8)]
samples += [(r, PerformanceCause.weather) for r in _series(ratio=0.60, count=4, cloud=80)]
components = analytics_service.attribute_losses(samples=samples, tariff_inr=6.5)
check("breakdown is non-empty", len(components) >= 2, str(len(components)))
check("shares total ~100%", abs(sum(c.share_pct for c in components) - 100) < 1.5)
soiling = next((c for c in components if c.cause == PerformanceCause.soiling), None)
weather = next((c for c in components if c.cause == PerformanceCause.weather), None)
check("soiling marked recoverable", soiling is not None and soiling.recoverable)
check("weather marked NOT recoverable", weather is not None and not weather.recoverable)

print("\n--- Tomorrow's prediction ---")
pred = analytics_service.predict_tomorrow(
    history=_series(ratio=0.72, count=20),
    diagnosed_causes=[PerformanceCause.soiling] * 12,
    forecast_cloud_pct=15.0,
    capacity_kw=5.0,
    tariff_inr=6.5,
)
check("persistent dust carries to tomorrow", pred.risk_cause == PerformanceCause.soiling, pred.risk_cause.value)
check("dust loss is preventable", pred.preventable)
check("advice mentions washing", "wash" in pred.advice.lower(), pred.advice)

pred = analytics_service.predict_tomorrow(
    history=_series(ratio=0.95, count=20),
    diagnosed_causes=[PerformanceCause.weather] * 10,
    forecast_cloud_pct=75.0,
    capacity_kw=5.0,
    tariff_inr=6.5,
)
check("weather today does not become tomorrow's fault",
      pred.risk_cause == PerformanceCause.normal, pred.risk_cause.value)
check("unavoidable loss is not 'preventable'", not pred.preventable)

print("\n--- Simulator produces diagnosable, varied telemetry ---")
sim = TelemetrySimulator(SystemProfile(system_id="test"), seed=7)
start = datetime(2026, 3, 1, 0, 0, tzinfo=timezone.utc)
samples_out, labels = [], set()
cursor = start
while cursor < start + timedelta(days=6):
    s = sim.tick(cursor)
    samples_out.append(s)
    labels.add(s["_ground_truth"])
    cursor += timedelta(minutes=30)

daylight = [s for s in samples_out if s["ghi_wm2"] > 80]
check("generates daylight samples", len(daylight) > 100, str(len(daylight)))
check("power never negative", all(s["actual_ac_power_kw"] >= 0 for s in samples_out))
check("respects inverter AC ceiling",
      all(s["actual_ac_power_kw"] <= 4.4 for s in samples_out))
check("night output is zero",
      all(s["actual_ac_power_kw"] < 0.1 for s in samples_out if s["ghi_wm2"] < 5))
check("exercises multiple fault modes", len(labels) >= 3, str(labels))
check("shading recurs at a fixed hour",
      len({(s["timestamp"] + timedelta(hours=5, minutes=30)).hour
           for s in samples_out if s["_ground_truth"] == "shading"}) <= 3
      or "shading" not in labels)

print("\n--- Soiling accumulates rather than flickering ---")
sim2 = TelemetrySimulator(SystemProfile(system_id="dust"), seed=3)
cursor = datetime(2026, 4, 1, 0, 0, tzinfo=timezone.utc)
first_loss = None
for _ in range(48 * 20):        # 20 days
    sim2.tick(cursor)
    if first_loss is None:
        first_loss = sim2.state.soiling_loss
    cursor += timedelta(minutes=30)
check("dust builds up over weeks", sim2.state.soiling_loss > (first_loss or 0),
      f"{first_loss} -> {sim2.state.soiling_loss}")

print(f"\n{'=' * 50}")
print(f"  {PASS} passed, {FAIL} failed")
print(f"{'=' * 50}\n")
raise SystemExit(1 if FAIL else 0)
