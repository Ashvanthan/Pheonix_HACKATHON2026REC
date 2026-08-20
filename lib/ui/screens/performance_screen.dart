import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/status_style.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/performance_result.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/data_providers.dart';
import '../widgets/async_states.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/panel_grid.dart';
import '../widgets/recommendation_card.dart';
import '../widgets/stat_tile.dart';
import '../widgets/status_chip.dart';
import '../widgets/surface_card.dart';

/// Agent 1's screen: what the panels are doing, why, and what to do about it.
///
/// The order is deliberate — verdict, then evidence, then action — because a
/// user who only reads the first card should still leave knowing whether
/// anything is wrong.
class PerformanceScreen extends ConsumerWidget {
  const PerformanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(currentPerformanceProvider);
    final history = ref.watch(performanceHistoryProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.amber,
          backgroundColor: AppColors.panel,
          onRefresh: () async {
            ref.invalidate(currentPerformanceProvider);
            ref.invalidate(performanceHistoryProvider);
            await ref.read(currentPerformanceProvider.future);
          },
          child: current.when(
            loading: () => const LoadingView(),
            error: (error, _) => _ScrollableError(
              error: error,
              onRetry: () => ref.invalidate(currentPerformanceProvider),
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
                        title: l10n.performanceTitle,
                        subtitle: l10n.performanceSubtitle,
                      ),
                      const SizedBox(height: AppSpace.xl),

                      _VerdictCard(result: result, l10n: l10n),
                      const SizedBox(height: AppSpace.lg),

                      _PowerComparison(result: result, l10n: l10n),
                      const SizedBox(height: AppSpace.lg),

                      if (result.hasLoss) ...[
                        _LossCard(result: result, l10n: l10n),
                        const SizedBox(height: AppSpace.lg),
                      ],

                      RecommendationCard(
                        code: result.recommendationCode,
                        accent: StatusStyle.forPerformance(result.status).color,
                        footnote: result.explanation,
                      ),

                      if (result.lossBreakdown.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.xxl),
                        SectionHeader(label: l10n.performanceLossBreakdown),
                        _LossBreakdownCard(result: result, l10n: l10n),
                      ],

                      if (result.prediction != null) ...[
                        const SizedBox(height: AppSpace.xxl),
                        SectionHeader(label: l10n.performanceTomorrow),
                        _PredictionCard(prediction: result.prediction!, l10n: l10n),
                      ],
                      const SizedBox(height: AppSpace.xxl),

                      SectionHeader(label: l10n.performanceHistory),
                      history.when(
                        loading: () => const SkeletonBlock(
                          height: 200,
                          borderRadius: AppRadius.lg,
                        ),
                        error: (error, _) => SurfaceCard(
                          child: ErrorView(
                            error: error,
                            onRetry: () =>
                                ref.invalidate(performanceHistoryProvider),
                          ),
                        ),
                        data: (points) => points.isEmpty
                            ? SurfaceCard(
                                child: EmptyView(
                                  icon: Icons.show_chart_rounded,
                                  title: l10n.performanceHistoryEmpty,
                                  message: l10n.performanceHistoryEmptyBody,
                                ),
                              )
                            : _HistoryChart(points: points, l10n: l10n),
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

/// The verdict: score, status and diagnosed cause, with the panel lattice
/// showing the score as lit cells.
class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.result, required this.l10n});

  final PerformanceResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forPerformance(result.status);

    return SurfaceCard(
      borderColor: style.border,
      backgroundColor: style.color.withValues(alpha: 0.06),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l10n.performanceScore.toUpperCase(),
                    style: AppText.label),
              ),
              StatusChip(
                label: l10n.performanceStatusLabel(result.status),
                style: style,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${result.performanceScore}',
                    style: AppText.hero.copyWith(color: style.color),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text('/ 100', style: AppText.unit),
                ],
              ),
              const Spacer(),
              // The lattice restates the score as material rather than as a
              // second number, so the two never disagree.
              SizedBox(
                width: 120,
                height: 44,
                child: PanelGrid(
                  fraction: result.performanceScore / 100,
                  columns: 10,
                  rows: 4,
                  litColor: style.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          const Divider(color: AppColors.grid),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Text(l10n.performanceCause, style: AppText.caption),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  l10n.causeLabel(result.cause),
                  style: AppText.bodyStrong,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          if (result.confidence > 0) ...[
            const SizedBox(height: AppSpace.xs),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                l10n.performanceConfidence(
                  Fmt.integer((result.confidence * 100).round()),
                ),
                style: AppText.caption,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Actual against expected power, with a bar showing the gap.
///
/// A ratio is abstract; two bars side by side make "you are getting less than
/// the weather allows" immediate.
class _PowerComparison extends StatelessWidget {
  const _PowerComparison({required this.result, required this.l10n});

  final PerformanceResult result;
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
                label: l10n.performanceActual,
                value: Fmt.kw(result.actualPowerKw),
                unit: l10n.unitKw,
                valueColor: AppColors.amber,
              ),
              StatTile(
                label: l10n.performanceExpected,
                value: Fmt.kw(result.expectedPowerKw),
                unit: l10n.unitKw,
              ),
              StatTile(
                label: l10n.performanceRatio,
                value: Fmt.ratioAsPercent(result.performanceRatio),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          _DeliveryBar(fraction: result.deliveredFraction),
        ],
      ),
    );
  }
}

/// A single bar: amber for what was delivered, hollow for the shortfall.
class _DeliveryBar extends StatelessWidget {
  const _DeliveryBar({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.pill,
      child: Stack(
        children: [
          Container(height: 10, color: AppColors.grid),
          FractionallySizedBox(
            widthFactor: fraction.clamp(0.0, 1.0),
            child: Container(
              height: 10,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.amberDeep, AppColors.amber],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LossCard extends StatelessWidget {
  const _LossCard({required this.result, required this.l10n});

  final PerformanceResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: StatGrid(
        children: [
          StatTile(
            label: l10n.performanceEnergyLoss,
            value: Fmt.kwh(result.energyLossKwh),
            unit: l10n.unitKwh,
            icon: Icons.trending_down_rounded,
            valueColor: AppColors.coral,
          ),
          StatTile(
            label: l10n.performanceFinancialLoss,
            value: Fmt.inr(result.financialLossInr),
            icon: Icons.currency_rupee_rounded,
            valueColor: AppColors.coral,
          ),
        ],
      ),
    );
  }
}

/// Today's lost energy attributed across causes, one row per cause.
///
/// Additive to the contract — [PerformanceResult.lossBreakdown] is empty on
/// older backends, so this card simply does not render then.
class _LossBreakdownCard extends StatelessWidget {
  const _LossBreakdownCard({required this.result, required this.l10n});

  final PerformanceResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final rows = [...result.lossBreakdown]
      ..sort((a, b) => b.energyKwh.compareTo(a.energyKwh));

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: AppSpace.md),
              const Divider(color: AppColors.grid, height: 1),
              const SizedBox(height: AppSpace.md),
            ],
            _LossBreakdownRow(component: rows[i], l10n: l10n),
          ],
        ],
      ),
    );
  }
}

class _LossBreakdownRow extends StatelessWidget {
  const _LossBreakdownRow({required this.component, required this.l10n});

  final PerformanceLossComponent component;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final accent = StatusStyle.forCause(component.cause).color;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(top: 6),
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(l10n.causeLabel(component.cause), style: AppText.bodyStrong),
                  ),
                  Text(Fmt.kwh(component.energyKwh), style: AppText.bodyStrong),
                  const SizedBox(width: AppSpace.xs),
                  Text(l10n.unitKwh, style: AppText.unit),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.performanceLossShare(Fmt.integer(component.sharePct.round())),
                      style: AppText.caption,
                    ),
                  ),
                  Text(
                    component.recoverable
                        ? l10n.performanceLossRecoverable
                        : l10n.performanceLossUnrecoverable,
                    style: AppText.caption.copyWith(
                      color: component.recoverable ? AppColors.teal : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tomorrow's expected generation and loss risk.
class _PredictionCard extends StatelessWidget {
  const _PredictionCard({required this.prediction, required this.l10n});

  final PerformancePrediction prediction;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final riskColor = switch (prediction.riskLevel) {
      'high' => AppColors.coral,
      'medium' => AppColors.saffron,
      _ => AppColors.teal,
    };
    final riskLabel = switch (prediction.riskLevel) {
      'high' => l10n.performanceRiskHigh,
      'medium' => l10n.performanceRiskMedium,
      _ => l10n.performanceRiskLow,
    };

    return SurfaceCard(
      borderColor: riskColor.withValues(alpha: 0.30),
      backgroundColor: riskColor.withValues(alpha: 0.06),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatGrid(
            children: [
              StatTile(
                label: l10n.performanceTomorrowGeneration,
                value: Fmt.kwh(prediction.expectedGenerationKwh),
                unit: l10n.unitKwh,
              ),
              StatTile(
                label: l10n.performanceTomorrowLoss,
                value: Fmt.kwh(prediction.expectedLossKwh),
                unit: l10n.unitKwh,
                valueColor: prediction.expectedLossKwh > 0 ? AppColors.coral : null,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              StatusChip(label: riskLabel, style: StatusStyle.raw(riskColor)),
              if (prediction.preventable) ...[
                const SizedBox(width: AppSpace.sm),
                StatusChip(
                  label: l10n.performanceRiskPreventable,
                  style: StatusStyle.raw(AppColors.teal),
                ),
              ],
            ],
          ),
          if (prediction.advice.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            Text(
              prediction.advice,
              style: AppText.body.copyWith(color: AppColors.textSecondary, height: 1.45),
            ),
          ],
        ],
      ),
    );
  }
}

/// Fourteen days of performance score.
///
/// A line, not bars: the question here is "is this getting worse?", which is a
/// question about trend, and a line answers it in one read.
class _HistoryChart extends StatelessWidget {
  const _HistoryChart({required this.points, required this.l10n});

  final List<PerformanceHistoryPoint> points;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();

    final spots = <FlSpot>[
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].performanceScore.toDouble()),
    ];

    return SurfaceCard(
      child: SizedBox(
        height: 200,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: 100,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: 25,
              getDrawingHorizontalLine: (_) => const FlLine(
                color: AppColors.grid,
                strokeWidth: 1,
              ),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 34,
                  interval: 25,
                  getTitlesWidget: (value, meta) => Text(
                    Fmt.integer(value),
                    style: AppText.caption.copyWith(fontSize: 10),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  // Label roughly every fourth day so the axis stays legible on
                  // a narrow phone.
                  interval: (points.length / 4).ceilToDouble().clamp(1, 99),
                  getTitlesWidget: (value, meta) {
                    final i = value.round();
                    if (i < 0 || i >= points.length) {
                      return const SizedBox.shrink();
                    }
                    final date = points[i].date;
                    if (date == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: AppSpace.sm),
                      child: Text(
                        Fmt.dayMonth(date, locale),
                        style: AppText.caption.copyWith(fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => AppColors.panelHigh,
                getTooltipItems: (spots) => [
                  for (final spot in spots)
                    LineTooltipItem(
                      '${spot.y.round()} / 100',
                      AppText.bodyStrong.copyWith(fontSize: 13),
                    ),
                ],
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                curveSmoothness: 0.25,
                color: AppColors.amber,
                barWidth: 2.5,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (spot, percent, bar, index) {
                    // Colour each point by that day's status, so a warning day
                    // is visible on the line itself.
                    final status = points[spot.x.round()].status;
                    return FlDotCirclePainter(
                      radius: 3,
                      color: StatusStyle.forPerformance(status).color,
                      strokeWidth: 0,
                    );
                  },
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.amber.withValues(alpha: 0.28),
                      AppColors.amber.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps pull-to-refresh usable while an error is showing.
class _ScrollableError extends StatelessWidget {
  const _ScrollableError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: ErrorView(error: error, onRetry: onRetry),
        ),
      ],
    );
  }
}
