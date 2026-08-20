// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'SolarNexus';

  @override
  String get appTagline => 'Your rooftop, watched by three agents.';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navPerformance => 'Performance';

  @override
  String get navForecast => 'Forecast';

  @override
  String get navAdvocate => 'Billing';

  @override
  String get navAlerts => 'Alerts';

  @override
  String get navSettings => 'Settings';

  @override
  String get actionRetry => 'Try again';

  @override
  String get actionRefresh => 'Refresh';

  @override
  String get actionSignIn => 'Sign in';

  @override
  String get actionSignOut => 'Sign out';

  @override
  String get actionSignUp => 'Create account';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionViewDetails => 'View details';

  @override
  String get actionDismiss => 'Dismiss';

  @override
  String get actionSeeAll => 'See all';

  @override
  String get authWelcomeTitle => 'Know what your roof is really doing.';

  @override
  String get authWelcomeBody =>
      'SolarNexus checks your generation, your bill and next week\'s weather, then tells you what to do about it.';

  @override
  String get authEmail => 'Email';

  @override
  String get authPassword => 'Password';

  @override
  String get authEmailHint => 'you@example.com';

  @override
  String get authNoAccount => 'No account yet?';

  @override
  String get authHaveAccount => 'Already have an account?';

  @override
  String get authInvalidEmail => 'Enter a valid email address.';

  @override
  String get authShortPassword => 'Password must be at least 6 characters.';

  @override
  String get authDemoMode => 'Continue without an account';

  @override
  String get authDemoModeHint => 'Explore SolarNexus with sample data.';

  @override
  String dashboardGreeting(String partOfDay) {
    return 'Good $partOfDay';
  }

  @override
  String get dashboardPartMorning => 'morning';

  @override
  String get dashboardPartAfternoon => 'afternoon';

  @override
  String get dashboardPartEvening => 'evening';

  @override
  String dashboardSystemSummary(String capacity) {
    return '$capacity kW rooftop system';
  }

  @override
  String get dashboardGeneratingNow => 'Generating now';

  @override
  String get dashboardTodayEnergy => 'Today\'s energy';

  @override
  String get dashboardAgentsTitle => 'Your agents';

  @override
  String get dashboardAlertsTitle => 'Needs your attention';

  @override
  String get dashboardNoAlerts => 'Nothing needs your attention.';

  @override
  String get dashboardNoAlertsBody =>
      'All three agents report normal operation.';

  @override
  String get performanceTitle => 'Performance';

  @override
  String get performanceSubtitle => 'How your panels are actually doing';

  @override
  String get performanceScore => 'Performance score';

  @override
  String get performanceRatio => 'Performance ratio';

  @override
  String get performanceActual => 'Actual power';

  @override
  String get performanceExpected => 'Expected power';

  @override
  String get performanceEnergyLoss => 'Energy lost';

  @override
  String get performanceFinancialLoss => 'Money lost';

  @override
  String get performanceCause => 'Likely cause';

  @override
  String performanceConfidence(String percent) {
    return '$percent% confidence';
  }

  @override
  String get performanceHistory => 'Recent days';

  @override
  String get performanceHistoryEmpty => 'No performance history yet.';

  @override
  String get performanceHistoryEmptyBody =>
      'Results appear here once your system reports telemetry.';

  @override
  String get performanceLossBreakdown => 'Today\'s loss breakdown';

  @override
  String performanceLossShare(String percent) {
    return '$percent% of today\'s loss';
  }

  @override
  String get performanceLossRecoverable => 'Recoverable';

  @override
  String get performanceLossUnrecoverable => 'Not recoverable';

  @override
  String get performanceTomorrow => 'Tomorrow\'s outlook';

  @override
  String get performanceTomorrowGeneration => 'Expected generation';

  @override
  String get performanceTomorrowLoss => 'Expected loss';

  @override
  String get performanceRiskLow => 'Low risk';

  @override
  String get performanceRiskMedium => 'Medium risk';

  @override
  String get performanceRiskHigh => 'High risk';

  @override
  String get performanceRiskPreventable => 'Preventable';

  @override
  String get forecastTitle => 'Forecast';

  @override
  String get forecastSubtitle => 'Next 7 days of generation vs your usage';

  @override
  String get forecastPredicted => 'Predicted generation';

  @override
  String get forecastConsumption => 'Expected usage';

  @override
  String get forecastShortfall => 'Shortfall';

  @override
  String get forecastSurplus => 'Surplus';

  @override
  String get forecastBattery => 'Battery capacity';

  @override
  String get forecastDaily => 'Day by day';

  @override
  String get forecastCloudCover => 'Cloud cover';

  @override
  String get forecastIrradiance => 'Irradiance';

  @override
  String get forecastEmpty => 'No forecast available.';

  @override
  String get forecastEmptyBody =>
      'The forecast agent needs weather data and a system profile.';

  @override
  String get advocateTitle => 'Billing';

  @override
  String get advocateSubtitle =>
      'Whether you were credited for what you exported';

  @override
  String get advocateExported => 'You exported';

  @override
  String get advocateCredited => 'You were credited';

  @override
  String get advocateExpected => 'You should have been credited';

  @override
  String get advocateDifference => 'Difference';

  @override
  String get advocateFinancialImpact => 'Worth';

  @override
  String get advocateExplanation => 'What this means';

  @override
  String get advocateEmpty => 'No billing result yet.';

  @override
  String get advocateEmptyBody =>
      'Add a billing record and the advocate agent will check it.';

  @override
  String get auditTitle => 'Billing audit';

  @override
  String get auditSubtitle => 'Your meter readings, checked against every bill';

  @override
  String get auditRecoverable => 'Recoverable';

  @override
  String get auditRecoverableHint =>
      'Missing credit across every month audited so far';

  @override
  String get auditMeterExport => 'Your meter';

  @override
  String get auditBilledCredit => 'They credited';

  @override
  String get auditExpectedYield => 'Physics says';

  @override
  String get auditDiscrepancy => 'Shortfall';

  @override
  String get auditFinancialLoss => 'Worth';

  @override
  String auditMonthsShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months short',
      one: '1 month short',
      zero: 'No months short',
    );
    return '$_temp0';
  }

  @override
  String get billTitle => 'Bill breakdown';

  @override
  String get billImportUnits => 'Import Units';

  @override
  String get billExportUnitsCredited => 'Export Units (Credited)';

  @override
  String get billNetBilledUnits => 'Net Billed Units';

  @override
  String get billEnergyCharge => 'Energy Charge';

  @override
  String get billFixedCharges => 'Fixed Charges';

  @override
  String get billTotalPayable => 'TOTAL AMOUNT PAYABLE';

  @override
  String billRateNote(String rate, String load) {
    return 'At $rate per unit · $load kW sanctioned load';
  }

  @override
  String get billUnderCreditedTitle => 'Under-credited units';

  @override
  String billUnderCreditedBody(String units) {
    return 'Your meter recorded $units kWh more export than the DISCOM credited. This is a separate dispute figure — it does not change the amount payable above.';
  }

  @override
  String get billUnavailable => 'No amount payable yet';

  @override
  String get billUnavailableBody =>
      'Upload this cycle\'s DISCOM bill so the import units and rate can be read.';

  @override
  String get auditHealthBalanced => 'Balanced';

  @override
  String get auditHealthLogged => 'Discrepancy logged';

  @override
  String get auditHealthDisputeReady => 'Dispute ready';

  @override
  String get auditLedgerTitle => 'Evidence ledger';

  @override
  String get auditLedgerSubtitle => 'One row per billing cycle';

  @override
  String get auditChartTitle => 'Meter against bill';

  @override
  String get auditChartLegendMeter => 'Meter export';

  @override
  String get auditChartLegendBilled => 'DISCOM credit';

  @override
  String get auditEmpty => 'No evidence logged yet.';

  @override
  String get auditEmptyBody =>
      'Photograph your net meter and upload a bill. Once both are in, every month is checked automatically.';

  @override
  String get auditAddEvidence => 'Add evidence';

  @override
  String auditThreshold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'A petition is offered once $count months are short.',
      one: 'A petition is offered once 1 month is short.',
    );
    return '$_temp0';
  }

  @override
  String auditSystemLine(String capacity, String discom) {
    return '$capacity kW rooftop solar · $discom · Active audit';
  }

  @override
  String get ledgerStatusMatched => 'Matched';

  @override
  String get ledgerStatusUnderCredited => 'Under-credited';

  @override
  String get ledgerStatusDisputeFiled => 'Dispute filed';

  @override
  String get ledgerStatusAwaiting => 'Awaiting evidence';

  @override
  String get anomalyBillingError => 'Billing error';

  @override
  String get anomalyBillingErrorBody =>
      'Your system generated normally and the meter recorded the export, but the bill credited less. This is the DISCOM\'s to correct.';

  @override
  String get anomalyHardwareFault => 'Check your inverter';

  @override
  String get anomalyHardwareFaultBody =>
      'There was sunlight, but the meter recorded no export. That points to a trip or a fault on your side, not a billing mistake.';

  @override
  String get anomalyMeterDefect => 'Meter reading looks wrong';

  @override
  String get anomalyMeterDefectBody =>
      'This reading cannot be reconciled with the weather for the period. Ask for the meter to be tested before filing anything.';

  @override
  String get anomalyNone => 'Nothing to dispute';

  @override
  String get anomalyNoneBody => 'Meter and bill agree for this cycle.';

  @override
  String get ingestTitle => 'Add evidence';

  @override
  String get ingestTabMeter => 'Scan net meter';

  @override
  String get ingestTabBill => 'Upload bill';

  @override
  String get ingestMeterPrompt => 'Photograph the meter display';

  @override
  String get ingestMeterHint =>
      'Fit the digits inside the frame. Hold steady — glare is the usual cause of a misread.';

  @override
  String get ingestBillPrompt => 'Upload your electricity bill';

  @override
  String get ingestBillHint =>
      'PDF, PNG or JPG. The export credit line is what we read.';

  @override
  String get ingestTakePhoto => 'Take photo';

  @override
  String get ingestChooseImage => 'Choose image';

  @override
  String get ingestChooseFile => 'Choose file';

  @override
  String get ingestReading => 'Reading the display…';

  @override
  String get ingestParsing => 'Reading the bill…';

  @override
  String get ingestExtractedExport => 'Exported units';

  @override
  String get ingestExtractedCredit => 'Credited units';

  @override
  String get ingestConfirmTitle => 'Check this reading';

  @override
  String get ingestConfirmBody =>
      'Compare it against the photo. Correct it if the digits are wrong.';

  @override
  String get ingestLowConfidence =>
      'Some digits were unclear — please confirm.';

  @override
  String get ingestPeriodLabel => 'Billing cycle';

  @override
  String get ingestPeriodHint => 'e.g. July 2026';

  @override
  String get ingestSave => 'Save to ledger';

  @override
  String get ingestSaved => 'Saved to your ledger';

  @override
  String get ingestRetake => 'Retake';

  @override
  String get ingestReplace => 'Choose another';

  @override
  String get ingestNeedsPeriod => 'Enter the billing cycle this belongs to.';

  @override
  String get ingestAccountNo => 'Account no.';

  @override
  String get ingestBillingCycle => 'Cycle type';

  @override
  String get ingestBilledImport => 'Billed import';

  @override
  String get ingestNetBilled => 'Net billed';

  @override
  String get ingestTariff => 'Tariff rate';

  @override
  String get ingestExtractedFrom => 'Read from your bill';

  @override
  String get ingestImportedUnits => 'Imported units';

  @override
  String get petitionTitle => 'CGRF petition';

  @override
  String get petitionSubtitle =>
      'A formal grievance, filled in from your ledger';

  @override
  String get petitionGenerate => 'Prepare petition';

  @override
  String get petitionGenerating => 'Assembling your petition…';

  @override
  String get petitionClaimed => 'Claiming';

  @override
  String get petitionPeriods => 'Cycles covered';

  @override
  String get petitionForum => 'Filing with';

  @override
  String get petitionLegalBasis => 'Legal basis';

  @override
  String get petitionAttachments => 'Attached evidence';

  @override
  String get petitionPreview => 'What will be filed';

  @override
  String get petitionDownload => 'Download PDF';

  @override
  String get petitionSubmit => 'Submit to grievance portal';

  @override
  String get petitionSubmitted => 'Petition filed';

  @override
  String get petitionSubmittedBody =>
      'Keep your reference number. The forum must respond within the statutory period.';

  @override
  String get petitionReference => 'Reference';

  @override
  String get petitionNotReady => 'Not enough evidence yet';

  @override
  String get petitionNotReadyBody =>
      'Log at least two under-credited cycles before filing. A single month is usually settled faster by asking the DISCOM directly.';

  @override
  String get petitionDisclaimer =>
      'Review every figure before filing. You are submitting this in your own name.';

  @override
  String get petitionUpload => 'Upload';

  @override
  String get petitionEditPreview => 'Edit this text';

  @override
  String get petitionSavePreview => 'Save';

  @override
  String get petitionCancelPreview => 'Cancel';

  @override
  String get petitionAccountNoLabel => 'Consumer account number';

  @override
  String get petitionAccountNoHint => 'e.g. 072440121782';

  @override
  String get petitionAccountNoSave => 'Save';

  @override
  String get petitionAccountNoSaved => 'Consumer account number saved';

  @override
  String get petitionPreviewSaved => 'Petition text updated';

  @override
  String get petitionEvidenceSaved => 'Evidence added to this petition';

  @override
  String get alertsTitle => 'Alerts';

  @override
  String get alertsEmpty => 'No alerts.';

  @override
  String get alertsEmptyBody =>
      'You\'re all clear. New alerts from any agent appear here.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsLanguageTamil => 'தமிழ்';

  @override
  String get settingsConnection => 'Connection';

  @override
  String get settingsApiBaseUrl => 'API base URL';

  @override
  String get settingsDataSource => 'Data source';

  @override
  String get settingsDataSourceMock => 'Sample data';

  @override
  String get settingsDataSourceLive => 'Live backend (Performance only)';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsAbout => 'About';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get statusNormal => 'Normal';

  @override
  String get statusWarning => 'Warning';

  @override
  String get statusCritical => 'Critical';

  @override
  String get statusInfo => 'Info';

  @override
  String get statusVerified => 'Verified';

  @override
  String get statusDiscrepancy => 'Discrepancy';

  @override
  String get statusNeedsReview => 'Needs review';

  @override
  String get causeNormal => 'Operating normally';

  @override
  String get causeWeather => 'Weather';

  @override
  String get causeSoiling => 'Dust on panels';

  @override
  String get causeShading => 'Shading';

  @override
  String get causeClipping => 'Inverter clipping';

  @override
  String get causeFault => 'Equipment fault';

  @override
  String get causeUnknown => 'Unknown';

  @override
  String get recCleanPanels => 'Clean your panels';

  @override
  String get recCleanPanelsBody =>
      'Dust is cutting your output. A wash should recover most of it.';

  @override
  String get recCheckShading => 'Check for shading';

  @override
  String get recCheckShadingBody =>
      'Something is blocking light — a branch, a pole or a new structure.';

  @override
  String get recCheckInverter => 'Check your inverter';

  @override
  String get recCheckInverterBody =>
      'The inverter is not converting what the panels are producing.';

  @override
  String get recMonitor => 'Keep monitoring';

  @override
  String get recMonitorBody =>
      'Nothing to do right now. We\'ll tell you if that changes.';

  @override
  String get recPrepareBackup => 'Prepare backup power';

  @override
  String get recPrepareBackupBody =>
      'Generation will not cover your usage. Charge your battery while you can.';

  @override
  String get recReduceUsage => 'Reduce usage';

  @override
  String get recReduceUsageBody =>
      'Shift heavy appliances to the sunniest hours this week.';

  @override
  String get recReviewBill => 'Review your bill';

  @override
  String get recReviewBillBody =>
      'Your credited export does not match what you sent to the grid.';

  @override
  String get recReduceUsageAndPrepareBackup => 'Cut usage and prepare backup';

  @override
  String get recReduceUsageAndPrepareBackupBody =>
      'A shortfall is coming. Do both to ride it out.';

  @override
  String get unitKw => 'kW';

  @override
  String get unitKwh => 'kWh';

  @override
  String get unitInr => '₹';

  @override
  String get unitPercent => '%';

  @override
  String get unitWm2 => 'W/m²';

  @override
  String get stateLoading => 'Loading…';

  @override
  String stateStale(String time) {
    return 'Showing data from $time';
  }

  @override
  String get stateOffline => 'You\'re offline';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get errorNetwork => 'Can\'t reach SolarNexus. Check your connection.';

  @override
  String get errorTimeout => 'The server took too long to respond.';

  @override
  String get errorUnauthenticated => 'Sign in to continue.';

  @override
  String get errorUnauthorized => 'You don\'t have access to this.';

  @override
  String get errorNotFound => 'We couldn\'t find that.';

  @override
  String get errorValidation => 'Some of the details were rejected.';

  @override
  String get errorServiceUnavailable =>
      'A service SolarNexus depends on is unavailable. Try again shortly.';

  @override
  String get errorWeatherUnavailable =>
      'Weather data is temporarily unavailable.';

  @override
  String get errorUnknown => 'An unexpected error occurred.';

  @override
  String get timeJustNow => 'just now';

  @override
  String timeMinutesAgo(int count) {
    return '${count}m ago';
  }

  @override
  String timeHoursAgo(int count) {
    return '${count}h ago';
  }

  @override
  String timeDaysAgo(int count) {
    return '${count}d ago';
  }
}
