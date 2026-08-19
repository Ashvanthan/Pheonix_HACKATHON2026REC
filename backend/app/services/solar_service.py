"""
Expected-power baseline.

Per the contract, this stays a deterministic physics/rules calculation
(pvlib), not a model — it is the yardstick the diagnosis is measured
against, so it must be reproducible and explainable, not learned.
"""

from datetime import datetime, timezone

import pvlib
from pvlib.location import Location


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

    poa = pvlib.irradiance.get_total_irradiance(
        surface_tilt=tilt_deg,
        surface_azimuth=azimuth_deg,
        solar_zenith=solar_position["apparent_zenith"].iloc[0],
        solar_azimuth=solar_position["azimuth"].iloc[0],
        dni=max(ghi_wm2 - 0.1 * ghi_wm2, 0),  # coarse DNI approximation from GHI
        ghi=ghi_wm2,
        dhi=0.1 * ghi_wm2,
    )
    poa_global = max(float(poa["poa_global"]), 0.0)

    # Standard test conditions reference: 1000 W/m^2 -> rated capacity.
    # Simple linear scaling plus a small temperature derate.
    irradiance_ratio = poa_global / 1000.0
    temp_c = ambient_temp_c if ambient_temp_c is not None else 25.0
    # ~-0.4%/°C above 25°C is a typical crystalline-silicon module coefficient.
    temp_derate = max(1 + (-0.004) * (temp_c - 25.0), 0.7)

    expected_kw = system_capacity_kw * irradiance_ratio * temp_derate
    return round(max(expected_kw, 0.0), 3)


def performance_ratio(actual_kw: float, expected_kw: float) -> float:
    if expected_kw <= 0:
        return 0.0
    return round(min(actual_kw / expected_kw, 1.5), 4)
