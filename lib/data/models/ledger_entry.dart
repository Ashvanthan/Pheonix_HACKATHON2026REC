import 'enums.dart';
import 'json_utils.dart';

/// One billing cycle in the forensic audit ledger.
///
/// A row holds the three numbers that make a case: what the physical meter read,
/// what the DISCOM credited, and what solar physics says the roof should have
/// produced. The third is what separates a billing error from a hardware fault,
/// so it is carried on every row even when no discrepancy exists.
///
/// Evidence URLs point at stored artefacts (the meter photograph, the bill PDF).
/// They are opaque to the app — it links to them, it does not interpret them.
class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.periodStart,
    required this.periodLabel,
    required this.meterExportKwh,
    required this.billedCreditKwh,
    required this.status,
    required this.anomalyClass,
    this.expectedYieldKwh,
    this.tariffInr,
    this.meterPhotoUrl,
    this.billDocumentUrl,
    this.capturedAt,
    this.consumerAccountNo,
    this.billedImportKwh,
    this.netBilledKwh,
    this.sanctionedLoadKw,
    this.importUnits,
    this.exportUnitsCredited,
    this.netBilledUnits,
    this.energyRateInr,
    this.energyChargeInr,
    this.fixedChargesInr,
    this.totalAmountPayableInr,
    this.underCreditedUnits,
    this.billUnavailableReason,
  });

  final String id;

  /// First day of the billing cycle. Used for ordering and axis labels; the
  /// human-facing name is [periodLabel].
  final DateTime periodStart;

  /// The cycle as the DISCOM names it ("July 2026"). Displayed verbatim so it
  /// matches the bill the user is holding.
  final String periodLabel;

  /// Ground truth from the bi-directional meter, via OCR or manual correction.
  final double meterExportKwh;

  /// What the DISCOM's bill actually credited.
  final double billedCreditKwh;

  final LedgerStatus status;
  final AnomalyClass anomalyClass;

  /// Physics-simulated generation for the period. Null when the backend has not
  /// run the digital twin for this cycle yet.
  final double? expectedYieldKwh;

  /// Per-unit rate used for this cycle's loss figure. Null falls back to the
  /// system tariff.
  final double? tariffInr;

  final String? meterPhotoUrl;
  final String? billDocumentUrl;

  /// EXIF capture time of the meter photograph — the timestamp that gives the
  /// evidence its standing.
  final DateTime? capturedAt;

  final String? consumerAccountNo;

  // ── The bill's own inputs, off the parsed DISCOM document ──────────────
  /// Units the DISCOM billed as imported this cycle. The missing half of the
  /// net-metering sum: without it there is no amount payable to show.
  final double? billedImportKwh;
  final double? netBilledKwh;

  /// Contracted demand printed on the bill ("Sanctioned Load: 4 KW"). Not the
  /// panel array's rating — the two are different quantities and are never
  /// substituted for one another.
  final double? sanctionedLoadKw;

  // ── The computed bill breakdown (server-side; the app never sums it) ────
  // Null together when the backend could not compute an honest bill; see
  // [billUnavailableReason]. A null here means "unknown", never "zero".
  final double? importUnits;
  final double? exportUnitsCredited;
  final double? netBilledUnits;
  final double? energyRateInr;
  final double? energyChargeInr;
  final double? fixedChargesInr;
  final double? totalAmountPayableInr;

  /// Physical meter export minus DISCOM-credited export.
  ///
  /// ANALYSIS ONLY. This is the dispute figure, and it is deliberately not part
  /// of the charge breakdown: the DISCOM's demand stands at
  /// [totalAmountPayableInr] until a grievance succeeds, so showing it as a
  /// charge line would misstate what the user actually owes today.
  final double? underCreditedUnits;

  /// Why no breakdown is available, when there isn't one.
  final String? billUnavailableReason;

  /// True only when every figure the breakdown displays is present.
  bool get hasBillBreakdown =>
      importUnits != null &&
      netBilledUnits != null &&
      energyChargeInr != null &&
      fixedChargesInr != null &&
      totalAmountPayableInr != null;

  factory LedgerEntry.fromJson(Map<String, dynamic> json) {
    return LedgerEntry(
      id: asString(json['id']),
      periodStart: asDateTimeOrNull(json['period_start']) ?? DateTime.now(),
      periodLabel: asString(json['period_label']),
      meterExportKwh: asDouble(json['meter_export_kwh']),
      billedCreditKwh: asDouble(json['billed_credit_kwh']),
      status: LedgerStatus.fromWire(asStringOrNull(json['status'])),
      anomalyClass: AnomalyClass.fromWire(asStringOrNull(json['anomaly_class'])),
      expectedYieldKwh: asDoubleOrNull(json['expected_yield_kwh']),
      tariffInr: asDoubleOrNull(json['tariff_inr']),
      meterPhotoUrl: asStringOrNull(json['meter_photo_url']),
      billDocumentUrl: asStringOrNull(json['bill_document_url']),
      capturedAt: asDateTimeOrNull(json['captured_at']),
      consumerAccountNo: asStringOrNull(json['consumer_account_no']),
      billedImportKwh: asDoubleOrNull(json['billed_import_kwh']),
      netBilledKwh: asDoubleOrNull(json['net_billed_kwh']),
      sanctionedLoadKw: asDoubleOrNull(json['sanctioned_load_kw']),
      importUnits: asDoubleOrNull(json['import_units']),
      exportUnitsCredited: asDoubleOrNull(json['export_units_credited']),
      netBilledUnits: asDoubleOrNull(json['net_billed_units']),
      energyRateInr: asDoubleOrNull(json['energy_rate_inr']),
      energyChargeInr: asDoubleOrNull(json['energy_charge_inr']),
      fixedChargesInr: asDoubleOrNull(json['fixed_charges_inr']),
      totalAmountPayableInr: asDoubleOrNull(json['total_amount_payable_inr']),
      underCreditedUnits: asDoubleOrNull(json['under_credited_units']),
      billUnavailableReason: asStringOrNull(json['bill_unavailable_reason']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'period_start': periodStart.toIso8601String(),
        'period_label': periodLabel,
        'meter_export_kwh': meterExportKwh,
        'billed_credit_kwh': billedCreditKwh,
        'status': status.wire,
        'anomaly_class': anomalyClass.wire,
        if (expectedYieldKwh != null) 'expected_yield_kwh': expectedYieldKwh,
        if (tariffInr != null) 'tariff_inr': tariffInr,
        if (meterPhotoUrl != null) 'meter_photo_url': meterPhotoUrl,
        if (billDocumentUrl != null) 'bill_document_url': billDocumentUrl,
        if (capturedAt != null) 'captured_at': capturedAt!.toIso8601String(),
        if (consumerAccountNo != null) 'consumer_account_no': consumerAccountNo,
        if (billedImportKwh != null) 'billed_import_kwh': billedImportKwh,
        if (netBilledKwh != null) 'net_billed_kwh': netBilledKwh,
        if (sanctionedLoadKw != null) 'sanctioned_load_kw': sanctionedLoadKw,
        if (importUnits != null) 'import_units': importUnits,
        if (exportUnitsCredited != null)
          'export_units_credited': exportUnitsCredited,
        if (netBilledUnits != null) 'net_billed_units': netBilledUnits,
        if (energyRateInr != null) 'energy_rate_inr': energyRateInr,
        if (energyChargeInr != null) 'energy_charge_inr': energyChargeInr,
        if (fixedChargesInr != null) 'fixed_charges_inr': fixedChargesInr,
        if (totalAmountPayableInr != null)
          'total_amount_payable_inr': totalAmountPayableInr,
        if (underCreditedUnits != null)
          'under_credited_units': underCreditedUnits,
        if (billUnavailableReason != null)
          'bill_unavailable_reason': billUnavailableReason,
      };

  /// Meter export minus billed credit. Positive means under-credited.
  ///
  /// Computed rather than read from the wire so the number on screen can always
  /// be re-derived from the two readings shown beside it — an audit trail the
  /// user can check by hand.
  double get discrepancyKwh => meterExportKwh - billedCreditKwh;

  bool get isUnderCredited => discrepancyKwh > 0.05;

  /// Rupee value of the missing credit at this cycle's tariff.
  double financialLossInr(double fallbackTariff) =>
      discrepancyKwh <= 0 ? 0 : discrepancyKwh * (tariffInr ?? fallbackTariff);

  /// Share of the meter reading the DISCOM actually paid for, for the rail bars.
  double get creditedFraction {
    if (meterExportKwh <= 0) return 1;
    return (billedCreditKwh / meterExportKwh).clamp(0.0, 1.0);
  }

  bool get hasEvidence => meterPhotoUrl != null || billDocumentUrl != null;
}
