import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/data_providers.dart';
import '../screens/advocate_screen.dart';
import '../screens/alerts_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/forecast_screen.dart';
import '../screens/performance_screen.dart';
import '../screens/settings_screen.dart';
import '../widgets/page_scaffold.dart';

/// The five destinations, declared once and rendered by either navigation
/// affordance.
class _Destination {
  const _Destination(this.icon, this.selectedIcon, this.labelOf);

  final IconData icon;
  final IconData selectedIcon;
  final String Function(AppLocalizations) labelOf;
}

const List<_Destination> _destinations = [
  _Destination(
    Icons.dashboard_outlined,
    Icons.dashboard_rounded,
    _dashboardLabel,
  ),
  _Destination(
    Icons.solar_power_outlined,
    Icons.solar_power_rounded,
    _performanceLabel,
  ),
  _Destination(
    Icons.calendar_month_outlined,
    Icons.calendar_month_rounded,
    _forecastLabel,
  ),
  _Destination(
    Icons.receipt_long_outlined,
    Icons.receipt_long_rounded,
    _advocateLabel,
  ),
  _Destination(
    Icons.notifications_none_rounded,
    Icons.notifications_rounded,
    _alertsLabel,
  ),
];

String _dashboardLabel(AppLocalizations l) => l.navDashboard;
String _performanceLabel(AppLocalizations l) => l.navPerformance;
String _forecastLabel(AppLocalizations l) => l.navForecast;
String _advocateLabel(AppLocalizations l) => l.navAdvocate;
String _alertsLabel(AppLocalizations l) => l.navAlerts;

/// Hosts the five main screens behind one navigation model.
///
/// Below 900px the destinations sit in a bottom bar, which is where a thumb
/// reaches on a phone. At and above it they move to a side rail, so a browser
/// window does not waste its height on a horizontal bar. The screens themselves
/// are identical in both cases — only the chrome changes.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  /// Keeps each tab's scroll position and provider subscriptions alive as the
  /// user moves between them.
  final _navigatorKeys = List.generate(5, (_) => GlobalKey());

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expanded = Breakpoints.isExpanded(context);
    final unread = ref.watch(unreadAlertCountProvider);

    final body = IndexedStack(
      index: _index,
      children: [
        KeyedSubtree(key: _navigatorKeys[0], child: const DashboardScreen()),
        KeyedSubtree(key: _navigatorKeys[1], child: const PerformanceScreen()),
        KeyedSubtree(key: _navigatorKeys[2], child: const ForecastScreen()),
        KeyedSubtree(key: _navigatorKeys[3], child: const AdvocateScreen()),
        KeyedSubtree(key: _navigatorKeys[4], child: const AlertsScreen()),
      ],
    );

    if (expanded) {
      return Scaffold(
        body: Row(
          children: [
            _SideRail(
              index: _index,
              onSelect: _select,
              unreadCount: unread,
              l10n: l10n,
            ),
            const VerticalDivider(width: 1, color: AppColors.grid),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          for (var i = 0; i < _destinations.length; i++)
            NavigationDestination(
              icon: _BadgedIcon(
                icon: _destinations[i].icon,
                // Only the alerts tab carries a count.
                count: i == 4 ? unread : 0,
              ),
              selectedIcon: _BadgedIcon(
                icon: _destinations[i].selectedIcon,
                count: i == 4 ? unread : 0,
              ),
              label: _destinations[i].labelOf(l10n),
            ),
        ],
      ),
    );
  }
}

/// The wide-layout navigation, with the app mark at the top and settings pinned
/// to the bottom where a rail has room for it.
class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.index,
    required this.onSelect,
    required this.unreadCount,
    required this.l10n,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final int unreadCount;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 232,
      color: AppColors.panel,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.xl,
                AppSpace.xl,
                AppSpace.lg,
                AppSpace.xl,
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.amber, AppColors.amberDeep],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: AppRadius.sm,
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      size: 18,
                      color: AppColors.onAmber,
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Text(
                      l10n.appName,
                      style: AppText.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                children: [
                  for (var i = 0; i < _destinations.length; i++)
                    _RailItem(
                      icon: index == i
                          ? _destinations[i].selectedIcon
                          : _destinations[i].icon,
                      label: _destinations[i].labelOf(l10n),
                      selected: index == i,
                      count: i == 4 ? unreadCount : 0,
                      onTap: () => onSelect(i),
                    ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.grid),
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: _RailItem(
                icon: Icons.settings_outlined,
                label: l10n.navSettings,
                selected: false,
                count: 0,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.amber : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Material(
        color: selected
            ? AppColors.amber.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: AppRadius.md,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.md,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.md,
            ),
            child: Row(
              children: [
                Icon(icon, size: 21, color: color),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(
                    label,
                    style: AppText.body.copyWith(
                      color: color,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (count > 0) _CountBadge(count: count),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Icon with an unread count. The badge is suppressed at zero rather than
/// showing "0", which would read as a state worth noticing.
class _BadgedIcon extends StatelessWidget {
  const _BadgedIcon({required this.icon, required this.count});

  final IconData icon;
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return Icon(icon);

    return Badge(
      backgroundColor: AppColors.coral,
      textColor: AppColors.textPrimary,
      label: Text(count > 9 ? '9+' : '$count'),
      child: Icon(icon),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: const BoxDecoration(
        color: AppColors.coral,
        borderRadius: AppRadius.pill,
      ),
      child: Text(
        count > 9 ? '9+' : '$count',
        style: AppText.caption.copyWith(
          color: AppColors.textPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
