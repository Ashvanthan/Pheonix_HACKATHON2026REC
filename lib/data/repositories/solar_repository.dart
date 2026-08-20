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
  ///
  /// [consumerAccountNo], [capturedAt] and [evidenceUrl] carry the rest of
  /// what a successful scan produced (see [ExtractionResult]) so the ledger
  /// row — and anything derived from it, like a CGRF petition's attachment
  /// checklist — can be built from real evidence instead of only the
  /// confirmed number. [evidenceUrl] is generic over both photo and document
  /// evidence; the implementation maps it onto the backend's
  /// `meter_photo_url` or `bill_document_url` field based on [kind].
  ///
  /// [value] is nullable so a consumer-account-number-only commit — attaching
  /// [consumerAccountNo] to a cycle without a new meter/bill reading, as the
  /// petition sheet's "Consumer account number" attachment row does — does
  /// not require fabricating a reading. At least one of [value] or
  /// [consumerAccountNo] must be supplied.
  ///
  /// [billedImportKwh], [netBilledKwh], [tariffInr] and [sanctionedLoadKw] are
  /// the bill's own figures, forwarded from the same [ExtractionResult]. They
  /// are what lets the backend compute the cycle's amount payable — without an
  /// import reading there is no net-metering sum to do, so a cycle committed
  /// from a meter photo alone simply carries no breakdown rather than a
  /// guessed one.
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
  });

  /// Generates a CGRF petition covering the currently disputable cycles.
  Future<DisputePetition> generatePetition();

  /// Marks a generated petition as filed with the forum.
  Future<DisputePetition> submitPetition(String petitionId);

  /// Persists a user's in-place rewrite of a petition's [DisputePetition.previewText],
  /// replacing the auto-generated version.
  ///
  /// Returns the updated petition so the caller can update its local state
  /// directly instead of invalidating [petitionProvider] — a fresh
  /// `generatePetition()` call would otherwise regenerate a brand-new
  /// petition and silently overwrite the user's edit.
  Future<DisputePetition> editPetitionPreview(String petitionId, String previewText);
}
