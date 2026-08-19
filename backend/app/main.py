import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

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

# The Android build talks to FastAPI over raw HTTP, which CORS never touches,
# but the Flutter *web* target runs in a browser and every request would
# otherwise be blocked before it leaves the tab. Wide open because this is a
# hackathon backend behind no auth yet — tighten to the deployed origin before
# this goes anywhere real.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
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
