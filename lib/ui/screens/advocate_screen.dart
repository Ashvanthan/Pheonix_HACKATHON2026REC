import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/status_style.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/advocate_result.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/data_providers.dart';
import '../widgets/async_states.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/recommendation_card.dart';
import '../widgets/stat_tile.dart';
import '../widgets/status_chip.dart';
import '../widgets/surface_card.dart';

/// Agent 2's screen: was the export actually credited?
///
/// This is the screen most likely to be shown to someone else — a utility desk,
/// a family member — so it is built as a legible statement: what you sent, what
/// they paid for, and the gap between, in that order.
class AdvocateScreen extends ConsumerWidget {
  const AdvocateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(advocateProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.amber,
          backgroundColor: AppColors.panel,
          onRefresh: () => ref.refresh(advocateProvider.future),
          child: async.when(
            loading: () => const LoadingView(),
            error: (error, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.7,
                  child: ErrorView(
                    error: error,
                    onRetry: () => ref.invalidate(advocateProvider),
                  ),
                ),
              ],
            ),
            data: (result) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.lg,
                AppSpace.page,
                AppSpace.xxxl,
              ),
              children: [
                ContentColumn(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ScreenHeader(
                        title: l10n.advocateTitle,
                        subtitle: l10n.advocateSubtitle,
                      ),
                      const SizedBox(height: AppSpace.xl),

                      _VerdictCard(result: result, l10n: l10n),
                      const SizedBox(height: AppSpace.lg),

                      _LedgerCard(result: result, l10n: l10n),
                      const SizedBox(height: AppSpace.lg),

                      RecommendationCard(
                        code: result.recommendationCode,
                        accent: StatusStyle.forAdvocate(result.status).color,
                        // The agent's prose explanation is supporting evidence,
                        // never the source of the verdict.
                        footnote: result.explanation,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.result, required this.l10n});

  final AdvocateResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forAdvocate(result.status);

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
                  (result.periodLabel ?? l10n.advocateFinancialImpact)
                      .toUpperCase(),
                  style: AppText.label,
                ),
              ),
              StatusChip(
                label: l10n.advocateStatusLabel(result.status),
                style: style,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            Fmt.inr(result.financialImpactInr),
            style: AppText.hero.copyWith(
              color: result.hasDiscrepancy ? style.color : AppColors.teal,
              fontSize: 46,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            '${l10n.advocateDifference}: '
            '${Fmt.kwh(result.differenceKwh)} ${l10n.unitKwh}',
            style: AppText.body,
          ),
        ],
      ),
    );
  }
}

/// The three figures side by side, plus a bar showing what share of the owed
/// credit was actually paid.
class _LedgerCard extends StatelessWidget {
  const _LedgerCard({required this.result, required this.l10n});

  final AdvocateResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatGrid(
            children: [
              StatTile(
                label: l10n.advocateExported,
                value: Fmt.kwh(result.exportedKwh),
                unit: l10n.unitKwh,
                icon: Icons.upload_rounded,
                valueColor: AppColors.amber,
              ),
              StatTile(
                label: l10n.advocateCredited,
                value: Fmt.kwh(result.creditedKwh),
                unit: l10n.unitKwh,
                icon: Icons.account_balance_rounded,
              ),
              StatTile(
                label: l10n.advocateExpected,
                value: Fmt.kwh(result.expectedCreditKwh),
                unit: l10n.unitKwh,
                icon: Icons.rule_rounded,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          // The bar's unfilled remainder is the missing credit — the shortfall
          // is shown as absence rather than as another number.
          ClipRRect(
            borderRadius: AppRadius.pill,
            child: Stack(
              children: [
                Container(height: 12, color: AppColors.coral.withValues(alpha: 0.35)),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: result.creditedFraction),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => FractionallySizedBox(
                    widthFactor: v,
                    child: Container(height: 12, color: AppColors.teal),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            '${Fmt.ratioAsPercent(result.creditedFraction)} '
            '${l10n.advocateCredited.toLowerCase()}',
            style: AppText.caption,
          ),
        ],
      ),
    );
  }
}
