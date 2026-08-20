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

  @override
  Future<AuditSummary> fetchAudit() async {
    final json = await _client.getJson(ApiEndpoints.advocateAudit);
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
    // The pipeline knows what it was given, but pinning the kind here means a
    // response that omits the field still parses into the right shape.
    return ExtractionResult.fromJson({
      'kind': EvidenceKind.meterPhoto.wire,
      ...json,
    });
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
    return ExtractionResult.fromJson({
      'kind': EvidenceKind.billDocument.wire,
      ...json,
    });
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
    final json = await _client.postJson(
      ApiEndpoints.advocateLedgerEntry,
      body: {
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
    final json = await _client.postJson(ApiEndpoints.advocatePetition);
    return DisputePetition.fromJson(json);
  }

  @override
  Future<DisputePetition> submitPetition(String petitionId) async {
    final json = await _client.postJson(
      ApiEndpoints.advocatePetitionSubmit,
      body: {'petition_id': petitionId},
    );
    return DisputePetition.fromJson(json);
  }

  @override
  Future<DisputePetition> editPetitionPreview(
    String petitionId,
    String previewText,
  ) async {
    final json = await _client.postJson(
      ApiEndpoints.advocatePetitionEdit,
      body: {'petition_id': petitionId, 'preview_text': previewText},
    );
    return DisputePetition.fromJson(json);
  }
}
