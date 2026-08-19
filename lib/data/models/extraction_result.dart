import 'enums.dart';
import 'json_utils.dart';

/// What the backend's vision or document pipeline read off a submitted file.
///
/// Every field is treated as a *proposal*, never a fact. OCR on a seven-segment
/// display misreads 8 as 0 often enough that confirming the number is part of
/// the flow, not an error path — [confidence] drives how loudly the UI asks for
/// that confirmation, and the user can always correct the value before it is
/// committed to the ledger.
class ExtractionResult {
  const ExtractionResult({
    required this.kind,
    this.exportKwh,
    this.importKwh,
    this.confidence,
    this.capturedAt,
    this.periodLabel,
    this.consumerAccountNo,
    this.billingCycle,
    this.creditedKwh,
    this.billedImportKwh,
    this.netBilledKwh,
    this.tariffInr,
    this.previewUrl,
    this.warning,
  });

  final EvidenceKind kind;

  // ── Meter-photo fields ────────────────────────────────────────────────
  /// Cumulative exported units from the meter display.
  final double? exportKwh;

  /// Cumulative imported units, when the display shows both registers.
  final double? importKwh;

  /// 0–1 OCR confidence. Below ~0.8 the UI asks the user to check the digits
  /// rather than presenting them as read.
  final double? confidence;

  /// EXIF timestamp of the photograph.
  final DateTime? capturedAt;

  // ── Bill-document fields ──────────────────────────────────────────────
  final String? periodLabel;
  final String? consumerAccountNo;
  final String? billingCycle;

  /// Export units the DISCOM credited on this bill.
  final double? creditedKwh;

  final double? billedImportKwh;
  final double? netBilledKwh;
  final double? tariffInr;

  /// Stored artefact for the cropped display or the uploaded document.
  final String? previewUrl;

  /// Set when the pipeline succeeded but something looked off — a glare-washed
  /// display, a partial crop. Shown as guidance, not as a failure.
  final String? warning;

  factory ExtractionResult.fromJson(Map<String, dynamic> json) {
    return ExtractionResult(
      kind: EvidenceKind.fromWire(asStringOrNull(json['kind'])),
      exportKwh: asDoubleOrNull(json['export_kwh']),
      importKwh: asDoubleOrNull(json['import_kwh']),
      confidence: asDoubleOrNull(json['confidence']),
      capturedAt: asDateTimeOrNull(json['captured_at']),
      periodLabel: asStringOrNull(json['period_label']),
      consumerAccountNo: asStringOrNull(json['consumer_account_no']),
      billingCycle: asStringOrNull(json['billing_cycle']),
      creditedKwh: asDoubleOrNull(json['credited_kwh'] ?? json['export_units_credited']),
      billedImportKwh:
          asDoubleOrNull(json['billed_import_kwh'] ?? json['import_units_billed']),
      netBilledKwh: asDoubleOrNull(json['net_billed_kwh']),
      tariffInr: asDoubleOrNull(json['tariff_inr']),
      previewUrl: asStringOrNull(json['preview_url']),
      warning: asStringOrNull(json['warning']),
    );
  }

  Map<String, dynamic> toJson() => {
        'kind': kind.wire,
        if (exportKwh != null) 'export_kwh': exportKwh,
        if (importKwh != null) 'import_kwh': importKwh,
        if (confidence != null) 'confidence': confidence,
        if (capturedAt != null) 'captured_at': capturedAt!.toIso8601String(),
        if (periodLabel != null) 'period_label': periodLabel,
        if (consumerAccountNo != null) 'consumer_account_no': consumerAccountNo,
        if (billingCycle != null) 'billing_cycle': billingCycle,
        if (creditedKwh != null) 'credited_kwh': creditedKwh,
        if (billedImportKwh != null) 'billed_import_kwh': billedImportKwh,
        if (netBilledKwh != null) 'net_billed_kwh': netBilledKwh,
        if (tariffInr != null) 'tariff_inr': tariffInr,
        if (previewUrl != null) 'preview_url': previewUrl,
        if (warning != null) 'warning': warning,
      };

  /// The figure this extraction contributes to the ledger — export from a
  /// meter, credited units from a bill.
  double? get primaryValue =>
      kind == EvidenceKind.meterPhoto ? exportKwh : creditedKwh;

  /// Below this the reading is shown as needing a look rather than as read.
  bool get isLowConfidence => (confidence ?? 1) < 0.8;

  ExtractionResult copyWith({double? primaryValue, double? importKwhValue}) {
    if (primaryValue == null && importKwhValue == null) return this;
    return ExtractionResult(
      kind: kind,
      exportKwh: primaryValue != null && kind == EvidenceKind.meterPhoto
          ? primaryValue
          : exportKwh,
      importKwh: importKwhValue ?? importKwh,
      // A hand-corrected figure is certain by definition, so confidence is
      // cleared rather than kept at the machine's original score.
      confidence: null,
      capturedAt: capturedAt,
      periodLabel: periodLabel,
      consumerAccountNo: consumerAccountNo,
      billingCycle: billingCycle,
      creditedKwh: primaryValue != null && kind == EvidenceKind.billDocument
          ? primaryValue
          : creditedKwh,
      billedImportKwh: billedImportKwh,
      netBilledKwh: netBilledKwh,
      tariffInr: tariffInr,
      previewUrl: previewUrl,
      warning: warning,
    );
  }
}
