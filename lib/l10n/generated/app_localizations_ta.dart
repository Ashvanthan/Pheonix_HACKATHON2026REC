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
  String get performanceLossBreakdown => 'இன்றைய இழப்பு பிரிவு';

  @override
  String performanceLossShare(String percent) {
    return 'இன்றைய இழப்பில் $percent%';
  }

  @override
  String get performanceLossRecoverable => 'மீட்டெடுக்கக்கூடியது';

  @override
  String get performanceLossUnrecoverable => 'மீட்டெடுக்க முடியாதது';

  @override
  String get performanceTomorrow => 'நாளையத்தின் முன்னோட்டம்';

  @override
  String get performanceTomorrowGeneration => 'எதிர்பார்க்கப்படும் உற்பத்தி';

  @override
  String get performanceTomorrowLoss => 'எதிர்பார்க்கப்படும் இழப்பு';

  @override
  String get performanceRiskLow => 'குறைந்த ஆபத்து';

  @override
  String get performanceRiskMedium => 'நடுத்தர ஆபத்து';

  @override
  String get performanceRiskHigh => 'அதிக ஆபத்து';

  @override
  String get performanceRiskPreventable => 'தடுக்கக்கூடியது';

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
  String get auditTitle => 'கட்டண தணிக்கை';

  @override
  String get auditSubtitle =>
      'உங்கள் மீட்டர் அளவீடுகள், ஒவ்வொரு பில்லுடனும் ஒப்பிடப்பட்டவை';

  @override
  String get auditRecoverable => 'திரும்பப் பெறத்தக்கது';

  @override
  String get auditRecoverableHint =>
      'இதுவரை தணிக்கை செய்யப்பட்ட அனைத்து மாதங்களிலும் விடுபட்ட வரவு';

  @override
  String get auditMeterExport => 'உங்கள் மீட்டர்';

  @override
  String get auditBilledCredit => 'வழங்கிய வரவு';

  @override
  String get auditExpectedYield => 'இயற்பியல் கணிப்பு';

  @override
  String get auditDiscrepancy => 'பற்றாக்குறை';

  @override
  String get auditFinancialLoss => 'மதிப்பு';

  @override
  String auditMonthsShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count மாதங்கள் பற்றாக்குறை',
      one: '1 மாதம் பற்றாக்குறை',
      zero: 'பற்றாக்குறை மாதங்கள் இல்லை',
    );
    return '$_temp0';
  }

  @override
  String get billTitle => 'கட்டண விவரம்';

  @override
  String get billImportUnits => 'பெறப்பட்ட யூனிட்கள்';

  @override
  String get billExportUnitsCredited => 'அனுப்பிய யூனிட்கள் (வரவு)';

  @override
  String get billNetBilledUnits => 'நிகர கட்டண யூனிட்கள்';

  @override
  String get billEnergyCharge => 'மின்சார கட்டணம்';

  @override
  String get billFixedCharges => 'நிலையான கட்டணம்';

  @override
  String get billTotalPayable => 'மொத்தம் செலுத்த வேண்டியது';

  @override
  String billRateNote(String rate, String load) {
    return 'ஒரு யூனிட் $rate · $load kW அனுமதிக்கப்பட்ட சுமை';
  }

  @override
  String get billUnderCreditedTitle => 'வரவு வைக்காத யூனிட்கள்';

  @override
  String billUnderCreditedBody(String units) {
    return 'உங்கள் மீட்டர் காட்டியதை விட $units kWh குறைவாகவே மின்வாரியம் வரவு வைத்துள்ளது. இது தனி புகார் தொகை — மேலே உள்ள செலுத்த வேண்டிய தொகையை இது மாற்றாது.';
  }

  @override
  String get billUnavailable => 'செலுத்த வேண்டிய தொகை இன்னும் இல்லை';

  @override
  String get billUnavailableBody =>
      'இந்த மாதத்தின் மின்கட்டண ரசீதை பதிவேற்றவும், அதில் இருந்து யூனிட்களும் விலையும் படிக்கப்படும்.';

  @override
  String get auditHealthBalanced => 'சமநிலை';

  @override
  String get auditHealthLogged => 'வேறுபாடு பதிவாகியுள்ளது';

  @override
  String get auditHealthDisputeReady => 'மனு தயார்';

  @override
  String get auditLedgerTitle => 'ஆதாரப் பதிவேடு';

  @override
  String get auditLedgerSubtitle => 'ஒவ்வொரு கட்டண சுழற்சிக்கும் ஒரு வரிசை';

  @override
  String get auditChartTitle => 'மீட்டர் மற்றும் பில்';

  @override
  String get auditChartLegendMeter => 'மீட்டர் ஏற்றுமதி';

  @override
  String get auditChartLegendBilled => 'மின்வாரிய வரவு';

  @override
  String get auditEmpty => 'இதுவரை ஆதாரம் எதுவும் பதிவாகவில்லை.';

  @override
  String get auditEmptyBody =>
      'உங்கள் நெட் மீட்டரைப் புகைப்படம் எடுத்து, ஒரு பில்லைப் பதிவேற்றுங்கள். இரண்டும் வந்தவுடன் ஒவ்வொரு மாதமும் தானாகச் சரிபார்க்கப்படும்.';

  @override
  String get auditAddEvidence => 'ஆதாரம் சேர்';

  @override
  String auditThreshold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count மாதங்கள் பற்றாக்குறை ஏற்பட்டால் மனு வழங்கப்படும்.',
      one: '1 மாதம் பற்றாக்குறை ஏற்பட்டால் மனு வழங்கப்படும்.',
    );
    return '$_temp0';
  }

  @override
  String auditSystemLine(String capacity, String discom) {
    return '$capacity kW கூரை சூரிய மின்சாரம் · $discom · தணிக்கை இயங்குகிறது';
  }

  @override
  String get ledgerStatusMatched => 'பொருந்தியது';

  @override
  String get ledgerStatusUnderCredited => 'குறைவாக வரவு';

  @override
  String get ledgerStatusDisputeFiled => 'மனு தாக்கல்';

  @override
  String get ledgerStatusAwaiting => 'ஆதாரம் எதிர்பார்ப்பு';

  @override
  String get anomalyBillingError => 'கட்டணப் பிழை';

  @override
  String get anomalyBillingErrorBody =>
      'உங்கள் அமைப்பு இயல்பாக மின்சாரம் உற்பத்தி செய்தது, மீட்டரும் ஏற்றுமதியைப் பதிவு செய்தது; ஆனால் பில்லில் குறைவாகவே வரவு வைக்கப்பட்டுள்ளது. இதைச் சரிசெய்ய வேண்டியது மின்வாரியம்.';

  @override
  String get anomalyHardwareFault => 'இன்வெர்ட்டரைச் சரிபார்க்கவும்';

  @override
  String get anomalyHardwareFaultBody =>
      'சூரிய ஒளி இருந்தும் மீட்டரில் ஏற்றுமதி பதிவாகவில்லை. இது கட்டணப் பிழை அல்ல, உங்கள் பக்கத்தில் ஏற்பட்ட கோளாறு எனத் தெரிகிறது.';

  @override
  String get anomalyMeterDefect => 'மீட்டர் அளவீடு தவறாகத் தெரிகிறது';

  @override
  String get anomalyMeterDefectBody =>
      'இந்த அளவீட்டை அந்தக் காலத்தின் வானிலையுடன் பொருத்த முடியவில்லை. மனு தாக்கல் செய்வதற்கு முன் மீட்டரைச் சோதிக்கக் கோருங்கள்.';

  @override
  String get anomalyNone => 'மனு தேவையில்லை';

  @override
  String get anomalyNoneBody =>
      'இந்தச் சுழற்சிக்கு மீட்டரும் பில்லும் ஒத்துப்போகின்றன.';

  @override
  String get ingestTitle => 'ஆதாரம் சேர்';

  @override
  String get ingestTabMeter => 'மீட்டரை ஸ்கேன் செய்';

  @override
  String get ingestTabBill => 'பில்லைப் பதிவேற்று';

  @override
  String get ingestMeterPrompt => 'மீட்டர் திரையைப் புகைப்படம் எடுங்கள்';

  @override
  String get ingestMeterHint =>
      'இலக்கங்களை சட்டத்திற்குள் வையுங்கள். அசையாமல் பிடியுங்கள் — தவறான வாசிப்புக்கு ஒளிப்பிரதிபலிப்பே பொதுவான காரணம்.';

  @override
  String get ingestBillPrompt =>
      'உங்கள் மின்சாரக் கட்டணப் பில்லைப் பதிவேற்றுங்கள்';

  @override
  String get ingestBillHint =>
      'PDF, PNG அல்லது JPG. ஏற்றுமதி வரவு வரியையே நாங்கள் படிக்கிறோம்.';

  @override
  String get ingestTakePhoto => 'புகைப்படம் எடு';

  @override
  String get ingestChooseImage => 'படத்தைத் தேர்ந்தெடு';

  @override
  String get ingestChooseFile => 'கோப்பைத் தேர்ந்தெடு';

  @override
  String get ingestReading => 'திரையைப் படிக்கிறது…';

  @override
  String get ingestParsing => 'பில்லைப் படிக்கிறது…';

  @override
  String get ingestExtractedExport => 'ஏற்றுமதி யூனிட்கள்';

  @override
  String get ingestExtractedCredit => 'வரவு யூனிட்கள்';

  @override
  String get ingestConfirmTitle => 'இந்த அளவீட்டைச் சரிபாருங்கள்';

  @override
  String get ingestConfirmBody =>
      'புகைப்படத்துடன் ஒப்பிடுங்கள். இலக்கங்கள் தவறாக இருந்தால் திருத்துங்கள்.';

  @override
  String get ingestLowConfidence =>
      'சில இலக்கங்கள் தெளிவாகத் தெரியவில்லை — உறுதிப்படுத்துங்கள்.';

  @override
  String get ingestPeriodLabel => 'கட்டண சுழற்சி';

  @override
  String get ingestPeriodHint => 'எ.கா. ஜூலை 2026';

  @override
  String get ingestSave => 'பதிவேட்டில் சேமி';

  @override
  String get ingestSaved => 'உங்கள் பதிவேட்டில் சேமிக்கப்பட்டது';

  @override
  String get ingestRetake => 'மீண்டும் எடு';

  @override
  String get ingestReplace => 'வேறொன்றைத் தேர்ந்தெடு';

  @override
  String get ingestNeedsPeriod =>
      'இது எந்தக் கட்டண சுழற்சிக்கு உரியது எனத் தட்டச்சு செய்யுங்கள்.';

  @override
  String get ingestAccountNo => 'கணக்கு எண்';

  @override
  String get ingestBillingCycle => 'சுழற்சி வகை';

  @override
  String get ingestBilledImport => 'பில் செய்யப்பட்ட இறக்குமதி';

  @override
  String get ingestNetBilled => 'நிகர பில்';

  @override
  String get ingestTariff => 'கட்டண விகிதம்';

  @override
  String get ingestExtractedFrom => 'உங்கள் பில்லிலிருந்து படிக்கப்பட்டது';

  @override
  String get ingestImportedUnits => 'இறக்குமதி யூனிட்கள்';

  @override
  String get petitionTitle => 'CGRF மனு';

  @override
  String get petitionSubtitle =>
      'உங்கள் பதிவேட்டிலிருந்து நிரப்பப்பட்ட முறையான குறைதீர் மனு';

  @override
  String get petitionGenerate => 'மனுவைத் தயார் செய்';

  @override
  String get petitionGenerating => 'உங்கள் மனு தயாராகிறது…';

  @override
  String get petitionClaimed => 'கோரப்படுவது';

  @override
  String get petitionPeriods => 'உள்ளடக்கிய சுழற்சிகள்';

  @override
  String get petitionForum => 'தாக்கல் செய்யப்படுவது';

  @override
  String get petitionLegalBasis => 'சட்ட அடிப்படை';

  @override
  String get petitionAttachments => 'இணைக்கப்பட்ட ஆதாரங்கள்';

  @override
  String get petitionPreview => 'தாக்கல் செய்யப்படுவதன் விவரம்';

  @override
  String get petitionDownload => 'PDF பதிவிறக்கு';

  @override
  String get petitionSubmit => 'குறைதீர் தளத்தில் சமர்ப்பி';

  @override
  String get petitionSubmitted => 'மனு தாக்கல் செய்யப்பட்டது';

  @override
  String get petitionSubmittedBody =>
      'உங்கள் குறிப்பு எண்ணைப் பாதுகாத்து வையுங்கள். சட்டப்படி நிர்ணயிக்கப்பட்ட காலத்திற்குள் மன்றம் பதிலளிக்க வேண்டும்.';

  @override
  String get petitionReference => 'குறிப்பு எண்';

  @override
  String get petitionNotReady => 'இன்னும் போதிய ஆதாரம் இல்லை';

  @override
  String get petitionNotReadyBody =>
      'தாக்கல் செய்வதற்கு முன் குறைந்தது இரண்டு பற்றாக்குறை சுழற்சிகளைப் பதிவு செய்யுங்கள். ஒரே மாதப் பிரச்சினையை மின்வாரியத்திடம் நேரடியாகக் கேட்பதே விரைவானது.';

  @override
  String get petitionDisclaimer =>
      'தாக்கல் செய்வதற்கு முன் ஒவ்வொரு எண்ணையும் சரிபாருங்கள். இதை உங்கள் பெயரிலேயே சமர்ப்பிக்கிறீர்கள்.';

  @override
  String get petitionUpload => 'பதிவேற்று';

  @override
  String get petitionEditPreview => 'இந்த உரையைத் திருத்து';

  @override
  String get petitionSavePreview => 'சேமி';

  @override
  String get petitionCancelPreview => 'ரத்துசெய்';

  @override
  String get petitionAccountNoLabel => 'நுகர்வோர் கணக்கு எண்';

  @override
  String get petitionAccountNoHint => 'எ.கா. 072440121782';

  @override
  String get petitionAccountNoSave => 'சேமி';

  @override
  String get petitionAccountNoSaved => 'நுகர்வோர் கணக்கு எண் சேமிக்கப்பட்டது';

  @override
  String get petitionPreviewSaved => 'மனு உரை புதுப்பிக்கப்பட்டது';

  @override
  String get petitionEvidenceSaved => 'இந்த மனுவில் ஆதாரம் சேர்க்கப்பட்டது';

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
  String get settingsDataSourceLive => 'நேரடி சேவையகம் (செயல்திறன் மட்டும்)';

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
