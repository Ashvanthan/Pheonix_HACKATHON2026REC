"""
Advocate Agent (Agent 2) schemas.

Field names, enum wire values and units mirror the Flutter model files
verbatim (do not rename/remove — see the module docstrings there for the
"why" of each field):

    lib/data/models/extraction_result.dart   -> ExtractionResult
    lib/data/models/ledger_entry.dart        -> LedgerEntry
    lib/data/models/audit_summary.dart       -> AuditSummary
    lib/data/models/dispute_petition.dart    -> DisputePetition
    lib/data/models/advocate_result.dart     -> AdvocateResponse (CLAUDE.md §10)
    lib/data/models/enums.dart               -> the four Advocate enums below

New fields may be added (the Flutter `fromJson` parsers ignore unknown
keys) but nothing published here may be renamed or removed.
"""

from datetime import datetime
from enum import Enum
from typing import Optional

from pydantic import BaseModel, Field


# ── Shared enums (CLAUDE.md §11 + lib/data/models/enums.dart) ──────────────


class AdvocateStatus(str, Enum):
    verified = "verified"
    discrepancy = "discrepancy"
    needs_review = "needs_review"


class RecommendationCode(str, Enum):
    CLEAN_PANELS = "CLEAN_PANELS"
    CHECK_SHADING = "CHECK_SHADING"
    CHECK_INVERTER = "CHECK_INVERTER"
    MONITOR = "MONITOR"
    PREPARE_BACKUP = "PREPARE_BACKUP"
    REDUCE_USAGE = "REDUCE_USAGE"
    REVIEW_BILL = "REVIEW_BILL"


class AnomalyClass(str, Enum):
    """The Advocate agent's forensic verdict on one billing cycle.

    Only DISCOM_BILLING_ERROR is disputable (see AnomalyClass.isDisputable
    on the Flutter side) — physics and the meter agree, the bill does not.
    """

    discom_billing_error = "DISCOM_BILLING_ERROR"
    inverter_trip_or_hardware_fault = "INVERTER_TRIP_OR_HARDWARE_FAULT"
    meter_defect = "METER_DEFECT"
    none = "NONE"
    unknown = "UNKNOWN"


class LedgerStatus(str, Enum):
    matched = "MATCHED"
    under_credited = "UNDER_CREDITED"
    dispute_filed = "DISPUTE_FILED"
    awaiting_evidence = "AWAITING_EVIDENCE"


class EvidenceKind(str, Enum):
    meter_photo = "meter_photo"
    bill_document = "bill_document"


# ── Extraction (POST /advocate/ingest/meter, /advocate/ingest/bill) ────────


class ExtractionResult(BaseModel):
    """What the vision/document pipeline read off a submitted file.

    Every optional field is a proposal, never a fact (see the Flutter
    ExtractionResult docstring) — a field the pipeline could not read with
    confidence comes back as null with `warning` set, never as a fabricated
    0.0.
    """

    kind: EvidenceKind

    # ── Meter-photo fields ──────────────────────────────────────────────
    export_kwh: Optional[float] = None
    import_kwh: Optional[float] = None
    confidence: Optional[float] = Field(default=None, ge=0.0, le=1.0)
    captured_at: Optional[datetime] = None

    # ── Bill-document fields ────────────────────────────────────────────
    period_label: Optional[str] = None
    consumer_account_no: Optional[str] = None
    billing_cycle: Optional[str] = None
    credited_kwh: Optional[float] = None
    billed_import_kwh: Optional[float] = None
    net_billed_kwh: Optional[float] = None
    tariff_inr: Optional[float] = None

    preview_url: Optional[str] = None
    warning: Optional[str] = None


# ── Ledger (POST /advocate/ledger, part of GET /advocate/audit) ────────────


class LedgerEntryModel(BaseModel):
    id: str
    period_start: datetime
    period_label: str
    meter_export_kwh: float
    billed_credit_kwh: float
    status: LedgerStatus
    anomaly_class: AnomalyClass
    expected_yield_kwh: Optional[float] = None
    tariff_inr: Optional[float] = None
    meter_photo_url: Optional[str] = None
    bill_document_url: Optional[str] = None
    captured_at: Optional[datetime] = None
    consumer_account_no: Optional[str] = None

    # ── Additive: the bill's own inputs, carried from the parsed document ──
    # `billed_import_kwh` is the missing half of the net-metering calculation:
    # without it there is no importUnits to bill against, which is why a cycle
    # committed from a meter photo alone has no breakdown below.
    billed_import_kwh: Optional[float] = None
    net_billed_kwh: Optional[float] = None
    sanctioned_load_kw: Optional[float] = None

    # ── Additive: the computed net-metering bill breakdown ────────────────
    # All null together when the cycle lacks the inputs to compute an honest
    # bill (no import units). Never defaulted to 0.0 — a fabricated zero would
    # render as a confident "you owe nothing", which is a different and false
    # claim from "we don't know yet". See `bill_unavailable_reason`.
    import_units: Optional[float] = None
    export_units_credited: Optional[float] = None
    net_billed_units: Optional[float] = None
    energy_rate_inr: Optional[float] = None
    energy_charge_inr: Optional[float] = None
    fixed_charges_inr: Optional[float] = None
    total_amount_payable_inr: Optional[float] = None
    bill_unavailable_reason: Optional[str] = None

    # Physical meter export minus DISCOM-credited export. ANALYSIS ONLY — it is
    # never added to or subtracted from `total_amount_payable_inr`. It is the
    # Advocate agent's dispute figure, deliberately kept as its own field so no
    # renderer can mistake it for a charge line.
    under_credited_units: Optional[float] = None


class LedgerCommitRequest(BaseModel):
    """POST /advocate/ledger body.

    `system_id` identifies which system's ledger this cycle belongs to —
    additive over the Flutter repository's call signature, which resolves it
    upstream via the same monitored-systems registry Agent 1 uses.
    """

    system_id: str
    kind: EvidenceKind
    period_label: str

    # Optional rather than required: an account-number-only update (see
    # PetitionAttachmentModel.kind == "account_number" on the Flutter side)
    # commits no new meter/bill reading at all, so there is no `value` to
    # send. commit_ledger_entry() only writes `value` onto the row's
    # meter_export_kwh/billed_credit_kwh field when it is not None, leaving
    # an existing reading untouched.
    value: Optional[float] = None
    entry_id: Optional[str] = None

    # Optional evidence captured alongside the commit, so a corrected reading
    # can still be tied to the photo/document that produced it.
    meter_photo_url: Optional[str] = None
    bill_document_url: Optional[str] = None
    captured_at: Optional[datetime] = None
    consumer_account_no: Optional[str] = None
    expected_yield_kwh: Optional[float] = None
    tariff_inr: Optional[float] = None

    # Additive: the bill's own figures, so a committed cycle carries the
    # importUnits / rate / sanctioned load the net-metering calculation needs.
    # The Flutter ingestion controller forwards these straight off the parsed
    # ExtractionResult; each is only written onto the row when supplied.
    billed_import_kwh: Optional[float] = None
    net_billed_kwh: Optional[float] = None
    sanctioned_load_kw: Optional[float] = None


# ── Audit (GET /advocate/audit) ─────────────────────────────────────────────


class AuditSummaryResponse(BaseModel):
    agent_type: str = "advocate"
    status: AdvocateStatus
    recoverable_inr: float
    under_credited_months: int
    total_discrepancy_kwh: float
    dispute_ready: bool
    entries: list[LedgerEntryModel] = Field(default_factory=list)
    discom_name: Optional[str] = None
    consumer_account_no: Optional[str] = None
    capacity_kw: Optional[float] = None
    tariff_inr: Optional[float] = None
    latest_anomaly_class: AnomalyClass = AnomalyClass.none
    dispute_threshold_months: int = 2
    generated_at: Optional[datetime] = None

    # ── Additive: annual net-metering settlement (CLAUDE.md contract §6 /
    # this session's spec) ────────────────────────────────────────────────
    # Not surfaced by any current screen; included so the figure is available
    # to a future UI without another contract change. Null until a system has
    # enough banked-credit history for the calculation to mean anything.
    annual_settlement_inr: Optional[float] = None
    annual_settlement_kwh: Optional[float] = None


# ── Petition (POST /advocate/petition, /advocate/petition/submit) ──────────


class PetitionAttachmentModel(BaseModel):
    label: str
    is_present: bool = True
    url: Optional[str] = None
    detail: Optional[str] = None

    # Additive discriminator: which evidence slot this row represents,
    # independent of `label`'s display text. `label` is a human-readable
    # string (and, per CLAUDE.md's localization gap, currently English-only
    # regardless of the request's locale) so it must never be pattern-matched
    # by the UI to decide behaviour (e.g. "does this row need an upload
    # button?") — that would silently break the moment copy changes. `kind`
    # is the stable value for that.
    kind: Optional[str] = None


class DisputePetitionResponse(BaseModel):
    id: str
    reference_no: str
    generated_at: datetime
    claimed_kwh: float
    claimed_inr: float
    periods_covered: list[str] = Field(default_factory=list)
    attachments: list[PetitionAttachmentModel] = Field(default_factory=list)
    pdf_url: Optional[str] = None
    portal_url: Optional[str] = None
    forum_name: Optional[str] = None
    legal_basis: list[str] = Field(default_factory=list)
    submitted_at: Optional[datetime] = None
    preview_text: Optional[str] = None


class PetitionGenerateRequest(BaseModel):
    system_id: str


class PetitionSubmitRequest(BaseModel):
    system_id: str
    petition_id: str


class PetitionEditPreviewRequest(BaseModel):
    """POST /advocate/petition/edit body — persists a user-edited rewrite of
    `preview_text` in place of the auto-generated version."""

    system_id: str
    petition_id: str
    preview_text: str


# ── Original stable contract (CLAUDE.md §9 / §10) ───────────────────────────
# GET /advocate/current and POST /advocate/analyze — pure deterministic
# billing-rules path, independent of the ledger/vision pipeline above.


class AdvocateAnalyzeRequest(BaseModel):
    system_id: str
    exported_kwh: float
    credited_kwh: float
    tariff_inr: Optional[float] = None
    period_label: Optional[str] = None


class AdvocateResponse(BaseModel):
    agent_type: str = "advocate"
    status: AdvocateStatus
    exported_kwh: float
    credited_kwh: float
    expected_credit_kwh: float
    difference_kwh: float
    financial_impact_inr: float
    recommendation_code: RecommendationCode
    explanation: Optional[str] = None
    period_label: Optional[str] = None


class ErrorDetail(BaseModel):
    code: str
    message: str
    request_id: str


class ErrorResponse(BaseModel):
    error: ErrorDetail
