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
