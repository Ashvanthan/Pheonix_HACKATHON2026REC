import 'package:flutter/material.dart';

import '../../data/models/enums.dart';
import 'app_colors.dart';

/// The visual vocabulary for a contract status value.
///
/// Every status-bearing widget resolves through here, so `warning` looks
/// identical whether it came from the Performance agent or the Forecast agent,
/// and a user learns the colour once.
class StatusStyle {
  const StatusStyle({
    required this.color,
    required this.icon,
  });

  final Color color;
  final IconData icon;

  /// A low-opacity fill of the same hue, for chip and card backgrounds.
  Color get surface => color.withValues(alpha: 0.14);

  /// A mid-opacity border, for outlining a status card.
  Color get border => color.withValues(alpha: 0.34);

  static const StatusStyle _normal =
      StatusStyle(color: AppColors.teal, icon: Icons.check_circle_rounded);
  static const StatusStyle _warning =
      StatusStyle(color: AppColors.saffron, icon: Icons.error_rounded);
  static const StatusStyle _critical =
      StatusStyle(color: AppColors.coral, icon: Icons.warning_rounded);
  static const StatusStyle _info =
      StatusStyle(color: AppColors.sky, icon: Icons.info_rounded);

  static StatusStyle forPerformance(PerformanceStatus status) {
    switch (status) {
      case PerformanceStatus.normal:
        return _normal;
      case PerformanceStatus.warning:
        return _warning;
      case PerformanceStatus.critical:
        return _critical;
    }
  }

  static StatusStyle forForecast(ForecastSeverity severity) {
    switch (severity) {
      case ForecastSeverity.info:
        return _info;
      case ForecastSeverity.warning:
        return _warning;
      case ForecastSeverity.critical:
        return _critical;
    }
  }

  static StatusStyle forAdvocate(AdvocateStatus status) {
    switch (status) {
      case AdvocateStatus.verified:
        return _normal;
      case AdvocateStatus.discrepancy:
        return _critical;
      case AdvocateStatus.needsReview:
        return _warning;
    }
  }

  static StatusStyle forLedger(LedgerStatus status) {
    switch (status) {
      case LedgerStatus.matched:
        return _normal;
      case LedgerStatus.underCredited:
        return _critical;
      case LedgerStatus.disputeFiled:
        // Filed is neither good nor bad — it is in progress, so it takes the
        // neutral notice colour rather than staying alarming.
        return _info;
      case LedgerStatus.awaitingEvidence:
        return const StatusStyle(
          color: AppColors.textMuted,
          icon: Icons.hourglass_empty_rounded,
        );
    }
  }

  /// A billing error is the only classification that reads as the utility's
  /// fault, so it takes the alarming colour; hardware problems are the user's
  /// to fix and take the warning colour instead.
  static StatusStyle forAnomaly(AnomalyClass value) {
    switch (value) {
      case AnomalyClass.discomBillingError:
        return const StatusStyle(
          color: AppColors.coral,
          icon: Icons.gavel_rounded,
        );
      case AnomalyClass.inverterTripOrHardwareFault:
        return const StatusStyle(
          color: AppColors.saffron,
          icon: Icons.electrical_services_rounded,
        );
      case AnomalyClass.meterDefect:
        return const StatusStyle(
          color: AppColors.saffron,
          icon: Icons.speed_rounded,
        );
      case AnomalyClass.none:
      case AnomalyClass.unknown:
        return _normal;
    }
  }

  static StatusStyle forAlert(AlertSeverity severity) {
    switch (severity) {
      case AlertSeverity.info:
        return _info;
      case AlertSeverity.warning:
        return _warning;
      case AlertSeverity.critical:
        return _critical;
    }
  }

  /// The dot colour for one cause in a loss breakdown — reuses the same three
  /// status hues rather than inventing a per-cause palette.
  static StatusStyle forCause(PerformanceCause cause) {
    switch (cause) {
      case PerformanceCause.normal:
        return _normal;
      case PerformanceCause.weather:
        return _info;
      case PerformanceCause.soiling:
      case PerformanceCause.shading:
        return _warning;
      case PerformanceCause.clipping:
        return _info;
      case PerformanceCause.fault:
        return _critical;
      case PerformanceCause.unknown:
        return const StatusStyle(color: AppColors.textMuted, icon: Icons.help_outline_rounded);
    }
  }

  /// Wraps an arbitrary colour for widgets, like [StatusChip], that need a
  /// [StatusStyle] but the colour comes from display-only backend text (e.g.
  /// prediction risk level) rather than a shared contract enum.
  static StatusStyle raw(Color color) =>
      StatusStyle(color: color, icon: Icons.circle);
}

/// Icons for each agent, used in alerts and navigation.
class AgentIcons {
  const AgentIcons._();

  static IconData forAgent(AgentType type) {
    switch (type) {
      case AgentType.performance:
        return Icons.solar_power_rounded;
      case AgentType.forecast:
        return Icons.calendar_month_rounded;
      case AgentType.advocate:
        return Icons.receipt_long_rounded;
      case AgentType.unknown:
        return Icons.bolt_rounded;
    }
  }

  /// Icon for the action a recommendation asks the user to take.
  static IconData forRecommendation(RecommendationCode code) {
    switch (code) {
      case RecommendationCode.cleanPanels:
        return Icons.cleaning_services_rounded;
      case RecommendationCode.checkShading:
        return Icons.filter_drama_rounded;
      case RecommendationCode.checkInverter:
        return Icons.electrical_services_rounded;
      case RecommendationCode.monitor:
        return Icons.visibility_rounded;
      case RecommendationCode.prepareBackup:
        return Icons.battery_charging_full_rounded;
      case RecommendationCode.reduceUsage:
        return Icons.trending_down_rounded;
      case RecommendationCode.reviewBill:
        return Icons.gavel_rounded;
      case RecommendationCode.reduceUsageAndPrepareBackup:
        return Icons.shield_moon_rounded;
      case RecommendationCode.unknown:
        return Icons.lightbulb_outline_rounded;
    }
  }
}
