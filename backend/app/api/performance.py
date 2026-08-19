import logging
import uuid

from fastapi import APIRouter, HTTPException, Path
from fastapi.responses import JSONResponse

from app.agents import performance_agent
from app.schemas.performance import (
    ErrorDetail,
    ErrorResponse,
    PerformanceAnalyzeRequest,
    PerformanceResponse,
)
from app.services.db_service import db

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1/performance", tags=["performance"])


def _error(code: str, message: str, status_code: int) -> JSONResponse:
    body = ErrorResponse(error=ErrorDetail(code=code, message=message, request_id=str(uuid.uuid4())))
    return JSONResponse(status_code=status_code, content=body.model_dump())


@router.post("/analyze", response_model=PerformanceResponse)
async def analyze_performance(request: PerformanceAnalyzeRequest):
    try:
        result = await performance_agent.analyze(request)
    except Exception:
        logger.exception("Performance analysis failed")
        return _error(
            code="PERFORMANCE_AGENT_ERROR",
            message="Could not complete performance analysis.",
            status_code=503,
        )

    await db.save_performance_result(request.system_id, result)
    return result


@router.get("/current", response_model=PerformanceResponse)
async def get_current_performance(system_id: str):
    result = await db.get_latest_performance(system_id)
    if result is None:
        return _error(
            code="NO_PERFORMANCE_DATA",
            message=f"No performance results found for system '{system_id}'.",
            status_code=404,
        )
    return result


@router.get("/history", response_model=list[PerformanceResponse])
async def get_performance_history(system_id: str, limit: int = 50):
    return await db.get_performance_history(system_id, limit=limit)
