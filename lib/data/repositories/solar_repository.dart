import '../models/advocate_result.dart';
import '../models/alert.dart';
import '../models/dashboard_summary.dart';
import '../models/forecast_result.dart';
import '../models/performance_result.dart';

/// The data contract the UI depends on.
///
/// Screens are written against this interface, so the mock and live
/// implementations are interchangeable and Section 21's "switch to real FastAPI
/// by changing API_BASE_URL only" holds. Every method throws [ApiException] on
/// failure and never returns a partially-parsed object.
abstract class SolarRepository {
  Future<DashboardSummary> fetchDashboard();

  Future<PerformanceResult> fetchCurrentPerformance();

  Future<List<PerformanceHistoryPoint>> fetchPerformanceHistory({int days = 14});

  Future<ForecastResult> fetchSevenDayForecast();

  Future<AdvocateResult> fetchCurrentAdvocate();

  Future<List<Alert>> fetchAlerts();
}
