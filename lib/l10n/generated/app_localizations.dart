import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ta.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ta'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'SolarNexus'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Your rooftop, watched by three agents.'**
  String get appTagline;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navPerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get navPerformance;

  /// No description provided for @navForecast.
  ///
  /// In en, this message translates to:
  /// **'Forecast'**
  String get navForecast;

  /// No description provided for @navAdvocate.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get navAdvocate;

  /// No description provided for @navAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get navAlerts;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionRetry;

  /// No description provided for @actionRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get actionRefresh;

  /// No description provided for @actionSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get actionSignIn;

  /// No description provided for @actionSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get actionSignOut;

  /// No description provided for @actionSignUp.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get actionSignUp;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @actionViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get actionViewDetails;

  /// No description provided for @actionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get actionDismiss;

  /// No description provided for @actionSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get actionSeeAll;

  /// No description provided for @authWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Know what your roof is really doing.'**
  String get authWelcomeTitle;

  /// No description provided for @authWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'SolarNexus checks your generation, your bill and next week\'s weather, then tells you what to do about it.'**
  String get authWelcomeBody;

  /// No description provided for @authEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPassword;

  /// No description provided for @authEmailHint.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get authEmailHint;

  /// No description provided for @authNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account yet?'**
  String get authNoAccount;

  /// No description provided for @authHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get authHaveAccount;

  /// No description provided for @authInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get authInvalidEmail;

  /// No description provided for @authShortPassword.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters.'**
  String get authShortPassword;

  /// No description provided for @authDemoMode.
  ///
  /// In en, this message translates to:
  /// **'Continue without an account'**
  String get authDemoMode;

  /// No description provided for @authDemoModeHint.
  ///
  /// In en, this message translates to:
  /// **'Explore SolarNexus with sample data.'**
  String get authDemoModeHint;

  /// No description provided for @dashboardGreeting.
  ///
  /// In en, this message translates to:
  /// **'Good {partOfDay}'**
  String dashboardGreeting(String partOfDay);

  /// No description provided for @dashboardPartMorning.
  ///
  /// In en, this message translates to:
  /// **'morning'**
  String get dashboardPartMorning;

  /// No description provided for @dashboardPartAfternoon.
  ///
  /// In en, this message translates to:
  /// **'afternoon'**
  String get dashboardPartAfternoon;

  /// No description provided for @dashboardPartEvening.
  ///
  /// In en, this message translates to:
  /// **'evening'**
  String get dashboardPartEvening;

  /// No description provided for @dashboardSystemSummary.
  ///
  /// In en, this message translates to:
  /// **'{capacity} kW rooftop system'**
  String dashboardSystemSummary(String capacity);

  /// No description provided for @dashboardGeneratingNow.
  ///
  /// In en, this message translates to:
  /// **'Generating now'**
  String get dashboardGeneratingNow;

  /// No description provided for @dashboardTodayEnergy.
  ///
  /// In en, this message translates to:
  /// **'Today\'s energy'**
  String get dashboardTodayEnergy;

  /// No description provided for @dashboardAgentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your agents'**
  String get dashboardAgentsTitle;

  /// No description provided for @dashboardAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Needs your attention'**
  String get dashboardAlertsTitle;

  /// No description provided for @dashboardNoAlerts.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs your attention.'**
  String get dashboardNoAlerts;

  /// No description provided for @dashboardNoAlertsBody.
  ///
  /// In en, this message translates to:
  /// **'All three agents report normal operation.'**
  String get dashboardNoAlertsBody;

  /// No description provided for @performanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get performanceTitle;

  /// No description provided for @performanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How your panels are actually doing'**
  String get performanceSubtitle;

  /// No description provided for @performanceScore.
  ///
  /// In en, this message translates to:
  /// **'Performance score'**
  String get performanceScore;

  /// No description provided for @performanceRatio.
  ///
  /// In en, this message translates to:
  /// **'Performance ratio'**
  String get performanceRatio;

  /// No description provided for @performanceActual.
  ///
  /// In en, this message translates to:
  /// **'Actual power'**
  String get performanceActual;

  /// No description provided for @performanceExpected.
  ///
  /// In en, this message translates to:
  /// **'Expected power'**
  String get performanceExpected;

  /// No description provided for @performanceEnergyLoss.
  ///
  /// In en, this message translates to:
  /// **'Energy lost'**
  String get performanceEnergyLoss;

  /// No description provided for @performanceFinancialLoss.
  ///
  /// In en, this message translates to:
  /// **'Money lost'**
  String get performanceFinancialLoss;

  /// No description provided for @performanceCause.
  ///
  /// In en, this message translates to:
  /// **'Likely cause'**
  String get performanceCause;

  /// No description provided for @performanceConfidence.
  ///
  /// In en, this message translates to:
  /// **'{percent}% confidence'**
  String performanceConfidence(String percent);

  /// No description provided for @performanceHistory.
  ///
  /// In en, this message translates to:
  /// **'Recent days'**
  String get performanceHistory;

  /// No description provided for @performanceHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No performance history yet.'**
  String get performanceHistoryEmpty;

  /// No description provided for @performanceHistoryEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Results appear here once your system reports telemetry.'**
  String get performanceHistoryEmptyBody;

  /// No description provided for @performanceLossBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Today\'s loss breakdown'**
  String get performanceLossBreakdown;

  /// No description provided for @performanceLossShare.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of today\'s loss'**
  String performanceLossShare(String percent);

  /// No description provided for @performanceLossRecoverable.
  ///
  /// In en, this message translates to:
  /// **'Recoverable'**
  String get performanceLossRecoverable;

  /// No description provided for @performanceLossUnrecoverable.
  ///
  /// In en, this message translates to:
  /// **'Not recoverable'**
  String get performanceLossUnrecoverable;

  /// No description provided for @performanceTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow\'s outlook'**
  String get performanceTomorrow;

  /// No description provided for @performanceTomorrowGeneration.
  ///
  /// In en, this message translates to:
  /// **'Expected generation'**
  String get performanceTomorrowGeneration;

  /// No description provided for @performanceTomorrowLoss.
  ///
  /// In en, this message translates to:
  /// **'Expected loss'**
  String get performanceTomorrowLoss;

  /// No description provided for @performanceRiskLow.
  ///
  /// In en, this message translates to:
  /// **'Low risk'**
  String get performanceRiskLow;

  /// No description provided for @performanceRiskMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium risk'**
  String get performanceRiskMedium;

  /// No description provided for @performanceRiskHigh.
  ///
  /// In en, this message translates to:
  /// **'High risk'**
  String get performanceRiskHigh;

  /// No description provided for @performanceRiskPreventable.
  ///
  /// In en, this message translates to:
  /// **'Preventable'**
  String get performanceRiskPreventable;

  /// No description provided for @forecastTitle.
  ///
  /// In en, this message translates to:
  /// **'Forecast'**
  String get forecastTitle;

  /// No description provided for @forecastSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Next 7 days of generation vs your usage'**
  String get forecastSubtitle;

  /// No description provided for @forecastPredicted.
  ///
  /// In en, this message translates to:
  /// **'Predicted generation'**
  String get forecastPredicted;

  /// No description provided for @forecastConsumption.
  ///
  /// In en, this message translates to:
  /// **'Expected usage'**
  String get forecastConsumption;

  /// No description provided for @forecastShortfall.
  ///
  /// In en, this message translates to:
  /// **'Shortfall'**
  String get forecastShortfall;

  /// No description provided for @forecastSurplus.
  ///
  /// In en, this message translates to:
  /// **'Surplus'**
  String get forecastSurplus;

  /// No description provided for @forecastBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery capacity'**
  String get forecastBattery;

  /// No description provided for @forecastDaily.
  ///
  /// In en, this message translates to:
  /// **'Day by day'**
  String get forecastDaily;

  /// No description provided for @forecastCloudCover.
  ///
  /// In en, this message translates to:
  /// **'Cloud cover'**
  String get forecastCloudCover;

  /// No description provided for @forecastIrradiance.
  ///
  /// In en, this message translates to:
  /// **'Irradiance'**
  String get forecastIrradiance;

  /// No description provided for @forecastEmpty.
  ///
  /// In en, this message translates to:
  /// **'No forecast available.'**
  String get forecastEmpty;

  /// No description provided for @forecastEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'The forecast agent needs weather data and a system profile.'**
  String get forecastEmptyBody;

  /// No description provided for @advocateTitle.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get advocateTitle;

  /// No description provided for @advocateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Whether you were credited for what you exported'**
  String get advocateSubtitle;

  /// No description provided for @advocateExported.
  ///
  /// In en, this message translates to:
  /// **'You exported'**
  String get advocateExported;

  /// No description provided for @advocateCredited.
  ///
  /// In en, this message translates to:
  /// **'You were credited'**
  String get advocateCredited;

  /// No description provided for @advocateExpected.
  ///
  /// In en, this message translates to:
  /// **'You should have been credited'**
  String get advocateExpected;

  /// No description provided for @advocateDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get advocateDifference;

  /// No description provided for @advocateFinancialImpact.
  ///
  /// In en, this message translates to:
  /// **'Worth'**
  String get advocateFinancialImpact;

  /// No description provided for @advocateExplanation.
  ///
  /// In en, this message translates to:
  /// **'What this means'**
  String get advocateExplanation;

  /// No description provided for @advocateEmpty.
  ///
  /// In en, this message translates to:
  /// **'No billing result yet.'**
  String get advocateEmpty;

  /// No description provided for @advocateEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add a billing record and the advocate agent will check it.'**
  String get advocateEmptyBody;

  /// No description provided for @auditTitle.
  ///
  /// In en, this message translates to:
  /// **'Billing audit'**
  String get auditTitle;

  /// No description provided for @auditSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your meter readings, checked against every bill'**
  String get auditSubtitle;

  /// No description provided for @auditRecoverable.
  ///
  /// In en, this message translates to:
  /// **'Recoverable'**
  String get auditRecoverable;

  /// No description provided for @auditRecoverableHint.
  ///
  /// In en, this message translates to:
  /// **'Missing credit across every month audited so far'**
  String get auditRecoverableHint;

  /// No description provided for @auditMeterExport.
  ///
  /// In en, this message translates to:
  /// **'Your meter'**
  String get auditMeterExport;

  /// No description provided for @auditBilledCredit.
  ///
  /// In en, this message translates to:
  /// **'They credited'**
  String get auditBilledCredit;

  /// No description provided for @auditExpectedYield.
  ///
  /// In en, this message translates to:
  /// **'Physics says'**
  String get auditExpectedYield;

  /// No description provided for @auditDiscrepancy.
  ///
  /// In en, this message translates to:
  /// **'Shortfall'**
  String get auditDiscrepancy;

  /// No description provided for @auditFinancialLoss.
  ///
  /// In en, this message translates to:
  /// **'Worth'**
  String get auditFinancialLoss;

  /// No description provided for @auditMonthsShort.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No months short} =1{1 month short} other{{count} months short}}'**
  String auditMonthsShort(int count);

  /// No description provided for @billTitle.
  ///
  /// In en, this message translates to:
  /// **'Bill breakdown'**
  String get billTitle;

  /// No description provided for @billImportUnits.
  ///
  /// In en, this message translates to:
  /// **'Import Units'**
  String get billImportUnits;

  /// No description provided for @billExportUnitsCredited.
  ///
  /// In en, this message translates to:
  /// **'Export Units (Credited)'**
  String get billExportUnitsCredited;

  /// No description provided for @billNetBilledUnits.
  ///
  /// In en, this message translates to:
  /// **'Net Billed Units'**
  String get billNetBilledUnits;

  /// No description provided for @billEnergyCharge.
  ///
  /// In en, this message translates to:
  /// **'Energy Charge'**
  String get billEnergyCharge;

  /// No description provided for @billFixedCharges.
  ///
  /// In en, this message translates to:
  /// **'Fixed Charges'**
  String get billFixedCharges;

  /// No description provided for @billTotalPayable.
  ///
  /// In en, this message translates to:
  /// **'TOTAL AMOUNT PAYABLE'**
  String get billTotalPayable;

  /// No description provided for @billRateNote.
  ///
  /// In en, this message translates to:
  /// **'At {rate} per unit · {load} kW sanctioned load'**
  String billRateNote(String rate, String load);

  /// No description provided for @billUnderCreditedTitle.
  ///
  /// In en, this message translates to:
  /// **'Under-credited units'**
  String get billUnderCreditedTitle;

  /// No description provided for @billUnderCreditedBody.
  ///
  /// In en, this message translates to:
  /// **'Your meter recorded {units} kWh more export than the DISCOM credited. This is a separate dispute figure — it does not change the amount payable above.'**
  String billUnderCreditedBody(String units);

  /// No description provided for @billUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No amount payable yet'**
  String get billUnavailable;

  /// No description provided for @billUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'Upload this cycle\'s DISCOM bill so the import units and rate can be read.'**
  String get billUnavailableBody;

  /// No description provided for @auditHealthBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get auditHealthBalanced;

  /// No description provided for @auditHealthLogged.
  ///
  /// In en, this message translates to:
  /// **'Discrepancy logged'**
  String get auditHealthLogged;

  /// No description provided for @auditHealthDisputeReady.
  ///
  /// In en, this message translates to:
  /// **'Dispute ready'**
  String get auditHealthDisputeReady;

  /// No description provided for @auditLedgerTitle.
  ///
  /// In en, this message translates to:
  /// **'Evidence ledger'**
  String get auditLedgerTitle;

  /// No description provided for @auditLedgerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One row per billing cycle'**
  String get auditLedgerSubtitle;

  /// No description provided for @auditChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Meter against bill'**
  String get auditChartTitle;

  /// No description provided for @auditChartLegendMeter.
  ///
  /// In en, this message translates to:
  /// **'Meter export'**
  String get auditChartLegendMeter;

  /// No description provided for @auditChartLegendBilled.
  ///
  /// In en, this message translates to:
  /// **'DISCOM credit'**
  String get auditChartLegendBilled;

  /// No description provided for @auditEmpty.
  ///
  /// In en, this message translates to:
  /// **'No evidence logged yet.'**
  String get auditEmpty;

  /// No description provided for @auditEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Photograph your net meter and upload a bill. Once both are in, every month is checked automatically.'**
  String get auditEmptyBody;

  /// No description provided for @auditAddEvidence.
  ///
  /// In en, this message translates to:
  /// **'Add evidence'**
  String get auditAddEvidence;

  /// No description provided for @auditThreshold.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{A petition is offered once 1 month is short.} other{A petition is offered once {count} months are short.}}'**
  String auditThreshold(int count);

  /// No description provided for @auditSystemLine.
  ///
  /// In en, this message translates to:
  /// **'{capacity} kW rooftop solar · {discom} · Active audit'**
  String auditSystemLine(String capacity, String discom);

  /// No description provided for @ledgerStatusMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get ledgerStatusMatched;

  /// No description provided for @ledgerStatusUnderCredited.
  ///
  /// In en, this message translates to:
  /// **'Under-credited'**
  String get ledgerStatusUnderCredited;

  /// No description provided for @ledgerStatusDisputeFiled.
  ///
  /// In en, this message translates to:
  /// **'Dispute filed'**
  String get ledgerStatusDisputeFiled;

  /// No description provided for @ledgerStatusAwaiting.
  ///
  /// In en, this message translates to:
  /// **'Awaiting evidence'**
  String get ledgerStatusAwaiting;

  /// No description provided for @anomalyBillingError.
  ///
  /// In en, this message translates to:
  /// **'Billing error'**
  String get anomalyBillingError;

  /// No description provided for @anomalyBillingErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Your system generated normally and the meter recorded the export, but the bill credited less. This is the DISCOM\'s to correct.'**
  String get anomalyBillingErrorBody;

  /// No description provided for @anomalyHardwareFault.
  ///
  /// In en, this message translates to:
  /// **'Check your inverter'**
  String get anomalyHardwareFault;

  /// No description provided for @anomalyHardwareFaultBody.
  ///
  /// In en, this message translates to:
  /// **'There was sunlight, but the meter recorded no export. That points to a trip or a fault on your side, not a billing mistake.'**
  String get anomalyHardwareFaultBody;

  /// No description provided for @anomalyMeterDefect.
  ///
  /// In en, this message translates to:
  /// **'Meter reading looks wrong'**
  String get anomalyMeterDefect;

  /// No description provided for @anomalyMeterDefectBody.
  ///
  /// In en, this message translates to:
  /// **'This reading cannot be reconciled with the weather for the period. Ask for the meter to be tested before filing anything.'**
  String get anomalyMeterDefectBody;

  /// No description provided for @anomalyNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing to dispute'**
  String get anomalyNone;

  /// No description provided for @anomalyNoneBody.
  ///
  /// In en, this message translates to:
  /// **'Meter and bill agree for this cycle.'**
  String get anomalyNoneBody;

  /// No description provided for @ingestTitle.
  ///
  /// In en, this message translates to:
  /// **'Add evidence'**
  String get ingestTitle;

  /// No description provided for @ingestTabMeter.
  ///
  /// In en, this message translates to:
  /// **'Scan net meter'**
  String get ingestTabMeter;

  /// No description provided for @ingestTabBill.
  ///
  /// In en, this message translates to:
  /// **'Upload bill'**
  String get ingestTabBill;

  /// No description provided for @ingestMeterPrompt.
  ///
  /// In en, this message translates to:
  /// **'Photograph the meter display'**
  String get ingestMeterPrompt;

  /// No description provided for @ingestMeterHint.
  ///
  /// In en, this message translates to:
  /// **'Fit the digits inside the frame. Hold steady — glare is the usual cause of a misread.'**
  String get ingestMeterHint;

  /// No description provided for @ingestBillPrompt.
  ///
  /// In en, this message translates to:
  /// **'Upload your electricity bill'**
  String get ingestBillPrompt;

  /// No description provided for @ingestBillHint.
  ///
  /// In en, this message translates to:
  /// **'PDF, PNG or JPG. The export credit line is what we read.'**
  String get ingestBillHint;

  /// No description provided for @ingestTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get ingestTakePhoto;

  /// No description provided for @ingestChooseImage.
  ///
  /// In en, this message translates to:
  /// **'Choose image'**
  String get ingestChooseImage;

  /// No description provided for @ingestChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get ingestChooseFile;

  /// No description provided for @ingestReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the display…'**
  String get ingestReading;

  /// No description provided for @ingestParsing.
  ///
  /// In en, this message translates to:
  /// **'Reading the bill…'**
  String get ingestParsing;

  /// No description provided for @ingestExtractedExport.
  ///
  /// In en, this message translates to:
  /// **'Exported units'**
  String get ingestExtractedExport;

  /// No description provided for @ingestExtractedCredit.
  ///
  /// In en, this message translates to:
  /// **'Credited units'**
  String get ingestExtractedCredit;

  /// No description provided for @ingestConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Check this reading'**
  String get ingestConfirmTitle;

  /// No description provided for @ingestConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Compare it against the photo. Correct it if the digits are wrong.'**
  String get ingestConfirmBody;

  /// No description provided for @ingestLowConfidence.
  ///
  /// In en, this message translates to:
  /// **'Some digits were unclear — please confirm.'**
  String get ingestLowConfidence;

  /// No description provided for @ingestPeriodLabel.
  ///
  /// In en, this message translates to:
  /// **'Billing cycle'**
  String get ingestPeriodLabel;

  /// No description provided for @ingestPeriodHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. July 2026'**
  String get ingestPeriodHint;

  /// No description provided for @ingestSave.
  ///
  /// In en, this message translates to:
  /// **'Save to ledger'**
  String get ingestSave;

  /// No description provided for @ingestSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to your ledger'**
  String get ingestSaved;

  /// No description provided for @ingestRetake.
  ///
  /// In en, this message translates to:
  /// **'Retake'**
  String get ingestRetake;

  /// No description provided for @ingestReplace.
  ///
  /// In en, this message translates to:
  /// **'Choose another'**
  String get ingestReplace;

  /// No description provided for @ingestNeedsPeriod.
  ///
  /// In en, this message translates to:
  /// **'Enter the billing cycle this belongs to.'**
  String get ingestNeedsPeriod;

  /// No description provided for @ingestAccountNo.
  ///
  /// In en, this message translates to:
  /// **'Account no.'**
  String get ingestAccountNo;

  /// No description provided for @ingestBillingCycle.
  ///
  /// In en, this message translates to:
  /// **'Cycle type'**
  String get ingestBillingCycle;

  /// No description provided for @ingestBilledImport.
  ///
  /// In en, this message translates to:
  /// **'Billed import'**
  String get ingestBilledImport;

  /// No description provided for @ingestNetBilled.
  ///
  /// In en, this message translates to:
  /// **'Net billed'**
  String get ingestNetBilled;

  /// No description provided for @ingestTariff.
  ///
  /// In en, this message translates to:
  /// **'Tariff rate'**
  String get ingestTariff;

  /// No description provided for @ingestExtractedFrom.
  ///
  /// In en, this message translates to:
  /// **'Read from your bill'**
  String get ingestExtractedFrom;

  /// No description provided for @ingestImportedUnits.
  ///
  /// In en, this message translates to:
  /// **'Imported units'**
  String get ingestImportedUnits;

  /// No description provided for @petitionTitle.
  ///
  /// In en, this message translates to:
  /// **'CGRF petition'**
  String get petitionTitle;

  /// No description provided for @petitionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A formal grievance, filled in from your ledger'**
  String get petitionSubtitle;

  /// No description provided for @petitionGenerate.
  ///
  /// In en, this message translates to:
  /// **'Prepare petition'**
  String get petitionGenerate;

  /// No description provided for @petitionGenerating.
  ///
  /// In en, this message translates to:
  /// **'Assembling your petition…'**
  String get petitionGenerating;

  /// No description provided for @petitionClaimed.
  ///
  /// In en, this message translates to:
  /// **'Claiming'**
  String get petitionClaimed;

  /// No description provided for @petitionPeriods.
  ///
  /// In en, this message translates to:
  /// **'Cycles covered'**
  String get petitionPeriods;

  /// No description provided for @petitionForum.
  ///
  /// In en, this message translates to:
  /// **'Filing with'**
  String get petitionForum;

  /// No description provided for @petitionLegalBasis.
  ///
  /// In en, this message translates to:
  /// **'Legal basis'**
  String get petitionLegalBasis;

  /// No description provided for @petitionAttachments.
  ///
  /// In en, this message translates to:
  /// **'Attached evidence'**
  String get petitionAttachments;

  /// No description provided for @petitionPreview.
  ///
  /// In en, this message translates to:
  /// **'What will be filed'**
  String get petitionPreview;

  /// No description provided for @petitionDownload.
  ///
  /// In en, this message translates to:
  /// **'Download PDF'**
  String get petitionDownload;

  /// No description provided for @petitionSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit to grievance portal'**
  String get petitionSubmit;

  /// No description provided for @petitionSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Petition filed'**
  String get petitionSubmitted;

  /// No description provided for @petitionSubmittedBody.
  ///
  /// In en, this message translates to:
  /// **'Keep your reference number. The forum must respond within the statutory period.'**
  String get petitionSubmittedBody;

  /// No description provided for @petitionReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get petitionReference;

  /// No description provided for @petitionNotReady.
  ///
  /// In en, this message translates to:
  /// **'Not enough evidence yet'**
  String get petitionNotReady;

  /// No description provided for @petitionNotReadyBody.
  ///
  /// In en, this message translates to:
  /// **'Log at least two under-credited cycles before filing. A single month is usually settled faster by asking the DISCOM directly.'**
  String get petitionNotReadyBody;

  /// No description provided for @petitionDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Review every figure before filing. You are submitting this in your own name.'**
  String get petitionDisclaimer;

  /// No description provided for @petitionUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get petitionUpload;

  /// No description provided for @petitionEditPreview.
  ///
  /// In en, this message translates to:
  /// **'Edit this text'**
  String get petitionEditPreview;

  /// No description provided for @petitionSavePreview.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get petitionSavePreview;

  /// No description provided for @petitionCancelPreview.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get petitionCancelPreview;

  /// No description provided for @petitionAccountNoLabel.
  ///
  /// In en, this message translates to:
  /// **'Consumer account number'**
  String get petitionAccountNoLabel;

  /// No description provided for @petitionAccountNoHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 072440121782'**
  String get petitionAccountNoHint;

  /// No description provided for @petitionAccountNoSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get petitionAccountNoSave;

  /// No description provided for @petitionAccountNoSaved.
  ///
  /// In en, this message translates to:
  /// **'Consumer account number saved'**
  String get petitionAccountNoSaved;

  /// No description provided for @petitionPreviewSaved.
  ///
  /// In en, this message translates to:
  /// **'Petition text updated'**
  String get petitionPreviewSaved;

  /// No description provided for @petitionEvidenceSaved.
  ///
  /// In en, this message translates to:
  /// **'Evidence added to this petition'**
  String get petitionEvidenceSaved;

  /// No description provided for @alertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alertsTitle;

  /// No description provided for @alertsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No alerts.'**
  String get alertsEmpty;

  /// No description provided for @alertsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re all clear. New alerts from any agent appear here.'**
  String get alertsEmptyBody;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEnglish;

  /// No description provided for @settingsLanguageTamil.
  ///
  /// In en, this message translates to:
  /// **'தமிழ்'**
  String get settingsLanguageTamil;

  /// No description provided for @settingsConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get settingsConnection;

  /// No description provided for @settingsApiBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'API base URL'**
  String get settingsApiBaseUrl;

  /// No description provided for @settingsDataSource.
  ///
  /// In en, this message translates to:
  /// **'Data source'**
  String get settingsDataSource;

  /// No description provided for @settingsDataSourceMock.
  ///
  /// In en, this message translates to:
  /// **'Sample data'**
  String get settingsDataSourceMock;

  /// No description provided for @settingsDataSourceLive.
  ///
  /// In en, this message translates to:
  /// **'Live backend (Performance only)'**
  String get settingsDataSourceLive;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsVersion(String version);

  /// No description provided for @statusNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get statusNormal;

  /// No description provided for @statusWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get statusWarning;

  /// No description provided for @statusCritical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get statusCritical;

  /// No description provided for @statusInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get statusInfo;

  /// No description provided for @statusVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get statusVerified;

  /// No description provided for @statusDiscrepancy.
  ///
  /// In en, this message translates to:
  /// **'Discrepancy'**
  String get statusDiscrepancy;

  /// No description provided for @statusNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get statusNeedsReview;

  /// No description provided for @causeNormal.
  ///
  /// In en, this message translates to:
  /// **'Operating normally'**
  String get causeNormal;

  /// No description provided for @causeWeather.
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get causeWeather;

  /// No description provided for @causeSoiling.
  ///
  /// In en, this message translates to:
  /// **'Dust on panels'**
  String get causeSoiling;

  /// No description provided for @causeShading.
  ///
  /// In en, this message translates to:
  /// **'Shading'**
  String get causeShading;

  /// No description provided for @causeClipping.
  ///
  /// In en, this message translates to:
  /// **'Inverter clipping'**
  String get causeClipping;

  /// No description provided for @causeFault.
  ///
  /// In en, this message translates to:
  /// **'Equipment fault'**
  String get causeFault;

  /// No description provided for @causeUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get causeUnknown;

  /// No description provided for @recCleanPanels.
  ///
  /// In en, this message translates to:
  /// **'Clean your panels'**
  String get recCleanPanels;

  /// No description provided for @recCleanPanelsBody.
  ///
  /// In en, this message translates to:
  /// **'Dust is cutting your output. A wash should recover most of it.'**
  String get recCleanPanelsBody;

  /// No description provided for @recCheckShading.
  ///
  /// In en, this message translates to:
  /// **'Check for shading'**
  String get recCheckShading;

  /// No description provided for @recCheckShadingBody.
  ///
  /// In en, this message translates to:
  /// **'Something is blocking light — a branch, a pole or a new structure.'**
  String get recCheckShadingBody;

  /// No description provided for @recCheckInverter.
  ///
  /// In en, this message translates to:
  /// **'Check your inverter'**
  String get recCheckInverter;

  /// No description provided for @recCheckInverterBody.
  ///
  /// In en, this message translates to:
  /// **'The inverter is not converting what the panels are producing.'**
  String get recCheckInverterBody;

  /// No description provided for @recMonitor.
  ///
  /// In en, this message translates to:
  /// **'Keep monitoring'**
  String get recMonitor;

  /// No description provided for @recMonitorBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing to do right now. We\'ll tell you if that changes.'**
  String get recMonitorBody;

  /// No description provided for @recPrepareBackup.
  ///
  /// In en, this message translates to:
  /// **'Prepare backup power'**
  String get recPrepareBackup;

  /// No description provided for @recPrepareBackupBody.
  ///
  /// In en, this message translates to:
  /// **'Generation will not cover your usage. Charge your battery while you can.'**
  String get recPrepareBackupBody;

  /// No description provided for @recReduceUsage.
  ///
  /// In en, this message translates to:
  /// **'Reduce usage'**
  String get recReduceUsage;

  /// No description provided for @recReduceUsageBody.
  ///
  /// In en, this message translates to:
  /// **'Shift heavy appliances to the sunniest hours this week.'**
  String get recReduceUsageBody;

  /// No description provided for @recReviewBill.
  ///
  /// In en, this message translates to:
  /// **'Review your bill'**
  String get recReviewBill;

  /// No description provided for @recReviewBillBody.
  ///
  /// In en, this message translates to:
  /// **'Your credited export does not match what you sent to the grid.'**
  String get recReviewBillBody;

  /// No description provided for @recReduceUsageAndPrepareBackup.
  ///
  /// In en, this message translates to:
  /// **'Cut usage and prepare backup'**
  String get recReduceUsageAndPrepareBackup;

  /// No description provided for @recReduceUsageAndPrepareBackupBody.
  ///
  /// In en, this message translates to:
  /// **'A shortfall is coming. Do both to ride it out.'**
  String get recReduceUsageAndPrepareBackupBody;

  /// No description provided for @unitKw.
  ///
  /// In en, this message translates to:
  /// **'kW'**
  String get unitKw;

  /// No description provided for @unitKwh.
  ///
  /// In en, this message translates to:
  /// **'kWh'**
  String get unitKwh;

  /// No description provided for @unitInr.
  ///
  /// In en, this message translates to:
  /// **'₹'**
  String get unitInr;

  /// No description provided for @unitPercent.
  ///
  /// In en, this message translates to:
  /// **'%'**
  String get unitPercent;

  /// No description provided for @unitWm2.
  ///
  /// In en, this message translates to:
  /// **'W/m²'**
  String get unitWm2;

  /// No description provided for @stateLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get stateLoading;

  /// No description provided for @stateStale.
  ///
  /// In en, this message translates to:
  /// **'Showing data from {time}'**
  String stateStale(String time);

  /// No description provided for @stateOffline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get stateOffline;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach SolarNexus. Check your connection.'**
  String get errorNetwork;

  /// No description provided for @errorTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to respond.'**
  String get errorTimeout;

  /// No description provided for @errorUnauthenticated.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue.'**
  String get errorUnauthenticated;

  /// No description provided for @errorUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have access to this.'**
  String get errorUnauthorized;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find that.'**
  String get errorNotFound;

  /// No description provided for @errorValidation.
  ///
  /// In en, this message translates to:
  /// **'Some of the details were rejected.'**
  String get errorValidation;

  /// No description provided for @errorServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A service SolarNexus depends on is unavailable. Try again shortly.'**
  String get errorServiceUnavailable;

  /// No description provided for @errorWeatherUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Weather data is temporarily unavailable.'**
  String get errorWeatherUnavailable;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred.'**
  String get errorUnknown;

  /// No description provided for @timeJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get timeJustNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}m ago'**
  String timeMinutesAgo(int count);

  /// No description provided for @timeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}h ago'**
  String timeHoursAgo(int count);

  /// No description provided for @timeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}d ago'**
  String timeDaysAgo(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ta'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ta':
      return AppLocalizationsTa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
