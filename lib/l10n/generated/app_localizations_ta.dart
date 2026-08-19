// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tamil (`ta`).
class AppLocalizationsTa extends AppLocalizations {
  AppLocalizationsTa([String locale = 'ta']) : super(locale);

  @override
  String get appName => 'சோலார்நெக்சஸ்';

  @override
  String get appTagline => 'உங்கள் மாடி, மூன்று உதவியாளர்களின் கண்காணிப்பில்.';

  @override
  String get navDashboard => 'முகப்பு';

  @override
  String get navPerformance => 'செயல்திறன்';

  @override
  String get navForecast => 'முன்னறிவிப்பு';

  @override
  String get navAdvocate => 'கட்டணம்';

  @override
  String get navAlerts => 'எச்சரிக்கைகள்';

  @override
  String get navSettings => 'அமைப்புகள்';

  @override
  String get actionRetry => 'மீண்டும் முயற்சி';

  @override
  String get actionRefresh => 'புதுப்பி';

  @override
  String get actionSignIn => 'உள்நுழை';

  @override
  String get actionSignOut => 'வெளியேறு';

  @override
  String get actionSignUp => 'கணக்கை உருவாக்கு';

  @override
  String get actionContinue => 'தொடர்';

  @override
  String get actionViewDetails => 'விவரங்களைப் பார்';

  @override
  String get actionDismiss => 'நிராகரி';

  @override
  String get actionSeeAll => 'அனைத்தையும் பார்';

  @override
  String get authWelcomeTitle =>
      'உங்கள் மாடி உண்மையில் என்ன செய்கிறது என்பதை அறியுங்கள்.';

  @override
  String get authWelcomeBody =>
      'சோலார்நெக்சஸ் உங்கள் உற்பத்தி, கட்டணம் மற்றும் அடுத்த வார வானிலையைச் சரிபார்த்து, என்ன செய்ய வேண்டும் என்று சொல்கிறது.';

  @override
  String get authEmail => 'மின்னஞ்சல்';

  @override
  String get authPassword => 'கடவுச்சொல்';

  @override
  String get authEmailHint => 'you@example.com';

  @override
  String get authNoAccount => 'இன்னும் கணக்கு இல்லையா?';

  @override
  String get authHaveAccount => 'ஏற்கனவே கணக்கு உள்ளதா?';

  @override
  String get authInvalidEmail => 'சரியான மின்னஞ்சல் முகவரியை உள்ளிடவும்.';

  @override
  String get authShortPassword =>
      'கடவுச்சொல் குறைந்தது 6 எழுத்துகள் இருக்க வேண்டும்.';

  @override
  String get authDemoMode => 'கணக்கு இல்லாமல் தொடர்';

  @override
  String get authDemoModeHint => 'மாதிரி தரவுடன் சோலார்நெக்சஸை ஆராயுங்கள்.';

  @override
  String dashboardGreeting(String partOfDay) {
    return '$partOfDay வணக்கம்';
  }

  @override
  String get dashboardPartMorning => 'காலை';

  @override
  String get dashboardPartAfternoon => 'மதிய';

  @override
  String get dashboardPartEvening => 'மாலை';

  @override
  String dashboardSystemSummary(String capacity) {
    return '$capacity kW மாடி அமைப்பு';
  }

  @override
  String get dashboardGeneratingNow => 'தற்போதைய உற்பத்தி';

  @override
  String get dashboardTodayEnergy => 'இன்றைய ஆற்றல்';

  @override
  String get dashboardAgentsTitle => 'உங்கள் உதவியாளர்கள்';

  @override
  String get dashboardAlertsTitle => 'உங்கள் கவனம் தேவை';

  @override
  String get dashboardNoAlerts => 'கவனம் தேவைப்படும் எதுவும் இல்லை.';

  @override
  String get dashboardNoAlertsBody =>
      'மூன்று உதவியாளர்களும் இயல்பான செயல்பாட்டைத் தெரிவிக்கின்றன.';

  @override
  String get performanceTitle => 'செயல்திறன்';

  @override
  String get performanceSubtitle =>
      'உங்கள் பேனல்கள் உண்மையில் எப்படி இயங்குகின்றன';

  @override
  String get performanceScore => 'செயல்திறன் மதிப்பெண்';

  @override
  String get performanceRatio => 'செயல்திறன் விகிதம்';

  @override
  String get performanceActual => 'உண்மையான மின்திறன்';

  @override
  String get performanceExpected => 'எதிர்பார்க்கப்பட்ட மின்திறன்';

  @override
  String get performanceEnergyLoss => 'இழந்த ஆற்றல்';

  @override
  String get performanceFinancialLoss => 'இழந்த பணம்';

  @override
  String get performanceCause => 'சாத்தியமான காரணம்';

  @override
  String performanceConfidence(String percent) {
    return '$percent% நம்பகத்தன்மை';
  }

  @override
  String get performanceHistory => 'சமீபத்திய நாட்கள்';

  @override
  String get performanceHistoryEmpty => 'இன்னும் செயல்திறன் வரலாறு இல்லை.';

  @override
  String get performanceHistoryEmptyBody =>
      'உங்கள் அமைப்பு தரவை அனுப்பியதும் முடிவுகள் இங்கே தோன்றும்.';

  @override
  String get forecastTitle => 'முன்னறிவிப்பு';

  @override
  String get forecastSubtitle => 'அடுத்த 7 நாட்கள்: உற்பத்தி vs பயன்பாடு';

  @override
  String get forecastPredicted => 'எதிர்பார்க்கப்படும் உற்பத்தி';

  @override
  String get forecastConsumption => 'எதிர்பார்க்கப்படும் பயன்பாடு';

  @override
  String get forecastShortfall => 'பற்றாக்குறை';

  @override
  String get forecastSurplus => 'உபரி';

  @override
  String get forecastBattery => 'பேட்டரி கொள்ளளவு';

  @override
  String get forecastDaily => 'நாள் வாரியாக';

  @override
  String get forecastCloudCover => 'மேக மூட்டம்';

  @override
  String get forecastIrradiance => 'சூரிய ஒளி';

  @override
  String get forecastEmpty => 'முன்னறிவிப்பு கிடைக்கவில்லை.';

  @override
  String get forecastEmptyBody =>
      'முன்னறிவிப்பு உதவியாளருக்கு வானிலைத் தரவும் அமைப்பு விவரமும் தேவை.';

  @override
  String get advocateTitle => 'கட்டணம்';

  @override
  String get advocateSubtitle => 'நீங்கள் அனுப்பியதற்கு சரியான வரவு கிடைத்ததா';

  @override
  String get advocateExported => 'நீங்கள் அனுப்பியது';

  @override
  String get advocateCredited => 'உங்களுக்கு வரவு வைக்கப்பட்டது';

  @override
  String get advocateExpected => 'வரவு வைக்கப்பட்டிருக்க வேண்டியது';

  @override
  String get advocateDifference => 'வித்தியாசம்';

  @override
  String get advocateFinancialImpact => 'மதிப்பு';

  @override
  String get advocateExplanation => 'இதன் பொருள்';

  @override
  String get advocateEmpty => 'இன்னும் கட்டண முடிவு இல்லை.';

  @override
  String get advocateEmptyBody =>
      'கட்டணப் பதிவைச் சேர்த்தால் உதவியாளர் அதைச் சரிபார்ப்பார்.';

  @override
  String get alertsTitle => 'எச்சரிக்கைகள்';

  @override
  String get alertsEmpty => 'எச்சரிக்கைகள் இல்லை.';

  @override
  String get alertsEmptyBody =>
      'எல்லாம் சரியாக உள்ளது. புதிய எச்சரிக்கைகள் இங்கே தோன்றும்.';

  @override
  String get settingsTitle => 'அமைப்புகள்';

  @override
  String get settingsLanguage => 'மொழி';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsLanguageTamil => 'தமிழ்';

  @override
  String get settingsConnection => 'இணைப்பு';

  @override
  String get settingsApiBaseUrl => 'API முகவரி';

  @override
  String get settingsDataSource => 'தரவு மூலம்';

  @override
  String get settingsDataSourceMock => 'மாதிரி தரவு';

  @override
  String get settingsDataSourceLive => 'நேரடி சேவையகம்';

  @override
  String get settingsAccount => 'கணக்கு';

  @override
  String get settingsAbout => 'பற்றி';

  @override
  String settingsVersion(String version) {
    return 'பதிப்பு $version';
  }

  @override
  String get statusNormal => 'இயல்பு';

  @override
  String get statusWarning => 'எச்சரிக்கை';

  @override
  String get statusCritical => 'தீவிரம்';

  @override
  String get statusInfo => 'தகவல்';

  @override
  String get statusVerified => 'சரிபார்க்கப்பட்டது';

  @override
  String get statusDiscrepancy => 'வித்தியாசம்';

  @override
  String get statusNeedsReview => 'பரிசீலனை தேவை';

  @override
  String get causeNormal => 'இயல்பாக இயங்குகிறது';

  @override
  String get causeWeather => 'வானிலை';

  @override
  String get causeSoiling => 'பேனல்களில் தூசி';

  @override
  String get causeShading => 'நிழல்';

  @override
  String get causeClipping => 'இன்வெர்ட்டர் வரம்பு';

  @override
  String get causeFault => 'உபகரணக் கோளாறு';

  @override
  String get causeUnknown => 'தெரியவில்லை';

  @override
  String get recCleanPanels => 'பேனல்களைச் சுத்தம் செய்யுங்கள்';

  @override
  String get recCleanPanelsBody =>
      'தூசி உங்கள் உற்பத்தியைக் குறைக்கிறது. கழுவினால் பெரும்பாலும் திரும்பும்.';

  @override
  String get recCheckShading => 'நிழலைச் சரிபாருங்கள்';

  @override
  String get recCheckShadingBody =>
      'ஏதோ ஒளியைத் தடுக்கிறது — மரக்கிளை, கம்பம் அல்லது புதிய கட்டிடம்.';

  @override
  String get recCheckInverter => 'இன்வெர்ட்டரைச் சரிபாருங்கள்';

  @override
  String get recCheckInverterBody =>
      'பேனல்கள் உற்பத்தி செய்வதை இன்வெர்ட்டர் மாற்றவில்லை.';

  @override
  String get recMonitor => 'கண்காணித்து வாருங்கள்';

  @override
  String get recMonitorBody =>
      'இப்போது எதுவும் செய்யத் தேவையில்லை. மாற்றம் வந்தால் சொல்கிறோம்.';

  @override
  String get recPrepareBackup => 'மாற்று மின்சாரத்தைத் தயார் செய்யுங்கள்';

  @override
  String get recPrepareBackupBody =>
      'உற்பத்தி உங்கள் பயன்பாட்டை ஈடுசெய்யாது. முடியும்போது பேட்டரியை நிரப்புங்கள்.';

  @override
  String get recReduceUsage => 'பயன்பாட்டைக் குறையுங்கள்';

  @override
  String get recReduceUsageBody =>
      'இந்த வாரம் அதிக மின்சாரம் தேவைப்படும் சாதனங்களை வெயில் நேரத்திற்கு மாற்றுங்கள்.';

  @override
  String get recReviewBill => 'உங்கள் கட்டணத்தைப் பரிசீலியுங்கள்';

  @override
  String get recReviewBillBody =>
      'நீங்கள் அனுப்பிய மின்சாரத்திற்கும் வரவு வைத்ததற்கும் வித்தியாசம் உள்ளது.';

  @override
  String get recReduceUsageAndPrepareBackup =>
      'பயன்பாட்டைக் குறைத்து மாற்று மின்சாரம் தயார் செய்யுங்கள்';

  @override
  String get recReduceUsageAndPrepareBackupBody =>
      'பற்றாக்குறை வரவிருக்கிறது. இரண்டையும் செய்யுங்கள்.';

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
  String get stateLoading => 'ஏற்றுகிறது…';

  @override
  String stateStale(String time) {
    return '$time நேரத்திய தரவு';
  }

  @override
  String get stateOffline => 'நீங்கள் இணையத்தில் இல்லை';

  @override
  String get errorTitle => 'ஏதோ தவறு நடந்தது';

  @override
  String get errorNetwork =>
      'சோலார்நெக்சஸை அணுக முடியவில்லை. இணைப்பைச் சரிபாருங்கள்.';

  @override
  String get errorTimeout => 'சேவையகம் பதிலளிக்க அதிக நேரம் எடுத்தது.';

  @override
  String get errorUnauthenticated => 'தொடர உள்நுழையவும்.';

  @override
  String get errorUnauthorized => 'இதை அணுக உங்களுக்கு அனுமதி இல்லை.';

  @override
  String get errorNotFound => 'அதைக் கண்டுபிடிக்க முடியவில்லை.';

  @override
  String get errorValidation => 'சில விவரங்கள் ஏற்கப்படவில்லை.';

  @override
  String get errorServiceUnavailable =>
      'சோலார்நெக்சஸ் சார்ந்திருக்கும் சேவை கிடைக்கவில்லை. சிறிது நேரத்தில் முயற்சிக்கவும்.';

  @override
  String get errorWeatherUnavailable =>
      'வானிலைத் தரவு தற்காலிகமாகக் கிடைக்கவில்லை.';

  @override
  String get errorUnknown => 'எதிர்பாராத பிழை ஏற்பட்டது.';

  @override
  String get timeJustNow => 'இப்போதுதான்';

  @override
  String timeMinutesAgo(int count) {
    return '$count நிமிடம் முன்';
  }

  @override
  String timeHoursAgo(int count) {
    return '$count மணி முன்';
  }

  @override
  String timeDaysAgo(int count) {
    return '$count நாள் முன்';
  }
}
