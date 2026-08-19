import 'dart:typed_data';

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

  // ── Forensic billing audit ─────────────────────────────────────────────

  /// The rolling audit position and its 12-month ledger.
  Future<AuditSummary> fetchAudit();

  /// Uploads a net-meter photograph and returns what the vision pipeline read.
  ///
  /// Bytes rather than a path, so the same call serves a camera capture on
  /// mobile and a file picked in a browser, where no filesystem path exists.
  Future<ExtractionResult> scanMeterPhoto({
    required Uint8List bytes,
    required String filename,
  });

  /// Uploads a DISCOM bill (PDF or scan) and returns the parsed line items.
  Future<ExtractionResult> parseBillDocument({
    required Uint8List bytes,
    required String filename,
  });

  /// Commits a confirmed reading — corrected by the user if necessary — to the
  /// ledger, returning the resulting row.
  Future<LedgerEntry> commitLedgerEntry({
    required EvidenceKind kind,
    required String periodLabel,
    required double value,
    String? entryId,
  });

  /// Generates a CGRF petition covering the currently disputable cycles.
  Future<DisputePetition> generatePetition();

  /// Marks a generated petition as filed with the forum.
  Future<DisputePetition> submitPetition(String petitionId);
}
