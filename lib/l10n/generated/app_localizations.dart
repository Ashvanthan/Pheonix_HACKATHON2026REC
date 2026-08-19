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
  /// **'Live backend'**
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
