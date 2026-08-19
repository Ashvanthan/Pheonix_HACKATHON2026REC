import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../models/advocate_result.dart';
import '../models/alert.dart';
import '../models/dashboard_summary.dart';
import '../models/forecast_result.dart';
import '../models/performance_result.dart';
import 'solar_repository.dart';

/// Live implementation, backed by FastAPI.
///
/// Each method is a thin mapping from a Section 9 endpoint to a Section 10
/// model. Any logic beyond parsing would duplicate backend responsibility, so
/// there deliberately isn't any.
class ApiSolarRepository implements SolarRepository {
  const ApiSolarRepository(this._client);

  final ApiClient _client;

  @override
  Future<DashboardSummary> fetchDashboard() async {
    final json = await _client.getJson(ApiEndpoints.dashboard);
    return DashboardSummary.fromJson(json);
  }

  @override
  Future<PerformanceResult> fetchCurrentPerformance() async {
    final json = await _client.getJson(ApiEndpoints.performanceCurrent);
    return PerformanceResult.fromJson(json);
  }

  @override
  Future<List<PerformanceHistoryPoint>> fetchPerformanceHistory({
    int days = 14,
  }) async {
    final rows = await _client.getJsonList(
      ApiEndpoints.performanceHistory,
      query: {'days': days},
    );
    return rows.map(PerformanceHistoryPoint.fromJson).toList(growable: false);
  }

  @override
  Future<ForecastResult> fetchSevenDayForecast() async {
    final json = await _client.getJson(ApiEndpoints.forecast7Day);
    return ForecastResult.fromJson(json);
  }

  @override
  Future<AdvocateResult> fetchCurrentAdvocate() async {
    final json = await _client.getJson(ApiEndpoints.advocateCurrent);
    return AdvocateResult.fromJson(json);
  }

  @override
  Future<List<Alert>> fetchAlerts() async {
    final rows = await _client.getJsonList(ApiEndpoints.alerts);
    return rows.map(Alert.fromJson).toList(growable: false);
  }
}
