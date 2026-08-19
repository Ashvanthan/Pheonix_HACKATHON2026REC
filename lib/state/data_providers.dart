import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/advocate_result.dart';
import '../data/models/alert.dart';
import '../data/models/dashboard_summary.dart';
import '../data/models/forecast_result.dart';
import '../data/models/performance_result.dart';
import 'app_providers.dart';

/// One provider per endpoint from CLAUDE.md Section 9.
///
/// They are `autoDispose` so leaving a screen releases its data and returning
/// re-fetches — appropriate for readings that go stale in minutes. `refresh()`
/// on any of these is what pull-to-refresh and the retry button call.

final dashboardProvider =
    FutureProvider.autoDispose<DashboardSummary>((ref) async {
  return ref.watch(solarRepositoryProvider).fetchDashboard();
});

final currentPerformanceProvider =
    FutureProvider.autoDispose<PerformanceResult>((ref) async {
  return ref.watch(solarRepositoryProvider).fetchCurrentPerformance();
});

final performanceHistoryProvider =
    FutureProvider.autoDispose<List<PerformanceHistoryPoint>>((ref) async {
  return ref.watch(solarRepositoryProvider).fetchPerformanceHistory();
});

final forecastProvider =
    FutureProvider.autoDispose<ForecastResult>((ref) async {
  return ref.watch(solarRepositoryProvider).fetchSevenDayForecast();
});

final advocateProvider =
    FutureProvider.autoDispose<AdvocateResult>((ref) async {
  return ref.watch(solarRepositoryProvider).fetchCurrentAdvocate();
});

final alertsProvider = FutureProvider.autoDispose<List<Alert>>((ref) async {
  return ref.watch(solarRepositoryProvider).fetchAlerts();
});

/// Count of unread alerts, for the navigation badge. Derived from the alerts
/// feed rather than fetched separately so the badge can never disagree with the
/// list behind it.
final unreadAlertCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(alertsProvider).maybeWhen(
        data: (alerts) => alerts.where((a) => !a.isRead).length,
        orElse: () => 0,
      );
});
