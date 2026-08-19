import 'dart:typed_data';

import '../../core/config/app_config.dart';
import '../mock/mock_fixtures.dart';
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

/// Mock implementation for `APP_MODE=mock` (CLAUDE.md Section 17).
///
/// It runs fixture JSON through the production `fromJson` parsers, so the whole
/// app can be finished before the backend exists and switching to
/// [ApiSolarRepository] needs no screen changes.
class MockSolarRepository implements SolarRepository {
  MockSolarRepository();

  /// Mirrors real network latency so loading states are visible in development
  /// instead of resolving in the same frame.
  Future<void> get _latency =>
      Future<void>.delayed(const Duration(milliseconds: AppConfig.mockLatencyMs));

  /// Ingestion and petition state for the session.
  ///
  /// The audit is held rather than regenerated so a reading committed during a
  /// demo is still there on the next screen — without this, the ingestion flow
  /// would appear to succeed and then silently lose the entry.
  Map<String, dynamic>? _audit;
  Map<String, dynamic>? _petition;

  Map<String, dynamic> get _auditState => _audit ??= MockFixtures.audit();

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

  @override
  Future<AuditSummary> fetchAudit() async {
    await _latency;
    return AuditSummary.fromJson(_auditState);
  }

  @override
  Future<ExtractionResult> scanMeterPhoto({
    required Uint8List bytes,
    required String filename,
  }) async {
    // Vision inference is slower than a JSON read, and the capture screen's
    // progress copy only makes sense if the wait is real.
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    return ExtractionResult.fromJson(MockFixtures.meterExtraction());
  }

  @override
  Future<ExtractionResult> parseBillDocument({
    required Uint8List bytes,
    required String filename,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    return ExtractionResult.fromJson(MockFixtures.billExtraction());
  }

  @override
  Future<LedgerEntry> commitLedgerEntry({
    required EvidenceKind kind,
    required String periodLabel,
    required double value,
    String? entryId,
  }) async {
    await _latency;

    final entries =
        (_auditState['entries'] as List).cast<Map<String, dynamic>>();

    final index = entries.indexWhere((e) => e['period_label'] == periodLabel);
    final field = kind == EvidenceKind.meterPhoto
        ? 'meter_export_kwh'
        : 'billed_credit_kwh';

    late Map<String, dynamic> row;
    if (index >= 0) {
      row = Map<String, dynamic>.from(entries[index]);
      row[field] = value;
      entries[index] = row;
    } else {
      // A period the ledger has not seen yet: the other half of the evidence is
      // still missing, so the row opens as awaiting rather than as matched.
      row = {
        'id': 'ledger_${DateTime.now().millisecondsSinceEpoch}',
        'period_start': DateTime.now().toIso8601String(),
        'period_label': periodLabel,
        'meter_export_kwh': 0.0,
        'billed_credit_kwh': 0.0,
        'expected_yield_kwh': null,
        'tariff_inr': 6.5,
        'status': 'AWAITING_EVIDENCE',
        'anomaly_class': 'NONE',
        field: value,
      };
      entries.add(row);
    }

    _reconcile(row);
    _recomputeTotals();
    return LedgerEntry.fromJson(row);
  }

  /// Re-derives one row's verdict after a reading changes.
  ///
  /// Mirrors what the backend's forensic engine does, so the mock ledger stays
  /// internally consistent instead of showing a stale status beside a new
  /// number.
  void _reconcile(Map<String, dynamic> row) {
    final meter = (row['meter_export_kwh'] as num?)?.toDouble() ?? 0;
    final billed = (row['billed_credit_kwh'] as num?)?.toDouble() ?? 0;

    if (meter <= 0 || billed <= 0) {
      row['status'] = 'AWAITING_EVIDENCE';
      row['anomaly_class'] = 'NONE';
      return;
    }

    if (meter - billed > 0.05) {
      row['status'] = 'UNDER_CREDITED';
      row['anomaly_class'] = 'DISCOM_BILLING_ERROR';
    } else {
      row['status'] = 'MATCHED';
      row['anomaly_class'] = 'NONE';
    }
  }

  void _recomputeTotals() {
    final entries =
        (_auditState['entries'] as List).cast<Map<String, dynamic>>();

    final under = entries.where((r) => r['status'] == 'UNDER_CREDITED');
    final kwh = under.fold<double>(
      0,
      (s, r) =>
          s +
          ((r['meter_export_kwh'] as num).toDouble() -
              (r['billed_credit_kwh'] as num).toDouble()),
    );

    _auditState['total_discrepancy_kwh'] =
        double.parse(kwh.toStringAsFixed(1));
    _auditState['recoverable_inr'] = double.parse((kwh * 6.5).toStringAsFixed(2));
    _auditState['under_credited_months'] = under.length;
    _auditState['dispute_ready'] = under.length >= 2;
    _auditState['status'] = under.isEmpty ? 'verified' : 'discrepancy';
    _auditState['latest_anomaly_class'] =
        under.isEmpty ? 'NONE' : 'DISCOM_BILLING_ERROR';
  }

  @override
  Future<DisputePetition> generatePetition() async {
    // Assembling and rendering a PDF is the slowest thing the backend does.
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    _petition ??= MockFixtures.petition();
    return DisputePetition.fromJson(_petition!);
  }

  @override
  Future<DisputePetition> submitPetition(String petitionId) async {
    await _latency;
    final petition = _petition ??= MockFixtures.petition();
    petition['submitted_at'] = DateTime.now().toIso8601String();

    final entries =
        (_auditState['entries'] as List).cast<Map<String, dynamic>>();
    for (final row in entries) {
      if (row['status'] == 'UNDER_CREDITED') {
        row['status'] = 'DISPUTE_FILED';
      }
    }

    return DisputePetition.fromJson(petition);
  }
}
