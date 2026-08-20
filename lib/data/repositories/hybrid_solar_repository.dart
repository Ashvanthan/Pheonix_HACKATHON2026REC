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

/// Routes each agent to the real FastAPI backend as its endpoints land, while
/// anything still unimplemented server-side keeps serving mock fixtures.
///
/// Every endpoint this app consumes — the three agents plus the `/dashboard`
/// and `/alerts` rollups — now has a real backend, so no method here delegates
/// to the mock fixture any more. The delegate is kept for one job only: the
/// dashboard's total-failure fallback, so the app's first screen still renders
/// something when the backend is unreachable entirely. This repository remains
/// the seam that let the two sides move independently, one endpoint at a time,
/// without the screens above it ever noticing the difference.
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

  // ── Dashboard: live ─────────────────────────────────────────────────────
  // Served whole by backend/app/api/dashboard.py. The client no longer
  // composes the envelope from several calls: the backend assembles it from
  // the same agent entry points the individual screens use, which is what
  // CLAUDE.md Section 9 specifies and turns four mobile round-trips into one.
  //
  // Per-section degradation still holds — it just happens server-side now. A
  // single agent being down yields `null` for that section and a populated
  // dashboard around it, so the mock fallback below is reached only when the
  // request itself fails and there is no envelope at all.

  @override
  Future<DashboardSummary> fetchDashboard() async {
    try {
      final systemId = await _resolveSystemId();
      final json = await _client.getJson(
        ApiEndpoints.dashboard,
        query: {'system_id': systemId},
      );
      return DashboardSummary.fromJson(json);
    } on Exception {
      // Total failure only: backend unreachable, or no monitored system to
      // ask about. The first screen of the app still renders rather than
      // showing an error page before the user has seen anything.
      return _mock.fetchDashboard();
    }
  }

  // ── Forecast Agent: live ────────────────────────────────────────────────
  // Agent 3 is served by backend/app/api/forecast.py: pvlib physics driven by
  // Open-Meteo's 7-day hourly irradiance, with the consumption baseline
  // derived from the `agent_reports` collection.

  @override
  Future<ForecastResult> fetchSevenDayForecast() async {
    final systemId = await _resolveSystemId();
    final json = await _client.getJson(
      ApiEndpoints.forecast7Day,
      query: {'system_id': systemId},
    );
    return ForecastResult.fromJson(json);
  }

  // ── Advocate Agent: live ─────────────────────────────────────────────────
  // The vision/document pipelines (PaddleOCR) and the ledger/audit/petition
  // endpoints all have real backends now (see backend/app/api/advocate.py).

  @override
  Future<AdvocateResult> fetchCurrentAdvocate() async {
    final systemId = await _resolveSystemId();
    final json = await _client.getJson(
      ApiEndpoints.advocateCurrent,
      query: {'system_id': systemId},
    );
    return AdvocateResult.fromJson(json);
  }

  // ── Alerts: live ────────────────────────────────────────────────────────
  // backend/app/api/alerts.py, reading the cross-agent `alerts` collection.
  // An empty list is a real result (a healthy system raises nothing), so it
  // is returned as-is rather than being treated as a failure worth masking
  // with fixtures.

  @override
  Future<List<Alert>> fetchAlerts() async {
    final systemId = await _resolveSystemId();
    final rows = await _client.getJsonList(
      ApiEndpoints.alerts,
      query: {'system_id': systemId},
    );
    return rows.map(Alert.fromJson).toList(growable: false);
  }

  @override
  Future<AuditSummary> fetchAudit() async {
    final systemId = await _resolveSystemId();
    final json = await _client.getJson(
      ApiEndpoints.advocateAudit,
      query: {'system_id': systemId},
    );
    return AuditSummary.fromJson(json);
  }

  @override
  Future<ExtractionResult> scanMeterPhoto({
    required Uint8List bytes,
    required String filename,
  }) async {
    final json = await _client.postFile(
      ApiEndpoints.advocateScanMeter,
      bytes: bytes,
      filename: filename,
    );
    return ExtractionResult.fromJson(json);
  }

  @override
  Future<ExtractionResult> parseBillDocument({
    required Uint8List bytes,
    required String filename,
  }) async {
    final json = await _client.postFile(
      ApiEndpoints.advocateParseBill,
      bytes: bytes,
      filename: filename,
    );
    return ExtractionResult.fromJson(json);
  }

  @override
  Future<LedgerEntry> commitLedgerEntry({
    required EvidenceKind kind,
    required String periodLabel,
    double? value,
    String? entryId,
    String? consumerAccountNo,
    DateTime? capturedAt,
    String? evidenceUrl,
    double? billedImportKwh,
    double? netBilledKwh,
    double? tariffInr,
    double? sanctionedLoadKw,
  }) async {
    final systemId = await _resolveSystemId();
    final json = await _client.postJson(
      ApiEndpoints.advocateLedgerEntry,
      body: {
        'system_id': systemId,
        'kind': kind.wire,
        'period_label': periodLabel,
        'value': ?value,
        'entry_id': ?entryId,
        if (evidenceUrl != null && kind == EvidenceKind.meterPhoto)
          'meter_photo_url': evidenceUrl,
        if (evidenceUrl != null && kind == EvidenceKind.billDocument)
          'bill_document_url': evidenceUrl,
        'captured_at': ?capturedAt?.toIso8601String(),
        'consumer_account_no': ?consumerAccountNo,
        'billed_import_kwh': ?billedImportKwh,
        'net_billed_kwh': ?netBilledKwh,
        'tariff_inr': ?tariffInr,
        'sanctioned_load_kw': ?sanctionedLoadKw,
      },
    );
    return LedgerEntry.fromJson(json);
  }

  @override
  Future<DisputePetition> generatePetition() async {
    final systemId = await _resolveSystemId();
    final json = await _client.postJson(
      ApiEndpoints.advocatePetition,
      body: {'system_id': systemId},
    );
    return DisputePetition.fromJson(json);
  }

  @override
  Future<DisputePetition> submitPetition(String petitionId) async {
    final systemId = await _resolveSystemId();
    final json = await _client.postJson(
      ApiEndpoints.advocatePetitionSubmit,
      body: {'system_id': systemId, 'petition_id': petitionId},
    );
    return DisputePetition.fromJson(json);
  }

  @override
  Future<DisputePetition> editPetitionPreview(
    String petitionId,
    String previewText,
  ) async {
    final systemId = await _resolveSystemId();
    final json = await _client.postJson(
      ApiEndpoints.advocatePetitionEdit,
      body: {
        'system_id': systemId,
        'petition_id': petitionId,
        'preview_text': previewText,
      },
    );
    return DisputePetition.fromJson(json);
  }
}
