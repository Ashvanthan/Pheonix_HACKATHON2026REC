import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/status_style.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/forecast_result.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/data_providers.dart';
import '../widgets/async_states.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/recommendation_card.dart';
import '../widgets/stat_tile.dart';
import '../widgets/status_chip.dart';
import '../widgets/surface_card.dart';

/// Agent 3's screen: next week's generation against expected usage.
///
/// The central question is not "how much will I generate" but "will it be
/// enough", so the balance between the two bars is the lead, and the per-day
/// detail follows for someone planning which day to run the washing machine.
class ForecastScreen extends ConsumerWidget {
  const ForecastScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(forecastProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.amber,
          backgroundColor: AppColors.panel,
          onRefresh: () => ref.refresh(forecastProvider.future),
          child: async.when(
            loading: () => const LoadingView(),
            error: (error, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.7,
                  child: ErrorView(
                    error: error,
                    onRetry: () => ref.invalidate(forecastProvider),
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
                        title: l10n.forecastTitle,
                        subtitle: l10n.forecastSubtitle,
                      ),
                      const SizedBox(height: AppSpace.xl),

                      _BalanceCard(result: result, l10n: l10n),
                      const SizedBox(height: AppSpace.lg),

                      _ForecastStats(result: result, l10n: l10n),
                      const SizedBox(height: AppSpace.lg),

                      RecommendationCard(
                        code: result.recommendationCode,
                        accent: StatusStyle.forForecast(result.severity).color,
                      ),
                      const SizedBox(height: AppSpace.xxl),

                      SectionHeader(label: l10n.forecastDaily),
                      if (result.dailyForecast.isEmpty)
                        SurfaceCard(
                          child: EmptyView(
                            icon: Icons.wb_cloudy_rounded,
                            title: l10n.forecastEmpty,
                            message: l10n.forecastEmptyBody,
                          ),
                        )
                      else ...[
                        _DailyChart(result: result, l10n: l10n),
                        const SizedBox(height: AppSpace.lg),
                        _DailyList(result: result, l10n: l10n),
                      ],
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

/// Generation against consumption as two stacked bars on a shared scale.
///
/// Sharing the scale is the whole point: the shortfall is the visible gap
/// between the bar ends, not a number the reader has to compute.
class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.result, required this.l10n});

  final ForecastResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forForecast(result.severity);
    final scale = result.predictedGenerationKwh > result.historicalConsumptionKwh
        ? result.predictedGenerationKwh
        : result.historicalConsumptionKwh;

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
                  '${result.forecastPeriodDays} '
                  '${l10n.forecastDaily.toLowerCase()}'.toUpperCase(),
                  style: AppText.label,
                ),
              ),
              StatusChip(
                label: l10n.forecastSeverityLabel(result.severity),
                style: style,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          _BalanceBar(
            label: l10n.forecastPredicted,
            value: result.predictedGenerationKwh,
            scale: scale,
            unit: l10n.unitKwh,
            color: AppColors.amber,
          ),
          const SizedBox(height: AppSpace.md),
          _BalanceBar(
            label: l10n.forecastConsumption,
            value: result.historicalConsumptionKwh,
            scale: scale,
            unit: l10n.unitKwh,
            color: AppColors.consumption,
          ),
          const SizedBox(height: AppSpace.lg),
          const Divider(color: AppColors.grid),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Icon(
                result.hasShortfall
                    ? Icons.trending_down_rounded
                    : Icons.trending_up_rounded,
                size: 17,
                color: result.hasShortfall ? style.color : AppColors.teal,
              ),
              const SizedBox(width: AppSpace.sm),
              Text(
                result.hasShortfall ? l10n.forecastShortfall : l10n.forecastSurplus,
                style: AppText.body,
              ),
              const Spacer(),
              Text(
                '${Fmt.kwh(result.hasShortfall ? result.shortfallKwh : result.surplusKwh)} '
                '${l10n.unitKwh}',
                style: AppText.bodyStrong.copyWith(
                  color: result.hasShortfall ? style.color : AppColors.teal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BalanceBar extends StatelessWidget {
  const _BalanceBar({
    required this.label,
    required this.value,
    required this.scale,
    required this.unit,
    required this.color,
  });

  final String label;
  final double value;
  final double scale;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fraction = scale <= 0 ? 0.0 : (value / scale).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: AppText.caption)),
            Text('${Fmt.kwh(value)} $unit', style: AppText.bodyStrong),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        ClipRRect(
          borderRadius: AppRadius.pill,
          child: Stack(
            children: [
              Container(height: 12, color: AppColors.grid),
              // A fixed-height animated fill keeps the two bars comparable even
              // while they are animating in.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: fraction),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => FractionallySizedBox(
                  widthFactor: v,
                  child: Container(height: 12, color: color),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ForecastStats extends StatelessWidget {
  const _ForecastStats({required this.result, required this.l10n});

  final ForecastResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: StatGrid(
        children: [
          StatTile(
            label: l10n.forecastPredicted,
            value: Fmt.kwh(result.predictedGenerationKwh),
            unit: l10n.unitKwh,
            valueColor: AppColors.amber,
            icon: Icons.wb_sunny_rounded,
          ),
          StatTile(
            label: l10n.forecastConsumption,
            value: Fmt.kwh(result.historicalConsumptionKwh),
            unit: l10n.unitKwh,
            valueColor: AppColors.consumption,
            icon: Icons.home_rounded,
          ),
          if (result.batteryCapacityKwh > 0)
            StatTile(
              label: l10n.forecastBattery,
              value: Fmt.kwh(result.batteryCapacityKwh),
              unit: l10n.unitKwh,
              icon: Icons.battery_charging_full_rounded,
            ),
        ],
      ),
    );
  }
}

/// Per-day generation as bars, tinted by how cloudy that day is.
///
/// Encoding cloud cover in the bar's own colour rather than a second series
/// keeps one bar per day while still explaining *why* a short day is short.
class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.result, required this.l10n});

  final ForecastResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final days = result.dailyForecast;
    final peak = result.peakDailyKwh;
    final maxY = peak <= 0 ? 1.0 : peak * 1.25;

    return SurfaceCard(
      child: SizedBox(
        height: 210,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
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
                  reservedSize: 32,
                  getTitlesWidget: (value, meta) {
                    if (value == meta.max) return const SizedBox.shrink();
                    return Text(
                      Fmt.integer(value),
                      style: AppText.caption.copyWith(fontSize: 10),
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  getTitlesWidget: (value, meta) {
                    final i = value.round();
                    if (i < 0 || i >= days.length) {
                      return const SizedBox.shrink();
                    }
                    final date = days[i].date;
                    if (date == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: AppSpace.sm),
                      child: Text(
                        Fmt.weekdayShort(date, locale),
                        style: AppText.caption.copyWith(fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.panelHigh,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final day = days[group.x];
                  return BarTooltipItem(
                    '${Fmt.kwh(day.predictedGenerationKwh)} ${l10n.unitKwh}\n',
                    AppText.bodyStrong.copyWith(fontSize: 13),
                    children: [
                      TextSpan(
                        text: '${l10n.forecastCloudCover} '
                            '${Fmt.percent(day.cloudCoverPct)}',
                        style: AppText.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  );
                },
              ),
            ),
            barGroups: [
              for (var i = 0; i < days.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: days[i].predictedGenerationKwh,
                      width: 18,
                      borderRadius: const BorderRadius.vertical(
                        top: AppRadius.smR,
                      ),
                      // Cloudier days shift from amber toward the deeper,
                      // duller end of the ramp.
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          AppColors.amberDeep,
                          Color.lerp(
                            AppColors.amber,
                            AppColors.grid,
                            (days[i].cloudCoverPct / 100).clamp(0.0, 1.0) * 0.6,
                          )!,
                        ],
                      ),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: AppColors.grid.withValues(alpha: 0.35),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The same seven days as rows, for the detail the chart cannot carry —
/// irradiance and exact cloud cover.
class _DailyList extends StatelessWidget {
  const _DailyList({required this.result, required this.l10n});

  final ForecastResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < result.dailyForecast.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.grid),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.lg,
                vertical: AppSpace.md,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      result.dailyForecast[i].date == null
                          ? '—'
                          : Fmt.weekdayShort(
                              result.dailyForecast[i].date!, locale),
                      style: AppText.bodyStrong,
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.cloud_rounded,
                          size: 13,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: AppSpace.xs + 2),
                        Text(
                          Fmt.percent(result.dailyForecast[i].cloudCoverPct),
                          style: AppText.caption,
                        ),
                        const SizedBox(width: AppSpace.md),
                        const Icon(
                          Icons.light_mode_rounded,
                          size: 13,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: AppSpace.xs + 2),
                        Flexible(
                          child: Text(
                            '${Fmt.wm2(result.dailyForecast[i].ghiWm2)} '
                            '${l10n.unitWm2}',
                            style: AppText.caption,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${Fmt.kwh(result.dailyForecast[i].predictedGenerationKwh)} '
                    '${l10n.unitKwh}',
                    style: AppText.bodyStrong.copyWith(color: AppColors.amber),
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
