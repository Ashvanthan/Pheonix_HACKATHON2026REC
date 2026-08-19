import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/status_style.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/advocate_result.dart';
import '../../data/models/alert.dart';
import '../../data/models/dashboard_summary.dart';
import '../../data/models/enums.dart';
import '../../data/models/forecast_result.dart';
import '../../data/models/performance_result.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/data_providers.dart';
import '../widgets/async_states.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/panel_grid.dart';
import '../widgets/status_chip.dart';
import '../widgets/surface_card.dart';
import 'advocate_screen.dart';
import 'alerts_screen.dart';
import 'forecast_screen.dart';
import 'performance_screen.dart';
import 'settings_screen.dart';

/// The home screen: one glance should answer "is my roof fine right now?".
///
/// The hero is live output rendered over the panel-grid motif, because that is
/// the most characteristic thing in this product's world — a module either
/// making power or not. Everything below it is a summary of the three agents,
/// each linking to its own screen.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(dashboardProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.amber,
          backgroundColor: AppColors.panel,
          onRefresh: () => ref.refresh(dashboardProvider.future),
          child: async.when(
            loading: () => const LoadingView(),
            error: (error, _) => ListView(
              // A scrollable is required for pull-to-refresh to stay available
              // when the screen is in an error state.
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.7,
                  child: ErrorView(
                    error: error,
                    onRetry: () => ref.invalidate(dashboardProvider),
                  ),
                ),
              ],
            ),
            data: (summary) => _DashboardBody(summary: summary, l10n: l10n),
          ),
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.summary, required this.l10n});

  final DashboardSummary summary;
  final AppLocalizations l10n;

  String _greeting(AppLocalizations l10n) {
    final hour = DateTime.now().hour;
    final part = hour < 12
        ? l10n.dashboardPartMorning
        : hour < 17
            ? l10n.dashboardPartAfternoon
            : l10n.dashboardPartEvening;
    return l10n.dashboardGreeting(part);
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final unread = summary.unreadAlerts;

    return ListView(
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
              _DashboardTopBar(
                greeting: _greeting(l10n),
                systemLabel: summary.system == null
                    ? null
                    : l10n.dashboardSystemSummary(
                        Fmt.kw(summary.system!.capacityKw),
                      ),
              ),
              const SizedBox(height: AppSpace.xl),

              _LiveOutputHero(summary: summary, l10n: l10n),

              if (summary.generatedAt != null) ...[
                const SizedBox(height: AppSpace.md),
                StaleBanner(
                  label: l10n.stateStale(
                    Fmt.relativeTime(summary.generatedAt!, l10n, locale),
                  ),
                ),
              ],

              const SizedBox(height: AppSpace.xxl),

              if (unread.isNotEmpty) ...[
                SectionHeader(
                  label: l10n.dashboardAlertsTitle,
                  action: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AlertsScreen(),
                      ),
                    ),
                    child: Text(l10n.actionSeeAll),
                  ),
                ),
                for (final alert in unread.take(2)) ...[
                  _AlertPreview(alert: alert, l10n: l10n, locale: locale),
                  const SizedBox(height: AppSpace.md),
                ],
                const SizedBox(height: AppSpace.lg),
              ],

              SectionHeader(label: l10n.dashboardAgentsTitle),
              _AgentCards(summary: summary, l10n: l10n),
            ],
          ),
        ),
      ],
    );
  }
}

class _DashboardTopBar extends StatelessWidget {
  const _DashboardTopBar({required this.greeting, this.systemLabel});

  final String greeting;
  final String? systemLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting, style: AppText.titleLarge),
              if (systemLabel != null) ...[
                const SizedBox(height: 2),
                Text(systemLabel!, style: AppText.caption),
              ],
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          ),
          icon: const Icon(Icons.settings_outlined),
          tooltip: AppLocalizations.of(context).navSettings,
        ),
      ],
    );
  }
}

/// The signature moment: current output set against a lit PV lattice.
///
/// The share of lit cells is the performance ratio itself, so the texture
/// behind the number is the same fact the number reports — the ornament cannot
/// drift out of sync with the data because it *is* the data.
class _LiveOutputHero extends StatelessWidget {
  const _LiveOutputHero({required this.summary, required this.l10n});

  final DashboardSummary summary;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final performance = summary.performance;
    final power = summary.currentPowerKw ?? performance?.actualPowerKw ?? 0;

    // Fall back to a neutral half-lit panel when no agent result exists yet,
    // rather than showing a fully dark module that would imply zero output.
    final fraction = performance?.deliveredFraction ?? 0.5;
    final style = performance == null
        ? null
        : StatusStyle.forPerformance(performance.status);

    return SurfaceCard(
      padding: EdgeInsets.zero,
      borderColor: style?.border,
      child: ClipRRect(
        borderRadius: AppRadius.lg,
        child: Stack(
          children: [
            // The lattice sits behind the figures at low opacity so it reads as
            // material, not as a chart competing with the number.
            Positioned.fill(
              child: Opacity(
                opacity: 0.30,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  child: PanelGrid(
                    fraction: fraction,
                    columns: 14,
                    rows: 7,
                    litColor: style?.color ?? AppColors.amber,
                    gap: 2,
                  ),
                ),
              ),
            ),
            // A scrim under the text keeps contrast at AA regardless of how
            // many cells happen to be lit.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      AppColors.panel,
                      AppColors.panel.withValues(alpha: 0.86),
                      AppColors.panel.withValues(alpha: 0.45),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.dashboardGeneratingNow.toUpperCase(),
                          style: AppText.label,
                        ),
                      ),
                      if (performance != null && style != null)
                        StatusChip(
                          label: l10n
                              .performanceStatusLabel(performance.status),
                          style: style,
                          compact: true,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        Fmt.kw(power),
                        style: AppText.hero.copyWith(color: AppColors.amber),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Text(
                        l10n.unitKw,
                        style: AppText.unit.copyWith(fontSize: 18),
                      ),
                    ],
                  ),
                  if (summary.todayEnergyKwh != null) ...[
                    const SizedBox(height: AppSpace.lg),
                    const Divider(color: AppColors.grid),
                    const SizedBox(height: AppSpace.md),
                    Row(
                      children: [
                        const Icon(
                          Icons.wb_sunny_rounded,
                          size: 15,
                          color: AppColors.amber,
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Text(
                          l10n.dashboardTodayEnergy,
                          style: AppText.caption,
                        ),
                        const Spacer(),
                        Text(
                          '${Fmt.kwh(summary.todayEnergyKwh!)} ${l10n.unitKwh}',
                          style: AppText.bodyStrong,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One summary card per agent, each opening the matching screen.
class _AgentCards extends StatelessWidget {
  const _AgentCards({required this.summary, required this.l10n});

  final DashboardSummary summary;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      if (summary.performance != null)
        _PerformanceSummaryCard(result: summary.performance!, l10n: l10n),
      if (summary.forecast != null)
        _ForecastSummaryCard(result: summary.forecast!, l10n: l10n),
      if (summary.advocate != null)
        _AdvocateSummaryCard(result: summary.advocate!, l10n: l10n),
    ];

    if (cards.isEmpty) {
      return EmptyView(
        icon: Icons.hourglass_empty_rounded,
        title: l10n.dashboardNoAlerts,
        message: l10n.dashboardNoAlertsBody,
      );
    }

    // Two columns once there is room; the cards are self-contained so they
    // reflow without any layout special-casing.
    if (Breakpoints.isAtLeastMedium(context)) {
      return Wrap(
        spacing: AppSpace.lg,
        runSpacing: AppSpace.lg,
        children: [
          for (final card in cards)
            SizedBox(
              width: (MediaQuery.sizeOf(context).width > AppSpace.maxContentWidth
                          ? AppSpace.maxContentWidth
                          : MediaQuery.sizeOf(context).width -
                              AppSpace.page * 2) /
                      2 -
                  AppSpace.lg / 2,
              child: card,
            ),
        ],
      );
    }

    return Column(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          cards[i],
          if (i != cards.length - 1) const SizedBox(height: AppSpace.md),
        ],
      ],
    );
  }
}

/// Shared chrome for the three agent summary cards, so they read as a set.
class _AgentSummaryCard extends StatelessWidget {
  const _AgentSummaryCard({
    required this.icon,
    required this.title,
    required this.chip,
    required this.headline,
    required this.detail,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final Widget chip;
  final Widget headline;
  final String detail;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(title.toUpperCase(), style: AppText.label)),
              chip,
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          headline,
          const SizedBox(height: AppSpace.sm),
          Text(detail, style: AppText.body, maxLines: 2),
        ],
      ),
    );
  }
}

class _PerformanceSummaryCard extends StatelessWidget {
  const _PerformanceSummaryCard({required this.result, required this.l10n});

  final PerformanceResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forPerformance(result.status);

    return _AgentSummaryCard(
      icon: Icons.solar_power_rounded,
      title: l10n.performanceTitle,
      accent: style.color,
      chip: StatusChip(
        label: l10n.performanceStatusLabel(result.status),
        style: style,
        compact: true,
      ),
      headline: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            '${result.performanceScore}',
            style: AppText.metric.copyWith(color: style.color),
          ),
          const SizedBox(width: AppSpace.xs),
          Text('/ 100', style: AppText.unit),
          const Spacer(),
          SizedBox(
            width: 84,
            height: 22,
            child: PanelGrid(
              fraction: result.performanceScore / 100,
              columns: 10,
              rows: 3,
              litColor: style.color,
              gap: 2,
            ),
          ),
        ],
      ),
      detail: result.cause == PerformanceCause.normal
          ? l10n.recommendationBody(result.recommendationCode)
          : '${l10n.performanceCause}: ${l10n.causeLabel(result.cause)}',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PerformanceScreen()),
      ),
    );
  }
}

class _ForecastSummaryCard extends StatelessWidget {
  const _ForecastSummaryCard({required this.result, required this.l10n});

  final ForecastResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forForecast(result.severity);
    final shortfall = result.hasShortfall;

    return _AgentSummaryCard(
      icon: Icons.calendar_month_rounded,
      title: l10n.forecastTitle,
      accent: style.color,
      chip: StatusChip(
        label: l10n.forecastSeverityLabel(result.severity),
        style: style,
        compact: true,
      ),
      headline: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            Fmt.kwh(result.predictedGenerationKwh),
            style: AppText.metric.copyWith(color: AppColors.amber),
          ),
          const SizedBox(width: AppSpace.xs),
          Text(l10n.unitKwh, style: AppText.unit),
          const Spacer(),
          Text(
            '${Fmt.ratioAsPercent(result.coverageFraction)} '
            '${l10n.forecastConsumption.toLowerCase()}',
            style: AppText.caption,
            textAlign: TextAlign.end,
          ),
        ],
      ),
      detail: shortfall
          ? '${l10n.forecastShortfall}: '
              '${Fmt.kwh(result.shortfallKwh)} ${l10n.unitKwh}'
          : '${l10n.forecastSurplus}: '
              '${Fmt.kwh(result.surplusKwh)} ${l10n.unitKwh}',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ForecastScreen()),
      ),
    );
  }
}

class _AdvocateSummaryCard extends ConsumerWidget {
  const _AdvocateSummaryCard({required this.result, required this.l10n});

  final AdvocateResult result;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Prefer the rolling audit position when it has loaded: the card opens the
    // audit screen, and a single month's impact beside a lifetime total would
    // read as two different answers to the same question. The single-cycle
    // result stays as the fallback so the card is never blank.
    final audit = ref.watch(auditProvider).valueOrNull;

    final style = StatusStyle.forAdvocate(audit?.status ?? result.status);
    final amount = audit?.recoverableInr ?? result.financialImpactInr;
    final isShort = audit != null
        ? audit.underCreditedMonths > 0
        : result.hasDiscrepancy;

    return _AgentSummaryCard(
      icon: Icons.receipt_long_rounded,
      title: audit != null ? l10n.auditTitle : l10n.advocateTitle,
      accent: style.color,
      chip: StatusChip(
        label: audit != null && audit.disputeReady
            ? l10n.auditHealthDisputeReady
            : l10n.advocateStatusLabel(audit?.status ?? result.status),
        style: style,
        compact: true,
      ),
      headline: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            Fmt.inr(amount),
            style: AppText.metric.copyWith(
              color: isShort ? style.color : AppColors.textPrimary,
            ),
          ),
        ],
      ),
      detail: audit != null
          ? l10n.auditMonthsShort(audit.underCreditedMonths)
          : '${l10n.advocateDifference}: '
              '${Fmt.kwh(result.differenceKwh)} ${l10n.unitKwh}',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AdvocateScreen()),
      ),
    );
  }
}

class _AlertPreview extends StatelessWidget {
  const _AlertPreview({
    required this.alert,
    required this.l10n,
    required this.locale,
  });

  final Alert alert;
  final AppLocalizations l10n;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forAlert(alert.severity);

    return SurfaceCard(
      backgroundColor: style.color.withValues(alpha: 0.08),
      borderColor: style.border,
      padding: const EdgeInsets.all(AppSpace.md),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AlertsScreen()),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(style.icon, size: 18, color: style.color),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.title ?? l10n.recommendationTitle(alert.recommendationCode),
                  style: AppText.bodyStrong,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (alert.createdAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    Fmt.relativeTime(alert.createdAt!, l10n, locale),
                    style: AppText.caption,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
