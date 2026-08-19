"""
Synthetic telemetry generator — the stand-in for a real inverter feed.

There is no live datalogger attached to this system yet, so the agent needs
an input source that behaves like one. This module is that source. It is a
generative model of a rooftop PV system: a physics baseline (what the panels
*should* make right now) multiplied by a stack of independent degradation
processes, each of which is a real way a solar installation loses energy.

Design rules that matter:

  * The simulator never decides the diagnosis. It produces raw telemetry and
    keeps its ground-truth fault label private (exposed only for evaluation).
    The agent must reach the same conclusion from the numbers alone, exactly
    as it would with a real meter — otherwise the pipeline is testing nothing.

  * Faults are stateful across ticks. Soiling accumulates over days and only
    resets on rain or a wash; an inverter fault persists until cleared. A
    memoryless random draw per call would produce a system that is dirty at
    10:00, clean at 10:30 and dirty again at 11:00, which no diagnosis could
    ever make sense of, and which would make the "constant loss -> dust,
    brief loss -> shading" rule impossible to satisfy.

  * Shading is deterministic in solar geometry, not random. Obstructions sit
    at a fixed bearing, so their shadow falls at the same hour each day and
    lifts as the sun moves. That time-locality is precisely the signal the
    agent uses to separate shading from soiling.
"""

from __future__ import annotations

import math
import random
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from enum import Enum
from typing import Optional


class FaultMode(str, Enum):
    """Every way this simulator can make a system underperform.

    These mirror the contract's `PerformanceCause` vocabulary, plus the
    healthy case. They are the ground truth the agent is scored against.
    """

    healthy = "healthy"
    soiling = "soiling"
    shading = "shading"
    cloud = "cloud"
    clipping = "clipping"
    inverter_fault = "inverter_fault"
    string_outage = "string_outage"
    degradation = "degradation"


@dataclass
class SystemProfile:
    """The physical installation being simulated."""

    system_id: str
    capacity_kw: float = 5.0
    latitude: float = 11.0168
    longitude: float = 76.9558
    tilt_deg: float = 20.0
    azimuth_deg: float = 180.0
    tariff_inr: float = 6.5

    # Age drives the irreversible annual degradation term.
    commissioned_on: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc) - timedelta(days=900)
    )

    # A fixed obstruction: a water tank, a parapet, a neighbouring roof.
    # Shading is only credible if it recurs at the same hour every day, so the
    # window is part of the installation, not re-rolled per tick.
    shade_start_hour: float = 16.0
    shade_end_hour: float = 17.5
    shade_depth: float = 0.45  # fraction of output lost at full shade

    # Inverter AC ceiling. Below the DC rating on most Indian rooftops, which
    # is what produces real clipping on clear spring days.
    inverter_ac_limit_kw: float = 4.2


@dataclass
class SystemState:
    """Mutable condition that persists between ticks.

    This is what makes the generated series diagnosable: a fault that exists
    at 10:00 is still there at 10:30 unless something cleared it.
    """

    soiling_loss: float = 0.02          # 0-1, grows daily, resets on rain
    days_since_clean: int = 3
    # Date of the last wash, so a single wet afternoon cleans the panels once
    # instead of once per tick. Without this the array is scrubbed dozens of
    # times a day and dust can never accumulate.
    last_rain_date: Optional[object] = None
    inverter_faulted: bool = False
    fault_started: Optional[datetime] = None
    string_out: bool = False
    last_tick: Optional[datetime] = None
    # Cloud is modelled as a slow-moving random walk rather than per-tick
    # noise, so overcast spells last for hours the way weather actually does.
    cloud_cover_pct: float = 20.0


class TelemetrySimulator:
    """Generates one telemetry sample per call, advancing internal state.

    Usage: one instance per system, held for the process lifetime. Call
    `tick()` on the agent's schedule.
    """

    def __init__(self, profile: SystemProfile, seed: int | None = None) -> None:
        self.profile = profile
        self.state = SystemState()
        self._rng = random.Random(seed)

    # ── Physics baseline ────────────────────────────────────────────────

    def _clear_sky_ghi(self, ts: datetime) -> float:
        """Clear-sky global horizontal irradiance for the moment, W/m^2.

        A smooth solar-elevation curve rather than a pvlib call: the agent
        already runs the authoritative pvlib model to decide what output it
        *expects*. If the simulator used the same model, expected and actual
        would agree by construction and every fault would be invisible. The
        two must be derived independently for the comparison to mean anything.
        """
        local = ts + timedelta(hours=5, minutes=30)  # IST
        hour = local.hour + local.minute / 60.0

        # Day length varies with season; approximate the solar declination.
        day_of_year = local.timetuple().tm_yday
        declination = 23.45 * math.sin(math.radians(360 * (284 + day_of_year) / 365))
        lat = math.radians(self.profile.latitude)
        dec = math.radians(declination)

        hour_angle = math.radians(15 * (hour - 12))
        elevation = math.asin(
            math.sin(lat) * math.sin(dec)
            + math.cos(lat) * math.cos(dec) * math.cos(hour_angle)
        )
        if elevation <= 0:
            return 0.0

        # Air-mass attenuation: the shallower the sun, the more atmosphere.
        air_mass = 1 / max(math.sin(elevation), 0.05)
        ghi = 1100 * math.sin(elevation) * (0.7 ** (air_mass ** 0.678))
        return max(ghi, 0.0)

    # ── Weather ─────────────────────────────────────────────────────────

    def _advance_cloud(self, minutes: float) -> None:
        """Random walk with mean reversion, so cloud persists across ticks."""
        drift = self._rng.gauss(0, 8) * (minutes / 30.0)
        pull_to_mean = (25.0 - self.state.cloud_cover_pct) * 0.05
        self.state.cloud_cover_pct = min(
            100.0, max(0.0, self.state.cloud_cover_pct + drift + pull_to_mean)
        )

    def _is_raining(self, ts: datetime) -> bool:
        """Heavy overcast occasionally becomes rain, which washes the panels.

        Gated to one wash per calendar day: rain falling across an afternoon is
        a single cleaning event, not one per half-hourly tick.
        """
        if self.state.last_rain_date == ts.date():
            return False
        return self.state.cloud_cover_pct > 80 and self._rng.random() < 0.06

    # ── Fault processes ─────────────────────────────────────────────────

    def _advance_soiling(self, ts: datetime) -> None:
        """Dust accumulates daily and clears when it rains.

        The loss curve saturates: panels get dirty fast for the first fortnight
        and then approach a steady state, which is what field data shows.
        """
        last = self.state.last_tick
        if last is not None and ts.date() != last.date():
            self.state.days_since_clean += 1
            # Asymptotic approach to ~18% loss, faster in dry weather.
            target = 0.18
            rate = 0.06 if self.state.cloud_cover_pct < 40 else 0.03
            self.state.soiling_loss += (target - self.state.soiling_loss) * rate

        if self._is_raining(ts):
            # Rain is a partial wash, not a perfect one.
            self.state.soiling_loss *= 0.35
            self.state.days_since_clean = 0
            self.state.last_rain_date = ts.date()

    def _shading_loss(self, ts: datetime) -> float:
        """Fixed obstruction shadow, locked to time of day.

        Ramps in and out rather than switching, because a shadow edge sweeps
        across an array over several minutes.
        """
        local = ts + timedelta(hours=5, minutes=30)
        hour = local.hour + local.minute / 60.0
        start, end = self.profile.shade_start_hour, self.profile.shade_end_hour
        if not (start <= hour <= end):
            return 0.0

        # Triangular profile: deepest in the middle of the window.
        midpoint = (start + end) / 2
        half_width = (end - start) / 2
        closeness = 1 - abs(hour - midpoint) / half_width
        return self.profile.shade_depth * max(closeness, 0.0)

    def _advance_hardware(self, ts: datetime) -> None:
        """Inverter trips and string dropouts — rare, but persistent once they start."""
        if self.state.inverter_faulted:
            # Faults get noticed and fixed; assume a service call within days.
            if self.state.fault_started and ts - self.state.fault_started > timedelta(days=2):
                self.state.inverter_faulted = False
                self.state.fault_started = None
        elif self._rng.random() < 0.0004:  # ~ once per 2500 ticks
            self.state.inverter_faulted = True
            self.state.fault_started = ts

        if self.state.string_out:
            if self._rng.random() < 0.002:
                self.state.string_out = False
        elif self._rng.random() < 0.0002:
            self.state.string_out = True

    def _degradation_factor(self, ts: datetime) -> float:
        """Irreversible annual loss, ~0.5%/year for crystalline silicon."""
        years = (ts - self.profile.commissioned_on).days / 365.25
        return max(1.0 - 0.005 * years, 0.75)

    # ── Public API ──────────────────────────────────────────────────────

    def tick(self, ts: datetime | None = None) -> dict:
        """Produce one telemetry sample and advance the simulation.

        Returns a dict shaped for `PerformanceAnalyzeRequest`, plus a
        `_ground_truth` key the agent must ignore — it exists so the
        diagnosis can be scored offline.
        """
        ts = ts or datetime.now(timezone.utc)
        minutes = 30.0
        if self.state.last_tick is not None:
            minutes = max((ts - self.state.last_tick).total_seconds() / 60.0, 1.0)

        self._advance_cloud(minutes)
        self._advance_soiling(ts)
        self._advance_hardware(ts)

        clear_ghi = self._clear_sky_ghi(ts)
        # Cloud attenuates but never fully blocks — diffuse light still lands.
        cloud_factor = 1 - 0.75 * (self.state.cloud_cover_pct / 100.0) ** 1.5
        actual_ghi = clear_ghi * cloud_factor

        profile = self.profile
        ambient_temp = self._ambient_temp(ts, clear_ghi)

        # DC output before any fault, from irradiance and temperature.
        irradiance_ratio = actual_ghi / 1000.0
        module_temp = ambient_temp + 0.030 * actual_ghi
        temp_derate = max(1 + (-0.004) * (module_temp - 25.0), 0.7)
        dc_kw = profile.capacity_kw * irradiance_ratio * temp_derate
        dc_kw *= self._degradation_factor(ts)

        # Apply the loss stack. Order matters only for realism of magnitudes.
        shading = self._shading_loss(ts)
        dc_kw *= (1 - self.state.soiling_loss)
        dc_kw *= (1 - shading)
        if self.state.string_out:
            dc_kw *= 0.5  # one of two strings offline

        ac_kw = dc_kw * 0.96  # inverter conversion efficiency
        clipped = False
        if ac_kw > profile.inverter_ac_limit_kw:
            ac_kw = profile.inverter_ac_limit_kw
            clipped = True
        if self.state.inverter_faulted:
            ac_kw = 0.0

        ac_kw = max(ac_kw + self._rng.gauss(0, 0.02), 0.0)  # measurement noise

        self.state.last_tick = ts

        return {
            "system_id": profile.system_id,
            "timestamp": ts,
            "actual_ac_power_kw": round(ac_kw, 3),
            "dc_power_kw": round(dc_kw, 3),
            "voltage_v": round(self._voltage(dc_kw), 1),
            "current_a": round(dc_kw * 1000 / max(self._voltage(dc_kw), 1), 2),
            "module_temp_c": round(module_temp, 1),
            "system_capacity_kw": profile.capacity_kw,
            "latitude": profile.latitude,
            "longitude": profile.longitude,
            "tilt_deg": profile.tilt_deg,
            "azimuth_deg": profile.azimuth_deg,
            "ghi_wm2": round(actual_ghi, 1),
            "cloud_cover_pct": round(self.state.cloud_cover_pct, 1),
            "ambient_temp_c": round(ambient_temp, 1),
            # Private: the agent must not read this. Kept for scoring only.
            "_ground_truth": self._label(shading, clipped),
        }

    def _ambient_temp(self, ts: datetime, clear_ghi: float) -> float:
        """Diurnal temperature curve, warmer in the afternoon than the morning."""
        local = ts + timedelta(hours=5, minutes=30)
        hour = local.hour + local.minute / 60.0
        # Peak around 15:00, trough around 05:00.
        seasonal = 28 + 4 * math.sin(math.radians(360 * (local.timetuple().tm_yday - 100) / 365))
        swing = 6 * math.sin(math.radians(15 * (hour - 9)))
        return seasonal + swing + self._rng.gauss(0, 0.5)

    def _voltage(self, dc_kw: float) -> float:
        """String voltage sags slightly under load; near-open-circuit at night."""
        if dc_kw <= 0.01:
            return 0.0
        return 380 - 18 * (dc_kw / max(self.profile.capacity_kw, 0.1))

    def _label(self, shading: float, clipped: bool) -> str:
        """Ground-truth fault label, most severe first."""
        if self.state.inverter_faulted:
            return FaultMode.inverter_fault.value
        if self.state.string_out:
            return FaultMode.string_outage.value
        if shading > 0.05:
            return FaultMode.shading.value
        if clipped:
            return FaultMode.clipping.value
        if self.state.cloud_cover_pct > 55:
            return FaultMode.cloud.value
        # Only label dust once it is worth acting on. A few percent of soiling
        # is the normal state of every rooftop array between washes; calling
        # that a fault would mean the ground truth disagrees with any correct
        # diagnosis, since the output is still within healthy range.
        if self.state.soiling_loss > 0.12:
            return FaultMode.soiling.value
        return FaultMode.healthy.value


# One simulator per system, created on demand and held for the process life so
# fault state accumulates instead of resetting on every request.
_simulators: dict[str, TelemetrySimulator] = {}


def get_simulator(profile: SystemProfile) -> TelemetrySimulator:
    sim = _simulators.get(profile.system_id)
    if sim is None:
        sim = TelemetrySimulator(profile)
        _simulators[profile.system_id] = sim
    return sim


def warmup(profile: SystemProfile, days: int = 14) -> list[dict]:
    """Pre-roll history so the agent has a trend to reason about immediately.

    Without this, a freshly started backend has a single reading and cannot
    tell a constant loss from a brief one — the soiling/shading distinction
    needs a past to compare against.
    """
    sim = get_simulator(profile)
    now = datetime.now(timezone.utc)
    samples: list[dict] = []
    cursor = now - timedelta(days=days)
    while cursor < now:
        sample = sim.tick(cursor)
        # Night readings carry no diagnostic signal; skip them in history.
        if sample["ghi_wm2"] > 20:
            samples.append(sample)
        cursor += timedelta(minutes=30)
    return samples
