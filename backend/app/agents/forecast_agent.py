"""
Agent 3 — Forecast & Optimization Agent.

    system profile (Firestore solar_systems)
            v
    7-day hourly forecast (Open-Meteo)      <- hard dependency; no weather,
            v                                  no forecast, 503 instead
    per-hour pvlib expected AC power
            v
    integrate daylight hours -> daily kWh   <- forecast_service
            v
    consumption baseline (agent_reports)    <- forecast_service
            v
    shortfall / severity / recommendation   <- rule engine
            v
    ForecastResponse + persist to energy_forecasts

This module is the I/O half; every calculation lives in
`app/services/forecast_service.py`, which is pure and unit-tested without
network or Firestore. See that module's docstring for why the generation
model is pvlib physics rather than the XGBoost regressor CLAUDE.md §7 names.

No LLM step: the forecast contract (§10) has no `explanation` field, and
adding prose the client cannot display would spend a network round-trip on
nothing.
"""

from __future__ import annotations

import logging
from datetime import datetime, timezone

from app.core.config import settings
from app.schemas.forecast import (
    DailyForecastModel,
    ForecastResponse,
)
from app.services import forecast_service, weather_service
from app.services.db_service import db

logger = logging.getLogger(__name__)


class ForecastAgentError(Exception):
    """Raised when a forecast cannot be produced honestly (e.g. no weather)."""


class UnknownSystemError(ForecastAgentError):
    """No profile exists for the requested system.

    Distinct from the base error so the route can answer 404 rather than
    reporting a weather outage for what is really a bad system_id — a
    misleading error code sends whoever is debugging it to the wrong service.
    """


def _profile_value(profile: dict | None, key: str, default: float) -> float:
    if not profile:
        return default
    value = profile.get(key)
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


async def run(system_id: str) -> ForecastResponse:
    """Produce a 7-day forecast for one system.

    Raises `ForecastAgentError` if Open-Meteo is unreachable. That is
    deliberate: the alternative is a clear-sky guess presented with the same
    confidence as a real forecast, and the caller can return a 503
    WEATHER_SERVICE_UNAVAILABLE per CLAUDE.md §12 instead.
    """
    try:
        profile = await db.get_system_profile(system_id)
    except Exception:
        logger.exception("Could not load system profile for %s", system_id)
        profile = None

    # Fall back to the scheduler's registry when the store has no document —
    # it holds the same real installations, loaded at startup.
    if not profile:
        from app.services import scheduler_service

        registered = next(
            (p for p in scheduler_service.MONITORED_SYSTEMS if p.system_id == system_id),
            None,
        )
        if registered is not None:
            profile = {
                "system_capacity_kw": registered.capacity_kw,
                "latitude": registered.latitude,
                "longitude": registered.longitude,
                "tilt_deg": registered.tilt_deg,
                "azimuth_deg": registered.azimuth_deg,
                "battery_capacity_kwh": 0.0,
            }

    if not profile:
        raise UnknownSystemError(f"No system profile available for '{system_id}'.")

    capacity_kw = _profile_value(profile, "system_capacity_kw", 5.0)
    latitude = _profile_value(profile, "latitude", 11.0168)
    longitude = _profile_value(profile, "longitude", 76.9558)
    tilt_deg = _profile_value(profile, "tilt_deg", 20.0)
    azimuth_deg = _profile_value(profile, "azimuth_deg", 180.0)
    battery_kwh = _profile_value(profile, "battery_capacity_kwh", 0.0)

    horizon = settings.forecast_horizon_days

    # ── Weather (hard dependency) ────────────────────────────────────────
    try:
        hourly = await weather_service.get_weekly_hourly_forecast(
            latitude, longitude, days=horizon
        )
    except weather_service.WeatherServiceError as exc:
        raise ForecastAgentError(f"Weather forecast unavailable: {exc}") from exc

    # ── Generation ───────────────────────────────────────────────────────
    days = forecast_service.daily_generation_forecast(
        hourly,
        latitude=latitude,
        longitude=longitude,
        system_capacity_kw=capacity_kw,
        tilt_deg=tilt_deg,
        azimuth_deg=azimuth_deg,
        horizon_days=horizon,
    )
    generation_kwh = forecast_service.total_generation_kwh(days)

    # ── Consumption ──────────────────────────────────────────────────────
    try:
        reports = await db.get_agent_reports(system_id)
    except Exception:
        logger.exception("Could not read agent_reports for %s", system_id)
        reports = []

    baseline = forecast_service.consumption_baseline_kwh(
        reports, system_capacity_kw=capacity_kw, horizon_days=horizon
    )

    # ── Verdict ──────────────────────────────────────────────────────────
    shortfall = forecast_service.shortfall_kwh(baseline.kwh, generation_kwh)
    severity = forecast_service.severity_for(
        baseline.kwh, generation_kwh, battery_capacity_kwh=battery_kwh
    )
    recommendation = forecast_service.recommendation_for(
        severity, battery_capacity_kwh=battery_kwh
    )

    return ForecastResponse(
        severity=severity,
        predicted_generation_kwh=generation_kwh,
        historical_consumption_kwh=baseline.kwh,
        shortfall_kwh=shortfall,
        battery_capacity_kwh=round(battery_kwh, 2),
        forecast_period_days=len(days) or horizon,
        daily_forecast=[
            DailyForecastModel(
                date=d.day,
                predicted_generation_kwh=d.generation_kwh,
                cloud_cover_pct=d.cloud_cover_pct,
                ghi_wm2=d.ghi_wm2,
            )
            for d in days
        ],
        recommendation_code=recommendation,
        generated_at=datetime.now(timezone.utc),
        consumption_basis=baseline.basis,
    )
