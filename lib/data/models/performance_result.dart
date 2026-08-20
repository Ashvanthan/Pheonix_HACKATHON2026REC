import 'enums.dart';
import 'json_utils.dart';

/// Agent 1 output — CLAUDE.md Section 10 "Performance response".
///
/// Units are fixed by the contract: power in kW, energy in kWh, money in INR,
/// `performance_ratio` as a 0–1 fraction and `performance_score` as 0–100.
class PerformanceResult {
  const PerformanceResult({
    required this.status,
    required this.cause,
    required this.confidence,
    required this.performanceScore,
    required this.actualPowerKw,
    required this.expectedPowerKw,
    required this.performanceRatio,
    required this.energyLossKwh,
    required this.financialLossInr,
    required this.recommendationCode,
    required this.timestamp,
    this.modelVersion,
    this.explanation,
    this.lossBreakdown = const [],
    this.prediction,
  });

  final PerformanceStatus status;
  final PerformanceCause cause;

  /// Random Forest confidence, 0–1.
  final double confidence;

  /// 0–100.
  final int performanceScore;

  final double actualPowerKw;
  final double expectedPowerKw;

  /// 0–1 fraction, not a percentage.
  final double performanceRatio;

  final double energyLossKwh;
  final double financialLossInr;

  final RecommendationCode recommendationCode;
  final DateTime? timestamp;

  /// Recorded by the backend per Section 14; absent in early mock responses.
  final String? modelVersion;

  /// Plain-language reason for the verdict. Additive field — display only,
  /// never parsed. Absent from older backends.
  final String? explanation;

  /// Today's lost energy attributed across causes. Additive field.
  final List<PerformanceLossComponent> lossBreakdown;

  /// Tomorrow's expected generation and loss risk. Additive field.
  final PerformancePrediction? prediction;

  factory PerformanceResult.fromJson(Map<String, dynamic> json) {
    return PerformanceResult(
      status: PerformanceStatus.fromWire(asStringOrNull(json['status'])),
      cause: PerformanceCause.fromWire(asStringOrNull(json['cause'])),
      confidence: asDouble(json['confidence']),
      performanceScore: asInt(json['performance_score']),
      actualPowerKw: asDouble(json['actual_power_kw']),
      expectedPowerKw: asDouble(json['expected_power_kw']),
      performanceRatio: asDouble(json['performance_ratio']),
      energyLossKwh: asDouble(json['energy_loss_kwh']),
      financialLossInr: asDouble(json['financial_loss_inr']),
      recommendationCode:
          RecommendationCode.fromWire(asStringOrNull(json['recommendation_code'])),
      timestamp: asDateTimeOrNull(json['timestamp']),
      modelVersion: asStringOrNull(json['model_version']),
      explanation: asStringOrNull(json['explanation']),
      lossBreakdown: (json['loss_breakdown'] as List?)
              ?.map((e) => PerformanceLossComponent.fromJson(e as Map<String, dynamic>))
              .toList(growable: false) ??
          const [],
      prediction: json['prediction'] is Map<String, dynamic>
          ? PerformancePrediction.fromJson(json['prediction'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'agent_type': AgentType.performance.wire,
        'status': status.wire,
        'cause': cause.wire,
        'confidence': confidence,
        'performance_score': performanceScore,
        'actual_power_kw': actualPowerKw,
        'expected_power_kw': expectedPowerKw,
        'performance_ratio': performanceRatio,
        'energy_loss_kwh': energyLossKwh,
        'financial_loss_inr': financialLossInr,
        'recommendation_code': recommendationCode.wire,
        'timestamp': timestamp?.toIso8601String(),
        if (modelVersion != null) 'model_version': modelVersion,
      };

  /// How much of the expected output was actually delivered, clamped for
  /// display. Derived here rather than requested from the backend because it is
  /// presentation only — the authoritative ratio is [performanceRatio].
  double get deliveredFraction {
    if (expectedPowerKw <= 0) return 0;
    return (actualPowerKw / expectedPowerKw).clamp(0.0, 1.0);
  }

  bool get hasLoss => energyLossKwh > 0 || financialLossInr > 0;
}

/// One line of the energy-loss breakdown: why energy was lost today.
///
/// Additive field on [PerformanceResult] — absent from older backends, so
/// every consumer must treat [PerformanceResult.lossBreakdown] as possibly
/// empty rather than assuming it is populated.
class PerformanceLossComponent {
  const PerformanceLossComponent({
    required this.cause,
    required this.energyKwh,
    required this.financialInr,
    required this.sharePct,
    required this.recoverable,
  });

  final PerformanceCause cause;
  final double energyKwh;
  final double financialInr;
  final double sharePct;

  /// False for weather and clipping — no user action recovers those.
  final bool recoverable;

  factory PerformanceLossComponent.fromJson(Map<String, dynamic> json) {
    return PerformanceLossComponent(
      cause: PerformanceCause.fromWire(asStringOrNull(json['cause'])),
      energyKwh: asDouble(json['energy_kwh']),
      financialInr: asDouble(json['financial_inr']),
      sharePct: asDouble(json['share_pct']),
      recoverable: json['recoverable'] == true,
    );
  }
}

/// Tomorrow's outlook: expected generation and loss risk. Additive field.
class PerformancePrediction {
  const PerformancePrediction({
    required this.expectedGenerationKwh,
    required this.expectedLossKwh,
    required this.riskCause,
    required this.riskLevel,
    required this.preventable,
    required this.advice,
  });

  final double expectedGenerationKwh;
  final double expectedLossKwh;
  final PerformanceCause riskCause;

  /// `"low"` | `"medium"` | `"high"` — display only, not a shared enum.
  final String riskLevel;
  final bool preventable;
  final String advice;

  factory PerformancePrediction.fromJson(Map<String, dynamic> json) {
    return PerformancePrediction(
      expectedGenerationKwh: asDouble(json['expected_generation_kwh']),
      expectedLossKwh: asDouble(json['expected_loss_kwh']),
      riskCause: PerformanceCause.fromWire(asStringOrNull(json['risk_cause'])),
      riskLevel: asStringOrNull(json['risk_level']) ?? 'low',
      preventable: json['preventable'] == true,
      advice: asStringOrNull(json['advice']) ?? '',
    );
  }
}

/// One entry in `/performance/history`.
///
/// The history endpoint returns the same shape as the current result, so this
/// wraps [PerformanceResult] with the date the row belongs to.
class PerformanceHistoryPoint {
  const PerformanceHistoryPoint({
    required this.date,
    required this.performanceScore,
    required this.performanceRatio,
    required this.energyLossKwh,
    required this.status,
  });

  final DateTime? date;
  final int performanceScore;
  final double performanceRatio;
  final double energyLossKwh;
  final PerformanceStatus status;

  factory PerformanceHistoryPoint.fromJson(Map<String, dynamic> json) {
    return PerformanceHistoryPoint(
      // Tolerates either a date-only `date` or a full `timestamp`.
      date: asDateTimeOrNull(json['date'] ?? json['timestamp']),
      performanceScore: asInt(json['performance_score']),
      performanceRatio: asDouble(json['performance_ratio']),
      energyLossKwh: asDouble(json['energy_loss_kwh']),
      status: PerformanceStatus.fromWire(asStringOrNull(json['status'])),
    );
  }
}
