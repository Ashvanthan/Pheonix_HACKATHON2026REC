import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api import advocate, alerts, dashboard, forecast, performance
from app.core.config import settings
from app.services import meter_vision_service, scheduler_service

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Start the half-hourly Performance Agent, and load the Advocate
    Agent's OCR model, alongside the API.

    Running the scheduler in-process keeps the agent's telemetry trail and
    the request handlers backed by the same store, so `/performance/current`
    always reflects the most recent scheduled run without a second service.

    The PaddleOCR engine is loaded exactly once here (CLAUDE.md §14/§23 —
    ML artifacts load once at startup, never per-request) and reused by both
    the meter-photo and bill-document ingestion endpoints.
    """
    if settings.agent_enabled:
        await scheduler_service.start()
    else:
        logger.info("AGENT_ENABLED is false — background agent not started.")

    try:
        meter_vision_service.load_engine()
    except meter_vision_service.VisionServiceError:
        logger.warning(
            "Advocate Agent OCR engine failed to load — "
            "/advocate/ingest/* will return 503 until this is resolved."
        )

    try:
        yield
    finally:
        await scheduler_service.stop()


app = FastAPI(
    title="SolarNexus Backend",
    version="0.3.0",
    description=(
        "FastAPI backend for SolarNexus. Exposes Agent 1 (Performance), "
        "Agent 2 (Advocate) and Agent 3 (Forecast & Optimization)."
    ),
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
app.include_router(advocate.router)
app.include_router(forecast.router)
app.include_router(alerts.router)
app.include_router(dashboard.router)


@app.get("/health")
async def health():
    return {
        "status": "ok",
        "app_mode": settings.app_mode,
        "agent_enabled": settings.agent_enabled,
        "agent_interval_minutes": settings.agent_interval_minutes,
        "advocate_vision_ready": meter_vision_service.is_engine_loaded(),
    }
