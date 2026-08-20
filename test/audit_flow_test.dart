import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_nexus/data/models/enums.dart';
import 'package:solar_nexus/data/repositories/mock_solar_repository.dart';

/// Exercises the audit chain through the mock repository.
///
/// These run against the same `fromJson` parsers and the same reconciliation
/// rules the live path uses, so they catch a contract drift between the fixture
/// shape and the models before it reaches a screen.
void main() {
  late MockSolarRepository repo;

  setUp(() => repo = MockSolarRepository());

  group('audit summary', () {
    test('parses the fixture ledger and totals agree with the rows', () async {
      final audit = await repo.fetchAudit();

      expect(audit.entries, hasLength(12));
      expect(audit.status, AdvocateStatus.discrepancy);
      expect(audit.underCreditedMonths, greaterThanOrEqualTo(2));

      // The published total must equal the sum of the rows behind it, or a
      // figure shown to a grievance forum would not survive being checked.
      final summed = audit.entries
          .where((e) => e.isUnderCredited)
          .fold<double>(0, (a, e) => a + e.discrepancyKwh);
      expect(audit.totalDiscrepancyKwh, closeTo(summed, 0.05));
    });

    test('is ordered newest first', () async {
      final audit = await repo.fetchAudit();
      for (var i = 1; i < audit.entries.length; i++) {
        expect(
          audit.entries[i - 1].periodStart.isAfter(audit.entries[i].periodStart),
          isTrue,
        );
      }
    });

    test('only flags rows where physics backs the meter', () async {
      final audit = await repo.fetchAudit();
      for (final entry in audit.disputableEntries) {
        expect(entry.anomalyClass, AnomalyClass.discomBillingError);
        expect(entry.expectedYieldKwh, isNotNull);
        // A billing error means the roof produced roughly what was recorded.
        expect(entry.expectedYieldKwh!, greaterThan(entry.meterExportKwh * 0.9));
      }
    });
  });

  group('ingestion', () {
    test('meter scan returns an export reading needing confirmation', () async {
      final result = await repo.scanMeterPhoto(
        bytes: Uint8List(4),
        filename: 'meter.jpg',
      );

      expect(result.kind, EvidenceKind.meterPhoto);
      expect(result.primaryValue, isNotNull);
      expect(result.isLowConfidence, isTrue);
    });

    test('bill parse returns the credited units', () async {
      final result = await repo.parseBillDocument(
        bytes: Uint8List(4),
        filename: 'bill.pdf',
      );

      expect(result.kind, EvidenceKind.billDocument);
      expect(result.creditedKwh, isNotNull);
      expect(result.primaryValue, result.creditedKwh);
    });

    test('a hand-corrected value clears the machine confidence', () async {
      final result = await repo.scanMeterPhoto(
        bytes: Uint8List(4),
        filename: 'meter.jpg',
      );

      final corrected = result.copyWith(primaryValue: 188.0);
      expect(corrected.exportKwh, 188.0);
      expect(corrected.confidence, isNull);
      expect(corrected.isLowConfidence, isFalse);
    });

    test('correcting the import reading leaves export untouched', () async {
      final result = await repo.scanMeterPhoto(
        bytes: Uint8List(4),
        filename: 'meter.jpg',
      );
      final originalExport = result.exportKwh;

      final corrected = result.copyWith(importKwhValue: 512.0);
      expect(corrected.importKwh, 512.0);
      expect(corrected.exportKwh, originalExport);
    });

    test('correcting export leaves a previously corrected import intact',
        () async {
      final result = await repo.scanMeterPhoto(
        bytes: Uint8List(4),
        filename: 'meter.jpg',
      );

      final afterImport = result.copyWith(importKwhValue: 512.0);
      final afterExport = afterImport.copyWith(primaryValue: 140.0);

      expect(afterExport.exportKwh, 140.0);
      expect(afterExport.importKwh, 512.0);
    });
  });

  group('ledger commit', () {
    test('raising the credit to match the meter clears the shortfall', () async {
      final before = await repo.fetchAudit();
      final short = before.entries.firstWhere((e) => e.isUnderCredited);

      await repo.commitLedgerEntry(
        kind: EvidenceKind.billDocument,
        periodLabel: short.periodLabel,
        value: short.meterExportKwh,
      );

      final after = await repo.fetchAudit();
      final row =
          after.entries.firstWhere((e) => e.periodLabel == short.periodLabel);

      expect(row.status, LedgerStatus.matched);
      expect(row.isUnderCredited, isFalse);
      expect(after.underCreditedMonths, before.underCreditedMonths - 1);
      expect(after.recoverableInr, lessThan(before.recoverableInr));
    });

    test('a matched row that loses credit becomes disputable', () async {
      final before = await repo.fetchAudit();
      final matched = before.entries.firstWhere((e) => !e.isUnderCredited);

      await repo.commitLedgerEntry(
        kind: EvidenceKind.billDocument,
        periodLabel: matched.periodLabel,
        value: matched.meterExportKwh - 20,
      );

      final after = await repo.fetchAudit();
      final row =
          after.entries.firstWhere((e) => e.periodLabel == matched.periodLabel);

      expect(row.status, LedgerStatus.underCredited);
      expect(row.anomalyClass, AnomalyClass.discomBillingError);
      expect(row.discrepancyKwh, closeTo(20, 0.05));
    });

    test('a period with only one half of the evidence awaits the other',
        () async {
      await repo.commitLedgerEntry(
        kind: EvidenceKind.meterPhoto,
        periodLabel: 'March 2099',
        value: 140,
      );

      final audit = await repo.fetchAudit();
      final row =
          audit.entries.firstWhere((e) => e.periodLabel == 'March 2099');

      // One reading alone is not a discrepancy — it is an incomplete row, and
      // reporting it as clean or as short would both be wrong.
      expect(row.status, LedgerStatus.awaitingEvidence);
      expect(row.meterExportKwh, 140);
      expect(row.billedCreditKwh, 0);
    });
  });

  group('petition', () {
    test('claims exactly what the disputable rows are short', () async {
      final audit = await repo.fetchAudit();
      final petition = await repo.generatePetition();

      expect(petition.claimedKwh, closeTo(audit.totalDiscrepancyKwh, 0.05));
      expect(petition.periodsCovered, hasLength(audit.underCreditedMonths));
      expect(petition.isSubmitted, isFalse);
      expect(petition.legalBasis, isNotEmpty);
    });

    test('reports an incomplete evidence bundle rather than hiding the gap',
        () async {
      final petition = await repo.generatePetition();

      // Attachments the backend has not collected yet are what the sheet's
      // upload / account-number controls key off, so a petition missing
      // evidence must say so instead of claiming to be complete.
      expect(petition.isComplete, isFalse);

      final missing = petition.attachments.where((a) => !a.isPresent);
      expect(missing, isNotEmpty);
      expect(
        missing.map((a) => a.kind),
        containsAll(['meter_photo', 'account_number']),
      );
    });

    test('submitting marks every disputed cycle as filed', () async {
      final petition = await repo.generatePetition();
      final submitted = await repo.submitPetition(petition.id);

      expect(submitted.isSubmitted, isTrue);

      final audit = await repo.fetchAudit();
      expect(
        audit.entries.where((e) => e.status == LedgerStatus.underCredited),
        isEmpty,
      );
      expect(
        audit.entries.where((e) => e.status == LedgerStatus.disputeFiled),
        isNotEmpty,
      );
    });
  });
}
