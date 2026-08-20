"""
HTTP layer for Agent 2 — Advocate Agent. Routes only: request parsing,
error translation, response shaping. All actual logic lives in
app/agents/advocate_agent.py and the services it calls, mirroring
app/api/performance.py.
"""

from __future__ import annotations

import logging
import uuid

from fastapi import APIRouter, File, HTTPException, UploadFile
from fastapi.responses import FileResponse, JSONResponse

from app.agents import advocate_agent
from app.schemas.advocate import (
    AdvocateAnalyzeRequest,
    AdvocateResponse,
    AuditSummaryResponse,
    DisputePetitionResponse,
    ErrorDetail,
    ErrorResponse,
    EvidenceKind,
    ExtractionResult,
    LedgerCommitRequest,
    LedgerEntryModel,
    PetitionEditPreviewRequest,
    PetitionGenerateRequest,
)
from app.services import bill_parsing_service, evidence_storage_service, meter_vision_service

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1/advocate", tags=["advocate"])


def _error(code: str, message: str, status_code: int) -> JSONResponse:
    body = ErrorResponse(error=ErrorDetail(code=code, message=message, request_id=str(uuid.uuid4())))
    return JSONResponse(status_code=status_code, content=body.model_dump())


# ── Meter photo / bill document ingestion ───────────────────────────────────


@router.post("/ingest/meter", response_model=ExtractionResult)
async def ingest_meter_photo(file: UploadFile = File(...)):
    if not meter_vision_service.is_engine_loaded():
        return _error(
            code="VISION_MODEL_UNAVAILABLE",
            message="The meter OCR model is not loaded.",
            status_code=503,
        )

    image_bytes = await file.read()
    if not image_bytes:
        return _error(code="EMPTY_FILE", message="Uploaded file is empty.", status_code=422)

    try:
        result = advocate_agent.build_meter_extraction_result(image_bytes, file.filename)
    except meter_vision_service.VisionServiceError as exc:
        logger.warning("Meter OCR failed: %s", exc)
        return _error(
            code="METER_EXTRACTION_FAILED",
            message="Could not read the meter photo. Try a clearer, well-lit shot of the display.",
            status_code=422,
        )
    except Exception:
        logger.exception("Unexpected meter extraction failure")
        return _error(
            code="METER_EXTRACTION_FAILED",
            message="Could not process the meter photo.",
            status_code=503,
        )

    return result


@router.post("/ingest/bill", response_model=ExtractionResult)
async def ingest_bill_document(file: UploadFile = File(...)):
    if not meter_vision_service.is_engine_loaded():
        return _error(
            code="VISION_MODEL_UNAVAILABLE",
            message="The document OCR model is not loaded.",
            status_code=503,
        )

    file_bytes = await file.read()
    if not file_bytes:
        return _error(code="EMPTY_FILE", message="Uploaded file is empty.", status_code=422)

    try:
        result = advocate_agent.build_bill_extraction_result(file_bytes, file.filename or "bill")
    except bill_parsing_service.BillParsingError as exc:
        logger.warning("Bill parsing failed: %s", exc)
        return _error(
            code="BILL_EXTRACTION_FAILED",
            message="Could not read the bill document. Confirm it is a valid PDF or image.",
            status_code=422,
        )
    except meter_vision_service.VisionServiceError as exc:
        logger.warning("Bill OCR failed: %s", exc)
        return _error(
            code="BILL_EXTRACTION_FAILED",
            message="Could not read the bill document.",
            status_code=422,
        )
    except Exception:
        logger.exception("Unexpected bill extraction failure")
        return _error(
            code="BILL_EXTRACTION_FAILED",
            message="Could not process the bill document.",
            status_code=503,
        )

    return result


# ── Stored evidence retrieval ───────────────────────────────────────────────


@router.get("/evidence/{file_id}")
async def get_evidence_file(file_id: str):
    """Serves back a file previously stored by /ingest/meter or /ingest/bill.

    `file_id` is the stored filename (uuid + extension) handed back as the
    tail of `preview_url` — see evidence_storage_service for why this is
    plain local-disk storage rather than a cloud bucket.
    """
    path = evidence_storage_service.resolve_evidence_path(file_id)
    if path is None:
        raise HTTPException(status_code=404, detail="Evidence file not found.")
    return FileResponse(path)


# ── Ledger / audit / petition ───────────────────────────────────────────────


@router.post("/ledger", response_model=LedgerEntryModel)
async def commit_ledger(request: LedgerCommitRequest):
    try:
        return await advocate_agent.commit_ledger_entry(request)
    except Exception:
        logger.exception("Ledger commit failed")
        return _error(
            code="LEDGER_COMMIT_FAILED",
            message="Could not commit this reading to the ledger.",
            status_code=503,
        )


@router.get("/audit", response_model=AuditSummaryResponse)
async def get_audit(system_id: str):
    try:
        return await advocate_agent.build_audit_summary(system_id)
    except Exception:
        logger.exception("Audit summary failed")
        return _error(
            code="AUDIT_UNAVAILABLE",
            message="Could not build the audit summary.",
            status_code=503,
        )


@router.post("/petition", response_model=DisputePetitionResponse)
async def create_petition(request: PetitionGenerateRequest):
    try:
        return await advocate_agent.generate_petition(request.system_id)
    except Exception:
        logger.exception("Petition generation failed")
        return _error(
            code="PETITION_GENERATION_FAILED",
            message="Could not generate the petition.",
            status_code=503,
        )


@router.post("/petition/submit", response_model=DisputePetitionResponse)
async def submit_petition(system_id: str, petition_id: str):
    try:
        result = await advocate_agent.submit_petition(system_id, petition_id)
    except Exception:
        logger.exception("Petition submission failed")
        return _error(
            code="PETITION_SUBMIT_FAILED",
            message="Could not submit the petition.",
            status_code=503,
        )
    if result is None:
        return _error(
            code="PETITION_NOT_FOUND",
            message=f"No petition '{petition_id}' found for this system.",
            status_code=404,
        )
    return result


@router.post("/petition/edit", response_model=DisputePetitionResponse)
async def edit_petition(request: PetitionEditPreviewRequest):
    """Persists a user's in-place rewrite of a petition's `preview_text` —
    the pencil-edit control on the petition sheet. Follows the same
    POST-with-body convention as /petition/submit rather than PATCH, so the
    two mutating-but-not-creating petition endpoints stay consistent."""
    try:
        result = await advocate_agent.edit_petition_preview(
            request.system_id, request.petition_id, request.preview_text
        )
    except Exception:
        logger.exception("Petition preview edit failed")
        return _error(
            code="PETITION_EDIT_FAILED",
            message="Could not save the edited petition text.",
            status_code=503,
        )
    if result is None:
        return _error(
            code="PETITION_NOT_FOUND",
            message=f"No petition '{request.petition_id}' found for this system.",
            status_code=404,
        )
    return result


# ── Original stable contract (CLAUDE.md §9/§10) ─────────────────────────────


@router.post("/analyze", response_model=AdvocateResponse)
async def analyze_billing(request: AdvocateAnalyzeRequest):
    try:
        result = advocate_agent.analyze_billing(
            exported_kwh=request.exported_kwh,
            credited_kwh=request.credited_kwh,
            tariff_inr=request.tariff_inr,
            period_label=request.period_label,
        )
    except Exception:
        logger.exception("Advocate analysis failed")
        return _error(
            code="ADVOCATE_AGENT_ERROR",
            message="Could not complete billing analysis.",
            status_code=503,
        )
    return result


@router.get("/current", response_model=AdvocateResponse)
async def get_current_advocate(system_id: str):
    result = await advocate_agent.current_from_ledger(system_id)
    if result is None:
        return _error(
            code="NO_ADVOCATE_DATA",
            message=f"No billing data found for system '{system_id}'.",
            status_code=404,
        )
    return result
