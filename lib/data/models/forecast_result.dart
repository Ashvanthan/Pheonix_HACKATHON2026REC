import 'enums.dart';
import 'json_utils.dart';

/// One day inside `daily_forecast` — CLAUDE.md Section 10.
class DailyForecast {
  const DailyForecast({
    required this.date,
    required this.predictedGenerationKwh,
    required this.cloudCoverPct,
    required this.ghiWm2,
  });

  final DateTime? date;
  final double predictedGenerationKwh;

  /// 0–100.
  final double cloudCoverPct;

  /// Global horizontal irradiance in W/m².
  final double ghiWm2;

  factory DailyForecast.fromJson(Map<String, dynamic> json) {
    return DailyForecast(
      date: asDateTimeOrNull(json['date']),
      predictedGenerationKwh: asDouble(json['predicted_generation_kwh']),
      cloudCoverPct: asDouble(json['cloud_cover_pct']),
      ghiWm2: asDouble(json['ghi_wm2']),
    );
  }
}

/// Agent 3 output — CLAUDE.md Section 10 "Forecast response".
class ForecastResult {
  const ForecastResult({
    required this.severity,
    required this.predictedGenerationKwh,
    required this.historicalConsumptionKwh,
    required this.shortfallKwh,
    required this.batteryCapacityKwh,
    required this.forecastPeriodDays,
    required this.dailyForecast,
    required this.recommendationCode,
    this.modelVersion,
  });

  final ForecastSeverity severity;

  /// Total predicted generation across [forecastPeriodDays].
  final double predictedGenerationKwh;

  final double historicalConsumptionKwh;

  /// Consumption minus generation. Positive means a shortage; the backend may
  /// send a negative value or zero when there is a surplus.
  final double shortfallKwh;

  final double batteryCapacityKwh;
  final int forecastPeriodDays;
  final List<DailyForecast> dailyForecast;
  final RecommendationCode recommendationCode;
  final String? modelVersion;

  factory ForecastResult.fromJson(Map<String, dynamic> json) {
    return ForecastResult(
      severity: ForecastSeverity.fromWire(asStringOrNull(json['severity'])),
      predictedGenerationKwh: asDouble(json['predicted_generation_kwh']),
      historicalConsumptionKwh: asDouble(json['historical_consumption_kwh']),
      shortfallKwh: asDouble(json['shortfall_kwh']),
      batteryCapacityKwh: asDouble(json['battery_capacity_kwh']),
      forecastPeriodDays: asInt(json['forecast_period_days'], fallback: 7),
      dailyForecast: asMapList(json['daily_forecast'])
          .map(DailyForecast.fromJson)
          .toList(growable: false),
      recommendationCode:
          RecommendationCode.fromWire(asStringOrNull(json['recommendation_code'])),
      modelVersion: asStringOrNull(json['model_version']),
    );
  }

  Map<String, dynamic> toJson() => {
        'agent_type': AgentType.forecast.wire,
        'severity': severity.wire,
        'predicted_generation_kwh': predictedGenerationKwh,
        'historical_consumption_kwh': historicalConsumptionKwh,
        'shortfall_kwh': shortfallKwh,
        'battery_capacity_kwh': batteryCapacityKwh,
        'forecast_period_days': forecastPeriodDays,
        'daily_forecast': [
          for (final d in dailyForecast)
            {
              'date': d.date?.toIso8601String(),
              'predicted_generation_kwh': d.predictedGenerationKwh,
              'cloud_cover_pct': d.cloudCoverPct,
              'ghi_wm2': d.ghiWm2,
            },
        ],
        'recommendation_code': recommendationCode.wire,
        if (modelVersion != null) 'model_version': modelVersion,
      };

  bool get hasShortfall => shortfallKwh > 0;

  /// Energy left over when generation exceeds consumption, in kWh.
  double get surplusKwh => shortfallKwh < 0 ? -shortfallKwh : 0;

  /// Share of expected consumption the forecast generation covers, clamped to
  /// 1.0 for the coverage meter.
  double get coverageFraction {
    if (historicalConsumptionKwh <= 0) return 1;
    return (predictedGenerationKwh / historicalConsumptionKwh).clamp(0.0, 1.0);
  }

  /// Largest single-day generation, used to scale the daily chart.
  double get peakDailyKwh => dailyForecast.fold<double>(
        0,
        (max, d) => d.predictedGenerationKwh > max ? d.predictedGenerationKwh : max,
      );
}
