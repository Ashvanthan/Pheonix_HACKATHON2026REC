import logging

from fastapi import FastAPI

from app.api import performance
from app.core.config import settings

logging.basicConfig(level=logging.INFO)

app = FastAPI(
    title="SolarNexus Backend",
    version="0.1.0",
    description="FastAPI backend for SolarNexus. Currently exposes Agent 1 (Performance Agent).",
)

app.include_router(performance.router)


@app.get("/health")
async def health():
    return {"status": "ok", "app_mode": settings.app_mode}
