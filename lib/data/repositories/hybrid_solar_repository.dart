import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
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
class HybridSolarRepository implements SolarRepository {
  HybridSolarRepository(this._client, {String? systemId})
      : _fixedSystemId = systemId,
        _mock = MockSolarRepository();

  final ApiClient _client;

  /// Backs every method this repository does not yet forward to a real
  /// endpoint.
  final MockSolarRepository _mock;

  /// Set only in tests or when a caller knows exactly which system to target.
  /// Left null in normal use so the id always comes from the backend itself.
  final String? _fixedSystemId;

  /// Resolved once per repository instance and reused after that.
  ///
  /// The backend's monitored-system registry is loaded from its own data
  /// store at startup (see `scheduler_service.load_monitored_systems`) and is
  /// not something this app controls or can predict — a hardcoded id here
  /// would drift silently the moment that registry changes shape, exactly as
  /// happened when the backend moved from one placeholder system to a set of
  /// real ones loaded from Firestore. Asking the backend which systems it is
  /// actually running removes that whole class of mismatch.
  Future<String>? _systemIdFuture;

  Future<String> _resolveSystemId() {
    if (_fixedSystemId != null) return Future.value(_fixedSystemId);
    return _systemIdFuture ??= _fetchFirstMonitoredSystemId();
  }

  Future<String> _fetchFirstMonitoredSystemId() async {
    final json = await _client.getJson(ApiEndpoints.performanceSystems);
    final ids = (json['system_ids'] as List?)?.whereType<String>().toList() ?? const [];
    if (ids.isEmpty) {
      throw ApiException.malformed(
        'Backend reports no monitored systems (GET ${ApiEndpoints.performanceSystems})',
      );
    }
    return ids.first;
  }

  // ── Performance Agent: live ─────────────────────────────────────────────

  @override
  Future<PerformanceResult> fetchCurrentPerformance() async {
    final systemId = await _resolveSystemId();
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
    final systemId = await _resolveSystemId();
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
