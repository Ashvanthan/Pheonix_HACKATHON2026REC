import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.api import performance
from app.core.config import settings
from app.services import scheduler_service

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Start the half-hourly Performance Agent alongside the API.

    Running it in-process keeps the agent's telemetry trail and the request
    handlers backed by the same store, so `/performance/current` always
    reflects the most recent scheduled run without a second service.
    """
    if settings.agent_enabled:
        await scheduler_service.start()
    else:
        logger.info("AGENT_ENABLED is false — background agent not started.")
    try:
        yield
    finally:
        await scheduler_service.stop()


app = FastAPI(
    title="SolarNexus Backend",
    version="0.2.0",
    description="FastAPI backend for SolarNexus. Currently exposes Agent 1 (Performance Agent).",
    lifespan=lifespan,
)

app.include_router(performance.router)


@app.get("/health")
async def health():
    return {
        "status": "ok",
        "app_mode": settings.app_mode,
        "agent_enabled": settings.agent_enabled,
        "agent_interval_minutes": settings.agent_interval_minutes,
    }
