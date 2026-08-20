"""
Deterministic net-metering billing math and forensic discrepancy
classification for the Advocate Agent (CLAUDE.md §6 — "no ML model required
for the MVP... use deterministic calculations").

Two independent pieces live here:

  1. Net metering math (net_metering_bill, annual_settlement) — pure
     arithmetic over import/export kWh and configured tariff slabs/rates.
     No I/O, no OCR, no LLM — fully unit-testable with plain numbers.

  2. Discrepancy classification (classify_discrepancy) — compares the
     physical meter's cumulative export (ground truth) against what the
     DISCOM's bill credited, and assigns one of the AnomalyClass values.
     Also pure: takes numbers in, returns an enum + reasoning out.

Neither function touches the network, the OCR engine or the database, so
both are exercised directly by test_advocate_agent.py without a real image
or a live model.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Optional

from app.core.config import settings
from app.schemas.advocate import AnomalyClass


# ── Net metering math ───────────────────────────────────────────────────────


@dataclass
class NetMeteringResult:
    net_units_kwh: float  # import - export; positive = net importer
    is_net_importer: bool
    energy_charge_inr: float
    fixed_charge_inr: float
    total_charge_inr: float
    banked_credit_kwh: float  # surplus units carried forward (0 if importer)

    # The spec's Step 1 figure, floored at zero: max(0, import - export).
    # Distinct from `net_units_kwh`, which stays SIGNED so the exporter branch
    # can still bank the surplus. This is the number that is multiplied by the
    # rate and the number the bill breakdown displays as "Net Billed Units".
    net_billed_units_kwh: float = 0.0

    # Echo of the inputs that produced the charge, so a caller rendering a bill
    # breakdown never has to re-derive (or worse, re-guess) them.
    import_units_kwh: float = 0.0
    export_units_credited_kwh: float = 0.0
    energy_rate_inr: Optional[float] = None  # None => progressive slabs were used
    sanctioned_load_kw: float = 0.0
    fixed_charge_per_kw_inr: float = 0.0


def _progressive_slab_charge(units_kwh: float) -> float:
    """Progressive tariff slabs (CLAUDE.md's "progressive tariff slab rate").

    Rs/unit rises with consumption, mirroring how most Indian state DISCOMs
    structure domestic LT tariffs: units 0-100 at the cheapest slab, 100-300
    at the middle slab, 300+ at the top slab. Rates are configurable
    (app/core/config.py) rather than tied to one state's actual order.
    """
    if units_kwh <= 0:
        return 0.0

    remaining = units_kwh
    charge = 0.0

    first_slab = min(remaining, 100.0)
    charge += first_slab * settings.tariff_slab_0_100_inr
    remaining -= first_slab

    if remaining > 0:
        second_slab = min(remaining, 200.0)  # units 100-300
        charge += second_slab * settings.tariff_slab_100_300_inr
        remaining -= second_slab

    if remaining > 0:
        charge += remaining * settings.tariff_slab_300_plus_inr

    return round(charge, 2)


def net_metering_bill(
    *,
    import_kwh: float,
    export_kwh: float,
    sanctioned_load_kw: float,
    prior_banked_credit_kwh: float = 0.0,
    energy_rate_inr: Optional[float] = None,
    fixed_charge_per_kw_inr: Optional[float] = None,
) -> NetMeteringResult:
    """The DISCOM's own four-step arithmetic:

        Step 1  netBilledUnits     = max(0, importUnits - exportUnitsCredited)
        Step 2  energyCharge       = netBilledUnits x energyRate
        Step 3  fixedCharges       = sanctionedLoadKW x fixedChargePerKW
        Step 4  totalAmountPayable = energyCharge + fixedCharges

    `export_kwh` here is ALWAYS the DISCOM-**credited** export, never the
    physical meter's export register. The gap between the two
    (physical - credited) is the under-credited figure the Advocate agent
    investigates via classify_discrepancy(); it is an analysis number only and
    must never be folded into the amount payable, because the amount payable is
    what the utility will actually demand until a dispute succeeds.

    Rate selection: when `energy_rate_inr` is supplied — a real per-unit rate
    parsed off a real bill (e.g. Rs 4.50/unit on a TANGEDCO bill) — the flat
    rate is used, so the app reproduces the DISCOM's arithmetic exactly. When
    it is None (an estimate with no bill in hand), the progressive slab
    fallback (_progressive_slab_charge, CLAUDE.md §6) applies instead.

    Net importer (Net Units > 0): billed for the positive difference. Any
    previously banked credit offsets the import before billing applies,
    mirroring how a DISCOM draws down a consumer's carried-forward surplus
    before charging fresh energy.

    Net exporter (Net Units < 0): energy charge is Rs 0 — which is exactly what
    Step 1's max(0, ...) floor produces (0 billed units -> 0 energy charge).
    Fixed charges still apply, tied to sanctioned load in kW, regardless of
    direction. The surplus (|Net Units|) is added to the banked credit.
    """
    per_kw = (
        fixed_charge_per_kw_inr
        if fixed_charge_per_kw_inr is not None
        else settings.fixed_charge_per_kw_inr
    )
    net_units = round(import_kwh - export_kwh, 3)
    net_billed_units = round(max(net_units, 0.0), 3)
    fixed_charge = round(sanctioned_load_kw * per_kw, 2)

    def _charge(units: float) -> float:
        if energy_rate_inr is not None:
            return round(max(units, 0.0) * energy_rate_inr, 2)
        return _progressive_slab_charge(units)

    common = dict(
        net_billed_units_kwh=net_billed_units,
        import_units_kwh=round(import_kwh, 3),
        export_units_credited_kwh=round(export_kwh, 3),
        energy_rate_inr=energy_rate_inr,
        sanctioned_load_kw=sanctioned_load_kw,
        fixed_charge_per_kw_inr=per_kw,
    )

    if net_units > 0:
        # Draw down any banked credit before charging for fresh net import.
        offset = min(prior_banked_credit_kwh, net_units)
        billable_units = net_units - offset
        remaining_bank = round(prior_banked_credit_kwh - offset, 3)
        energy_charge = _charge(billable_units)
        return NetMeteringResult(
            net_units_kwh=net_units,
            is_net_importer=True,
            energy_charge_inr=energy_charge,
            fixed_charge_inr=fixed_charge,
            total_charge_inr=round(energy_charge + fixed_charge, 2),
            banked_credit_kwh=max(remaining_bank, 0.0),
            **common,
        )

    # Net exporter (or exactly balanced): no energy charge, surplus banks.
    surplus = round(-net_units, 3)
    return NetMeteringResult(
        net_units_kwh=net_units,
        is_net_importer=False,
        energy_charge_inr=0.0,
        fixed_charge_inr=fixed_charge,
        total_charge_inr=fixed_charge,
        banked_credit_kwh=round(prior_banked_credit_kwh + surplus, 3),
        **common,
    )


def annual_settlement(
    *,
    unadjusted_banked_credit_kwh: float,
    appc_rate_inr: Optional[float] = None,
) -> float:
    """Annual (typically March / FY-end) true-up: whatever banked surplus
    units were never drawn down against a later import get cashed out by the
    DISCOM at the fixed APPC (Average Power Purchase Cost) rate — usually
    Rs 2-4/unit, far below the retail tariff, which is exactly why banking
    and self-consuming is worth more to the consumer than the annual payout.

    Kept as its own function (not folded into net_metering_bill) so it can
    be called once a year against whatever credit survived every monthly
    cycle, independent of the monthly billing loop.
    """
    rate = appc_rate_inr if appc_rate_inr is not None else settings.appc_rate_inr
    if unadjusted_banked_credit_kwh <= 0:
        return 0.0
    return round(unadjusted_banked_credit_kwh * rate, 2)


# ── Discrepancy / anomaly classification ────────────────────────────────────


@dataclass
class DiscrepancyVerdict:
    anomaly_class: AnomalyClass
    discrepancy_kwh: float  # meter_export - billed_credit; positive = under-credited
    reasoning: str


def classify_discrepancy(
    *,
    meter_export_kwh: float,
    billed_credit_kwh: float,
    expected_yield_kwh: Optional[float] = None,
    tolerance_kwh: Optional[float] = None,
) -> DiscrepancyVerdict:
    """The forensic comparison at the heart of the Advocate agent: what the
    physical meter recorded (ground truth) versus what the DISCOM's bill
    actually credited.

    Classification logic:

      - Agreement within tolerance                       -> NONE
      - Meter > bill AND (no physics figure, or physics
        backs the meter's higher reading)                -> DISCOM_BILLING_ERROR
        (the only disputable class — physics/meter agree, the bill doesn't)
      - Meter > bill AND physics also reads low (near the
        bill, not the meter)                              -> METER_DEFECT
        (the meter itself looks wrong, not the DISCOM)
      - Meter < bill notably, or physics predicted high
        generation but the meter recorded little/none      -> INVERTER_TRIP_OR_HARDWARE_FAULT
        (irradiance was available but the meter under-recorded — the fault
        sits on the consumer's side of the connection)

    Kept pure (no I/O) so the rules are directly unit-testable against
    hand-built number triples.
    """
    tol = tolerance_kwh if tolerance_kwh is not None else settings.advocate_discrepancy_tolerance_kwh
    discrepancy = round(meter_export_kwh - billed_credit_kwh, 3)

    if abs(discrepancy) <= tol:
        return DiscrepancyVerdict(
            anomaly_class=AnomalyClass.none,
            discrepancy_kwh=discrepancy,
            reasoning="Meter export and billed credit agree within tolerance.",
        )

    if discrepancy > tol:
        # Meter recorded more than the bill credited.
        if expected_yield_kwh is None:
            return DiscrepancyVerdict(
                anomaly_class=AnomalyClass.discom_billing_error,
                discrepancy_kwh=discrepancy,
                reasoning=(
                    "Meter recorded more export than the bill credited; no "
                    "physics baseline available to check the meter itself, "
                    "so the meter reading is taken as ground truth."
                ),
            )
        # Physics backs the meter (within a generous band) -> billing error.
        if expected_yield_kwh >= billed_credit_kwh + tol:
            # Physics is consistent with the meter's higher figure (or at
            # least not consistent with the bill's lower one) -> the bill is
            # the outlier.
            if abs(expected_yield_kwh - meter_export_kwh) <= max(0.15 * expected_yield_kwh, tol):
                return DiscrepancyVerdict(
                    anomaly_class=AnomalyClass.discom_billing_error,
                    discrepancy_kwh=discrepancy,
                    reasoning=(
                        "Meter reading is consistent with the physics-simulated "
                        "expected yield, but the DISCOM's bill under-credited it — "
                        "the bill is the outlier."
                    ),
                )
        # Physics tracks the bill's lower number instead of the meter's
        # higher one -> the meter itself looks suspect.
        if abs(expected_yield_kwh - billed_credit_kwh) <= max(0.15 * expected_yield_kwh, tol):
            return DiscrepancyVerdict(
                anomaly_class=AnomalyClass.meter_defect,
                discrepancy_kwh=discrepancy,
                reasoning=(
                    "Expected yield tracks the bill's lower figure rather than "
                    "the meter's higher one — the meter reading looks unreliable "
                    "rather than the DISCOM under-crediting a correct reading."
                ),
            )
        return DiscrepancyVerdict(
            anomaly_class=AnomalyClass.discom_billing_error,
            discrepancy_kwh=discrepancy,
            reasoning=(
                "Meter recorded more export than credited and physics does not "
                "clearly back the lower bill figure; treating the meter as "
                "ground truth."
            ),
        )

    # discrepancy < -tol: bill claims MORE credit than the meter recorded.
    # This is not the under-credit case the audit exists to catch — it is
    # either a hardware fault (meter under-recorded true generation) or a
    # meter defect, never a billing error against the consumer.
    if expected_yield_kwh is not None and expected_yield_kwh > meter_export_kwh + tol:
        return DiscrepancyVerdict(
            anomaly_class=AnomalyClass.inverter_trip_or_hardware_fault,
            discrepancy_kwh=discrepancy,
            reasoning=(
                "Physics expected substantially more generation than the meter "
                "recorded even though the bill credited more than the meter — "
                "irradiance was available but the system under-produced, "
                "consistent with an inverter trip or hardware fault."
            ),
        )
    return DiscrepancyVerdict(
        anomaly_class=AnomalyClass.meter_defect,
        discrepancy_kwh=discrepancy,
        reasoning=(
            "Billed credit exceeds the meter's own recorded export with no "
            "physics basis for the higher figure — the meter reading looks "
            "unreliable."
        ),
    )
