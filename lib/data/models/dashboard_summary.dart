import 'advocate_result.dart';
import 'alert.dart';
import 'forecast_result.dart';
import 'json_utils.dart';
import 'performance_result.dart';
import 'solar_system.dart';

/// Response of `GET /api/v1/dashboard` (CLAUDE.md Section 9).
///
/// Section 10 pins the three agent payloads but not the dashboard envelope, so
/// this model composes those exact contracts under agent-named keys and treats
/// every section as optional: a dashboard must still render when one agent has
/// no result yet, which is the normal state on a fresh account.
class DashboardSummary {
  const DashboardSummary({
    this.system,
    this.performance,
    this.forecast,
    this.advocate,
    this.alerts = const [],
    this.currentPowerKw,
    this.todayEnergyKwh,
    this.generatedAt,
  });

  final SolarSystem? system;
  final PerformanceResult? performance;
  final ForecastResult? forecast;
  final AdvocateResult? advocate;
  final List<Alert> alerts;

  /// Instantaneous output in kW, when the backend includes live telemetry.
  final double? currentPowerKw;

  /// Energy generated so far today in kWh.
  final double? todayEnergyKwh;

  final DateTime? generatedAt;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    final performanceJson = json['performance'];
    final forecastJson = json['forecast'];
    final advocateJson = json['advocate'];
    final systemJson = json['system'] ?? json['solar_system'];

    return DashboardSummary(
      system: systemJson == null ? null : SolarSystem.fromJson(asMap(systemJson)),
      performance: performanceJson == null
          ? null
          : PerformanceResult.fromJson(asMap(performanceJson)),
      forecast: forecastJson == null
          ? null
          : ForecastResult.fromJson(asMap(forecastJson)),
      advocate: advocateJson == null
          ? null
          : AdvocateResult.fromJson(asMap(advocateJson)),
      alerts: asMapList(json['alerts']).map(Alert.fromJson).toList(growable: false),
      currentPowerKw: asDoubleOrNull(json['current_power_kw']),
      todayEnergyKwh: asDoubleOrNull(json['today_energy_kwh']),
      generatedAt: asDateTimeOrNull(json['generated_at'] ?? json['timestamp']),
    );
  }

  /// Alerts worth interrupting the user for, newest first.
  List<Alert> get unreadAlerts =>
      alerts.where((a) => !a.isRead).toList(growable: false);
}
