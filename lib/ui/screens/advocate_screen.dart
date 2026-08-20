import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/status_style.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/audit_summary.dart';
import '../../data/models/enums.dart';
import '../../data/models/ledger_entry.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/data_providers.dart';
import '../widgets/async_states.dart';
import '../widgets/dual_rail.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/stat_tile.dart';
import '../widgets/status_chip.dart';
import '../widgets/surface_card.dart';
import 'ingestion_sheet.dart';
import 'petition_sheet.dart';

/// Agent 2's screen: the forensic billing audit.
///
/// The order is the order of the argument. What you are owed, then the twelve
/// months that prove it, then the classification that says whose fault it is,
/// then the filing. A user should be able to hand this screen to a utility desk
/// and have it make the case without them narrating it.
class AdvocateScreen extends ConsumerWidget {
  const AdvocateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(auditProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.amber,
          backgroundColor: AppColors.panel,
          onRefresh: () => ref.refresh(auditProvider.future),
          child: async.when(
            loading: () => const LoadingView(),
            error: (error, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.7,
                  child: ErrorView(
                    error: error,
                    onRetry: () => ref.invalidate(auditProvider),
                  ),
                ),
              ],
            ),
            data: (audit) => audit.isEmpty
                ? _EmptyAudit(l10n: l10n)
                : _AuditBody(audit: audit, l10n: l10n),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => IngestionSheet.show(context),
        backgroundColor: AppColors.amber,
        foregroundColor: AppColors.onAmber,
        icon: const Icon(Icons.add_a_photo_rounded, size: 20),
        label: Text(l10n.auditAddEvidence, style: AppText.button),
      ),
    );
  }
}

class _EmptyAudit extends StatelessWidget {
  const _EmptyAudit({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: EmptyView(
            icon: Icons.document_scanner_rounded,
            title: l10n.auditEmpty,
            message: l10n.auditEmptyBody,
            actionLabel: l10n.auditAddEvidence,
            onAction: () => IngestionSheet.show(context),
          ),
        ),
      ],
    );
  }
}

class _AuditBody extends ConsumerWidget {
  const _AuditBody({required this.audit, required this.l10n});

  final AuditSummary audit;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.lg,
        AppSpace.page,
        // Clear the floating action button.
        AppSpace.xxxl * 2,
      ),
      children: [
        ContentColumn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(
                title: l10n.auditTitle,
                subtitle: l10n.auditSubtitle,
              ),
              const SizedBox(height: AppSpace.md),
              _SystemLine(audit: audit, l10n: l10n),
              const SizedBox(height: AppSpace.xl),

              _RecoverableCard(audit: audit, l10n: l10n),
              const SizedBox(height: AppSpace.lg),

              if (audit.latest != null) ...[
                _LatestCycleCard(entry: audit.latest!, audit: audit, l10n: l10n),
                const SizedBox(height: AppSpace.lg),

                // What the DISCOM is actually asking for this cycle, above the
                // argument about what it got wrong — a user opening this screen
                // with a bill in hand should find their own bill's arithmetic
                // first, and be able to check it line by line.
                _BillBreakdownCard(entry: audit.latest!, l10n: l10n),
                const SizedBox(height: AppSpace.lg),
              ],

              // The verdict on responsibility. Placed before the filing control
              // because it is what decides whether filing is the right move at
              // all.
              if (audit.latestAnomalyClass != AnomalyClass.none &&
                  audit.latestAnomalyClass != AnomalyClass.unknown) ...[
                _AnomalyCard(value: audit.latestAnomalyClass, l10n: l10n),
                const SizedBox(height: AppSpace.lg),
              ],

              _DisputeCard(audit: audit, l10n: l10n),
              const SizedBox(height: AppSpace.xxl),

              SectionHeader(label: l10n.auditLedgerTitle),
              _LedgerCard(audit: audit, l10n: l10n),
            ],
          ),
        ),
      ],
    );
  }
}

/// "5 kW rooftop solar · TANGEDCO · Active audit".
class _SystemLine extends StatelessWidget {
  const _SystemLine({required this.audit, required this.l10n});

  final AuditSummary audit;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    if (audit.capacityKw == null && audit.discomName == null) {
      return const SizedBox.shrink();
    }

    return Row(
      children: [
        const Icon(Icons.verified_user_rounded,
            size: 14, color: AppColors.textMuted),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Text(
            l10n.auditSystemLine(
              Fmt.kw(audit.capacityKw ?? 0),
              audit.discomName ?? '—',
            ),
            style: AppText.caption,
            maxLines: 2,
          ),
        ),
      ],
    );
  }
}

/// The headline figure: everything the audit says is owed.
class _RecoverableCard extends StatelessWidget {
  const _RecoverableCard({required this.audit, required this.l10n});

  final AuditSummary audit;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forAdvocate(audit.status);
    final healthLabel = audit.disputeReady
        ? l10n.auditHealthDisputeReady
        : audit.underCreditedMonths > 0
            ? l10n.auditHealthLogged
            : l10n.auditHealthBalanced;

    return SurfaceCard(
      borderColor: style.border,
      backgroundColor: style.color.withValues(alpha: 0.06),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.auditRecoverable.toUpperCase(),
                  style: AppText.label,
                ),
              ),
              StatusChip(label: healthLabel, style: style),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            Fmt.inr(audit.recoverableInr),
            style: AppText.hero.copyWith(
              fontSize: 46,
              color: audit.recoverableInr > 0 ? style.color : AppColors.teal,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            '${Fmt.kwh(audit.totalDiscrepancyKwh)} ${l10n.unitKwh} · '
            '${l10n.auditMonthsShort(audit.underCreditedMonths)}',
            style: AppText.body,
          ),
          const SizedBox(height: AppSpace.xs),
          Text(l10n.auditRecoverableHint, style: AppText.caption),
        ],
      ),
    );
  }
}

/// Last month's two readings, side by side with the physics expectation.
class _LatestCycleCard extends StatelessWidget {
  const _LatestCycleCard({
    required this.entry,
    required this.audit,
    required this.l10n,
  });

  final LedgerEntry entry;
  final AuditSummary audit;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.periodLabel.toUpperCase(),
                  style: AppText.label,
                ),
              ),
              StatusChip(
                label: l10n.ledgerStatusLabel(entry.status),
                style: StatusStyle.forLedger(entry.status),
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          StatGrid(
            minTileWidth: 130,
            children: [
              StatTile(
                label: l10n.auditMeterExport,
                value: Fmt.kwh(entry.meterExportKwh),
                unit: l10n.unitKwh,
                icon: Icons.speed_rounded,
                valueColor: AppColors.amber,
              ),
              StatTile(
                label: l10n.auditBilledCredit,
                value: Fmt.kwh(entry.billedCreditKwh),
                unit: l10n.unitKwh,
                icon: Icons.receipt_long_rounded,
              ),
              if (entry.expectedYieldKwh != null)
                StatTile(
                  label: l10n.auditExpectedYield,
                  value: Fmt.kwh(entry.expectedYieldKwh!),
                  unit: l10n.unitKwh,
                  icon: Icons.wb_sunny_rounded,
                ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          DualRail(
            meterValue: entry.meterExportKwh,
            billedValue: entry.billedCreditKwh,
            scaleMax: _scaleMax,
            height: 11,
          ),
          const SizedBox(height: AppSpace.md),
          DualRailLegend(
            meterLabel: l10n.auditChartLegendMeter,
            billedLabel: l10n.auditChartLegendBilled,
          ),
        ],
      ),
    );
  }

  /// The card's rails share the ledger's scale, so the bar lengths here mean
  /// the same thing as the bar lengths in the table below.
  double get _scaleMax {
    final values = audit.entries
        .expand((e) => [e.meterExportKwh, e.billedCreditKwh, e.expectedYieldKwh ?? 0]);
    final max = values.fold<double>(0, (a, b) => b > a ? b : a);
    return max <= 0 ? 1 : max;
  }
}

/// The DISCOM's own four-step arithmetic for this cycle, line by line.
///
///   Net Billed Units = max(0, Import − Credited Export)
///   Energy Charge    = Net Billed Units × rate
///   Fixed Charges    = sanctioned load × rate/kW
///   Total            = Energy + Fixed
///
/// The lines are shown in that order so the user can follow the sum down the
/// card against the paper bill in their hand. Every figure comes from the
/// backend; the app never sums them itself, so what is on screen always matches
/// the server's record.
///
/// Under-credited units sit BELOW the total, in their own visually distinct
/// note. That separation is the point: the shortfall is a claim being made
/// against the utility, not a deduction from what is owed today.
class _BillBreakdownCard extends StatelessWidget {
  const _BillBreakdownCard({required this.entry, required this.l10n});

  final LedgerEntry entry;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    if (!entry.hasBillBreakdown) {
      return SurfaceCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.request_quote_rounded,
                size: 20, color: AppColors.textMuted),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.billUnavailable, style: AppText.bodyStrong),
                  const SizedBox(height: AppSpace.xs),
                  Text(l10n.billUnavailableBody, style: AppText.body),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l10n.billTitle.toUpperCase(), style: AppText.label),
              ),
              Text(entry.periodLabel, style: AppText.caption),
            ],
          ),
          const SizedBox(height: AppSpace.lg),

          _BillLine(
            label: l10n.billImportUnits,
            value: Fmt.kwh(entry.importUnits!),
          ),
          _BillLine(
            label: l10n.billExportUnitsCredited,
            value: Fmt.kwh(entry.exportUnitsCredited ?? entry.billedCreditKwh),
          ),
          _BillLine(
            label: l10n.billNetBilledUnits,
            value: Fmt.kwh(entry.netBilledUnits!),
            emphasise: true,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Divider(color: AppColors.grid, height: 1),
          ),
          _BillLine(
            label: l10n.billEnergyCharge,
            value: Fmt.inr(entry.energyChargeInr!),
          ),
          _BillLine(
            label: l10n.billFixedCharges,
            value: Fmt.inr(entry.fixedChargesInr!),
          ),

          const SizedBox(height: AppSpace.md),
          // The bottom line, weighted like one.
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.md,
            ),
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.10),
              borderRadius: AppRadius.md,
              border: Border.all(color: AppColors.amber.withValues(alpha: 0.28)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.billTotalPayable,
                    style: AppText.label.copyWith(color: AppColors.amber),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Text(
                  Fmt.inr(entry.totalAmountPayableInr!),
                  style: AppText.metric.copyWith(
                    fontSize: 24,
                    color: AppColors.amber,
                  ),
                ),
              ],
            ),
          ),

          if (entry.energyRateInr != null && entry.sanctionedLoadKw != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              l10n.billRateNote(
                Fmt.inr(entry.energyRateInr!),
                Fmt.kw(entry.sanctionedLoadKw!),
              ),
              style: AppText.caption,
            ),
          ],

          // Deliberately after the total, and styled as a note rather than as a
          // line item, so it can never be read as part of the sum above.
          if ((entry.underCreditedUnits ?? 0) > 0.05) ...[
            const SizedBox(height: AppSpace.lg),
            Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: AppColors.coral.withValues(alpha: 0.08),
                borderRadius: AppRadius.md,
                border: Border.all(color: AppColors.coral.withValues(alpha: 0.22)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.report_problem_rounded,
                      size: 18, color: AppColors.coral),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${l10n.billUnderCreditedTitle} · '
                          '${Fmt.kwh(entry.underCreditedUnits!)} ${l10n.unitKwh}',
                          style: AppText.bodyStrong
                              .copyWith(color: AppColors.coral),
                        ),
                        const SizedBox(height: AppSpace.xs),
                        Text(
                          l10n.billUnderCreditedBody(
                            Fmt.kwh(entry.underCreditedUnits!),
                          ),
                          style: AppText.body,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One label-and-figure row of the breakdown.
class _BillLine extends StatelessWidget {
  const _BillLine({
    required this.label,
    required this.value,
    this.emphasise = false,
  });

  final String label;
  final String value;

  /// Net billed units is the pivot of the whole sum, so it carries slightly
  /// more weight than the readings it derives from.
  final bool emphasise;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: emphasise ? AppText.bodyStrong : AppText.body,
              maxLines: 2,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Text(
            value,
            style: emphasise
                ? AppText.metric.copyWith(fontSize: 16)
                : AppText.metric.copyWith(
                    fontSize: 15,
                    color: AppColors.textSecondary,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Whose fault the shortfall is.
class _AnomalyCard extends StatelessWidget {
  const _AnomalyCard({required this.value, required this.l10n});

  final AnomalyClass value;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forAnomaly(value);

    return SurfaceCard(
      backgroundColor: style.color.withValues(alpha: 0.08),
      borderColor: style.border,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: style.color.withValues(alpha: 0.18),
              borderRadius: AppRadius.md,
            ),
            child: Icon(style.icon, size: 20, color: style.color),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.anomalyLabel(value),
                  style: AppText.bodyStrong.copyWith(color: style.color),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(l10n.anomalyBody(value), style: AppText.body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The filing control, or the reason there isn't one yet.
class _DisputeCard extends StatelessWidget {
  const _DisputeCard({required this.audit, required this.l10n});

  final AuditSummary audit;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    // A petition is only offered when the backend says the evidence supports
    // one AND the anomaly is the DISCOM's. Offering it otherwise would send a
    // user to a grievance forum over their own inverter.
    final canFile = audit.disputeReady && audit.latestAnomalyClass.isDisputable;

    if (!canFile) {
      return SurfaceCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.gavel_rounded, size: 20, color: AppColors.textMuted),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.petitionNotReady, style: AppText.bodyStrong),
                  const SizedBox(height: AppSpace.xs),
                  Text(l10n.petitionNotReadyBody, style: AppText.body),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    l10n.auditThreshold(audit.disputeThresholdMonths),
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SurfaceCard(
      backgroundColor: AppColors.coral.withValues(alpha: 0.10),
      borderColor: AppColors.coral.withValues(alpha: 0.30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.coral.withValues(alpha: 0.18),
                  borderRadius: AppRadius.md,
                ),
                child: const Icon(Icons.gavel_rounded,
                    size: 20, color: AppColors.coral),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.petitionTitle,
                      style: AppText.bodyStrong.copyWith(color: AppColors.coral),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(l10n.petitionSubtitle, style: AppText.body),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => PetitionSheet.show(context),
              icon: const Icon(Icons.description_rounded, size: 18),
              label: Text(l10n.petitionGenerate),
            ),
          ),
        ],
      ),
    );
  }
}

/// The twelve-month evidence table.
///
/// On a phone this is a list of stacked rows; from [Breakpoints.medium] up it
/// gains the numeric columns a printed audit table would have. The rails are
/// present at every width, because they are what make the rows comparable at a
/// glance.
class _LedgerCard extends StatelessWidget {
  const _LedgerCard({required this.audit, required this.l10n});

  final AuditSummary audit;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final wide = Breakpoints.isAtLeastMedium(context);

    final scaleMax = audit.entries
        .expand((e) => [e.meterExportKwh, e.billedCreditKwh])
        .fold<double>(0, (a, b) => b > a ? b : a);

    return SurfaceCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.sm,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
            child: DualRailLegend(
              meterLabel: l10n.auditChartLegendMeter,
              billedLabel: l10n.auditChartLegendBilled,
            ),
          ),
          const Divider(color: AppColors.grid, height: 1),
          for (final entry in audit.entries) ...[
            _LedgerRow(
              entry: entry,
              scaleMax: scaleMax <= 0 ? 1 : scaleMax,
              tariff: audit.effectiveTariff,
              wide: wide,
              l10n: l10n,
            ),
            if (entry != audit.entries.last)
              const Divider(color: AppColors.grid, height: 1),
          ],
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.entry,
    required this.scaleMax,
    required this.tariff,
    required this.wide,
    required this.l10n,
  });

  final LedgerEntry entry;
  final double scaleMax;
  final double tariff;
  final bool wide;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forLedger(entry.status);
    final loss = entry.financialLossInr(tariff);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  entry.periodLabel,
                  style: AppText.bodyStrong,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (entry.isUnderCredited) ...[
                Text(
                  '−${Fmt.kwh(entry.discrepancyKwh)} ${l10n.unitKwh}',
                  style: AppText.bodyStrong.copyWith(color: AppColors.coral),
                ),
                const SizedBox(width: AppSpace.md),
              ],
              StatusChip(
                label: l10n.ledgerStatusLabel(entry.status),
                style: style,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          DualRail(
            meterValue: entry.meterExportKwh,
            billedValue: entry.billedCreditKwh,
            scaleMax: scaleMax,
          ),
          const SizedBox(height: AppSpace.sm),
          DefaultTextStyle(
            style: AppText.caption,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${Fmt.kwh(entry.meterExportKwh)} → '
                    '${Fmt.kwh(entry.billedCreditKwh)} ${l10n.unitKwh}'
                    '${wide && entry.expectedYieldKwh != null ? '  ·  ${l10n.auditExpectedYield} ${Fmt.kwh(entry.expectedYieldKwh!)}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (loss > 0)
                  Text(
                    Fmt.inr(loss),
                    style: AppText.caption.copyWith(color: AppColors.coral),
                  ),
              ],
            ),
          ),
          if (entry.hasEvidence) ...[
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                if (entry.meterPhotoUrl != null)
                  const _EvidencePip(icon: Icons.photo_camera_rounded),
                if (entry.billDocumentUrl != null) ...[
                  const SizedBox(width: AppSpace.sm),
                  const _EvidencePip(icon: Icons.picture_as_pdf_rounded),
                ],
                if (entry.capturedAt != null) ...[
                  const SizedBox(width: AppSpace.sm),
                  Text(
                    Fmt.dayMonth(
                      entry.capturedAt!,
                      Localizations.localeOf(context).toString(),
                    ),
                    style: AppText.caption.copyWith(fontSize: 11),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A marker that an artefact is attached to this row. Small on purpose — the
/// presence of evidence matters, its filename does not.
class _EvidencePip extends StatelessWidget {
  const _EvidencePip({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.panelHigh,
        borderRadius: AppRadius.sm,
      ),
      child: Icon(icon, size: 12, color: AppColors.textSecondary),
    );
  }
}
