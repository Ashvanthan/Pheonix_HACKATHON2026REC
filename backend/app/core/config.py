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

    # NVIDIA NIM / Nemotron
    nvidia_api_key: str = ""
    nvidia_api_base_url: str = "https://integrate.api.nvidia.com/v1"
    nvidia_model: str = "nvidia/llama-3.1-nemotron-70b-instruct"

    # Weather
    weather_base_url: str = "https://api.open-meteo.com"

    # Firebase (wired later — safe to leave blank for now)
    firebase_credentials_path: str = ""
    firebase_project_id: str = ""


settings = Settings()
