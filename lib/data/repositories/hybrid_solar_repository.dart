import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../models/advocate_result.dart';
import '../models/alert.dart';
import '../models/audit_summary.dart';
import '../models/dashboard_summary.dart';
import '../models/dispute_petition.dart';
import '../models/enums.dart';
import '../models/extraction_result.dart';
import '../models/forecast_result.dart';
import '../models/ledger_entry.dart';
import '../models/performance_result.dart';
import 'mock_solar_repository.dart';
import 'solar_repository.dart';

/// Routes the Performance Agent to the real FastAPI backend while every other
/// agent keeps serving mock fixtures.
///
/// Only Agent 1 has a working backend right now — Forecast, Advocate and the
/// Dashboard/Alerts rollups have no server-side implementation yet, so
/// pointing them at FastAPI would just trade a realistic mock for a 404. This
/// repository is the seam that lets the two move independently: as each
/// remaining agent gets a real endpoint, its methods move from the mock
/// delegate to a direct API call, one at a time, without the screens above
/// this layer ever noticing the difference.
///
/// [systemId] must match a system the backend's scheduler actually monitors
/// (see `backend/app/services/scheduler_service.py::MONITORED_SYSTEMS`) — the
/// live performance endpoints are keyed by it and return 404 for anything
/// else.
class HybridSolarRepository implements SolarRepository {
  HybridSolarRepository(this._client, {this.systemId = 'sys_7c21'})
      : _mock = MockSolarRepository();

  final ApiClient _client;
  final String systemId;

  /// Backs every method this repository does not yet forward to a real
  /// endpoint.
  final MockSolarRepository _mock;

  // ── Performance Agent: live ─────────────────────────────────────────────

  @override
  Future<PerformanceResult> fetchCurrentPerformance() async {
    final json = await _client.getJson(
      ApiEndpoints.performanceCurrent,
      query: {'system_id': systemId},
    );
    return PerformanceResult.fromJson(json);
  }

  @override
  Future<List<PerformanceHistoryPoint>> fetchPerformanceHistory({
    int days = 14,
  }) async {
    final rows = await _client.getJsonList(
      ApiEndpoints.performanceHistory,
      query: {'system_id': systemId, 'limit': days * 48},
    );
    return rows.map(PerformanceHistoryPoint.fromJson).toList(growable: false);
  }

  // ── Everything else: still mock ─────────────────────────────────────────
  // The dashboard's bundled performance figure stays on the mock fixture too:
  // /api/v1/dashboard does not exist server-side, and half-live/half-mock data
  // inside one screen would be more confusing than a screen that is
  // consistently one or the other.

  @override
  Future<DashboardSummary> fetchDashboard() => _mock.fetchDashboard();

  @override
  Future<ForecastResult> fetchSevenDayForecast() => _mock.fetchSevenDayForecast();

  @override
  Future<AdvocateResult> fetchCurrentAdvocate() => _mock.fetchCurrentAdvocate();

  @override
  Future<List<Alert>> fetchAlerts() => _mock.fetchAlerts();

  @override
  Future<AuditSummary> fetchAudit() => _mock.fetchAudit();

  @override
  Future<ExtractionResult> scanMeterPhoto({
    required Uint8List bytes,
    required String filename,
  }) =>
      _mock.scanMeterPhoto(bytes: bytes, filename: filename);

  @override
  Future<ExtractionResult> parseBillDocument({
    required Uint8List bytes,
    required String filename,
  }) =>
      _mock.parseBillDocument(bytes: bytes, filename: filename);

  @override
  Future<LedgerEntry> commitLedgerEntry({
    required EvidenceKind kind,
    required String periodLabel,
    required double value,
    String? entryId,
  }) =>
      _mock.commitLedgerEntry(
        kind: kind,
        periodLabel: periodLabel,
        value: value,
        entryId: entryId,
      );

  @override
  Future<DisputePetition> generatePetition() => _mock.generatePetition();

  @override
  Future<DisputePetition> submitPetition(String petitionId) =>
      _mock.submitPetition(petitionId);
}
