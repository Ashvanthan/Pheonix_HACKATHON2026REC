import 'enums.dart';
import 'json_utils.dart';

/// Agent 2 output — CLAUDE.md Section 10 "Advocate response".
///
/// The numeric fields are deterministic backend calculations. `explanation` may
/// be LLM-written prose, so the UI treats it as supporting text only and drives
/// every decision from [status] and [recommendationCode].
class AdvocateResult {
  const AdvocateResult({
    required this.status,
    required this.exportedKwh,
    required this.creditedKwh,
    required this.expectedCreditKwh,
    required this.differenceKwh,
    required this.financialImpactInr,
    required this.recommendationCode,
    this.explanation,
    this.periodLabel,
  });

  final AdvocateStatus status;
  final double exportedKwh;
  final double creditedKwh;
  final double expectedCreditKwh;

  /// Expected credit minus actual credit, in kWh.
  final double differenceKwh;

  final double financialImpactInr;
  final RecommendationCode recommendationCode;

  /// Optional human-language explanation. Never parsed — display only.
  final String? explanation;

  /// Optional billing period label, when the backend supplies one.
  final String? periodLabel;

  factory AdvocateResult.fromJson(Map<String, dynamic> json) {
    return AdvocateResult(
      status: AdvocateStatus.fromWire(asStringOrNull(json['status'])),
      exportedKwh: asDouble(json['exported_kwh']),
      creditedKwh: asDouble(json['credited_kwh']),
      expectedCreditKwh: asDouble(json['expected_credit_kwh']),
      differenceKwh: asDouble(json['difference_kwh']),
      financialImpactInr: asDouble(json['financial_impact_inr']),
      recommendationCode:
          RecommendationCode.fromWire(asStringOrNull(json['recommendation_code'])),
      explanation: asStringOrNull(json['explanation']),
      periodLabel: asStringOrNull(json['period_label'] ?? json['period']),
    );
  }

  Map<String, dynamic> toJson() => {
        'agent_type': AgentType.advocate.wire,
        'status': status.wire,
        'exported_kwh': exportedKwh,
        'credited_kwh': creditedKwh,
        'expected_credit_kwh': expectedCreditKwh,
        'difference_kwh': differenceKwh,
        'financial_impact_inr': financialImpactInr,
        'recommendation_code': recommendationCode.wire,
        if (explanation != null) 'explanation': explanation,
        if (periodLabel != null) 'period_label': periodLabel,
      };

  bool get hasDiscrepancy => status == AdvocateStatus.discrepancy;

  /// Share of the expected credit that was actually paid, for the credit meter.
  double get creditedFraction {
    if (expectedCreditKwh <= 0) return 1;
    return (creditedKwh / expectedCreditKwh).clamp(0.0, 1.0);
  }
}
