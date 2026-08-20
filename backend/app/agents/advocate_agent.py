"""
Agent 2 — Advocate Agent.

    meter photo -> meter_vision_service (PaddleOCR + regex)   -> ExtractionResult
    bill document -> bill_parsing_service (PaddleOCR + regex) -> ExtractionResult
                              v
              commit to ledger (db_service, billing_records)
                              v
        billing_service.classify_discrepancy (pure, deterministic)
                              v
              LedgerEntry.status / anomaly_class
                              v
              AuditSummary (rolling totals across all cycles)
                              v
              DisputePetition (CGRF Section 42, disputable cycles only)

This module is the orchestration layer only — OCR/model inference lives in
app/services/meter_vision_service.py and bill_parsing_service.py, billing
math and classification in app/services/billing_service.py, HTTP concerns in
app/api/advocate.py, mirroring the Performance Agent's layout exactly
(CLAUDE.md §23).
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timezone
from typing import Optional

from app.core.config import settings
from app.schemas.advocate import (
    AdvocateResponse,
    AdvocateStatus,
    AnomalyClass,
    DisputePetitionResponse,
    EvidenceKind,
    ExtractionResult,
    LedgerCommitRequest,
    LedgerEntryModel,
    LedgerStatus,
    PetitionAttachmentModel,
    RecommendationCode,
)
from app.services import billing_service, bill_parsing_service, evidence_storage_service, meter_vision_service
from app.services.db_service import db

logger = logging.getLogger(__name__)


# ── Meter photo ingestion ───────────────────────────────────────────────────


def build_meter_extraction_result(image_bytes: bytes, filename: Optional[str] = None) -> ExtractionResult:
    reading = meter_vision_service.extract_meter_reading(image_bytes)

    preview_url = None
    try:
        _, preview_url = evidence_storage_service.save_evidence_file(
            image_bytes, original_filename=filename, content_type="image/jpeg"
        )
    except OSError:
        # Storage is best-effort: a disk failure should not fail the whole
        # extraction when the OCR reading itself succeeded.
        logger.exception("Failed to persist meter photo evidence file")

    return ExtractionResult(
        kind=EvidenceKind.meter_photo,
        export_kwh=reading.export_kwh,
        import_kwh=reading.import_kwh,
        confidence=reading.confidence,
        captured_at=reading.captured_at,
        preview_url=preview_url,
        warning=reading.warning,
    )


# ── Bill document ingestion ─────────────────────────────────────────────────


def build_bill_extraction_result(file_bytes: bytes, filename: str) -> ExtractionResult:
    reading = bill_parsing_service.extract_bill_reading(file_bytes, filename)

    preview_url = None
    try:
        _, preview_url = evidence_storage_service.save_evidence_file(
            file_bytes, original_filename=filename, content_type="application/pdf"
        )
    except OSError:
        logger.exception("Failed to persist bill document evidence file")

    return ExtractionResult(
        kind=EvidenceKind.bill_document,
        credited_kwh=reading.credited_kwh,
        billed_import_kwh=reading.billed_import_kwh,
        net_billed_kwh=reading.net_billed_kwh,
        tariff_inr=reading.tariff_inr,
        consumer_account_no=reading.consumer_account_no,
        billing_cycle=reading.billing_cycle,
        period_label=reading.period_label,
        confidence=reading.confidence,
        preview_url=preview_url,
        warning=reading.warning,
    )


# ── Ledger ───────────────────────────────────────────────────────────────────


def _reconcile_row(row: dict) -> dict:
    """Re-derives a ledger row's status/anomaly_class after a reading
    changes — the real-backend counterpart of MockSolarRepository._reconcile,
    now backed by billing_service's actual forensic classification instead
    of the mock's simple threshold check."""
    meter = float(row.get("meter_export_kwh") or 0.0)
    billed = float(row.get("billed_credit_kwh") or 0.0)

    if meter <= 0 or billed <= 0:
        row["status"] = LedgerStatus.awaiting_evidence.value
        row["anomaly_class"] = AnomalyClass.none.value
        return row

    verdict = billing_service.classify_discrepancy(
        meter_export_kwh=meter,
        billed_credit_kwh=billed,
        expected_yield_kwh=row.get("expected_yield_kwh"),
    )
    row["anomaly_class"] = verdict.anomaly_class.value
    row["status"] = (
        LedgerStatus.under_credited.value
        if verdict.anomaly_class != AnomalyClass.none
        else LedgerStatus.matched.value
    )
    return row


async def commit_ledger_entry(request: LedgerCommitRequest) -> LedgerEntryModel:
    """Commits a confirmed/corrected reading to a billing-cycle row,
    upserting by (system_id, period_label) exactly like the Flutter mock's
    in-session ledger state."""
    rows = await db.get_ledger_entries(request.system_id)
    existing = next((r for r in rows if r.get("period_label") == request.period_label), None)

    field = "meter_export_kwh" if request.kind == EvidenceKind.meter_photo else "billed_credit_kwh"

    if existing is not None:
        row = dict(existing)
    else:
        row = {
            "id": request.entry_id or f"ledger_{uuid.uuid4().hex[:12]}",
            "period_start": datetime.now(timezone.utc).isoformat(),
            "period_label": request.period_label,
            "meter_export_kwh": 0.0,
            "billed_credit_kwh": 0.0,
            "expected_yield_kwh": None,
            "tariff_inr": None,
            "status": LedgerStatus.awaiting_evidence.value,
            "anomaly_class": AnomalyClass.none.value,
        }

    # `value` is optional (see LedgerCommitRequest) so an account-number-only
    # commit — attaching a consumer account number to a cycle without a new
    # meter/bill reading — does not clobber an existing reading with 0/None.
    if request.value is not None:
        row[field] = request.value
    if request.meter_photo_url:
        row["meter_photo_url"] = request.meter_photo_url
    if request.bill_document_url:
        row["bill_document_url"] = request.bill_document_url
    if request.captured_at:
        row["captured_at"] = request.captured_at.isoformat()
    if request.consumer_account_no:
        row["consumer_account_no"] = request.consumer_account_no
    if request.expected_yield_kwh is not None:
        row["expected_yield_kwh"] = request.expected_yield_kwh
    if request.tariff_inr is not None:
        row["tariff_inr"] = request.tariff_inr
    if request.billed_import_kwh is not None:
        row["billed_import_kwh"] = request.billed_import_kwh
    if request.net_billed_kwh is not None:
        row["net_billed_kwh"] = request.net_billed_kwh
    if request.sanctioned_load_kw is not None:
        row["sanctioned_load_kw"] = request.sanctioned_load_kw

    _reconcile_row(row)
    await db.upsert_ledger_entry(request.system_id, row)
    return _row_to_model(row)


def _row_to_model(row: dict) -> LedgerEntryModel:
    period_start = row.get("period_start")
    if isinstance(period_start, str):
        try:
            period_start = datetime.fromisoformat(period_start)
        except ValueError:
            period_start = datetime.now(timezone.utc)
    elif not isinstance(period_start, datetime):
        period_start = datetime.now(timezone.utc)

    captured_at = row.get("captured_at")
    if isinstance(captured_at, str):
        try:
            captured_at = datetime.fromisoformat(captured_at)
        except ValueError:
            captured_at = None

    meter_export = float(row.get("meter_export_kwh") or 0.0)
    billed_credit = float(row.get("billed_credit_kwh") or 0.0)
    breakdown = _bill_breakdown(row, billed_credit_kwh=billed_credit, meter_export_kwh=meter_export)

    return LedgerEntryModel(
        id=row["id"],
        period_start=period_start,
        period_label=row["period_label"],
        meter_export_kwh=meter_export,
        billed_credit_kwh=billed_credit,
        status=LedgerStatus(row.get("status", LedgerStatus.awaiting_evidence.value)),
        anomaly_class=AnomalyClass(row.get("anomaly_class", AnomalyClass.none.value)),
        expected_yield_kwh=row.get("expected_yield_kwh"),
        tariff_inr=row.get("tariff_inr"),
        meter_photo_url=row.get("meter_photo_url"),
        bill_document_url=row.get("bill_document_url"),
        captured_at=captured_at,
        consumer_account_no=row.get("consumer_account_no"),
        billed_import_kwh=_as_float_or_none(row.get("billed_import_kwh")),
        net_billed_kwh=_as_float_or_none(row.get("net_billed_kwh")),
        sanctioned_load_kw=_as_float_or_none(row.get("sanctioned_load_kw")),
        **breakdown,
    )


def _as_float_or_none(value) -> Optional[float]:
    if value is None:
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def _bill_breakdown(row: dict, *, billed_credit_kwh: float, meter_export_kwh: float) -> dict:
    """Runs the DISCOM's four-step net-metering arithmetic over one ledger row.

    Two figures deliberately kept apart:

      - the BILL, computed from the DISCOM-credited export only. This is what
        the utility will actually demand.
      - `under_credited_units` = physical meter export - credited export. An
        analysis figure for the dispute, returned alongside but NEVER folded
        into the total. Adding it would silently show the user a bill the
        DISCOM never issued.

    Returns all-null (with `bill_unavailable_reason` set) rather than a
    fabricated zero when the cycle has no import units — a bill with no import
    reading is unknown, not free.
    """
    import_units = _as_float_or_none(row.get("billed_import_kwh"))

    # Analysis-only figure: computable from the two readings alone, so it is
    # available even when the bill breakdown is not.
    under_credited = (
        round(meter_export_kwh - billed_credit_kwh, 3)
        if meter_export_kwh > 0 and billed_credit_kwh > 0
        else None
    )

    if import_units is None:
        return {
            "under_credited_units": under_credited,
            "bill_unavailable_reason": (
                "No import units recorded for this cycle — upload the DISCOM "
                "bill so the amount payable can be computed."
            ),
        }

    # Flat rate when the cycle carries one (parsed off the real bill);
    # progressive slabs only as the documented fallback (CLAUDE.md §6).
    rate = _as_float_or_none(row.get("tariff_inr"))
    load = _as_float_or_none(row.get("sanctioned_load_kw"))
    if load is None:
        load = settings.default_sanctioned_load_kw

    bill = billing_service.net_metering_bill(
        import_kwh=import_units,
        export_kwh=billed_credit_kwh,
        sanctioned_load_kw=load,
        energy_rate_inr=rate,
    )

    return {
        "import_units": bill.import_units_kwh,
        "export_units_credited": bill.export_units_credited_kwh,
        "net_billed_units": bill.net_billed_units_kwh,
        "energy_rate_inr": bill.energy_rate_inr,
        "energy_charge_inr": bill.energy_charge_inr,
        "fixed_charges_inr": bill.fixed_charge_inr,
        "total_amount_payable_inr": bill.total_charge_inr,
        "under_credited_units": under_credited,
    }


# ── Audit summary ────────────────────────────────────────────────────────────


async def build_audit_summary(system_id: str):
    from app.schemas.advocate import AuditSummaryResponse

    rows = await db.get_ledger_entries(system_id)
    entries = [_row_to_model(r) for r in rows]
    entries.sort(key=lambda e: e.period_start, reverse=True)

    under_credited = [e for e in entries if e.status == LedgerStatus.under_credited]
    tariff_fallback = entries[0].tariff_inr if entries and entries[0].tariff_inr else settings.default_tariff_inr

    total_discrepancy = round(
        sum(max(e.meter_export_kwh - e.billed_credit_kwh, 0.0) for e in under_credited), 3
    )
    recoverable_inr = round(
        sum(
            max(e.meter_export_kwh - e.billed_credit_kwh, 0.0) * (e.tariff_inr or tariff_fallback)
            for e in under_credited
        ),
        2,
    )

    disputable = [e for e in under_credited if e.anomaly_class == AnomalyClass.discom_billing_error]

    latest_anomaly = entries[0].anomaly_class if entries else AnomalyClass.none
    consumer_account_no = next((e.consumer_account_no for e in entries if e.consumer_account_no), None)

    return AuditSummaryResponse(
        status=(
            AdvocateStatus.discrepancy
            if under_credited
            else (AdvocateStatus.verified if entries else AdvocateStatus.needs_review)
        ),
        recoverable_inr=recoverable_inr,
        under_credited_months=len(under_credited),
        total_discrepancy_kwh=total_discrepancy,
        dispute_ready=len(disputable) >= settings.advocate_dispute_threshold_months,
        entries=entries,
        consumer_account_no=consumer_account_no,
        tariff_inr=tariff_fallback,
        latest_anomaly_class=latest_anomaly,
        dispute_threshold_months=settings.advocate_dispute_threshold_months,
        generated_at=datetime.now(timezone.utc),
    )


# ── Petition ─────────────────────────────────────────────────────────────────

_LEGAL_BASIS = [
    "Section 42(5)-(8) of the Electricity Act, 2003 — right to lodge a grievance "
    "with the Consumer Grievance Redressal Forum (CGRF) against a distribution licensee.",
    "State Electricity Regulatory Commission (SERC) net-metering / rooftop solar "
    "regulations governing export credit computation and banking of surplus units.",
    "Electricity Supply Code — obligation on the distribution licensee to bill "
    "net-metered consumers using the readings recorded by the sanctioned "
    "bi-directional meter.",
]


async def generate_petition(system_id: str) -> DisputePetitionResponse:
    summary = await build_audit_summary(system_id)
    disputable = [
        e
        for e in summary.entries
        if e.status == LedgerStatus.under_credited and e.anomaly_class == AnomalyClass.discom_billing_error
    ]

    claimed_kwh = round(sum(e.meter_export_kwh - e.billed_credit_kwh for e in disputable), 3)
    tariff_fallback = summary.tariff_inr or settings.default_tariff_inr
    claimed_inr = round(
        sum((e.meter_export_kwh - e.billed_credit_kwh) * (e.tariff_inr or tariff_fallback) for e in disputable),
        2,
    )
    periods = [e.period_label for e in disputable]
    consumer_account_no = summary.consumer_account_no or next(
        (e.consumer_account_no for e in disputable if e.consumer_account_no), None
    )

    attachments = [
        PetitionAttachmentModel(
            label="Meter photographs",
            kind="meter_photo",
            is_present=any(e.meter_photo_url for e in disputable),
            detail=f"{sum(1 for e in disputable if e.meter_photo_url)} photograph(s) attached.",
        ),
        PetitionAttachmentModel(
            label="DISCOM bill copies",
            kind="bill_document",
            is_present=any(e.bill_document_url for e in disputable),
            detail=f"{sum(1 for e in disputable if e.bill_document_url)} document(s) attached.",
        ),
        PetitionAttachmentModel(
            label="Consumer account number",
            kind="account_number",
            is_present=consumer_account_no is not None,
            detail=consumer_account_no or "Not yet captured from a bill upload.",
        ),
    ]

    petition_id = f"petition_{uuid.uuid4().hex[:12]}"
    reference_no = f"CGRF-{datetime.now(timezone.utc):%Y%m}-{uuid.uuid4().hex[:6].upper()}"
    generated_at = datetime.now(timezone.utc)

    preview_lines = [
        "PETITION UNDER SECTION 42 OF THE ELECTRICITY ACT, 2003",
        "Before the Consumer Grievance Redressal Forum",
        "",
        f"Consumer Account No.: {consumer_account_no or '[to be filled from a bill upload]'}",
        f"Reference No.: {reference_no}",
        f"Date: {generated_at:%d %B %Y}",
        "",
        "Subject: Under-crediting of net-metered solar export units.",
        "",
        (
            f"The petitioner's bi-directional meter recorded a cumulative export of "
            f"{sum(e.meter_export_kwh for e in disputable):.2f} kWh across the cycle(s) "
            f"listed below, against which the distribution licensee credited only "
            f"{sum(e.billed_credit_kwh for e in disputable):.2f} kWh, a shortfall of "
            f"{claimed_kwh:.2f} kWh valued at approximately Rs {claimed_inr:.2f} at the "
            f"applicable tariff."
        ),
        "",
        "Billing cycles covered: " + (", ".join(periods) if periods else "none"),
        "",
        "The petitioner requests that the Forum direct the distribution licensee to "
        "reconcile the export credit against the meter readings and issue the "
        "corrected credit for the periods above.",
    ]

    petition = DisputePetitionResponse(
        id=petition_id,
        reference_no=reference_no,
        generated_at=generated_at,
        claimed_kwh=claimed_kwh,
        claimed_inr=claimed_inr,
        periods_covered=periods,
        attachments=attachments,
        legal_basis=list(_LEGAL_BASIS),
        preview_text="\n".join(preview_lines),
    )

    await db.save_petition(system_id, petition.model_dump(mode="json"))
    return petition


async def submit_petition(system_id: str, petition_id: str) -> Optional[DisputePetitionResponse]:
    stored = await db.get_petition(system_id, petition_id)
    if stored is None:
        return None
    stored["submitted_at"] = datetime.now(timezone.utc).isoformat()
    await db.save_petition(system_id, stored)

    # Mark every cycle this petition covered as DISPUTE_FILED so the ledger
    # reflects that the case has moved past "ready to file".
    periods = set(stored.get("periods_covered") or [])
    rows = await db.get_ledger_entries(system_id)
    for row in rows:
        if row.get("period_label") in periods:
            row["status"] = LedgerStatus.dispute_filed.value
            await db.upsert_ledger_entry(system_id, row)

    return DisputePetitionResponse(**_strip_unknown(stored, DisputePetitionResponse))


async def edit_petition_preview(
    system_id: str, petition_id: str, preview_text: str
) -> Optional[DisputePetitionResponse]:
    """Persists a user-rewritten `preview_text`, replacing the auto-generated
    version — the counterpart to the pencil-edit control on the petition
    sheet (CLAUDE.md contract §10 keeps `preview_text` unchanged in shape;
    only its source of truth changes here, from generated to user-edited).
    """
    stored = await db.get_petition(system_id, petition_id)
    if stored is None:
        return None
    stored["preview_text"] = preview_text
    await db.save_petition(system_id, stored)
    return DisputePetitionResponse(**_strip_unknown(stored, DisputePetitionResponse))


def _strip_unknown(doc: dict, model) -> dict:
    allowed = set(model.model_fields.keys())
    return {k: v for k, v in doc.items() if k in allowed}


# ── Original stable contract: /advocate/current, /advocate/analyze ─────────
# Pure deterministic billing-rules path (CLAUDE.md §6/§10), independent of
# the ledger/vision pipeline above.


def analyze_billing(
    *, exported_kwh: float, credited_kwh: float, tariff_inr: Optional[float] = None, period_label: Optional[str] = None
) -> AdvocateResponse:
    expected_credit_kwh = exported_kwh  # DISCOM should credit exactly what was exported
    difference_kwh = round(expected_credit_kwh - credited_kwh, 3)
    tariff = tariff_inr if tariff_inr is not None else settings.default_tariff_inr
    financial_impact_inr = round(max(difference_kwh, 0.0) * tariff, 2)

    tol = settings.advocate_discrepancy_tolerance_kwh
    if difference_kwh > tol:
        status = AdvocateStatus.discrepancy
        recommendation = RecommendationCode.REVIEW_BILL
        explanation = (
            f"{difference_kwh:.1f} kWh appears to be missing from the credited export."
        )
    elif difference_kwh < -tol:
        # Credited more than exported — unusual, flag for manual review
        # rather than asserting a (favourable) discrepancy.
        status = AdvocateStatus.needs_review
        recommendation = RecommendationCode.REVIEW_BILL
        explanation = (
            f"Credited units exceed the reported export by {abs(difference_kwh):.1f} kWh — "
            "please double-check the submitted export figure."
        )
    else:
        status = AdvocateStatus.verified
        recommendation = RecommendationCode.MONITOR
        explanation = "Credited export matches the reported meter reading."

    return AdvocateResponse(
        status=status,
        exported_kwh=exported_kwh,
        credited_kwh=credited_kwh,
        expected_credit_kwh=expected_credit_kwh,
        difference_kwh=difference_kwh,
        financial_impact_inr=financial_impact_inr,
        recommendation_code=recommendation,
        explanation=explanation,
        period_label=period_label,
    )


async def current_from_ledger(system_id: str) -> Optional[AdvocateResponse]:
    """Thin wrapper: derives the §9/§10 stable-contract response from the
    most recent ledger row, so /advocate/current stays meaningful once a
    system has real ledger data instead of only serving fresh /analyze
    submissions."""
    rows = await db.get_ledger_entries(system_id)
    if not rows:
        return None
    rows_sorted = sorted(rows, key=lambda r: r.get("period_start") or "", reverse=True)
    latest = rows_sorted[0]
    meter = float(latest.get("meter_export_kwh") or 0.0)
    billed = float(latest.get("billed_credit_kwh") or 0.0)
    if meter <= 0 and billed <= 0:
        return None
    return analyze_billing(
        exported_kwh=meter,
        credited_kwh=billed,
        tariff_inr=latest.get("tariff_inr"),
        period_label=latest.get("period_label"),
    )
