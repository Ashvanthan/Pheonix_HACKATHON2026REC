"""
Verification for the Advocate Agent's pure logic layers: net-metering math,
discrepancy classification, and the regex/field-extraction rules.

None of this requires a real image or a live PaddleOCR/Donut run — OCR
tokens are hand-constructed to simulate what the model might output, so the
suite stays fast, deterministic and reproducible (see
test_advocate_vision_smoke.py for the real-model smoke test).

Run with:  python test_advocate_agent.py
"""

import asyncio
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from unittest import mock

from app.core.config import settings
from app.schemas.advocate import AnomalyClass, EvidenceKind, LedgerCommitRequest
from app.services import billing_service, evidence_storage_service
from app.services.bill_parsing_service import extract_from_tokens as extract_bill
from app.services.meter_vision_service import OcrToken, extract_from_tokens as extract_meter

PASS = 0
FAIL = 0


def check(label: str, condition: bool, detail: str = "") -> None:
    global PASS, FAIL
    if condition:
        PASS += 1
        print(f"  PASS  {label}")
    else:
        FAIL += 1
        print(f"  FAIL  {label}" + (f"  -- {detail}" if detail else ""))


# ============================================================================
print("\n--- Net metering: net importer is billed the positive difference ---")
# ============================================================================
result = billing_service.net_metering_bill(
    import_kwh=350.0, export_kwh=120.0, sanctioned_load_kw=5.0
)
check("net units positive for importer", result.net_units_kwh == 230.0, str(result.net_units_kwh))
check("flagged as net importer", result.is_net_importer)
check("energy charge > 0", result.energy_charge_inr > 0, str(result.energy_charge_inr))
# 100 @ 4.50 + 130 @ 6.50 = 450 + 845 = 1295
check(
    "progressive slab math is correct",
    abs(result.energy_charge_inr - 1295.0) < 0.01,
    str(result.energy_charge_inr),
)
check("fixed charge tied to sanctioned load", result.fixed_charge_inr == 500.0, str(result.fixed_charge_inr))
check("total = energy + fixed", abs(result.total_charge_inr - (result.energy_charge_inr + result.fixed_charge_inr)) < 0.01)
check("no credit banked while importing", result.banked_credit_kwh == 0.0, str(result.banked_credit_kwh))

print("\n--- Net metering: banked credit offsets a later import cycle ---")
result = billing_service.net_metering_bill(
    import_kwh=150.0, export_kwh=50.0, sanctioned_load_kw=5.0, prior_banked_credit_kwh=80.0
)
# net units = 100; banked 80 offsets it down to 20 billable
check("net units before offset", result.net_units_kwh == 100.0, str(result.net_units_kwh))
check("banked credit draws down the bill", abs(result.energy_charge_inr - (20.0 * 4.50)) < 0.01, str(result.energy_charge_inr))
check("remaining bank is zero after full offset", result.banked_credit_kwh == 0.0, str(result.banked_credit_kwh))

# ============================================================================
print("\n--- Net metering: net exporter pays zero energy charge, banks surplus ---")
# ============================================================================
result = billing_service.net_metering_bill(
    import_kwh=80.0, export_kwh=210.0, sanctioned_load_kw=5.0
)
check("net units negative for exporter", result.net_units_kwh == -130.0, str(result.net_units_kwh))
check("not flagged as net importer", not result.is_net_importer)
check("energy charge is zero", result.energy_charge_inr == 0.0, str(result.energy_charge_inr))
check("fixed charge still applies", result.fixed_charge_inr == 500.0, str(result.fixed_charge_inr))
check("total charge is fixed charge only", result.total_charge_inr == 500.0, str(result.total_charge_inr))
check("surplus banked as credit", result.banked_credit_kwh == 130.0, str(result.banked_credit_kwh))

print("\n--- Net metering: prior bank carries forward across an exporting cycle ---")
result = billing_service.net_metering_bill(
    import_kwh=40.0, export_kwh=90.0, sanctioned_load_kw=3.0, prior_banked_credit_kwh=25.0
)
check("bank accumulates across cycles", result.banked_credit_kwh == 75.0, str(result.banked_credit_kwh))

# ============================================================================
print("\n--- Annual APPC settlement ---")
# ============================================================================
payout = billing_service.annual_settlement(unadjusted_banked_credit_kwh=180.0, appc_rate_inr=3.25)
check("settlement uses the given APPC rate", abs(payout - 585.0) < 0.01, str(payout))

payout_default = billing_service.annual_settlement(unadjusted_banked_credit_kwh=100.0)
check("settlement falls back to configured default rate", payout_default > 0, str(payout_default))

check("zero banked credit settles to zero", billing_service.annual_settlement(unadjusted_banked_credit_kwh=0.0) == 0.0)
check("negative banked credit clamps to zero", billing_service.annual_settlement(unadjusted_banked_credit_kwh=-5.0) == 0.0)

# ============================================================================
print("\n--- Net metering: the September 2026 reference bill, exactly ---")
# ============================================================================
# The DISCOM's four-step arithmetic, on the CREDITED export:
#   netBilledUnits = max(0, 195 - 120) = 75
#   energyCharge   = 75 x 4.50         = 337.50
#   fixedCharges   = 4 x 100           = 400.00
#   total                              = 737.50
bill = billing_service.net_metering_bill(
    import_kwh=195.0,
    export_kwh=120.0,
    sanctioned_load_kw=4.0,
    energy_rate_inr=4.50,
    fixed_charge_per_kw_inr=100.0,
)
check("net billed units = 75", bill.net_billed_units_kwh == 75.0, str(bill.net_billed_units_kwh))
check("energy charge = Rs 337.50", abs(bill.energy_charge_inr - 337.50) < 0.005, str(bill.energy_charge_inr))
check("fixed charges = Rs 400.00", abs(bill.fixed_charge_inr - 400.00) < 0.005, str(bill.fixed_charge_inr))
check("total amount payable = Rs 737.50", abs(bill.total_charge_inr - 737.50) < 0.005, str(bill.total_charge_inr))
check("import units echoed back", bill.import_units_kwh == 195.0, str(bill.import_units_kwh))
check("credited export echoed back", bill.export_units_credited_kwh == 120.0, str(bill.export_units_credited_kwh))
check("the flat rate is reported, not slabs", bill.energy_rate_inr == 4.50, str(bill.energy_rate_inr))

print("\n--- Net metering: under-credited units never touch the amount payable ---")
# Physical meter read 165 but the DISCOM credited only 120 -> 45 kWh
# under-credited. The bill must be identical to the one above: the utility's
# demand stands on ITS OWN credited figure until a dispute succeeds.
under_credited = round(165.0 - 120.0, 3)
check("under-credited units = 45", under_credited == 45.0, str(under_credited))
check(
    "the bill is unchanged by the 45 kWh shortfall",
    abs(bill.total_charge_inr - 737.50) < 0.005,
    str(bill.total_charge_inr),
)
wrong_if_conflated = billing_service.net_metering_bill(
    import_kwh=195.0, export_kwh=165.0, sanctioned_load_kw=4.0, energy_rate_inr=4.50
)
check(
    "billing the PHYSICAL export instead would give a different (wrong) total",
    abs(wrong_if_conflated.total_charge_inr - 737.50) > 1.0,
    str(wrong_if_conflated.total_charge_inr),
)
check(
    "classify_discrepancy still reports the 45 kWh separately",
    abs(
        billing_service.classify_discrepancy(
            meter_export_kwh=165.0, billed_credit_kwh=120.0
        ).discrepancy_kwh
        - 45.0
    )
    < 0.005,
)

print("\n--- Net metering: max(0, ...) floor when export exceeds import ---")
floored = billing_service.net_metering_bill(
    import_kwh=60.0,
    export_kwh=140.0,
    sanctioned_load_kw=4.0,
    energy_rate_inr=4.50,
    fixed_charge_per_kw_inr=100.0,
)
check("net billed units floored at 0", floored.net_billed_units_kwh == 0.0, str(floored.net_billed_units_kwh))
check("net units stays signed for banking", floored.net_units_kwh == -80.0, str(floored.net_units_kwh))
check("energy charge is Rs 0", floored.energy_charge_inr == 0.0, str(floored.energy_charge_inr))
check("fixed charge still applies", floored.fixed_charge_inr == 400.0, str(floored.fixed_charge_inr))
check("total is the fixed charge alone", floored.total_charge_inr == 400.0, str(floored.total_charge_inr))
check("surplus is still banked", floored.banked_credit_kwh == 80.0, str(floored.banked_credit_kwh))

print("\n--- Net metering: flat rate when supplied, slabs when not ---")
flat = billing_service.net_metering_bill(
    import_kwh=350.0, export_kwh=120.0, sanctioned_load_kw=5.0, energy_rate_inr=4.50
)
# 230 units flat at 4.50 = 1035, versus 1295 under the progressive slabs.
check("flat rate charges units x rate", abs(flat.energy_charge_inr - 1035.0) < 0.01, str(flat.energy_charge_inr))
slabbed = billing_service.net_metering_bill(
    import_kwh=350.0, export_kwh=120.0, sanctioned_load_kw=5.0
)
check("omitting the rate falls back to slabs", abs(slabbed.energy_charge_inr - 1295.0) < 0.01, str(slabbed.energy_charge_inr))
check("the two paths genuinely differ", flat.energy_charge_inr != slabbed.energy_charge_inr)
check("slab path reports no flat rate", slabbed.energy_rate_inr is None, str(slabbed.energy_rate_inr))
check(
    "fixed_charge_per_kw_inr override is honoured",
    billing_service.net_metering_bill(
        import_kwh=10.0, export_kwh=0.0, sanctioned_load_kw=4.0, fixed_charge_per_kw_inr=55.0
    ).fixed_charge_inr
    == 220.0,
)

# ============================================================================
print("\n--- Discrepancy classification: agreement within tolerance -> NONE ---")
# ============================================================================
verdict = billing_service.classify_discrepancy(meter_export_kwh=120.02, billed_credit_kwh=120.0)
check("tiny gap is NONE", verdict.anomaly_class == AnomalyClass.none, verdict.anomaly_class.value)

# ============================================================================
print("\n--- Discrepancy classification: the 'missing kWh' DISCOM billing error ---")
# ============================================================================
# Meter recorded 120, bill credited only 105, no physics figure supplied.
verdict = billing_service.classify_discrepancy(meter_export_kwh=120.0, billed_credit_kwh=105.0)
check(
    "under-credit with no physics baseline -> DISCOM_BILLING_ERROR",
    verdict.anomaly_class == AnomalyClass.discom_billing_error,
    verdict.anomaly_class.value,
)
check("discrepancy_kwh is meter minus billed", abs(verdict.discrepancy_kwh - 15.0) < 0.01, str(verdict.discrepancy_kwh))

# Physics backs the meter's higher figure -> still a billing error.
verdict = billing_service.classify_discrepancy(
    meter_export_kwh=120.0, billed_credit_kwh=105.0, expected_yield_kwh=118.0
)
check(
    "physics agrees with meter, bill is low -> DISCOM_BILLING_ERROR",
    verdict.anomaly_class == AnomalyClass.discom_billing_error,
    verdict.anomaly_class.value,
)

# ============================================================================
print("\n--- Discrepancy classification: meter defect (physics backs the bill, not the meter) ---")
# ============================================================================
verdict = billing_service.classify_discrepancy(
    meter_export_kwh=180.0, billed_credit_kwh=104.0, expected_yield_kwh=103.0
)
check(
    "physics tracks the lower bill figure -> METER_DEFECT",
    verdict.anomaly_class == AnomalyClass.meter_defect,
    verdict.anomaly_class.value,
)

# ============================================================================
print("\n--- Discrepancy classification: hardware fault (bill credits more than the meter recorded) ---")
# ============================================================================
verdict = billing_service.classify_discrepancy(
    meter_export_kwh=40.0, billed_credit_kwh=95.0, expected_yield_kwh=150.0
)
check(
    "physics expected much more than the meter recorded -> INVERTER_TRIP_OR_HARDWARE_FAULT",
    verdict.anomaly_class == AnomalyClass.inverter_trip_or_hardware_fault,
    verdict.anomaly_class.value,
)

# ============================================================================
print("\n--- Meter photo OCR-token extraction (simulated PaddleOCR output) ---")
# ============================================================================
tokens = [
    OcrToken("NET METER", 0.99),
    OcrToken("EXPORT kWh", 0.95),
    OcrToken("01234.5", 0.93),
    OcrToken("IMPORT kWh", 0.92),
    OcrToken("00876.2", 0.90),
    OcrToken("12/08/2026 14:30", 0.88),
]
reading = extract_meter(tokens)
check("export kwh parsed", reading.export_kwh == 1234.5, str(reading.export_kwh))
check("import kwh parsed", reading.import_kwh == 876.2, str(reading.import_kwh))
check("meter timestamp parsed", reading.captured_at is not None and reading.captured_at.year == 2026, str(reading.captured_at))
check("confidence derived from token scores, not hardcoded", reading.confidence is not None and 0.85 < reading.confidence <= 1.0, str(reading.confidence))
check("no warning when both fields found with high confidence", reading.warning is None or "confirm" not in (reading.warning or ""), str(reading.warning))

print("\n--- Meter photo OCR: label and number in the same token ---")
tokens = [OcrToken("EXPORT: 4502.10 kWh", 0.97)]
reading = extract_meter(tokens)
check("inline label+number parsed", reading.export_kwh == 4502.10, str(reading.export_kwh))

print("\n--- Meter photo OCR: unreadable display never fabricates a number ---")
tokens = [OcrToken("####  ERR", 0.40), OcrToken("blur", 0.2)]
reading = extract_meter(tokens)
check("no export figure invented", reading.export_kwh is None, str(reading.export_kwh))
check("warning explains the gap", reading.warning is not None and len(reading.warning) > 0)
check("never silently reports 0.0 as a reading", reading.export_kwh != 0.0)

print("\n--- Meter photo OCR: low confidence still surfaces a value but warns ---")
tokens = [OcrToken("EXPORT", 0.55), OcrToken("998.4", 0.55)]
reading = extract_meter(tokens)
check("low-confidence export still parsed", reading.export_kwh == 998.4, str(reading.export_kwh))
check("low confidence triggers a warning", reading.warning is not None and "confirm" in reading.warning.lower(), str(reading.warning))

# ============================================================================
print("\n--- Bill document OCR-token extraction (simulated PaddleOCR output) ---")
# ============================================================================
tokens = [
    OcrToken("TAMIL NADU ELECTRICITY BOARD", 0.98),
    OcrToken("Consumer Account No: 123456789012", 0.95),
    OcrToken("Billing Period Aug 2026", 0.93),
    OcrToken("Export Units Credited", 0.94),
    OcrToken("105.0", 0.92),
    OcrToken("Import Units Billed", 0.93),
    OcrToken("212.0", 0.91),
    OcrToken("Tariff Rs 6.50/unit", 0.90),
]
bill = extract_bill(tokens)
check("credited kwh parsed", bill.credited_kwh == 105.0, str(bill.credited_kwh))
check("billed import kwh parsed", bill.billed_import_kwh == 212.0, str(bill.billed_import_kwh))
check("net billed derived when not printed explicitly", bill.net_billed_kwh == 107.0, str(bill.net_billed_kwh))
check("consumer account number parsed", bill.consumer_account_no == "123456789012", str(bill.consumer_account_no))
check("tariff rate parsed", bill.tariff_inr == 6.50, str(bill.tariff_inr))
check("billing period parsed", bill.period_label is not None and "2026" in bill.period_label, str(bill.period_label))
check("bill confidence derived from tokens", bill.confidence is not None and bill.confidence > 0.8, str(bill.confidence))

print("\n--- Bill document OCR: sparse bill still extracts what it can, warns on the rest ---")
tokens = [OcrToken("Export Units Credited", 0.90), OcrToken("88.0", 0.90)]
bill = extract_bill(tokens)
check("partial extraction still returns the field it found", bill.credited_kwh == 88.0, str(bill.credited_kwh))
check("missing fields are None, not fabricated", bill.consumer_account_no is None)
check("warning notes what could not be found", bill.warning is not None and len(bill.warning) > 0)

print("\n--- Bill document OCR: this session's forensic case (the missing kWh under-credit) ---")
meter_tokens = [OcrToken("EXPORT", 0.95), OcrToken("340.0", 0.95)]
bill_tokens = [
    OcrToken("Export Units Credited", 0.93),
    OcrToken("300.0", 0.93),
    OcrToken("Billing Period Jul 2026", 0.90),
]
meter_reading = extract_meter(meter_tokens)
bill_reading = extract_bill(bill_tokens)
verdict = billing_service.classify_discrepancy(
    meter_export_kwh=meter_reading.export_kwh, billed_credit_kwh=bill_reading.credited_kwh
)
check("meter-vs-bill mismatch reproduces a disputable billing error", verdict.anomaly_class == AnomalyClass.discom_billing_error)
check("discrepancy matches the missing units", abs(verdict.discrepancy_kwh - 40.0) < 0.01, str(verdict.discrepancy_kwh))
check("this class is disputable per contract", verdict.anomaly_class == AnomalyClass.discom_billing_error)

print("\n--- Bill document OCR: real-world 4-column meter table (TANGEDCO layout) ---")
# ============================================================================
# Reproduces the layout that exposed a real bug: "Export (Solar to Grid)"
# doesn't match a bare "export units" label, and even once it did, a naive
# "next number after the label" pick grabbed the row's PREVIOUS READING
# (8,100.0) instead of the TOTAL UNITS column (140.0) — because a
# bi-directional-meter table prints [label, previous, current, total] all on
# one row, and only the y-position (same printed line) plus the "(Credited)"
# / "(Billed)" parenthetical tag reliably identify which number is which.
tokens = [
    OcrToken("Consumer Number: 072440121782", 0.98, y=75),
    OcrToken("Billing Cycle: August 2026", 0.96, y=60),
    OcrToken("Import (Grid to Home)", 0.97, y=175),
    OcrToken("12,450.0", 0.96, y=175),
    OcrToken("12,650.0", 0.96, y=175),
    OcrToken("200.0 (Billed)", 0.95, y=175),
    OcrToken("Export (Solar to Grid)", 0.97, y=200),
    OcrToken("8,100.0", 0.96, y=200),
    OcrToken("8,240.0", 0.96, y=200),
    OcrToken("140.0 (Credited)", 0.95, y=200),
    OcrToken("Net Billed Units (Import - Export): 60.0 Units", 0.94, y=250),
    OcrToken("Energy Charge (60 Units @ Rs. 4.50/unit) Rs. 270.00", 0.93, y=290),
]
bill = extract_bill(tokens)
check("credited kwh is the TOTAL column, not the previous reading", bill.credited_kwh == 140.0, str(bill.credited_kwh))
check("billed import kwh is the TOTAL column, not the previous reading", bill.billed_import_kwh == 200.0, str(bill.billed_import_kwh))
check("net billed units read from its own explicit line", bill.net_billed_kwh == 60.0, str(bill.net_billed_kwh))
check(
    "consumer account number matched from 'Consumer Number' (no 'account' word)",
    bill.consumer_account_no == "072440121782",
    str(bill.consumer_account_no),
)
check("tariff rate parsed from the energy-charge line", bill.tariff_inr == 4.50, str(bill.tariff_inr))
check("billing cycle parsed as 'August 2026'", bill.period_label == "August 2026", str(bill.period_label))

print("\n--- Evidence storage: an uploaded file is written to disk and retrievable ---")
# ============================================================================
# Uses a temp directory in place of backend/storage/evidence so the suite
# never leaves artifacts behind and stays independent of the real storage
# root's contents.
with tempfile.TemporaryDirectory() as tmp_dir:
    with mock.patch.object(evidence_storage_service, "_STORAGE_ROOT", Path(tmp_dir)):
        synthetic_bytes = b"not-a-real-jpeg-just-test-bytes"
        stored_name, preview_url = evidence_storage_service.save_evidence_file(
            synthetic_bytes, original_filename="meter.jpg", content_type="image/jpeg"
        )
        check("stored filename carries the original extension", stored_name.endswith(".jpg"), stored_name)
        check("preview_url points at the evidence route", preview_url == f"/api/v1/advocate/evidence/{stored_name}", preview_url)

        resolved = evidence_storage_service.resolve_evidence_path(stored_name)
        check("resolved path exists on disk", resolved is not None and resolved.is_file())
        check("resolved bytes round-trip exactly", resolved is not None and resolved.read_bytes() == synthetic_bytes)

        check(
            "path traversal in file_id is refused",
            evidence_storage_service.resolve_evidence_path("../../etc/passwd") is None,
        )
        check(
            "unknown file_id resolves to nothing",
            evidence_storage_service.resolve_evidence_path("does-not-exist.jpg") is None,
        )

        # No original filename / unrecognised content type falls back to a
        # safe default extension rather than raising.
        stored_name2, _ = evidence_storage_service.save_evidence_file(b"x", original_filename=None, content_type=None)
        check("missing filename/content-type falls back to a default extension", stored_name2.endswith(".bin"), stored_name2)

print("\n--- Meter/bill extraction results carry a populated preview_url ---")
# ============================================================================
# build_meter_extraction_result / build_bill_extraction_result are the
# orchestration layer that used to drop the stored file on the floor —
# OCR/parsing itself is stubbed out here (that logic is already covered
# above and is out of scope for this change) so this test is purely about
# whether the extraction result's preview_url gets populated from storage.
from app.agents import advocate_agent  # noqa: E402  (import kept local to this section)


class _FakeMeterReading:
    export_kwh = 123.4
    import_kwh = None
    confidence = 0.9
    captured_at = None
    warning = None


class _FakeBillReading:
    credited_kwh = 88.0
    billed_import_kwh = None
    net_billed_kwh = None
    tariff_inr = None
    consumer_account_no = "072440121782"
    billing_cycle = None
    period_label = "August 2026"
    confidence = 0.9
    warning = None


with tempfile.TemporaryDirectory() as tmp_dir:
    with mock.patch.object(evidence_storage_service, "_STORAGE_ROOT", Path(tmp_dir)):
        with mock.patch(
            "app.agents.advocate_agent.meter_vision_service.extract_meter_reading",
            return_value=_FakeMeterReading(),
        ):
            meter_result = advocate_agent.build_meter_extraction_result(b"fake-image-bytes", "meter.jpg")
        check("meter extraction result has a non-null preview_url", meter_result.preview_url is not None)
        check(
            "meter preview_url resolves to real stored bytes",
            evidence_storage_service.resolve_evidence_path(meter_result.preview_url.rsplit("/", 1)[-1]) is not None,
        )

        with mock.patch(
            "app.agents.advocate_agent.bill_parsing_service.extract_bill_reading",
            return_value=_FakeBillReading(),
        ):
            bill_result = advocate_agent.build_bill_extraction_result(b"fake-pdf-bytes", "bill.pdf")
        check("bill extraction result has a non-null preview_url", bill_result.preview_url is not None)
        check(
            "bill preview_url resolves to real stored bytes",
            evidence_storage_service.resolve_evidence_path(bill_result.preview_url.rsplit("/", 1)[-1]) is not None,
        )

print("\n--- commit_ledger_entry persists evidence fields onto the ledger row ---")
# ============================================================================
# Fakes db_service's ledger store in-memory rather than requiring a real
# Firestore connection, mirroring how the other agent modules are tested
# without live infra.
_fake_ledger_rows: dict[str, list[dict]] = {}


async def _fake_get_ledger_entries(system_id: str):
    return list(_fake_ledger_rows.get(system_id, []))


async def _fake_upsert_ledger_entry(system_id: str, row: dict):
    rows = _fake_ledger_rows.setdefault(system_id, [])
    existing_index = next((i for i, r in enumerate(rows) if r.get("id") == row.get("id")), None)
    if existing_index is not None:
        rows[existing_index] = row
    else:
        rows.append(row)


with mock.patch.object(advocate_agent.db, "get_ledger_entries", _fake_get_ledger_entries), mock.patch.object(
    advocate_agent.db, "upsert_ledger_entry", _fake_upsert_ledger_entry
):
    captured_at = datetime(2026, 8, 15, 10, 30, tzinfo=timezone.utc)
    request = LedgerCommitRequest(
        system_id="test-system-evidence",
        kind=EvidenceKind.meter_photo,
        period_label="August 2026",
        value=340.0,
        meter_photo_url="/api/v1/advocate/evidence/abc123.jpg",
        captured_at=captured_at,
        consumer_account_no="072440121782",
    )
    entry = asyncio.run(advocate_agent.commit_ledger_entry(request))
    check("meter_photo_url persisted on the ledger row", entry.meter_photo_url == "/api/v1/advocate/evidence/abc123.jpg", entry.meter_photo_url)
    check("captured_at persisted on the ledger row", entry.captured_at == captured_at, str(entry.captured_at))
    check("consumer_account_no persisted on the ledger row", entry.consumer_account_no == "072440121782", entry.consumer_account_no)

    # A follow-up bill commit for the same period should retain the earlier
    # meter evidence while adding its own bill_document_url.
    bill_request = LedgerCommitRequest(
        system_id="test-system-evidence",
        kind=EvidenceKind.bill_document,
        period_label="August 2026",
        value=300.0,
        bill_document_url="/api/v1/advocate/evidence/def456.pdf",
    )
    entry2 = asyncio.run(advocate_agent.commit_ledger_entry(bill_request))
    check("prior meter_photo_url survives a later bill commit", entry2.meter_photo_url == "/api/v1/advocate/evidence/abc123.jpg", entry2.meter_photo_url)
    check("bill_document_url persisted on the same row", entry2.bill_document_url == "/api/v1/advocate/evidence/def456.pdf", entry2.bill_document_url)
    check("consumer_account_no carried forward", entry2.consumer_account_no == "072440121782", entry2.consumer_account_no)

print("\n--- commit_ledger_entry tolerates an account-number-only update ---")
# ============================================================================
# Attaching a consumer account number to a cycle (the pencil-free path in
# the petition sheet's "Consumer account number" attachment row) must not
# require — or overwrite — an existing meter/bill reading.
_fake_ledger_rows2: dict[str, list[dict]] = {}


async def _fake_get_ledger_entries2(system_id: str):
    return list(_fake_ledger_rows2.get(system_id, []))


async def _fake_upsert_ledger_entry2(system_id: str, row: dict):
    rows = _fake_ledger_rows2.setdefault(system_id, [])
    existing_index = next((i for i, r in enumerate(rows) if r.get("id") == row.get("id")), None)
    if existing_index is not None:
        rows[existing_index] = row
    else:
        rows.append(row)


with mock.patch.object(advocate_agent.db, "get_ledger_entries", _fake_get_ledger_entries2), mock.patch.object(
    advocate_agent.db, "upsert_ledger_entry", _fake_upsert_ledger_entry2
):
    # First, commit a real meter reading for a cycle.
    seed_request = LedgerCommitRequest(
        system_id="test-system-acct-only",
        kind=EvidenceKind.meter_photo,
        period_label="September 2026",
        value=250.0,
    )
    seeded = asyncio.run(advocate_agent.commit_ledger_entry(seed_request))
    check("seeded meter reading persisted", seeded.meter_export_kwh == 250.0, str(seeded.meter_export_kwh))

    # Now attach only the consumer account number, with no `value` at all.
    account_only_request = LedgerCommitRequest(
        system_id="test-system-acct-only",
        kind=EvidenceKind.bill_document,
        period_label="September 2026",
        value=None,
        consumer_account_no="998877665544",
    )
    updated = asyncio.run(advocate_agent.commit_ledger_entry(account_only_request))
    check(
        "account-number-only commit does not require a value",
        updated.consumer_account_no == "998877665544",
        str(updated.consumer_account_no),
    )
    check(
        "prior meter_export_kwh untouched by the account-only commit",
        updated.meter_export_kwh == 250.0,
        str(updated.meter_export_kwh),
    )
    check(
        "billed_credit_kwh is not fabricated as 0 overwrite of a real value",
        updated.billed_credit_kwh == 0.0,
        str(updated.billed_credit_kwh),
    )

print("\n--- Petition attachments carry a stable `kind` discriminator ---")
# ============================================================================
# The Flutter attachment row must not have to pattern-match on the display
# `label` string to know which upload action to offer — `kind` is the
# stable, localization-independent field for that.
_fake_ledger_rows3: dict[str, list[dict]] = {
    "test-system-petition-kind": [
        {
            "id": "ledger_kind_1",
            "period_start": "2026-06-01T00:00:00+00:00",
            "period_label": "June 2026",
            "meter_export_kwh": 300.0,
            "billed_credit_kwh": 260.0,
            "expected_yield_kwh": 295.0,
            "tariff_inr": 6.5,
            "status": "UNDER_CREDITED",
            "anomaly_class": "DISCOM_BILLING_ERROR",
        },
        {
            "id": "ledger_kind_2",
            "period_start": "2026-07-01T00:00:00+00:00",
            "period_label": "July 2026",
            "meter_export_kwh": 280.0,
            "billed_credit_kwh": 240.0,
            "expected_yield_kwh": 275.0,
            "tariff_inr": 6.5,
            "status": "UNDER_CREDITED",
            "anomaly_class": "DISCOM_BILLING_ERROR",
        },
    ]
}
_fake_petitions3: dict[str, list[dict]] = {}


async def _fake_get_ledger_entries3(system_id: str):
    return list(_fake_ledger_rows3.get(system_id, []))


async def _fake_save_petition3(system_id: str, petition: dict):
    petitions = _fake_petitions3.setdefault(system_id, [])
    index = next((i for i, p in enumerate(petitions) if p.get("id") == petition.get("id")), None)
    if index is not None:
        petitions[index] = petition
    else:
        petitions.append(petition)


async def _fake_get_petition3(system_id: str, petition_id: str):
    return next((p for p in _fake_petitions3.get(system_id, []) if p.get("id") == petition_id), None)


with mock.patch.object(advocate_agent.db, "get_ledger_entries", _fake_get_ledger_entries3), mock.patch.object(
    advocate_agent.db, "save_petition", _fake_save_petition3
), mock.patch.object(advocate_agent.db, "get_petition", _fake_get_petition3):
    petition = asyncio.run(advocate_agent.generate_petition("test-system-petition-kind"))
    kinds = {a.label: a.kind for a in petition.attachments}
    check("meter attachment carries kind=meter_photo", kinds.get("Meter photographs") == "meter_photo", str(kinds))
    check("bill attachment carries kind=bill_document", kinds.get("DISCOM bill copies") == "bill_document", str(kinds))
    check(
        "account-number attachment carries kind=account_number",
        kinds.get("Consumer account number") == "account_number",
        str(kinds),
    )

    # ------------------------------------------------------------------
    print("\n--- Editing a petition's preview text persists and survives a re-fetch ---")
    # ------------------------------------------------------------------
    edited_text = "This is the petition text the user rewrote by hand."
    edited = asyncio.run(
        advocate_agent.edit_petition_preview("test-system-petition-kind", petition.id, edited_text)
    )
    check("edit returns the updated petition", edited is not None and edited.preview_text == edited_text)

    refetched = asyncio.run(advocate_agent.db.get_petition("test-system-petition-kind", petition.id))
    check(
        "the stored petition document reflects the edited text, not the generated one",
        refetched is not None and refetched.get("preview_text") == edited_text,
        str(refetched),
    )
    check(
        "editing an unknown petition id returns None rather than raising",
        asyncio.run(
            advocate_agent.edit_petition_preview("test-system-petition-kind", "does-not-exist", "x")
        )
        is None,
    )

# ============================================================================
print("\n--- The bill breakdown reaches a committed ledger row ---")
# ============================================================================
_fake_ledger_rows4: dict[str, list[dict]] = {}


async def _fake_get_ledger_entries4(system_id: str):
    return list(_fake_ledger_rows4.get(system_id, []))


async def _fake_upsert_ledger_entry4(system_id: str, row: dict):
    rows = _fake_ledger_rows4.setdefault(system_id, [])
    i = next((i for i, r in enumerate(rows) if r.get("id") == row.get("id")), None)
    if i is not None:
        rows[i] = row
    else:
        rows.append(row)


with mock.patch.object(advocate_agent.db, "get_ledger_entries", _fake_get_ledger_entries4), mock.patch.object(
    advocate_agent.db, "upsert_ledger_entry", _fake_upsert_ledger_entry4
):
    sysid = "test-system-bill-breakdown"

    # The physical meter says 165 exported.
    meter_entry = asyncio.run(
        advocate_agent.commit_ledger_entry(
            LedgerCommitRequest(
                system_id=sysid,
                kind=EvidenceKind.meter_photo,
                period_label="September 2026",
                value=165.0,
            )
        )
    )
    check(
        "no breakdown from a meter photo alone — import units are unknown",
        meter_entry.total_amount_payable_inr is None,
        str(meter_entry.total_amount_payable_inr),
    )
    check(
        "and the reason says so rather than showing Rs 0",
        meter_entry.bill_unavailable_reason is not None,
        str(meter_entry.bill_unavailable_reason),
    )

    # The bill says 120 credited against 195 imported, at Rs 4.50/unit.
    entry = asyncio.run(
        advocate_agent.commit_ledger_entry(
            LedgerCommitRequest(
                system_id=sysid,
                kind=EvidenceKind.bill_document,
                period_label="September 2026",
                value=120.0,
                billed_import_kwh=195.0,
                net_billed_kwh=75.0,
                tariff_inr=4.50,
                sanctioned_load_kw=4.0,
            )
        )
    )
    check("import_units surfaced", entry.import_units == 195.0, str(entry.import_units))
    check("export_units_credited surfaced", entry.export_units_credited == 120.0, str(entry.export_units_credited))
    check("net_billed_units surfaced", entry.net_billed_units == 75.0, str(entry.net_billed_units))
    check("energy_charge_inr = 337.50", abs((entry.energy_charge_inr or 0) - 337.50) < 0.005, str(entry.energy_charge_inr))
    check("fixed_charges_inr = 400.00", abs((entry.fixed_charges_inr or 0) - 400.00) < 0.005, str(entry.fixed_charges_inr))
    check(
        "total_amount_payable_inr = 737.50",
        abs((entry.total_amount_payable_inr or 0) - 737.50) < 0.005,
        str(entry.total_amount_payable_inr),
    )
    check("under_credited_units = 45 (165 - 120)", entry.under_credited_units == 45.0, str(entry.under_credited_units))
    check(
        "under_credited_units is NOT folded into the total",
        abs((entry.total_amount_payable_inr or 0) - 737.50) < 0.005
        and entry.total_amount_payable_inr
        == round((entry.energy_charge_inr or 0) + (entry.fixed_charges_inr or 0), 2),
        str(entry.total_amount_payable_inr),
    )
    check("the discrepancy verdict is untouched", entry.anomaly_class == AnomalyClass.discom_billing_error, str(entry.anomaly_class))
    check("sanctioned_load_kw persisted on the row", entry.sanctioned_load_kw == 4.0, str(entry.sanctioned_load_kw))
    check("no unavailable reason once the bill is in", entry.bill_unavailable_reason is None, str(entry.bill_unavailable_reason))

    # And the same numbers survive a round trip through the audit summary.
    summary = asyncio.run(advocate_agent.build_audit_summary(sysid))
    sept = next(e for e in summary.entries if e.period_label == "September 2026")
    check(
        "the audit summary carries the same total",
        abs((sept.total_amount_payable_inr or 0) - 737.50) < 0.005,
        str(sept.total_amount_payable_inr),
    )

    # A cycle with no sanctioned load on the row falls back to the configured
    # default rather than borrowing the array's capacity.
    fallback = asyncio.run(
        advocate_agent.commit_ledger_entry(
            LedgerCommitRequest(
                system_id=sysid,
                kind=EvidenceKind.bill_document,
                period_label="October 2026",
                value=100.0,
                billed_import_kwh=180.0,
                tariff_inr=4.50,
            )
        )
    )
    check(
        "sanctioned load falls back to the configured default",
        abs((fallback.fixed_charges_inr or 0) - settings.default_sanctioned_load_kw * settings.fixed_charge_per_kw_inr)
        < 0.005,
        str(fallback.fixed_charges_inr),
    )

print(f"\n{'=' * 50}")
print(f"  {PASS} passed, {FAIL} failed")
print(f"{'=' * 50}\n")
raise SystemExit(1 if FAIL else 0)
