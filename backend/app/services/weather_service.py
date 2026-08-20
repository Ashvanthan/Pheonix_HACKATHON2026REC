"""
Open-Meteo client. Only FastAPI talks to this — never call Open-Meteo
directly from the frontend.
"""

from datetime import datetime
from typing import Optional

import httpx

from app.core.config import settings


class WeatherServiceError(Exception):
    pass


async def get_current_weather(
    latitude: float, longitude: float
) -> dict:
    """
    Returns current GHI, cloud cover and ambient temperature for the
    given coordinates. Raises WeatherServiceError on failure so the
    caller can surface a 503 WEATHER_SERVICE_UNAVAILABLE.
    """
    params = {
        "latitude": latitude,
        "longitude": longitude,
        "current": "temperature_2m,cloud_cover,shortwave_radiation",
        "timezone": "auto",
    }
    url = f"{settings.weather_base_url}/v1/forecast"

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.get(url, params=params)
            resp.raise_for_status()
            data = resp.json()
    except (httpx.HTTPError, ValueError) as exc:
        raise WeatherServiceError(str(exc)) from exc

    current = data.get("current", {})
    return {
        "ghi_wm2": current.get("shortwave_radiation"),
        "cloud_cover_pct": current.get("cloud_cover"),
        "ambient_temp_c": current.get("temperature_2m"),
        "timestamp": current.get("time"),
    }


async def get_tomorrow_cloud_cover(latitude: float, longitude: float) -> Optional[float]:
    """Mean daytime cloud cover for tomorrow, percent.

    Used by the next-day prediction. Averaged over daylight hours only —
    including the overnight hours would drag the figure toward whatever the
    sky does at 3am, which has no bearing on tomorrow's generation.

    Returns None rather than raising: a missing forecast should degrade the
    prediction to persistence-only, not fail the whole analysis.
    """
    params = {
        "latitude": latitude,
        "longitude": longitude,
        "hourly": "cloud_cover",
        "forecast_days": 2,
        "timezone": "auto",
    }
    url = f"{settings.weather_base_url}/v1/forecast"

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.get(url, params=params)
            resp.raise_for_status()
            data = resp.json()
    except (httpx.HTTPError, ValueError):
        return None

    hourly = data.get("hourly", {})
    times = hourly.get("time") or []
    covers = hourly.get("cloud_cover") or []
    if not times or not covers:
        return None

    today = datetime.now().date()
    daytime: list[float] = []
    for stamp, cover in zip(times, covers):
        try:
            when = datetime.fromisoformat(stamp)
        except ValueError:
            continue
        if when.date() > today and 8 <= when.hour <= 17 and cover is not None:
            daytime.append(float(cover))

    if not daytime:
        return None
    return round(sum(daytime) / len(daytime), 1)


async def get_weekly_hourly_forecast(
    latitude: float, longitude: float, *, days: int = 7
) -> list[dict]:
    """Hourly irradiance/cloud/temperature for the next `days`, in local time.

    Raises `WeatherServiceError` rather than degrading, unlike
    `get_tomorrow_cloud_cover` above. The distinction is deliberate: there,
    the forecast only sharpened a prediction that persistence could still
    produce; here it *is* the input. A 7-day generation forecast with no
    irradiance would be a fabricated number wearing a forecast's clothes, so
    the caller must surface a 503 WEATHER_SERVICE_UNAVAILABLE instead.

    `timezone=auto` makes Open-Meteo return timestamps in the site's local
    time, which is what the daylight-hour integration needs — integrating
    against UTC hours would smear each Indian site's generation curve across
    two calendar days.

    Returns rows of {timestamp, ghi_wm2, cloud_cover_pct, ambient_temp_c},
    oldest first. Hours whose timestamp cannot be parsed are dropped.
    """
    params = {
        "latitude": latitude,
        "longitude": longitude,
        "hourly": "shortwave_radiation,cloud_cover,temperature_2m",
        "forecast_days": days,
        "timezone": "auto",
    }
    url = f"{settings.weather_base_url}/v1/forecast"

    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            resp = await client.get(url, params=params)
            resp.raise_for_status()
            data = resp.json()
    except (httpx.HTTPError, ValueError) as exc:
        raise WeatherServiceError(str(exc)) from exc

    hourly = data.get("hourly") or {}
    times = hourly.get("time") or []
    radiation = hourly.get("shortwave_radiation") or []
    clouds = hourly.get("cloud_cover") or []
    temps = hourly.get("temperature_2m") or []

    if not times or not radiation:
        raise WeatherServiceError("Open-Meteo returned no hourly forecast series.")

    rows: list[dict] = []
    for index, stamp in enumerate(times):
        try:
            when = datetime.fromisoformat(stamp)
        except (ValueError, TypeError):
            continue

        def _at(series: list, i: int = index):
            return series[i] if i < len(series) else None

        ghi = _at(radiation)
        rows.append(
            {
                "timestamp": when,
                "ghi_wm2": float(ghi) if ghi is not None else 0.0,
                "cloud_cover_pct": (
                    float(c) if (c := _at(clouds)) is not None else None
                ),
                "ambient_temp_c": (
                    float(t) if (t := _at(temps)) is not None else None
                ),
            }
        )

    if not rows:
        raise WeatherServiceError("Open-Meteo hourly forecast had no parseable rows.")
    return rows
