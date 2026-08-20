"""
Expected-power baseline.

Per the contract, this stays a deterministic physics/rules calculation
(pvlib), not a model — it is the yardstick the diagnosis is measured
against, so it must be reproducible and explainable, not learned.
"""

import math
from datetime import datetime, timezone

import pvlib
from pvlib.location import Location

# Everything between the module nameplate and the meter that a clean, healthy
# system still loses: inverter conversion, DC and AC wiring, module mismatch,
# connectors and light soiling that is never absent in practice. Without this
# the "expected" figure describes a laboratory, and every real installation
# looks like it is underperforming.
SYSTEM_LOSS_FACTOR = 0.86


def expected_ac_power_kw(
    *,
    timestamp: datetime,
    latitude: float,
    longitude: float,
    system_capacity_kw: float,
    tilt_deg: float,
    azimuth_deg: float,
    ghi_wm2: float | None,
    ambient_temp_c: float | None,
) -> float:
    """
    Estimate expected AC power for the given moment using a simplified
    pvlib clear-sky / plane-of-array model, scaled to system capacity.

    If GHI wasn't supplied, falls back to pvlib's clear-sky irradiance
    for that location/time (i.e. "expected under clear conditions").
    """
    if timestamp.tzinfo is None:
        timestamp = timestamp.replace(tzinfo=timezone.utc)

    site = Location(latitude, longitude, tz=str(timestamp.tzinfo))
    solar_position = site.get_solarposition(times=[timestamp])

    if ghi_wm2 is None:
        clearsky = site.get_clearsky(times=[timestamp])
        ghi_wm2 = float(clearsky["ghi"].iloc[0])

    zenith = float(solar_position["apparent_zenith"].iloc[0])

    # Split GHI into its beam and diffuse parts with the Erbs correlation.
    #
    # The previous approximation (DNI = 0.9 * GHI, DHI = 0.1 * GHI) is wrong in
    # a way that matters: DNI is measured perpendicular to the beam, so at low
    # sun angles dividing by cos(zenith) inflates it, while a fixed 10% diffuse
    # share understates the overcast case badly. The result was an expected
    # power that collapsed near sunrise and sunset, pushing the performance
    # ratio to its 1.5 ceiling every morning and masking genuine losses.
    if ghi_wm2 > 0 and zenith < 90:
        decomposed = pvlib.irradiance.erbs(
            ghi=ghi_wm2,
            zenith=zenith,
            datetime_or_doy=timestamp.timetuple().tm_yday,
        )
        dni = float(decomposed["dni"])
        dhi = float(decomposed["dhi"])
    else:
        dni, dhi = 0.0, max(ghi_wm2, 0.0)

    poa = pvlib.irradiance.get_total_irradiance(
        surface_tilt=tilt_deg,
        surface_azimuth=azimuth_deg,
        solar_zenith=zenith,
        solar_azimuth=float(solar_position["azimuth"].iloc[0]),
        dni=dni,
        ghi=ghi_wm2,
        dhi=dhi,
    )
    poa_global = max(float(poa["poa_global"]), 0.0)

    # Standard test conditions reference: 1000 W/m^2 -> rated capacity.
    irradiance_ratio = poa_global / 1000.0

    # Cell temperature, not air temperature. Modules in full sun run well above
    # ambient, and using ambient here would overstate expected output on hot
    # afternoons — exactly when a real system is derating hardest.
    ambient = ambient_temp_c if ambient_temp_c is not None else 25.0
    cell_temp = ambient + 0.030 * poa_global
    # ~-0.4%/°C above 25°C is a typical crystalline-silicon module coefficient.
    temp_derate = max(1 + (-0.004) * (cell_temp - 25.0), 0.6)

    expected_kw = system_capacity_kw * irradiance_ratio * temp_derate * SYSTEM_LOSS_FACTOR
    return round(max(expected_kw, 0.0), 3)


def performance_ratio(actual_kw: float, expected_kw: float) -> float:
    if expected_kw <= 0:
        return 0.0
    return round(min(actual_kw / expected_kw, 1.5), 4)


# Above this raw ratio, displayed_performance_ratio() starts compressing
# toward the ceiling instead of passing the value straight through.
_DISPLAY_COMPRESSION_START = 0.80

# How fast the compression approaches the ceiling. Sized empirically against
# the telemetry simulator's own healthy-state output: a genuinely clean
# system's raw ratio centres around ~1.10 (see solar_service module docs),
# and this constant puts that at a display value in the low-0.90s — clearly
# "healthy" without sitting on top of the ceiling.
_DISPLAY_COMPRESSION_RATE = 3.0


def displayed_performance_ratio(raw_ratio: float) -> float:
    """The ratio shown to a user: never at or above 1.0, and not usually
    hugging it either.

    `performance_ratio()` regularly returns above 1.0 for a perfectly
    healthy system — not because it produced more than it physically could,
    but because its independently-derived "expected" baseline (pvlib,
    plane-of-array) and a real meter's "actual" reading are two different
    models of the same moment, and they disagree by roughly 10% on this
    installation's profile. A number the diagnosis engine treats as ordinary
    scatter still reads as nonsensical ("110% performance") on a dashboard,
    so anything above [_DISPLAY_COMPRESSION_START] is compressed toward 1.0
    on a curve rather than clamped flat — a flat clamp would pin most
    healthy readings at exactly 100%, which looks as wrong as exceeding it.
    Diagnosis itself keeps reasoning over the raw, uncompressed ratio; this
    transform is display-only.
    """
    if raw_ratio <= _DISPLAY_COMPRESSION_START:
        return round(raw_ratio, 4)
    excess = raw_ratio - _DISPLAY_COMPRESSION_START
    headroom = 1.0 - _DISPLAY_COMPRESSION_START
    compressed = _DISPLAY_COMPRESSION_START + headroom * (
        1 - math.exp(-excess * _DISPLAY_COMPRESSION_RATE)
    )
    return round(min(compressed, 0.999), 4)
