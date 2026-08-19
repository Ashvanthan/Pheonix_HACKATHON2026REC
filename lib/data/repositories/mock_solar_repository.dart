import '../../core/config/app_config.dart';
import '../mock/mock_fixtures.dart';
import '../models/advocate_result.dart';
import '../models/alert.dart';
import '../models/dashboard_summary.dart';
import '../models/forecast_result.dart';
import '../models/performance_result.dart';
import 'solar_repository.dart';

/// Mock implementation for `APP_MODE=mock` (CLAUDE.md Section 17).
///
/// It runs fixture JSON through the production `fromJson` parsers, so the whole
/// app can be finished before the backend exists and switching to
/// [ApiSolarRepository] needs no screen changes.
class MockSolarRepository implements SolarRepository {
  const MockSolarRepository();

  /// Mirrors real network latency so loading states are visible in development
  /// instead of resolving in the same frame.
  Future<void> get _latency =>
      Future<void>.delayed(const Duration(milliseconds: AppConfig.mockLatencyMs));

  @override
  Future<DashboardSummary> fetchDashboard() async {
    await _latency;
    return DashboardSummary.fromJson(MockFixtures.dashboard());
  }

  @override
  Future<PerformanceResult> fetchCurrentPerformance() async {
    await _latency;
    return PerformanceResult.fromJson(MockFixtures.performanceCurrent());
  }

  @override
  Future<List<PerformanceHistoryPoint>> fetchPerformanceHistory({
    int days = 14,
  }) async {
    await _latency;
    final rows = MockFixtures.performanceHistory();
    final trimmed = rows.length > days ? rows.sublist(rows.length - days) : rows;
    return trimmed.map(PerformanceHistoryPoint.fromJson).toList(growable: false);
  }

  @override
  Future<ForecastResult> fetchSevenDayForecast() async {
    await _latency;
    return ForecastResult.fromJson(MockFixtures.forecast7Day());
  }

  @override
  Future<AdvocateResult> fetchCurrentAdvocate() async {
    await _latency;
    return AdvocateResult.fromJson(MockFixtures.advocateCurrent());
  }

  @override
  Future<List<Alert>> fetchAlerts() async {
    await _latency;
    return MockFixtures.alerts().map(Alert.fromJson).toList(growable: false);
  }
}
