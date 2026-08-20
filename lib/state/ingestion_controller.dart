import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models/enums.dart';
import '../data/models/extraction_result.dart';
import 'app_providers.dart';
import 'data_providers.dart';

/// Where a submission has got to.
///
/// [extracted] is a distinct stage rather than a success terminal because the
/// machine's reading is a proposal: nothing reaches the ledger until the user
/// has looked at the digits and confirmed them.
enum IngestionStage { idle, uploading, extracted, committing, committed, failed }

class IngestionState {
  const IngestionState({
    this.stage = IngestionStage.idle,
    this.kind = EvidenceKind.meterPhoto,
    this.result,
    this.error,
    this.previewBytes,
    this.filename,
    this.periodLabel,
  });

  final IngestionStage stage;
  final EvidenceKind kind;

  /// What the pipeline read, once it has returned.
  final ExtractionResult? result;

  final Object? error;

  /// The submitted image, kept for on-screen preview beside the extracted
  /// figure — the user checks the number against the photo, so both must be
  /// visible at once.
  final Uint8List? previewBytes;

  final String? filename;

  /// The billing cycle this evidence belongs to.
  final String? periodLabel;

  bool get isBusy =>
      stage == IngestionStage.uploading || stage == IngestionStage.committing;

  IngestionState copyWith({
    IngestionStage? stage,
    EvidenceKind? kind,
    ExtractionResult? result,
    Object? error,
    Uint8List? previewBytes,
    String? filename,
    String? periodLabel,
    bool clearError = false,
  }) {
    return IngestionState(
      stage: stage ?? this.stage,
      kind: kind ?? this.kind,
      result: result ?? this.result,
      error: clearError ? null : (error ?? this.error),
      previewBytes: previewBytes ?? this.previewBytes,
      filename: filename ?? this.filename,
      periodLabel: periodLabel ?? this.periodLabel,
    );
  }
}

/// Drives one ingestion attempt from submission to ledger commit.
///
/// Kept out of the widgets so the same flow serves the camera path and the file
/// path, and so a screen rebuild mid-upload cannot restart the request.
class IngestionController extends StateNotifier<IngestionState> {
  IngestionController(this._ref, EvidenceKind kind)
      : super(IngestionState(kind: kind));

  final Ref _ref;

  /// Sends bytes to the pipeline and holds whatever it read.
  Future<void> submit({
    required Uint8List bytes,
    required String filename,
  }) async {
    state = state.copyWith(
      stage: IngestionStage.uploading,
      previewBytes: bytes,
      filename: filename,
      clearError: true,
    );

    try {
      final repo = _ref.read(solarRepositoryProvider);
      final result = state.kind == EvidenceKind.meterPhoto
          ? await repo.scanMeterPhoto(bytes: bytes, filename: filename)
          : await repo.parseBillDocument(bytes: bytes, filename: filename);

      if (!mounted) return;
      state = state.copyWith(
        stage: IngestionStage.extracted,
        result: result,
        periodLabel: result.periodLabel ?? state.periodLabel,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      state = state.copyWith(stage: IngestionStage.failed, error: e);
    }
  }

  /// Replaces the machine's reading with one the user typed.
  void correctValue(double value) {
    final current = state.result;
    if (current == null) return;
    state = state.copyWith(result: current.copyWith(primaryValue: value));
  }

  /// Replaces the machine's import-register reading with one the user typed.
  ///
  /// Separate from [correctValue] because a bi-directional meter shows export
  /// and import as two independent digit groups — correcting one must never
  /// touch the other.
  void correctImportValue(double value) {
    final current = state.result;
    if (current == null) return;
    state = state.copyWith(result: current.copyWith(importKwhValue: value));
  }

  void setPeriodLabel(String label) {
    state = state.copyWith(periodLabel: label);
  }

  /// Writes the confirmed figure to the ledger and refreshes the audit behind
  /// it, so the ledger the user returns to already includes this row.
  Future<bool> commit() async {
    final result = state.result;
    final value = result?.primaryValue;
    final period = state.periodLabel;

    if (result == null || value == null || period == null || period.isEmpty) {
      return false;
    }

    state = state.copyWith(stage: IngestionStage.committing, clearError: true);

    try {
      await _ref.read(solarRepositoryProvider).commitLedgerEntry(
            kind: state.kind,
            periodLabel: period,
            value: value,
            consumerAccountNo: result.consumerAccountNo,
            capturedAt: result.capturedAt,
            evidenceUrl: result.previewUrl,
            // The rest of what the bill said. Forwarded rather than dropped
            // because the amount payable cannot be computed without the import
            // reading and the bill's own per-unit rate — and a rate guessed
            // from a default would reproduce a bill the DISCOM never issued.
            billedImportKwh: result.billedImportKwh,
            netBilledKwh: result.netBilledKwh,
            tariffInr: result.tariffInr,
          );

      _ref.invalidate(auditProvider);
      // A new reading can change whether a petition is warranted, so any draft
      // built from the previous ledger is no longer valid.
      _ref.invalidate(petitionProvider);

      if (!mounted) return true;
      state = state.copyWith(stage: IngestionStage.committed);
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      state = state.copyWith(stage: IngestionStage.failed, error: e);
      return false;
    }
  }

  /// Returns to the capture prompt, discarding the current attempt.
  void reset() {
    state = IngestionState(kind: state.kind);
  }
}

/// One controller per pathway, so a half-finished meter scan is not clobbered by
/// switching to the bill tab and back.
final ingestionControllerProvider = StateNotifierProvider.autoDispose
    .family<IngestionController, IngestionState, EvidenceKind>((ref, kind) {
  return IngestionController(ref, kind);
});
