"""
Central app configuration.

Everything secret (API keys, credential paths) is read from the environment /
.env — never hardcoded. See .env.example for the full list of variables.
"""

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    # App
    app_mode: str = "production"  # "production" | "mock"
    default_tariff_inr: float = 6.50

    # Performance Agent cadence. Half-hourly matches typical inverter logging
    # and is frequent enough that a shadow lasting an hour still shows up in
    # two readings rather than one.
    agent_interval_minutes: int = 30

    # Set false to run the API without the background agent (useful for tests
    # and for pointing the app at a machine that should stay idle).
    agent_enabled: bool = True

    # Demo/prototype mode: the simulator ticks against a fixed midday IST
    # clock instead of the real wall clock, so the Performance screen always
    # shows live daylight generation whenever a jury or reviewer opens the
    # app, regardless of the real time of day. Turn off for a genuine
    # day/night deployment.
    demo_force_daylight: bool = True

    # NVIDIA NIM / Nemotron
    nvidia_api_key: str = ""
    nvidia_api_base_url: str = "https://integrate.api.nvidia.com/v1"
    nvidia_model: str = "nvidia/llama-3.1-nemotron-70b-instruct"

    # Weather
    weather_base_url: str = "https://api.open-meteo.com"

    # Firebase (wired later — safe to leave blank for now)
    firebase_credentials_path: str = ""
    firebase_project_id: str = ""

    # ── Advocate Agent (Agent 2) ─────────────────────────────────────────
    # Average Power Purchase Cost — the fixed rate most Indian DISCOMs use to
    # cash out a net-exporter's unadjusted banked units at the annual (usually
    # March/FY-end) true-up. Varies by state (roughly Rs 2-4/unit); configurable
    # rather than hardcoded since this backend is not tied to one state's tariff
    # order. Only used by the annual settlement calculation (see
    # billing_service.annual_settlement) — no UI currently surfaces it.
    appc_rate_inr: float = 3.00

    # Below this OCR/parse confidence, ExtractionResult.warning is set and the
    # UI is expected to ask the user to confirm the reading by hand rather than
    # presenting it as read. Mirrors ExtractionResult.isLowConfidence (0.8) on
    # the Flutter side.
    advocate_min_confidence: float = 0.80

    # Meter-vs-bill discrepancy below this many kWh is treated as noise
    # (rounding, meter creep) rather than a real under-credit — keeps a 0.01 kWh
    # OCR wobble from being reported as a billing dispute. Mirrors
    # LedgerEntry.isUnderCredited (0.05 kWh) on the Flutter side.
    advocate_discrepancy_tolerance_kwh: float = 0.05

    # How many UNDER_CREDITED + DISCOM_BILLING_ERROR cycles must accumulate
    # before AuditSummary.dispute_ready flips true and a petition is offered.
    advocate_dispute_threshold_months: int = 2

    # Pretrained model checkpoints. No fine-tuning is performed against either
    # (see backend/app/services/meter_vision_service.py and
    # bill_parsing_service.py docstrings for why).
    paddleocr_lang: str = "en"
    donut_model_id: str = "naver-clova-ix/donut-base"

    # Progressive import-tariff slabs (Rs/unit) used by billing_service's net
    # metering math when a cycle's bill does not itself carry a parsed rate.
    # A generic three-slab default — not any single state's actual tariff
    # order — good enough for demo math, meant to be overridden per system.
    tariff_slab_0_100_inr: float = 4.50
    tariff_slab_100_300_inr: float = 6.50
    tariff_slab_300_plus_inr: float = 8.50

    # Rs/kW/month fixed charge tied to sanctioned load, billed regardless of
    # net export/import direction.
    fixed_charge_per_kw_inr: float = 100.0

    # Sanctioned load (kW) used for the fixed-charge line when a ledger cycle
    # does not itself carry one. Sanctioned load is the connection's contracted
    # demand as printed on the bill ("Sanctioned Load: 4 KW" on a TANGEDCO
    # bill) — it is NOT the same quantity as solar_systems.system_capacity_kw
    # (the panel array's rating), so the two are deliberately never
    # substituted for one another. Preferred source order:
    #   1. the ledger row's own sanctioned_load_kw, captured at commit time
    #      from the bill the user uploaded (see LedgerCommitRequest)
    #   2. this configured default, for a deployment whose consumers share a
    #      standard sanctioned load
    # 4 kW matches the common domestic LT connection this app is demoed with.
    default_sanctioned_load_kw: float = 4.0

    # ── Forecast & Optimization Agent (Agent 3) ──────────────────────────
    # How far ahead the generation forecast runs. Open-Meteo serves 7 days of
    # hourly irradiance on the free tier without an API key; going beyond that
    # would need a paid plan, and the contract's forecast_period_days is 7.
    forecast_horizon_days: int = 7

    # Coverage = predicted generation / expected consumption over the horizon.
    # Above the warning threshold the week is comfortable (info). Between the
    # two, the user runs short on the cloudy days but the battery and normal
    # grid import absorb it (warning). Below the critical threshold the roof
    # covers under half the week's demand, which is a "change your plans"
    # situation, not a notification.
    forecast_coverage_warning: float = 0.90
    forecast_coverage_critical: float = 0.50

    # How many of the most recent agent_reports rows are averaged into the
    # consumption baseline. One row is noisy (a holiday week, a heatwave
    # month); averaging a couple smooths that without reaching so far back
    # that a household's changed usage no longer shows.
    forecast_consumption_report_samples: int = 3

    # Fallback ONLY when a system has no agent_reports at all: assumed daily
    # household consumption per kW of installed capacity. Indian rooftop
    # systems are typically sized near a household's own daily load, so
    # ~4 kWh/kW/day is a defensible order-of-magnitude estimate — but it is an
    # ESTIMATE, never a measurement. Responses derived this way report
    # consumption_basis="capacity_estimate" so it is never passed off as read
    # from meters. See forecast_service.consumption_baseline_kwh.
    forecast_fallback_consumption_kwh_per_kw_day: float = 4.0


settings = Settings()
