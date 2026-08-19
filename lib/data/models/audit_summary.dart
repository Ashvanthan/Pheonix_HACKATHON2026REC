import 'enums.dart';
import 'json_utils.dart';
import 'ledger_entry.dart';

/// The rolling audit position across every logged billing cycle.
///
/// This is what the Advocate screen opens with: the total recoverable amount,
/// the most recent cycle's two readings, and whether the case is strong enough
/// to file. The backend computes the totals; the app never sums them itself, so
/// a figure shown to a grievance forum always matches the server's record.
class AuditSummary {
  const AuditSummary({
    required this.status,
    required this.recoverableInr,
    required this.underCreditedMonths,
    required this.totalDiscrepancyKwh,
    required this.entries,
    required this.disputeReady,
    this.discomName,
    this.consumerAccountNo,
    this.capacityKw,
    this.tariffInr,
    this.latestAnomalyClass = AnomalyClass.none,
    this.disputeThresholdMonths = 2,
    this.generatedAt,
  });

  /// Health of the audit overall — green/amber/red in the brief's terms, mapped
  /// onto the contract's existing advocate vocabulary so the colour language
  /// stays identical to the rest of the app.
  final AdvocateStatus status;

  /// Lifetime rupees of missing credit across all under-credited cycles.
  final double recoverableInr;

  final int underCreditedMonths;
  final double totalDiscrepancyKwh;

  /// Newest first. The ledger view and the chart both read this one list.
  final List<LedgerEntry> entries;

  /// True when the backend judges the evidence sufficient to file a petition.
  /// The app renders the CTA from this flag rather than deciding for itself,
  /// because the threshold is a legal question, not a UI one.
  final bool disputeReady;

  final String? discomName;
  final String? consumerAccountNo;
  final double? capacityKw;
  final double? tariffInr;

  /// The classification of the most recent anomaly, which determines whether
  /// the next step is a petition or an inverter inspection.
  final AnomalyClass latestAnomalyClass;

  /// How many under-credited cycles the backend requires before a petition is
  /// offered. Shown to the user so the threshold is never mysterious.
  final int disputeThresholdMonths;

  final DateTime? generatedAt;

  factory AuditSummary.fromJson(Map<String, dynamic> json) {
    final entries = asMapList(json['entries'] ?? json['ledger'])
        .map(LedgerEntry.fromJson)
        .toList()
      ..sort((a, b) => b.periodStart.compareTo(a.periodStart));

    return AuditSummary(
      status: AdvocateStatus.fromWire(asStringOrNull(json['status'])),
      recoverableInr: asDouble(json['recoverable_inr']),
      underCreditedMonths: asInt(json['under_credited_months']),
      totalDiscrepancyKwh: asDouble(json['total_discrepancy_kwh']),
      entries: entries,
      disputeReady: asBool(json['dispute_ready']),
      discomName: asStringOrNull(json['discom_name']),
      consumerAccountNo: asStringOrNull(json['consumer_account_no']),
      capacityKw: asDoubleOrNull(json['capacity_kw']),
      tariffInr: asDoubleOrNull(json['tariff_inr']),
      latestAnomalyClass:
          AnomalyClass.fromWire(asStringOrNull(json['latest_anomaly_class'])),
      disputeThresholdMonths:
          asInt(json['dispute_threshold_months'], fallback: 2),
      generatedAt: asDateTimeOrNull(json['generated_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'agent_type': AgentType.advocate.wire,
        'status': status.wire,
        'recoverable_inr': recoverableInr,
        'under_credited_months': underCreditedMonths,
        'total_discrepancy_kwh': totalDiscrepancyKwh,
        'dispute_ready': disputeReady,
        'entries': entries.map((e) => e.toJson()).toList(),
        if (discomName != null) 'discom_name': discomName,
        if (consumerAccountNo != null) 'consumer_account_no': consumerAccountNo,
        if (capacityKw != null) 'capacity_kw': capacityKw,
        if (tariffInr != null) 'tariff_inr': tariffInr,
        'latest_anomaly_class': latestAnomalyClass.wire,
        'dispute_threshold_months': disputeThresholdMonths,
        if (generatedAt != null) 'generated_at': generatedAt!.toIso8601String(),
      };

  /// Most recent cycle, or null before any evidence has been logged.
  LedgerEntry? get latest => entries.isEmpty ? null : entries.first;

  /// Oldest-first, for charts that read left-to-right through time.
  List<LedgerEntry> get chronological => entries.reversed.toList(growable: false);

  /// Cycles that would be attached to a petition.
  List<LedgerEntry> get disputableEntries => entries
      .where((e) => e.isUnderCredited && e.anomalyClass.isDisputable)
      .toList(growable: false);

  bool get isEmpty => entries.isEmpty;

  /// Fallback tariff for per-row loss figures when a row carries none.
  double get effectiveTariff => tariffInr ?? 6.5;
}
