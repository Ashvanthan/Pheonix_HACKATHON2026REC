import '../../data/models/enums.dart';
import '../../l10n/generated/app_localizations.dart';
import '../api/api_exception.dart';

/// Turns contract enum values into localized text.
///
/// This is the only place wire values become human words. Screens pass the enum
/// straight through, which is what lets Tamil and English stay in step and
/// satisfies the rule that the UI never parses English sentences from the
/// backend.
extension EnumLabels on AppLocalizations {
  String performanceStatusLabel(PerformanceStatus status) {
    switch (status) {
      case PerformanceStatus.normal:
        return statusNormal;
      case PerformanceStatus.warning:
        return statusWarning;
      case PerformanceStatus.critical:
        return statusCritical;
    }
  }

  String forecastSeverityLabel(ForecastSeverity severity) {
    switch (severity) {
      case ForecastSeverity.info:
        return statusInfo;
      case ForecastSeverity.warning:
        return statusWarning;
      case ForecastSeverity.critical:
        return statusCritical;
    }
  }

  String advocateStatusLabel(AdvocateStatus status) {
    switch (status) {
      case AdvocateStatus.verified:
        return statusVerified;
      case AdvocateStatus.discrepancy:
        return statusDiscrepancy;
      case AdvocateStatus.needsReview:
        return statusNeedsReview;
    }
  }

  String alertSeverityLabel(AlertSeverity severity) {
    switch (severity) {
      case AlertSeverity.info:
        return statusInfo;
      case AlertSeverity.warning:
        return statusWarning;
      case AlertSeverity.critical:
        return statusCritical;
    }
  }

  String causeLabel(PerformanceCause cause) {
    switch (cause) {
      case PerformanceCause.normal:
        return causeNormal;
      case PerformanceCause.weather:
        return causeWeather;
      case PerformanceCause.soiling:
        return causeSoiling;
      case PerformanceCause.shading:
        return causeShading;
      case PerformanceCause.clipping:
        return causeClipping;
      case PerformanceCause.fault:
        return causeFault;
      case PerformanceCause.unknown:
        return causeUnknown;
    }
  }

  String ledgerStatusLabel(LedgerStatus status) {
    switch (status) {
      case LedgerStatus.matched:
        return ledgerStatusMatched;
      case LedgerStatus.underCredited:
        return ledgerStatusUnderCredited;
      case LedgerStatus.disputeFiled:
        return ledgerStatusDisputeFiled;
      case LedgerStatus.awaitingEvidence:
        return ledgerStatusAwaiting;
    }
  }

  /// The forensic verdict's headline. This is the sentence that decides whether
  /// the user files a petition or calls an electrician, so it names the
  /// responsible party plainly.
  String anomalyLabel(AnomalyClass value) {
    switch (value) {
      case AnomalyClass.discomBillingError:
        return anomalyBillingError;
      case AnomalyClass.inverterTripOrHardwareFault:
        return anomalyHardwareFault;
      case AnomalyClass.meterDefect:
        return anomalyMeterDefect;
      case AnomalyClass.none:
      case AnomalyClass.unknown:
        return anomalyNone;
    }
  }

  String anomalyBody(AnomalyClass value) {
    switch (value) {
      case AnomalyClass.discomBillingError:
        return anomalyBillingErrorBody;
      case AnomalyClass.inverterTripOrHardwareFault:
        return anomalyHardwareFaultBody;
      case AnomalyClass.meterDefect:
        return anomalyMeterDefectBody;
      case AnomalyClass.none:
      case AnomalyClass.unknown:
        return anomalyNoneBody;
    }
  }

  String agentLabel(AgentType type) {
    switch (type) {
      case AgentType.performance:
        return performanceTitle;
      case AgentType.forecast:
        return forecastTitle;
      case AgentType.advocate:
        return advocateTitle;
      case AgentType.unknown:
        return appName;
    }
  }

  /// The headline of a recommendation — an imperative the user can act on.
  String recommendationTitle(RecommendationCode code) {
    switch (code) {
      case RecommendationCode.cleanPanels:
        return recCleanPanels;
      case RecommendationCode.checkShading:
        return recCheckShading;
      case RecommendationCode.checkInverter:
        return recCheckInverter;
      case RecommendationCode.monitor:
        return recMonitor;
      case RecommendationCode.prepareBackup:
        return recPrepareBackup;
      case RecommendationCode.reduceUsage:
        return recReduceUsage;
      case RecommendationCode.reviewBill:
        return recReviewBill;
      case RecommendationCode.reduceUsageAndPrepareBackup:
        return recReduceUsageAndPrepareBackup;
      case RecommendationCode.unknown:
        return recMonitor;
    }
  }

  /// The supporting sentence explaining why the action helps.
  String recommendationBody(RecommendationCode code) {
    switch (code) {
      case RecommendationCode.cleanPanels:
        return recCleanPanelsBody;
      case RecommendationCode.checkShading:
        return recCheckShadingBody;
      case RecommendationCode.checkInverter:
        return recCheckInverterBody;
      case RecommendationCode.monitor:
        return recMonitorBody;
      case RecommendationCode.prepareBackup:
        return recPrepareBackupBody;
      case RecommendationCode.reduceUsage:
        return recReduceUsageBody;
      case RecommendationCode.reviewBill:
        return recReviewBillBody;
      case RecommendationCode.reduceUsageAndPrepareBackup:
        return recReduceUsageAndPrepareBackupBody;
      case RecommendationCode.unknown:
        return recMonitorBody;
    }
  }

  /// User-facing copy for a failure. Backend `message` text is never shown —
  /// only this mapping, so no stack trace can reach the screen (Section 12).
  String apiErrorMessage(ApiException error) {
    // A known error code gets more specific copy than its HTTP status alone.
    if (error.code == 'WEATHER_SERVICE_UNAVAILABLE') {
      return errorWeatherUnavailable;
    }
    switch (error.kind) {
      case ApiErrorKind.network:
        return errorNetwork;
      case ApiErrorKind.timeout:
        return errorTimeout;
      case ApiErrorKind.badRequest:
        return errorValidation;
      case ApiErrorKind.unauthenticated:
        return errorUnauthenticated;
      case ApiErrorKind.unauthorized:
        return errorUnauthorized;
      case ApiErrorKind.notFound:
        return errorNotFound;
      case ApiErrorKind.validation:
        return errorValidation;
      case ApiErrorKind.serviceUnavailable:
        return errorServiceUnavailable;
      case ApiErrorKind.unknown:
        return errorUnknown;
    }
  }
}
