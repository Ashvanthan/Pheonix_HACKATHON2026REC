import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/status_style.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/alert.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/data_providers.dart';
import '../widgets/async_states.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/surface_card.dart';

/// Everything the three agents want the user to know, newest first.
///
/// Each row names the agent that raised it, so a user can tell a billing
/// dispute from a dirty panel before reading the text.
class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(alertsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.amber,
          backgroundColor: AppColors.panel,
          onRefresh: () => ref.refresh(alertsProvider.future),
          child: async.when(
            loading: () => const LoadingView(),
            error: (error, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.7,
                  child: ErrorView(
                    error: error,
                    onRetry: () => ref.invalidate(alertsProvider),
                  ),
                ),
              ],
            ),
            data: (alerts) {
              if (alerts.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * 0.7,
                      child: EmptyView(
                        icon: Icons.notifications_off_rounded,
                        title: l10n.alertsEmpty,
                        message: l10n.alertsEmptyBody,
                      ),
                    ),
                  ],
                );
              }

              // Newest first, tolerating rows with no timestamp by keeping them
              // in the order the backend returned.
              final sorted = [...alerts]..sort((a, b) {
                  final aTime = a.createdAt;
                  final bTime = b.createdAt;
                  if (aTime == null || bTime == null) return 0;
                  return bTime.compareTo(aTime);
                });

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
                        ScreenHeader(title: l10n.alertsTitle),
                        const SizedBox(height: AppSpace.xl),
                        for (var i = 0; i < sorted.length; i++) ...[
                          _AlertRow(alert: sorted[i], l10n: l10n),
                          if (i != sorted.length - 1)
                            const SizedBox(height: AppSpace.md),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert, required this.l10n});

  final Alert alert;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.forAlert(alert.severity);
    final locale = Localizations.localeOf(context).toLanguageTag();

    return SurfaceCard(
      borderColor: alert.isRead ? null : style.border,
      backgroundColor:
          alert.isRead ? null : style.color.withValues(alpha: 0.07),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: style.color.withValues(alpha: 0.16),
              borderRadius: AppRadius.sm,
            ),
            child: Icon(
              AgentIcons.forAgent(alert.agentType),
              size: 18,
              color: style.color,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.agentLabel(alert.agentType).toUpperCase(),
                      style: AppText.label.copyWith(color: style.color),
                    ),
                    const Spacer(),
                    if (alert.createdAt != null)
                      Text(
                        Fmt.relativeTime(alert.createdAt!, l10n, locale),
                        style: AppText.caption.copyWith(fontSize: 11),
                      ),
                    // An unread marker, not a colour change alone, so the state
                    // survives a colour-blind reading.
                    if (!alert.isRead) ...[
                      const SizedBox(width: AppSpace.sm),
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: style.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  // Prefer the backend's copy; fall back to the localized
                  // recommendation so a Tamil reader is never shown English.
                  alert.title ??
                      l10n.recommendationTitle(alert.recommendationCode),
                  style: AppText.bodyStrong,
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  alert.message ??
                      l10n.recommendationBody(alert.recommendationCode),
                  style: AppText.body,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
