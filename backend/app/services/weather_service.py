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
