// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tamil (`ta`).
class AppLocalizationsTa extends AppLocalizations {
  AppLocalizationsTa([String locale = 'ta']) : super(locale);

  @override
  String get navHome => 'முகப்பு';

  @override
  String get navOrders => 'ஆர்டர்கள்';

  @override
  String get navEarnings => 'வருமானம்';

  @override
  String get navProfile => 'சுயவிவரம்';

  @override
  String stepOf5(num step) {
    return 'படி $step / 5';
  }

  @override
  String get languageTitle => 'மொழி';

  @override
  String get langDefault => 'இயல்புநிலை';

  @override
  String get langEn => 'English';

  @override
  String get langTa => 'தமிழ்';

  @override
  String get langSi => 'සිංහල';

  @override
  String get notAdded => 'சேர்க்கப்படவில்லை';

  @override
  String get statusAssigned => 'புதிய ஆர்டர்';

  @override
  String get statusAccepted => 'ஏற்கப்பட்டது';

  @override
  String get statusAtPickup => 'எடுப்பிடத்தில்';

  @override
  String get statusPickedUp => 'எடுக்கப்பட்டது';

  @override
  String get statusArrived => 'வந்தடைந்தது';

  @override
  String get statusDelivered => 'வழங்கப்பட்டது';

  @override
  String get statusCancelled => 'ரத்து செய்யப்பட்டது';

  @override
  String get settingsTitle => 'அமைப்புகள்';

  @override
  String get secDeliveries => 'டெலிவரிகள்';

  @override
  String get autoAcceptTitle => 'அருகிலுள்ள ஆர்டர்களை தானாக ஏற்கவும்';

  @override
  String get autoAcceptSub => 'உங்கள் இடத்திலிருந்து 2 கி.மீ. உள்ளே';

  @override
  String get zoneTitle => 'நகரம், ஹப் & டெலிவரி சுற்றளவு';

  @override
  String get noHub => 'ஹப் இல்லை';

  @override
  String get navTitle => 'வழிசெலுத்தல்';

  @override
  String get navInApp => 'இன்-ஆப் வரைபடங்கள்';

  @override
  String get navGoogleMaps => 'Google Maps · படிப்படியான வழிகாட்டுதல்';

  @override
  String get secAlerts => 'எச்சரிக்கைகள்';

  @override
  String get newOrderSoundTitle => 'புதிய ஆர்டர் ஒலி';

  @override
  String get newOrderSoundSub => 'அமைதி பயன்முறையிலும் இயங்கும்';

  @override
  String get payoutAlertsTitle => 'பணம் & போனஸ் எச்சரிக்கைகள்';

  @override
  String get offersTitle => 'சலுகைகள் & பிரச்சாரங்கள்';

  @override
  String get secApp => 'செயலி';

  @override
  String get darkModeTitle => 'இரவு ஷிஃப்ட்களுக்கு இருண்ட பயன்முறை';

  @override
  String get dataSaverTitle => 'தரவு சேமிப்பு';

  @override
  String get dataSaverSub => '3G / பலவீனமான சமிக்ஞையில் இலகுவான வரைபடங்கள்';

  @override
  String get secSecurity => 'பாதுகாப்பு';

  @override
  String get changePasswordTitle => 'கடவுச்சொல்லை மாற்றவும்';

  @override
  String get fingerprintTitle => 'கைரேகை திறப்பு';

  @override
  String get loadingSettings => 'அமைப்புகள் ஏற்றப்படுகின்றன…';

  @override
  String get errLoadSettings => 'அமைப்புகளை ஏற்ற முடியவில்லை';

  @override
  String get errSaveSetting => 'அந்த அமைப்பை சேமிக்க முடியவில்லை';

  @override
  String get appLanguageTitle => 'செயலி மொழி';

  @override
  String get appLanguageDesc =>
      'மெனுக்கள், எச்சரிக்கைகள் மற்றும் குரல் வழிசெலுத்தலுக்கான மொழியைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get voiceNavTitle => 'அதே மொழியில் குரல் வழிசெலுத்தல்';

  @override
  String get voiceNavSub => 'படிப்படியான வழிகாட்டுதல்';

  @override
  String get saving => 'சேமிக்கப்படுகிறது…';

  @override
  String get apply => 'பயன்படுத்து';

  @override
  String languageSetTo(String name) {
    return 'மொழி $name ஆக அமைக்கப்பட்டது';
  }

  @override
  String get errChangeLanguage => 'மொழியை மாற்ற முடியவில்லை';

  @override
  String get profileTitle => 'சுயவிவரம்';

  @override
  String get kycVerified => 'KYC சரிபார்க்கப்பட்டது';

  @override
  String get kycInReview => 'KYC மதிப்பாய்வில்';

  @override
  String get kycNotStarted => 'KYC தொடங்கப்படவில்லை';

  @override
  String get kycNeedsAttention => 'KYC கவனம் தேவை';

  @override
  String partnerId(String code, String place) {
    return 'பார்ட்னர் ஐடி $code · $place';
  }

  @override
  String get statRating => 'மதிப்பீடு';

  @override
  String get statDeliveries => 'டெலிவரிகள்';

  @override
  String get statPartnerSince => 'பார்ட்னர் முதல்';

  @override
  String get secAccount => 'கணக்கு';

  @override
  String get personalInfoTitle => 'தனிப்பட்ட தகவல்';

  @override
  String get documentsTitle => 'ஆவணங்கள்';

  @override
  String docsToUpload(num count) {
    return '$count பதிவேற்ற வேண்டும்';
  }

  @override
  String docsExpiring(num count) {
    return '$count காலாவதியாகிறது';
  }

  @override
  String get bankTitle => 'வங்கி & UPI';

  @override
  String get vehicleTitle => 'வாகனம்';

  @override
  String get secAppSupport => 'செயலி & ஆதரவு';

  @override
  String get helpSupport => 'உதவி & ஆதரவு';

  @override
  String get sosContacts => 'SOS & அவசர தொடர்புகள்';

  @override
  String get aboutApp => 'VP Nexues பற்றி';

  @override
  String get logoutRow => 'வெளியேறு';

  @override
  String get logoutTitle => 'வெளியேறவா?';

  @override
  String get logoutBody => 'மீண்டும் உள்நுழையும் வரை புதிய ஆர்டர்கள் வராது.';

  @override
  String get logoutBtn => 'வெளியேறு';

  @override
  String get cancelBtn => 'ரத்து';

  @override
  String get greetingMorning => 'காலை வணக்கம்';

  @override
  String get greetingAfternoon => 'மதிய வணக்கம்';

  @override
  String get greetingEvening => 'மாலை வணக்கம்';

  @override
  String get online => 'ஆன்லைனில்';

  @override
  String get offline => 'ஆஃப்லைனில்';

  @override
  String get change => 'மாற்று';

  @override
  String get newOrderPill => 'புதிய ஆர்டர் · ஏற்க தட்டவும்';

  @override
  String nextPill(String status) {
    return 'அடுத்து · $status';
  }

  @override
  String orderOnWay(String code) {
    return '#$code வழியில் உள்ளது';
  }

  @override
  String orderAtHub(String code) {
    return '#$code ஹப்பில் காத்திருக்கிறது';
  }

  @override
  String get viewOrder => 'ஆர்டரைக் காண்க';

  @override
  String get continueBtn => 'தொடரவும்';

  @override
  String crates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count கூடைகள்',
      one: '$count கூடை',
    );
    return '$_temp0';
  }

  @override
  String get checkingOrders => 'ஆர்டர்கள் சரிபார்க்கப்படுகின்றன…';

  @override
  String get allCaughtUp => 'அனைத்தும் முடிந்தது';

  @override
  String get loadingOrders => 'உங்கள் ஆர்டர்கள் ஏற்றப்படுகின்றன';

  @override
  String get noOrders => 'இப்போது ஆர்டர்கள் இல்லை';

  @override
  String get stayOnline =>
      'உங்கள் மண்டலத்திற்குள் ஆன்லைனில் இருங்கள். ஹப் ஒதுக்கியதும் புதிய ஆர்டர்கள் இங்கே தோன்றும்.';

  @override
  String get goOnline => 'ஹப்பிலிருந்து ஆர்டர்களைப் பெற ஆன்லைனில் செல்லுங்கள்.';

  @override
  String get creating => 'உருவாக்கப்படுகிறது…';

  @override
  String get createDemo => 'டெமோ ஆர்டர் உருவாக்கு (சோதனை)';

  @override
  String get thenDeliverTo => 'பின்னர் இங்கே வழங்கவும்';

  @override
  String get yourDaySoFar => 'இன்றைய உங்கள் நாள்';

  @override
  String deliveriesToday(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'இன்று $count டெலிவரிகள்',
      one: 'இன்று $count டெலிவரி',
    );
    return '$_temp0';
  }

  @override
  String get earningsCreditNote =>
      'நீங்கள் ஒப்படைத்ததும் வருமானம் வரவு வைக்கப்படும்';

  @override
  String get viewEarnings => 'வருமானத்தைக் காண்க →';

  @override
  String todayEarned(String amount) {
    return 'இன்று: $amount சம்பாதித்தது';
  }

  @override
  String availableToWithdraw(String amount) {
    return 'திரும்பப் பெற கிடைப்பது: $amount';
  }

  @override
  String moreQueued(num count) {
    return '$count மேலும் வரிசையில்';
  }

  @override
  String get errStatus => 'உங்கள் நிலையை மாற்ற முடியவில்லை';

  @override
  String demoCreated(String code, String demoCode) {
    return 'டெமோ ஆர்டர் $code உருவாக்கப்பட்டது · டெலிவரி கோடு $demoCode';
  }

  @override
  String get errDemo => 'டெமோ ஆர்டரை உருவாக்க முடியவில்லை';

  @override
  String get apiBaseUrlTitle => 'API சேவையர் முகவரி';

  @override
  String get cancel => 'ரத்து';

  @override
  String get save => 'சேமிக்க';

  @override
  String get handoverTitle => 'ஆர்டரை ஒப்படைக்கவும்';

  @override
  String get atDoorstep => 'வாசலில்';

  @override
  String orderCratesLine(String code, String crates) {
    return '#$code · $crates';
  }

  @override
  String askDeliveryCode(String name) {
    return '$name அவர்களிடம் 4 இலக்க டெலிவரி கோடைக் கேளுங்கள்';
  }

  @override
  String get deliveryCodeHint =>
      'வாடிக்கையாளர் இந்தக் கோடை தங்கள் செயலியிலும் SMS இலும் காண்பார்.';

  @override
  String get errEnterDeliveryCode => '4 இலக்க டெலிவரி கோடை உள்ளிடவும்.';

  @override
  String get errWrongDeliveryCode =>
      'அந்தக் கோடு சரியில்லை. வாடிக்கையாளரைச் சரிபார்க்கச் சொல்லுங்கள்.';

  @override
  String get errConfirmDelivery => 'டெலிவரியை உறுதிப்படுத்த முடியவில்லை';

  @override
  String get errLoadOrder => 'இந்த ஆர்டரை ஏற்ற முடியவில்லை';

  @override
  String get customerFallback => 'வாடிக்கையாளர்';

  @override
  String get customerNotAnswering => 'வாடிக்கையாளர் பதிலளிக்கவில்லையா?';

  @override
  String callCustomer(String name) {
    return '$name அவர்களை அழைக்கவும்';
  }

  @override
  String get leaveWithSecurity => 'பாதுகாப்புப் பணியாளரிடம் விடுங்கள்';

  @override
  String get contactSupport => 'ஆதரவைத் தொடர்பு கொள்ளவும்';

  @override
  String get maskedPrivacy => 'தனியுரிமைக்காக எண் மறைக்கப்பட்டுள்ளது';

  @override
  String get photoProofApproval => 'புகைப்பட ஆதாரம் · ஆதரவு அனுமதி தேவை';

  @override
  String get avgReplyTwoMin => 'சராசரி பதில் 2 நிமிடங்களுக்குள்';

  @override
  String maskedCallsSoon(String number) {
    return 'அழைப்புகள் மறைக்கப்பட்ட எண் ($number) வழியாக இணைக்கப்படும். விரைவில்.';
  }

  @override
  String get openSupportFromProfile =>
      'சுயவிவரத்திலிருந்து உதவி & ஆதரவைத் திறக்கவும்';

  @override
  String get confirmDelivery => 'டெலிவரியை உறுதிப்படுத்து';

  @override
  String get confirming => 'உறுதிப்படுத்தப்படுகிறது…';

  @override
  String greetingName(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String hubRadiusKm(String hub, num km) {
    return '$hub · $km கி.மீ.';
  }

  @override
  String orderMeta(String distance, num eta, String crates) {
    return '$distance கி.மீ. · $eta நிமி · $crates';
  }

  @override
  String orderMetaNoEta(String distance, String crates) {
    return '$distance கி.மீ. · $crates';
  }

  @override
  String get myZone => 'என் மண்டலம்';

  @override
  String get loadingShort => 'ஏற்றப்படுகிறது…';

  @override
  String get noHubAssigned => 'ஹப் ஒதுக்கப்படவில்லை';

  @override
  String get yourHub => 'உங்கள் ஹப்';

  @override
  String get zoneExplain =>
      'உங்கள் சுற்றளவுக்குள் மட்டுமே ஆர்டர்கள் வழங்கப்படும். பெரிய சுற்றளவு அதிக ஆர்டர்களைத் தரும், ஆனால் பயணங்கள் நீளும்.';

  @override
  String cityHubChange(String city) {
    return '$city · நகரம் / ஹப்பை மாற்று';
  }

  @override
  String get deliveryRadius => 'டெலிவரி சுற்றளவு';

  @override
  String kmValue(num km) {
    return '$km கி.மீ.';
  }

  @override
  String serviceRadius(num km) {
    return '$km கி.மீ. சேவை சுற்றளவு';
  }

  @override
  String recommendedRadius(num km) {
    return 'இந்த ஹப்பிற்கு பரிந்துரைக்கப்படுவது: $km கி.மீ.';
  }

  @override
  String get pickDistance =>
      'நீங்கள் வசதியாக பயணிக்கக்கூடிய தூரத்தைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get areasCovered => 'உள்ளடக்கிய பகுதிகள்';

  @override
  String get areasUnavailable => 'இந்த ஹப்பிற்கான பகுதி பட்டியல் இன்னும் இல்லை';

  @override
  String get saveRadius => 'சுற்றளவைச் சேமி';

  @override
  String radiusSetTo(num km) {
    return 'டெலிவரி சுற்றளவு $km கி.மீ. ஆக அமைக்கப்பட்டது';
  }

  @override
  String get zoneRefreshed => 'மண்டலம் புதுப்பிக்கப்பட்டது';

  @override
  String get errLoadZone => 'உங்கள் மண்டலத்தை ஏற்ற முடியவில்லை';

  @override
  String get errSaveRadius => 'சுற்றளவைச் சேமிக்க முடியவில்லை';

  @override
  String get changeCityHub => 'நகரம் அல்லது வேறு ஹப்பைக் கோரவும்';

  @override
  String get changeCityTitle => 'நகரம் அல்லது ஹப்பை மாற்று';

  @override
  String get chooseCity => 'உங்கள் டெலிவரி நகரத்தைத் தேர்ந்தெடுக்கவும்';

  @override
  String currentCity(String city) {
    return 'தற்போதைய நகரம்: $city';
  }

  @override
  String get loadingCities => 'நகரங்கள் ஏற்றப்படுகின்றன…';

  @override
  String get deliveryHub => 'டெலிவரி ஹப்';

  @override
  String get thisCity => 'இந்த நகரம்';

  @override
  String hubToConfirm(String city) {
    return '$city · ஹப் உறுதிசெய்யப்பட வேண்டும்';
  }

  @override
  String get changeHubNote =>
      'உங்கள் ஹப் அல்லது நகரத்தை மாற்றுகிறீர்களா? மாற்றம் அமலாகும் முன் ஆதரவு கவரேஜை உறுதிசெய்யும்.';

  @override
  String get keepZoneTitle => 'உங்கள் தற்போதைய மண்டலத்தை செயலில் வைத்திருங்கள்';

  @override
  String keepZoneNote(String city) {
    return 'ஆதரவு மாற்றத்தை உறுதிசெய்யும் வரை உங்கள் தற்போதைய $city மண்டலம் மாறாது.';
  }

  @override
  String get sendRequestSupport => 'ஆதரவுக்கு கோரிக்கையை அனுப்பு';

  @override
  String get sending => 'அனுப்பப்படுகிறது…';

  @override
  String get keepCurrentLocation => 'என் தற்போதைய இடத்தையே வைத்திருங்கள்';

  @override
  String get chooseCityToast => 'ஒரு நகரத்தைத் தேர்ந்தெடுக்கவும்';

  @override
  String get requestSent =>
      'கோரிக்கை அனுப்பப்பட்டது. ஆதரவு மாற்றத்தை உறுதிசெய்யும்.';

  @override
  String get errLoadCities => 'நகரங்களை ஏற்ற முடியவில்லை';

  @override
  String get errSendRequest => 'கோரிக்கையை அனுப்ப முடியவில்லை';

  @override
  String zoneRowSub(String city, String hub, num km) {
    return '$city · $hub · $km கி.மீ.';
  }

  @override
  String get apiServer => 'API சேவையகம்';

  @override
  String get rangeToday => 'இன்று';

  @override
  String get rangeWeek => 'இந்த வாரம்';

  @override
  String get rangeMonth => 'இந்த மாதம்';

  @override
  String get rangeAll => 'எல்லா நேரமும்';

  @override
  String get tabActive => 'செயலில்';

  @override
  String get tabUpcoming => 'வரவிருக்கும்';

  @override
  String get tabCompleted => 'முடிந்தவை';

  @override
  String newOrderNearby(String code) {
    return 'அருகில் புதிய ஆர்டர்: #$code';
  }

  @override
  String get errGoOnline => 'ஆன்லைனுக்குச் செல்ல முடியவில்லை';

  @override
  String get keepItFreshPre => 'இன்றைய வேலையை ';

  @override
  String get keepItFreshAccent => 'புதுப்பாக!';

  @override
  String get loadingYourOrders => 'உங்கள் ஆர்டர்கள் ஏற்றப்படுகின்றன…';

  @override
  String activeOrderCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count செயலில் உள்ள ஆர்டர்கள்',
      one: '$count செயலில் உள்ள ஆர்டர்',
    );
    return '$_temp0';
  }

  @override
  String get noActiveOrders => 'இப்போது செயலில் ஆர்டர்கள் இல்லை';

  @override
  String get stayOnlineZone =>
      'உங்கள் மண்டலத்திற்குள் ஆன்லைனில் இருங்கள். ஹப் ஒதுக்கும் போதே புதிய ஆர்டர்கள் இங்கே தோன்றும்.';

  @override
  String get youreOffline => 'நீங்கள் ஆஃப்லைனில் உள்ளீர்கள்.';

  @override
  String get goOnlineReceive =>
      ' புதிய ஆர்டர்களைப் பெற ஆன்லைனுக்குச் செல்லுங்கள்.';

  @override
  String ordersStillOpen(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ஆர்டர்கள் இன்னும் திறந்துள்ளன',
      one: '$count ஆர்டர் இன்னும் திறந்துள்ளது',
    );
    return '$_temp0';
  }

  @override
  String get goOnlineKeepWorking =>
      'உங்கள் திறந்த ஆர்டர்களில் தொடர ஆன்லைனுக்குச் செல்லுங்கள்.';

  @override
  String get goOnlineBtn => 'ஆன்லைனுக்குச் செல்';

  @override
  String get myZoneBtn => 'என் மண்டலம்';

  @override
  String get nextInQueue => 'உங்கள் வரிசையில் அடுத்தது';

  @override
  String get scheduledNote =>
      'திட்டமிடப்பட்ட ஆர்டர்கள் தொடங்கும் முன் இங்கே தோன்றும்.';

  @override
  String get nothingScheduled => 'இன்னும் எதுவும் திட்டமிடப்படவில்லை';

  @override
  String get bookedForLater =>
      'பிற்பகுதிக்குப் பதிவு செய்யப்பட்ட ஆர்டர்கள் இங்கே தோன்றும்.';

  @override
  String get searchOrderHint => 'ஆர்டர் அல்லது வாடிக்கையாளரைத் தேடுங்கள்';

  @override
  String get noSearchMatch => 'உங்கள் தேடலுக்கு ஆர்டர்கள் இல்லை.';

  @override
  String get noCompletedPeriod => 'இந்தக் காலத்தில் முடிந்த ஆர்டர்கள் இல்லை.';

  @override
  String orderCodeCustomer(String code, String name) {
    return '#$code · $name';
  }

  @override
  String deliveredAtLine(String date, String km) {
    return '$date அன்று வழங்கப்பட்டது · $km கி.மீ.';
  }

  @override
  String scheduledLine(String date) {
    return 'திட்டமிடப்பட்டது · $date';
  }

  @override
  String assignedLine(String date, String crates) {
    return 'ஒதுக்கப்பட்டது $date · $crates';
  }

  @override
  String get newAcceptIt => 'புதியது · ஏற்கவும்';

  @override
  String get pickupPoint => 'எடுப்பிடம்';

  @override
  String distanceEta(String distance, num eta) {
    return '$distance கி.மீ. · $eta நிமி';
  }

  @override
  String distanceOnly(String distance) {
    return '$distance கி.மீ.';
  }

  @override
  String get viewAccept => 'பார்த்து ஏற்கவும்';

  @override
  String get continueOrder => 'ஆர்டரைத் தொடரவும்';

  @override
  String get viewOrderBtn => 'ஆர்டரைப் பார்';

  @override
  String get odTitle => 'ஆர்டர்';

  @override
  String get orderUnavailable => 'ஆர்டர் கிடைக்கவில்லை';

  @override
  String get retryBtn => 'மீண்டும் முயற்சி';

  @override
  String get stepAssignedSub => 'உறுதிப்படுத்த ஏற்கவும்';

  @override
  String get stepAcceptedSub => 'ஹப்பிற்குச் செல்லுங்கள்';

  @override
  String get stepPickedSub =>
      'ஹப்பில் ஒவ்வொரு க்ரேட்டின் QR ஐயும் ஸ்கேன் செய்யுங்கள்';

  @override
  String get stepArrivedSub => 'வந்ததும் ஸ்வைப் செய்யுங்கள்';

  @override
  String get stepDeliveredSub => 'விற்பனையாளர் ஹேண்ட்ஓவர் கோடால் உறுதிசெய்வார்';

  @override
  String stepPickedAt(String time, String crates) {
    return '$time · $crates';
  }

  @override
  String get odAccepting => 'ஏற்கப்படுகிறது…';

  @override
  String get odAcceptOrder => 'ஆர்டரை ஏற்கவும்';

  @override
  String get odScanPickup => 'எடுப்பு QR ஸ்கேன்';

  @override
  String get odContinueTrip => 'பயணத்தைத் தொடரவும்';

  @override
  String get odHandOver => 'ஆர்டரை ஒப்படைக்கவும்';

  @override
  String get odBackToOrders => 'ஆர்டர்களுக்குத் திரும்பு';

  @override
  String get errAcceptOrder => 'ஆர்டரை ஏற்க முடியவில்லை';

  @override
  String get orderAccepted => 'ஆர்டர் ஏற்கப்பட்டது. ஹப்பிற்குச் செல்லுங்கள்.';

  @override
  String get declineTitle => 'இந்த ஆர்டரை நிராகரிக்கவா?';

  @override
  String get declineBody =>
      'ஒரு காரணத்தைத் தேர்ந்தெடுக்கவும். இந்த அமர்விற்கு ஆர்டர் பட்டியலில் இருந்து மறைக்கப்படும்.';

  @override
  String get declineTooFar => 'மிகத் தொலைவு';

  @override
  String get declineVehicle => 'வாகனப் பிரச்சனை';

  @override
  String get declineUnavailable => 'இப்போது முடியாது';

  @override
  String get declineOther => 'மற்றவை';

  @override
  String get declineOrderBtn => 'ஆர்டரை நிராகரி';

  @override
  String get orderDeclined => 'ஆர்டர் நிராகரிக்கப்பட்டது';

  @override
  String get errOpenMaps => 'Maps ஐத் திறக்க முடியவில்லை';

  @override
  String get handoverOtp => 'ஹேண்ட்ஓவர் OTP';

  @override
  String get etaNa => 'ETA இல்லை';

  @override
  String distanceEtaNa(String distance) {
    return '$distance கி.மீ. · ETA இல்லை';
  }

  @override
  String get navigateBtn => 'வழிகாட்டு';

  @override
  String get orderUpper => 'ஆர்டர்';

  @override
  String get youEarn => 'நீங்கள் சம்பாதிப்பது';

  @override
  String get customerNotePrefix => 'வாடிக்கையாளர் குறிப்பு: ';

  @override
  String get noInstructions => 'சிறப்பு அறிவுறுத்தல்கள் இல்லை.';

  @override
  String get orderDetailsUpper => 'ஆர்டர் விவரங்கள்';

  @override
  String detailsCratesWeight(num count, String weight) {
    return 'க்ரேட்டுகள்: $count · மொத்த எடை: $weight கி.கி';
  }

  @override
  String detailsPay(String base, String distance, String tip) {
    return 'ஊதியம்: அடிப்படை $base + தூரம் $distance + டிப் $tip';
  }

  @override
  String detailsPickup(String name) {
    return 'எடுப்பு: $name';
  }

  @override
  String get rejectBtn => 'நிராகரி';

  @override
  String get reportProblem => 'இந்த ஆர்டரில் சிக்கலைத் தெரிவிக்கவும்';

  @override
  String get scanPickupQr => 'எடுப்பு QR ஸ்கேன்';

  @override
  String get errLoadCrates => 'க்ரேட்டுகளை ஏற்ற முடியவில்லை';

  @override
  String crateVerifiedToast(num position, num total, String label) {
    return 'க்ரேட் $position/$total சரிபார்க்கப்பட்டது · $label';
  }

  @override
  String get errVerifyCrate => 'இந்த க்ரேட்டைச் சரிபார்க்க முடியவில்லை';

  @override
  String errCodeSuffix(String message, String code) {
    return '$message ($code)';
  }

  @override
  String get allCratesScanned => 'எல்லா க்ரேட்டுகளும் ஸ்கேன் ஆனது';

  @override
  String get pickupConfirmed => 'எடுப்பு உறுதிசெய்யப்பட்டது. பயணம் தொடங்கியது.';

  @override
  String get errConfirmPickup => 'எடுப்பை உறுதிசெய்ய முடியவில்லை';

  @override
  String get allCratesVerified => 'எல்லா க்ரேட்டுகளும் சரிபார்க்கப்பட்டன';

  @override
  String get pointAtQr => 'ஒவ்வொரு க்ரேட்டின் QR லேபிளை நோக்கிக் காட்டுங்கள்';

  @override
  String get qrVerified => 'QR சரிபார்க்கப்பட்டது';

  @override
  String get scanningCrates => 'க்ரேட்டுகள் ஸ்கேன் ஆகின்றன';

  @override
  String orderMatched(String code) {
    return '#$code பொருந்தியது';
  }

  @override
  String get noCratesFound => 'இந்த ஆர்டருக்கு க்ரேட்டுகள் இல்லை.';

  @override
  String crateOf(num position, num total) {
    return 'க்ரேட் $position/$total';
  }

  @override
  String crateMeta(String label, String weight, String state) {
    return '$label · $weight கி.கி · $state';
  }

  @override
  String get crateVerified => 'சரிபார்க்கப்பட்டது';

  @override
  String get crateScanNext => 'அடுத்ததை ஸ்கேன் செய்யுங்கள்';

  @override
  String get crateNotScanned => 'ஸ்கேன் ஆகவில்லை';

  @override
  String get damagedCrateWarning =>
      'சீல் உடைந்ததா அல்லது க்ரேட் சேதமா? அதை எடுக்க வேண்டாம் — முதலில் ஹப்பிற்குத் தெரிவியுங்கள்.';

  @override
  String get pleaseWait => 'காத்திருங்கள்...';

  @override
  String get confirmPickupStartTrip => 'எடுப்பை உறுதிசெய்து பயணத்தைத் தொடங்கு';

  @override
  String scanMoreCrates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'இன்னும் $count க்ரேட்டுகள் ஸ்கேன் செய்',
      one: 'இன்னும் $count க்ரேட் ஸ்கேன் செய்',
    );
    return '$_temp0';
  }

  @override
  String get enterCrateCodeManually => 'க்ரேட் கோடை கைமுறையாக உள்ளிடுங்கள்';

  @override
  String get enterCrateCode => 'க்ரேட் கோடை உள்ளிடுங்கள்';

  @override
  String get typeCodeUnderQr =>
      'QR லேபிளின் கீழே அச்சிடப்பட்ட கோடைத் தட்டுங்கள்.';

  @override
  String get verifyCrate => 'க்ரேட்டைச் சரிபார்';

  @override
  String get checking => 'சரிபார்க்கப்படுகிறது…';

  @override
  String get enterCrateCodeToast => 'க்ரேட் கோடை உள்ளிடுங்கள்';

  @override
  String supportGreeting(String name) {
    return 'வணக்கம் $name, எப்படி உதவலாம்?';
  }

  @override
  String get searchSupportHint => 'தேடுங்கள்: ஊதியம், OTP, காப்பீடு';

  @override
  String get chatLabel => 'அரட்டை';

  @override
  String get callLabel => 'அழை';

  @override
  String get sosLabel => 'SOS';

  @override
  String get brandName => 'VP NEXUES';

  @override
  String get ind => 'IND';

  @override
  String get dash => '–';

  @override
  String get ellipsis => '…';

  @override
  String get apiBaseHint => 'http://192.168.1.1:4000';

  @override
  String get scanCodeHint => 'VPN-CRATE-1234';

  @override
  String get utrLabel => 'UTR';

  @override
  String get panNumber => 'PAN';

  @override
  String get rupee => '₹';

  @override
  String get chatSub => '~2 நிமிடத்தில் பதில்';

  @override
  String get callSub => '24x7 பங்குதாரர் வரி';

  @override
  String get sosSub => 'அவசரம்';

  @override
  String get helplineSoon =>
      'பங்குதாரர் உதவி எண் அமைக்கப்பட்டதும் இங்கே தோன்றும்';

  @override
  String problemWithOrder(String code) {
    return '#$code ஆர்டரில் சிக்கலா?';
  }

  @override
  String get issueUnreachable => 'வாடிக்கையாளரைத் தொடர்புகொள்ள முடியவில்லை';

  @override
  String get issueWrongAddress => 'தவறான முகவரி';

  @override
  String get issueDamaged => 'பொருட்கள் சேதம்';

  @override
  String get issueHubDelay => 'ஹப் தாமதம்';

  @override
  String get noActiveOrder => 'செயலில் ஆர்டர் இல்லை';

  @override
  String get supportNoOrderBody =>
      'டெலிவரி சிக்கல்களை ஆர்டரிலிருந்தே தெரிவிக்கலாம். மற்றவற்றுக்கு அரட்டையைத் தொடங்குங்கள்.';

  @override
  String get startChat => 'அரட்டையைத் தொடங்கு';

  @override
  String get popularTopics => 'பிரபல தலைப்புகள்';

  @override
  String noTopicsMatch(String query) {
    return '\"$query\" உடன் தலைப்புகள் இல்லை.';
  }

  @override
  String get supportReported =>
      'தெரிவிக்கப்பட்டது. ஆதரவு அரட்டையில் பதிலளிக்கும்.';

  @override
  String get errReport => 'அதைத் தெரிவிக்க முடியவில்லை';

  @override
  String get faqPaidQ => 'எப்போது பணம் கிடைக்கும்?';

  @override
  String get faqPaidA =>
      'திங்கள் முதல் ஞாயிறு வரையிலான வருவாய் ஒவ்வொரு திங்களும் மாலை 6 மணிக்கு வழங்கப்படும். விரைவாக வேண்டுமா? வருவாய் தாவலில் உடனடி பணப்பரிமாற்றத்தைப் பயன்படுத்துங்கள்.';

  @override
  String get faqDocQ => 'என் ஆவணம் இன்னும் பரிசீலனையில் இருப்பது ஏன்?';

  @override
  String get faqDocA =>
      'பரிசீலனைக்கு 2–24 மணி நேரம் ஆகும். ஒவ்வொரு ஆவணமும் அங்கீகரிக்கப்படும்போது உங்களுக்கு அறிவிப்பு வரும்.';

  @override
  String get faqCodeQ => 'வாடிக்கையாளரிடம் டெலிவரி கோட் இல்லை';

  @override
  String get faqCodeA =>
      'அவர்கள் தங்கள் ஆப்பில் ஆர்டரைத் திறக்கச் சொல்லுங்கள் அல்லது SMS-ஐப் பார்க்கச் சொல்லுங்கள். இன்னும் தோல்வியடைந்தால், ஒப்படைப்புத் திரையில் \"ஆதரவைத் தொடர்புகொள்\" என்பதைத் தட்டுங்கள்.';

  @override
  String get faqZoneQ => 'என் டெலிவரி மண்டலத்தை மாற்றுவது';

  @override
  String get faqZoneA =>
      'அமைப்புகள் → நகரம், ஹப் & டெலிவரி ஆரம் என்பதைத் திறக்கவும். ஆரம் மாற்றங்கள் உடனே பொருந்தும்; நகரம் அல்லது ஹப் மாற்றங்களை ஆதரவு உறுதிசெய்யும்.';

  @override
  String get faqCoverQ => 'விபத்து காப்பீட்டில் என்ன அடங்கும்?';

  @override
  String get faqCoverA =>
      'நீங்கள் ஆன்லைனில் இருக்கும்போதும் செயலில் உள்ள ஆர்டரில் இருக்கும்போதும் பாதுகாக்கப்படுவீர்கள். பாதுகாப்பு & SOS மூலம் பாதுகாப்புக் குழுவை அணுகுங்கள்.';

  @override
  String get supportChatTitle => 'ஆதரவு அரட்டை';

  @override
  String get agentsReplySoon =>
      'முகவர்கள் பொதுவாக சில நிமிடங்களில் பதிலளிப்பார்கள்';

  @override
  String get startConversation => 'உரையாடலைத் தொடங்கு';

  @override
  String get typeYourMessage => 'உங்கள் செய்தியைத் தட்டச்சு செய்யுங்கள்.';

  @override
  String get sendBtn => 'அனுப்பு';

  @override
  String get verificationBtn => 'சரிபார்ப்பு';

  @override
  String get payoutsBtn => 'ஊதியங்கள்';

  @override
  String chatNeedHelp(String topic) {
    return '$topic பற்றி உதவி தேவை.';
  }

  @override
  String get errLoadConversation => 'உரையாடலை ஏற்ற முடியவில்லை';

  @override
  String get errSendMessage => 'செய்தியை அனுப்ப முடியவில்லை';

  @override
  String supportBotGreeting(String name) {
    return 'வணக்கம் $name. டெலிவரி, ஊதியம் அல்லது ஆவணங்கள் — எதில் உதவி தேவை என்பதைச் சொல்லுங்கள்; ஆதரவு முகவர் இங்கே பதிலளிப்பார்.';
  }

  @override
  String get generalHelp => 'பொதுவான உதவி';

  @override
  String get earningsTitle => 'வருவாய்';

  @override
  String get periodToday => 'இன்று';

  @override
  String get periodYesterday => 'நேற்று';

  @override
  String get periodWeekly => 'வாரம்';

  @override
  String get periodMonthly => 'மாதம்';

  @override
  String get periodYearly => 'ஆண்டு';

  @override
  String tagToday(String date) {
    return 'இன்று · $date';
  }

  @override
  String tagYesterday(String date) {
    return 'நேற்று · $date';
  }

  @override
  String get tagThisWeek => 'இந்த வாரம்';

  @override
  String tagMonthYear(String date) {
    return '$date';
  }

  @override
  String tagYear(num year) {
    return 'ஆண்டு $year';
  }

  @override
  String get chartToday => 'இன்று மணி வாரியாக';

  @override
  String get chartYesterday => 'நேற்று மணி வாரியாக';

  @override
  String get chartWeek => 'இந்த வாரம் மணி வாரியாக';

  @override
  String get chartMonth => 'இந்த மாதம் மணி வாரியாக';

  @override
  String get chartYear => 'இந்த ஆண்டு மணி வாரியாக';

  @override
  String get updating => 'புதுப்பிக்கப்படுகிறது…';

  @override
  String deliveriesAfterDeductions(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count டெலிவரிகள் · கழிவுகளுக்குப் பின்',
      one: '$count டெலிவரி · கழிவுகளுக்குப் பின்',
    );
    return '$_temp0';
  }

  @override
  String get statAvgDelivery => 'சராசரி / டெலிவரி';

  @override
  String get statWithdrawable => 'எடுக்கக்கூடியது';

  @override
  String get timeRange => 'காலை 7 – இரவு 9';

  @override
  String get everyRupeeExplained => 'ஒவ்வொரு ரூபாயும் விளக்கமாக';

  @override
  String get payDelivery => 'டெலிவரி ஊதியம்';

  @override
  String get payDistance => 'தூர ஊதியம்';

  @override
  String get payTips => 'டிப் & போனஸ்';

  @override
  String nextPayout(String date) {
    return 'அடுத்த வாராந்திர ஊதியம் · $date';
  }

  @override
  String get weekdayMonday => 'திங்கள்';

  @override
  String get withdrawNow => 'இப்போது எடு';

  @override
  String get instantPayout => 'உடனடி ஊதியம்';

  @override
  String get payoutBlurb =>
      'பணம் சில நிமிடங்களில் உங்கள் சரிபார்க்கப்பட்ட கணக்கை அடையும்.';

  @override
  String get amountRupees => 'தொகை (₹)';

  @override
  String availableFeeLine(String amount) {
    return 'கிடைப்பது: $amount · ₹10 உடனடி கட்டணம் · குறைந்தபட்சம் ₹100';
  }

  @override
  String get withdrawing => 'எடுக்கப்படுகிறது…';

  @override
  String get withdrawBtn => 'எடு';

  @override
  String get instantPayoutRequested => 'உடனடி ஊதியம் கோரப்பட்டது';

  @override
  String get minWithdrawal => 'குறைந்தபட்ச எடுப்பு ₹100';

  @override
  String get errStartPayout => 'ஊதியத்தைத் தொடங்க முடியவில்லை';

  @override
  String get statusNotStarted => 'தொடங்கவில்லை';

  @override
  String get statusInReview => 'பரிசீலனையில்';

  @override
  String get statusVerified => 'சரிபார்க்கப்பட்டது';

  @override
  String get statusRejected => 'நிராகரிக்கப்பட்டது';

  @override
  String get statusPending => 'நிலுவையில்';

  @override
  String get statusOpen => 'திறந்துள்ளது';

  @override
  String get statusResolved => 'தீர்க்கப்பட்டது';

  @override
  String get statusClosed => 'மூடப்பட்டது';

  @override
  String get statusActive => 'செயலில்';

  @override
  String get statusSuspended => 'இடைநிறுத்தப்பட்டது';

  @override
  String get statusDeactivated => 'செயலிழக்கப்பட்டது';

  @override
  String get statusPaid => 'வழங்கப்பட்டது';

  @override
  String get statusProcessing => 'செயலாக்கத்தில்';

  @override
  String get statusFailed => 'தோல்வி';

  @override
  String get statusInstant => 'உடனடி';

  @override
  String get statusWeekly => 'வாராந்திர';

  @override
  String get docAadhaar => 'ஆதார் அட்டை';

  @override
  String get docPan => 'பான் அட்டை';

  @override
  String get docDrivingLicence => 'ஓட்டுநர் உரிமம்';

  @override
  String get docVehicleRc => 'வாகன RC';

  @override
  String get docVehicleInsurance => 'வாகன காப்பீடு';

  @override
  String get docPucc => 'மாசு சான்றிதழ்';

  @override
  String get docPoliceVerification => 'காவல்துறை சரிபார்ப்பு';

  @override
  String get docSelfie => 'செல்ஃபி';

  @override
  String get vehicleMotorbike => 'மோட்டார் சைக்கிள்';

  @override
  String get vehicleScooter => 'ஸ்கூட்டர்';

  @override
  String get vehicleElectricScooter => 'மின்சார ஸ்கூட்டர்';

  @override
  String get vehicleBicycle => 'மிதிவண்டி';

  @override
  String get ledgerDeliveryBase => 'டெலிவரி ஊதியம்';

  @override
  String get ledgerDeliveryDistance => 'தூர ஊதியம்';

  @override
  String get ledgerTip => 'வாடிக்கையாளர் டிப்';

  @override
  String get ledgerBonus => 'போனஸ்';

  @override
  String get ledgerIncentive => 'ஊக்கம்';

  @override
  String get ledgerDeduction => 'கழிவு';

  @override
  String get ledgerAdjustment => 'சரிசெய்தல்';

  @override
  String get ledgerPayout => 'ஊதியம்';

  @override
  String get ledgerPayoutFee => 'ஊதியக் கட்டணம்';

  @override
  String get langEnglish => 'ஆங்கிலம்';

  @override
  String get langTamil => 'தமிழ்';

  @override
  String get langSinhala => 'சிங்களம்';

  @override
  String get langHindi => 'இந்தி';

  @override
  String get langMalayalam => 'மலையாளம்';

  @override
  String get langTelugu => 'தெலுங்கு';

  @override
  String get langKannada => 'கன்னடம்';

  @override
  String get langMalay => 'மலாய்';

  @override
  String get langMalaySingapore => 'மலாய் (சிங்கப்பூர்)';

  @override
  String get transactionsTitle => 'பரிவர்த்தனைகள்';

  @override
  String get statementSoon => 'அறிக்கை பதிவிறக்கம் விரைவில் வரும்';

  @override
  String get searchTxnHint => 'ஆர்டர் ID அல்லது UTR தேடுங்கள்';

  @override
  String get catAll => 'அனைத்தும்';

  @override
  String get catEarnings => 'வருவாய்';

  @override
  String get catPayouts => 'ஊதியங்கள்';

  @override
  String get catBonuses => 'போனஸ்';

  @override
  String get catDeductions => 'கழிவுகள்';

  @override
  String txnInMonth(String month) {
    return 'வரவு · $month';
  }

  @override
  String txnPaidOutMonth(String month) {
    return 'வழங்கியது · $month';
  }

  @override
  String get txnsSection => 'பரிவர்த்தனைகள்';

  @override
  String get noTxnSearch => 'உங்கள் தேடலுடன் பரிவர்த்தனைகள் இல்லை.';

  @override
  String get noTxns =>
      'இன்னும் பரிவர்த்தனைகள் இல்லை. ஒவ்வொரு டெலிவரிக்குப் பின் வருவாய் இங்கே தோன்றும்.';

  @override
  String get downloadStatement => 'அறிக்கையைப் பதிவிறக்கு (PDF)';

  @override
  String get errLoadTransactions => 'பரிவர்த்தனைகளை ஏற்ற முடியவில்லை';

  @override
  String get bankPayoutTitle => 'வங்கி ஊதியம்';

  @override
  String get availableToWithdrawLabel => 'எடுக்கக் கிடைப்பது';

  @override
  String autoPayoutDate(String date) {
    return 'தானியங்கி ஊதியம் $date';
  }

  @override
  String get weeklyPayout => 'வாராந்திர ஊதியம்';

  @override
  String weeklyPayoutSub(String day) {
    return 'இலவசம் · $day மாலை 6 மணிக்கு';
  }

  @override
  String get freeBadge => '●  இலவசம்';

  @override
  String get instantPayoutSub => '30 நிமிடத்தில் · குறைந்தபட்சம் ₹100';

  @override
  String get instantFeeBadge => '●  ₹10 கட்டணம்';

  @override
  String get amountLabel => 'தொகை';

  @override
  String get allAmount => 'அனைத்தும்';

  @override
  String get checkingPayoutAccount => 'ஊதியக் கணக்கு சரிபார்க்கப்படுகிறது';

  @override
  String get primaryPayoutAccount => 'முதன்மை ஊதியக் கணக்கு';

  @override
  String get noPayoutAccount => 'இன்னும் ஊதியக் கணக்கு இல்லை';

  @override
  String get savedAccountDetails => 'சேமித்த கணக்கு விவரங்கள்';

  @override
  String get addOneToGetPaid => 'பணம் பெற ஒன்றைச் சேர்க்கவும்';

  @override
  String get viewBtn => 'பார்';

  @override
  String get addBtn => 'சேர்';

  @override
  String get summaryAmount => 'தொகை';

  @override
  String get instantFeeFromBalance => 'உடனடி கட்டணம் (இருப்பிலிருந்து)';

  @override
  String get payoutFee => 'ஊதியக் கட்டணம்';

  @override
  String get youReceive => 'நீங்கள் பெறுவது';

  @override
  String get errAddPrimary =>
      'முதலில் முதன்மை ஊதியக் கணக்கைச் சேர்த்து சரிபார்க்கவும்.';

  @override
  String get errMinInstant => 'குறைந்தபட்ச உடனடி ஊதியம் ₹100.';

  @override
  String get errOverBalance =>
      'கிடைக்கும் இருப்பை விட அதிகமாக இருக்கக் கூடாது.';

  @override
  String get payoutSubmitted => 'ஊதியக் கோரிக்கை வெற்றிகரமாக அனுப்பப்பட்டது.';

  @override
  String get errSubmitPayout =>
      'ஊதியத்தை அனுப்ப முடியவில்லை. மீண்டும் முயற்சிக்கவும்.';

  @override
  String transferNow(String amount) {
    return '$amount இப்போது மாற்று';
  }

  @override
  String get weeklyPayoutSelected => 'வாராந்திர ஊதியம் தேர்ந்தெடுக்கப்பட்டது';

  @override
  String get payoutFootnote =>
      'ஊதியம் சரிபார்க்கப்பட்ட முதன்மைக் கணக்கிற்கு மட்டுமே செல்லும்.';

  @override
  String get upiLabel => 'UPI';

  @override
  String get bankWord => 'வங்கி';

  @override
  String get bankAccount => 'வங்கிக் கணக்கு';

  @override
  String get primaryPill => 'முதன்மை';

  @override
  String get verificationPending => 'சரிபார்ப்பு நிலுவையில்';

  @override
  String get addPayoutAccountBlurb =>
      'வாராந்திர மற்றும் உடனடி ஊதியம் பெற வங்கிக் கணக்கு அல்லது UPI ஐச் சேர்க்கவும்.';

  @override
  String get addAccountBtn => 'கணக்கு சேர்';

  @override
  String addedOn(String date) {
    return '$date அன்று சேர்க்கப்பட்டது';
  }

  @override
  String get primaryWord => 'முதன்மை';

  @override
  String get backupWord => 'காப்பு';

  @override
  String get payoutSchedule => 'ஊதிய அட்டவணை';

  @override
  String get everyMondayAuto => 'ஒவ்வொரு திங்களும் · தானியங்கி';

  @override
  String get withdrawWord => 'எடு';

  @override
  String get panLinkedTds => 'TDS-க்கு PAN இணைக்கப்பட்டது';

  @override
  String get addPanInDocs => 'ஆவணங்களில் PAN சேர்க்கவும்';

  @override
  String maskedStatus(String masked, String status) {
    return '$masked · $status';
  }

  @override
  String get linkedPill => 'இணைக்கப்பட்டது';

  @override
  String get payoutHistory => 'ஊதிய வரலாறு';

  @override
  String get payoutHistorySub => 'ஒவ்வொரு ஊதியமும் வங்கிக் குறிப்புடன்';

  @override
  String get addBankAccountBtn => 'வங்கிக் கணக்கு சேர்';

  @override
  String get addUpiBtn => 'UPI ID சேர்';

  @override
  String get primaryPayoutAccountDesc => 'இதுவே உங்கள் முதன்மை ஊதியக் கணக்கு.';

  @override
  String get makePrimaryDesc => 'இதை முதன்மைக் கணக்காக்கவும் அல்லது நீக்கவும்.';

  @override
  String get makePrimaryBtn => 'முதன்மையாக்கு';

  @override
  String get primaryCantRemove => 'முதன்மையை நீக்க முடியாது';

  @override
  String get removeBtn => 'நீக்கு';

  @override
  String get chooseAnotherPrimary =>
      'முதலில் வேறு முதன்மைக் கணக்கைத் தேர்ந்தெடுக்கவும்';

  @override
  String primaryNow(String name) {
    return '$name இப்போது உங்கள் முதன்மைக் கணக்கு';
  }

  @override
  String get payoutMethodRemoved => 'ஊதிய முறை நீக்கப்பட்டது';

  @override
  String get errLoadPayoutMethods => 'ஊதிய முறைகளை ஏற்ற முடியவில்லை';

  @override
  String get errUpdateAccount => 'கணக்கைப் புதுப்பிக்க முடியவில்லை';

  @override
  String get errRemoveAccount => 'கணக்கை நீக்க முடியவில்லை';

  @override
  String get addPayoutMethodTitle => 'ஊதிய முறையைச் சேர்';

  @override
  String get addBankAccountTitle => 'வங்கிக் கணக்கைச் சேர்';

  @override
  String get tabUpiId => 'UPI ID';

  @override
  String get sendEarningsQ => 'உங்கள் வருமானத்தை\nஎங்கு அனுப்பலாம்?';

  @override
  String get becomesPrimary => 'இதுவே உங்கள் முதன்மை ஊதியக் கணக்காகும்.';

  @override
  String get accountHolderName => 'கணக்கு வைத்திருப்பவர் பெயர்';

  @override
  String get asOnPassbook => 'வங்கிப் பாஸ்புக்கில் உள்ளபடி';

  @override
  String get mustMatchAadhaar => 'ஆதாரில் உள்ள பெயருடன் பொருந்த வேண்டும்.';

  @override
  String get accountNumber => 'கணக்கு எண்';

  @override
  String get digits9to18 => '9–18 இலக்கங்கள்';

  @override
  String get reenterAccount => 'கணக்கு எண்ணை மீண்டும் இடுங்கள்';

  @override
  String get ifscCode => 'IFSC குறியீடு';

  @override
  String get ifscExample => 'எ.கா. HDFC0001234';

  @override
  String get validPill => 'சரி';

  @override
  String get bankNameHint => 'வங்கிப் பெயர் (எ.கா. HDFC Bank)';

  @override
  String branchCode(String code) {
    return 'கிளைக் குறியீடு $code';
  }

  @override
  String get ifscChequeBook =>
      'உங்கள் காசோலைப் புத்தகத்திலிருந்து IFSC இடுங்கள்';

  @override
  String get accountType => 'கணக்கு வகை';

  @override
  String get savings => 'சேமிப்பு';

  @override
  String get current => 'நடப்பு';

  @override
  String get savingEllipsis => 'சேமிக்கப்படுகிறது…';

  @override
  String get saveBankAccountBtn => 'வங்கிக் கணக்கைச் சேமி';

  @override
  String get getPaidToUpi => 'UPI-க்கு ஊதியம் பெறுங்கள்';

  @override
  String get upiBlurb => 'உடனடி ஊதியம் சில வினாடிகளில், வாரத்தின் எந்த நாளும்.';

  @override
  String get upiId => 'UPI ID';

  @override
  String get upiPlaceholder => 'yourname@okhdfcbank';

  @override
  String get looksRight => 'சரியாக உள்ளது';

  @override
  String get upiNameCheck => 'சேமித்த பின் UPI பெயரை ஆதாருடன் சரிபார்ப்போம்.';

  @override
  String get commonHandles => 'பொதுவான ஹேண்டில்கள்';

  @override
  String get setPrimaryMethod => 'முதன்மையாக்கு';

  @override
  String get keepBankBackup => 'வங்கிக் கணக்கைக் காப்பாக வை';

  @override
  String get weeklyInstantHere => 'வாராந்திர/உடனடி ஊதியம் இங்கே';

  @override
  String get usedIfFail => 'UPI ஊதியம் தோல்வியானால் பயன்படும்';

  @override
  String get payoutSafetyNote =>
      'பாதுகாப்பிற்காக ஊதியம் சரிபார்க்கப்பட்ட கணக்குகளுக்கு மட்டுமே செல்லும். UPI ID சரிபார்க்கப்பட்டதும் தெரிவிப்போம்.';

  @override
  String get saveUpiBtn => 'UPI ID சேமி';

  @override
  String get enterHolderName => 'கணக்கு வைத்திருப்பவர் பெயரை இடுங்கள்';

  @override
  String get accountDigitsError =>
      'கணக்கு எண் 9–18 இலக்கங்களாக இருக்க வேண்டும்';

  @override
  String get accountsDontMatch => 'கணக்கு எண்கள் பொருந்தவில்லை';

  @override
  String get validIfscError => 'சரியான 11-எழுத்து IFSC இடுங்கள்';

  @override
  String get validUpiError => 'சரியான UPI ID இடுங்கள், எ.கா. name@okhdfcbank';

  @override
  String get bankSavedToast =>
      'வங்கிக் கணக்கு சேமிக்கப்பட்டது. சரிபார்ப்பு சில நிமிடங்கள் எடுக்கும்.';

  @override
  String get upiSavedToast =>
      'UPI ID சேமிக்கப்பட்டது. சரிபார்ப்பு சில நிமிடங்கள் எடுக்கும்.';

  @override
  String get errSaveAccount => 'கணக்கைச் சேமிக்க முடியவில்லை';

  @override
  String get errSaveUpi => 'UPI ID சேமிக்க முடியவில்லை';

  @override
  String deliveredAt(String time) {
    return 'வழங்கப்பட்டது · $time';
  }

  @override
  String get freshAnd => 'புதியது, ';

  @override
  String get rightOnTime => 'சரியான நேரத்தில்';

  @override
  String orderHandedTo(String code, String name) {
    return '$code $name-இடம் ஒப்படைக்கப்பட்டது';
  }

  @override
  String orderHandedToTrip(String code, String name, num min) {
    return '$code $name-இடம் ஒப்படைக்கப்பட்டது · $min நிமிட பயணம்';
  }

  @override
  String get youEarned => 'நீங்கள் சம்பாதித்தது';

  @override
  String get basePay => 'அடிப்படை ஊதியம்';

  @override
  String distancePayKm(String km) {
    return 'தூர ஊதியம் · $km கி.மீ';
  }

  @override
  String tipAmount(String amount) {
    return 'டிப் $amount';
  }

  @override
  String get todaySoFar => 'இன்று இதுவரை';

  @override
  String deliveriesAndAmount(num count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count டெலிவரிகள்',
      one: '$count டெலிவரி',
    );
    return '$_temp0 · $amount';
  }

  @override
  String get weeklyOrInstant => 'வார ஊதியம் திங்கள் அல்லது உடனே எடு.';

  @override
  String get howWasDropoff => 'டெலிவரி எப்படி இருந்தது?';

  @override
  String get feedbackSmooth => 'சுலபம்';

  @override
  String get feedbackHardToFind => 'கண்டுபிடிக்க கஷ்டம்';

  @override
  String get feedbackLongWait => 'நீண்ட காத்திருப்பு';

  @override
  String get backToOrders => 'ஆர்டர்களுக்குத் திரும்பு';

  @override
  String get backToHome => 'முகப்புக்குத் திரும்பு';

  @override
  String get errWrapUpOrder => 'இந்த ஆர்டரை முடிக்க முடியவில்லை';

  @override
  String get thanksFeedback => 'கருத்துக்கு நன்றி';

  @override
  String get errSaveFeedback => 'கருத்தைச் சேமிக்க முடியவில்லை';

  @override
  String get tripTitle => 'பயணம்';

  @override
  String get tripUnavailable => 'பயணம் கிடைக்கவில்லை';

  @override
  String get openTurnByTurn => 'Maps-ல் வழிகாட்டலைத் திற';

  @override
  String get outForDelivery => 'டெலிவரிக்குப் புறப்பட்டது';

  @override
  String minutesValue(num min) {
    return '$min நிமிடம்';
  }

  @override
  String tripPickedUp(String km, String time) {
    return '$km கி.மீ பயணம் · $time எடுக்கப்பட்டது';
  }

  @override
  String tripDistance(String km) {
    return '$km கி.மீ பயணம்';
  }

  @override
  String noteWith(String note) {
    return 'குறிப்பு: $note';
  }

  @override
  String get markingArrived => 'வந்ததாகக் குறிக்கிறது...';

  @override
  String get swipeArrived => 'ஸ்வைப் - நான் வந்துவிட்டேன்';

  @override
  String get errLoadTrip => 'பயணத்தை ஏற்ற முடியவில்லை';

  @override
  String get errMarkArrival => 'வருகையைக் குறிக்க முடியவில்லை';

  @override
  String get piTitle => 'தனிப்பட்ட தகவல்';

  @override
  String get changePhotoToast =>
      'சுயப்படம் உங்கள் சரிபார்க்கப்பட்ட செல்ஃபியிலிருந்து எடுக்கப்படுகிறது';

  @override
  String get photoMustMatch =>
      'புகைப்படம் சரிபார்க்கப்பட்ட செல்ஃபியுடன் பொருந்த வேண்டும்';

  @override
  String get fullName => 'முழுப் பெயர்';

  @override
  String get asOnAadhaar => 'ஆதாரில் உள்ளபடி';

  @override
  String get mobileNumber => 'கைபேசி எண்';

  @override
  String get emailForStatements => 'மின்னஞ்சல் (ஊதிய அறிக்கைக்கு)';

  @override
  String get emailPlaceholder => 'you@example.com';

  @override
  String get dateOfBirth => 'பிறந்த தேதி';

  @override
  String get selectDate => 'தேதியைத் தேர்ந்தெடு';

  @override
  String get bloodGroup => 'இரத்தப் பிரிவு';

  @override
  String get currentAddress => 'தற்போதைய முகவரி';

  @override
  String get addressHint => 'வீடு, தெரு, பகுதி, நகரம், PIN';

  @override
  String get emergencyContact => 'அவசரத் தொடர்பு';

  @override
  String get notAddedYet => 'இன்னும் சேர்க்கப்படவில்லை';

  @override
  String get editWord => 'திருத்து';

  @override
  String get saveChanges => 'மாற்றங்களைச் சேமி';

  @override
  String get notAvailable => 'கிடைக்கவில்லை';

  @override
  String contactLine(String name, String relation, String phone) {
    return '$name ($relation) · $phone';
  }

  @override
  String get validEmailError => 'சரியான மின்னஞ்சலை இடுங்கள்';

  @override
  String get changesSaved => 'மாற்றங்கள் சேமிக்கப்பட்டன';

  @override
  String get errSaveChanges => 'மாற்றங்களைச் சேமிக்க முடியவில்லை';

  @override
  String get myVehicleTitle => 'என் வாகனம்';

  @override
  String get tapToAdd => 'சேர்க்கத் தட்டு';

  @override
  String get addVehicleToStart => 'டெலிவரி செய்ய வாகனத்தைச் சேர்';

  @override
  String vehicleSummary(String type, String fuel, String status) {
    return '$type · $fuel · $status';
  }

  @override
  String get specMakeModel => 'மாடல்';

  @override
  String get specYear => 'ஆண்டு';

  @override
  String get specColour => 'நிறம்';

  @override
  String get specFuel => 'எரிபொருள்';

  @override
  String get specOwner => 'உரிமையாளர்';

  @override
  String get specType => 'வகை';

  @override
  String get fuelPetrol => 'பெட்ரோல்';

  @override
  String get fuelElectric => 'மின்சாரம்';

  @override
  String get fuelCng => 'CNG';

  @override
  String get fuelNone => 'இல்லை';

  @override
  String get uploadInsuranceBtn => 'காப்பீட்டைப் பதிவேற்று';

  @override
  String get renewInsuranceBtn => 'காப்பீட்டைப் புதுப்பி';

  @override
  String get addVehicleDetailsBtn => 'வாகன விவரங்களைச் சேர்';

  @override
  String get editVehicleDetailsBtn => 'வாகன விவரங்களைத் திருத்து';

  @override
  String get vehicleDetailsTitle => 'வாகன விவரங்கள்';

  @override
  String get registrationNumber => 'பதிவு எண்';

  @override
  String get registrationHint => 'TN 02 AB 4821';

  @override
  String get makeModelHint => 'எ.கா. TVS Raider 125';

  @override
  String get colourHint => 'பச்சை';

  @override
  String get saveVehicleBtn => 'வாகனத்தைச் சேமி';

  @override
  String get activeForDeliveries => 'டெலிவரிக்கு செயலில்';

  @override
  String get pendingApproval => 'அனுமதிக்காகக் காத்திருக்கிறது';

  @override
  String get errLoadVehicle => 'வாகனத்தை ஏற்ற முடியவில்லை';

  @override
  String get errEnterReg => 'பதிவு எண்ணை இடுங்கள்';

  @override
  String get vehicleSaved => 'வாகனம் சேமிக்கப்பட்டது';

  @override
  String get errSaveVehicle => 'வாகனத்தைச் சேமிக்க முடியவில்லை';

  @override
  String get myDocsTitle => 'என் ஆவணங்கள்';

  @override
  String docSavedToast(String doc) {
    return '$doc இந்தச் சாதன அமர்வில் சேமிக்கப்பட்டது';
  }

  @override
  String get statusUploaded => 'பதிவேற்றப்பட்டது';

  @override
  String get statusExpired => 'காலாவதியானது';

  @override
  String get statusExpiring => 'காலாவதியாகிறது';

  @override
  String get statusReupload => 'மீண்டும் பதிவேற்று';

  @override
  String get tapToUpload => 'பதிவேற்றத் தட்டு';

  @override
  String validTill(String date) {
    return '$date வரை செல்லுபடி';
  }

  @override
  String expiredOn(String date) {
    return '$date அன்று காலாவதியானது';
  }

  @override
  String submittedOn(String date) {
    return '$date சமர்ப்பிக்கப்பட்டது';
  }

  @override
  String docNotApproved(String doc) {
    return '$doc அங்கீகரிக்கப்படவில்லை. ஆர்டர்களைப் பெற அதைப் புதுப்பிக்கவும்.';
  }

  @override
  String docHasExpired(String doc) {
    return '$doc காலாவதியானது. ஆர்டர்களைப் பெற அதைப் புதுப்பிக்கவும்.';
  }

  @override
  String docExpiresSoon(String doc) {
    return '$doc விரைவில் காலாவதியாகிறது. ஆர்டர்களைப் பெற அதைப் புதுப்பிக்கவும்.';
  }

  @override
  String docsStillToUpload(num count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ஆவணங்கள் இன்னும் பதிவேற்ற வேண்டும்: $list.',
      one: '$count ஆவணம் இன்னும் பதிவேற்ற வேண்டும்: $list.',
    );
    return '$_temp0';
  }

  @override
  String docsStillToAdd(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ஆவணங்கள் இன்னும் சேர்க்க வேண்டும்.',
      one: '$count ஆவணம் இன்னும் சேர்க்க வேண்டும்.',
    );
    return '$_temp0';
  }

  @override
  String get allDocsSelected =>
      'உங்கள் ஆவணங்கள் அனைத்தும் தேர்ந்தெடுக்கப்பட்டுள்ளன.';

  @override
  String get updateBtn => 'புதுப்பி';

  @override
  String get uploadBtn => 'பதிவேற்று';

  @override
  String get verificationDashboard => 'சரிபார்ப்பு டாஷ்போர்டு';

  @override
  String get verificationDashboardSub =>
      'நிலை, காலாவதி மற்றும் புதுப்பித்தல்கள் ஒரே இடத்தில்';

  @override
  String get verificationDashboardSoon =>
      'சரிபார்ப்பு டாஷ்போர்டு விரைவில் வருகிறது';

  @override
  String get chooseHowToAdd => 'ஆவணத்தை எப்படிச் சேர்ப்பது எனத் தேர்ந்தெடு';

  @override
  String get takePhoto => 'புகைப்படம் எடு';

  @override
  String get chooseFromGallery => 'கேலரியிலிருந்து தேர்ந்தெடு';

  @override
  String get errImageEmpty =>
      'தேர்ந்தெடுத்த படம் காலியாக உள்ளது. மீண்டும் முயற்சி செய்.';

  @override
  String get errPickerFailed =>
      'கேமரா அல்லது கேலரியைத் திறக்க முடியவில்லை. மீண்டும் முயற்சி செய்.';

  @override
  String get errChoosePhotoFirst =>
      'முதலில் ஆவணத்தின் புகைப்படத்தைத் தேர்ந்தெடு';

  @override
  String get errConsentRequired => 'e-KYC-க்கு ஒப்புதல் தேவை';

  @override
  String get uploadClearPhoto =>
      'அசல் ஆவணத்தின் தெளிவான புகைப்படத்தைப் பதிவேற்று.';

  @override
  String get documentSelectedReplace =>
      'ஆவணம் தேர்ந்தெடுக்கப்பட்டது. புதிய புகைப்படத்தால் மாற்றலாம்.';

  @override
  String get selectedDocument => 'தேர்ந்தெடுத்த ஆவணம்';

  @override
  String get choosePhoto => 'புகைப்படம் தேர்ந்தெடு';

  @override
  String get photoFormats => 'JPG அல்லது PNG · 10 MB வரை';

  @override
  String get replacePhoto => 'புகைப்படத்தை மாற்று';

  @override
  String get takePhotoGallery => 'புகைப்படம் / கேலரி';

  @override
  String get removeSelectedPhoto => 'தேர்ந்தெடுத்த புகைப்படத்தை நீக்கு';

  @override
  String get documentNumberOptional => 'ஆவண எண் (விருப்பம்)';

  @override
  String get last4Hint => 'கடைசி 4 இலக்கங்கள் மட்டும் காட்டப்படும்';

  @override
  String get expiryDateOptional => 'காலாவதி தேதி (விருப்பம்)';

  @override
  String get ekycConsent =>
      'இந்த ஆவணத்தை e-KYC மூலம் சரிபார்க்க ஒப்புக்கொள்கிறேன்';

  @override
  String get saveDocumentBtn => 'ஆவணத்தைச் சேமி';

  @override
  String get uploadDocsTitle => 'ஆவணங்களைச் சரிபார்';

  @override
  String get kycProgress => 'KYC முன்னேற்றம்';

  @override
  String get uploadTheseToStart => 'டெலிவரி செய்ய இவற்றைப் பதிவேற்று';

  @override
  String get verifyTimePrefix => 'சரிபார்ப்பு பொதுவாக ';

  @override
  String get verifyTimeHours => '2–24 மணி நேரம்.';

  @override
  String get verifyTimeSuffix =>
      ' ஒவ்வொரு ஆவணமும் அங்கீகரிக்கப்படும்போது தெரிவிப்போம்.';

  @override
  String get docAadhaarSub => 'எண் + புகைப்படம் · e-KYC';

  @override
  String get docPanSub => 'ஊதியத்திற்குத் தேவை (TDS)';

  @override
  String get docDlSub => 'இருசக்கர வாகன வகை';

  @override
  String get docRcSub => 'பதிவுச் சான்றிதழ்';

  @override
  String get docSelfieSub => 'உங்கள் ஆதார் புகைப்படத்துடன் பொருந்தும்';

  @override
  String get takeWord => 'எடு';

  @override
  String get donePill => 'முடிந்தது';

  @override
  String get uploadedTapReplace => 'பதிவேற்றப்பட்டது · மாற்றத் தட்டு';

  @override
  String get takeLiveSelfie => 'நேரடி செல்ஃபி எடு';

  @override
  String uploadDocTitle(String doc) {
    return '$doc பதிவேற்று';
  }

  @override
  String get selfieLightingNote =>
      'நல்ல வெளிச்சத்தில் உங்கள் முகம் தெளிவாகத் தெரிவதை உறுதிசெய்.';

  @override
  String get docSharpNote =>
      'ஆவணத்தின் அனைத்து விவரங்களும் தெளிவாக இருப்பதை உறுதிசெய்.';

  @override
  String get openFrontCamera => 'முன் கேமராவைத் திற';

  @override
  String get selfieSelected => 'நேரடி செல்ஃபி தேர்ந்தெடுக்கப்பட்டது';

  @override
  String docSelectedToast(String doc) {
    return '$doc தேர்ந்தெடுக்கப்பட்டது';
  }

  @override
  String get errSelectImage =>
      'படத்தைத் தேர்ந்தெடுக்க முடியவில்லை. மீண்டும் முயற்சி செய்.';

  @override
  String get continuingEllipsis => 'தொடர்கிறது…';

  @override
  String get continueToBankDetailsBtn => 'வங்கி விவரங்களுக்குத் தொடர்';

  @override
  String get finishLater => 'இதைப் பின்னர் முடிக்கிறேன்';

  @override
  String get backLabel => 'பின்';

  @override
  String get notificationsTitle => 'அறிவிப்புகள்';

  @override
  String get markAllRead => 'அனைத்தையும் படித்ததாகக் குறி';

  @override
  String get catOrders => 'ஆர்டர்கள்';

  @override
  String get catAccount => 'கணக்கு';

  @override
  String allNewCount(num count) {
    return 'அனைத்தும் · $count புதியது';
  }

  @override
  String get notificationsSection => 'அறிவிப்புகள்';

  @override
  String get noNotifications =>
      'இன்னும் அறிவிப்புகள் இல்லை. ஆர்டர், ஊதிய மற்றும் கணக்கு புதுப்பிப்புகள் இங்கே தோன்றும்.';

  @override
  String get errLoadNotifications => 'அறிவிப்புகளை ஏற்ற முடியவில்லை';

  @override
  String get errMarkAllRead => 'அனைத்தையும் படித்ததாகக் குறிக்க முடியவில்லை';

  @override
  String get justNow => 'இப்போதுதான்';

  @override
  String minutesAgo(num count) {
    return '$count நிமிடம் முன்';
  }

  @override
  String hoursAgo(num count) {
    return '$count மணி முன்';
  }

  @override
  String get aboutTitle => 'பற்றி';

  @override
  String get taglineLine1 => 'பண்ணையிலிருந்து வீட்டு வாசலுக்கு,';

  @override
  String get taglineLine2 => 'அதே நாளில்.';

  @override
  String get aboutBody =>
      'VP Nexues உள்ளூர் விவசாயிகளை வீடுகள் மற்றும் வணிகங்களுடன் இணைக்கிறது. எங்கள் டெலிவரி கூட்டாளர்களே கடைசி, மிக முக்கியமான மைல்.';

  @override
  String get valueFreshnessTitle => 'புதுமை முதலில்';

  @override
  String get valueFreshnessSub =>
      'அறுவடை செய்து, பேக் செய்து சில மணி நேரங்களில் வழங்கப்படும்.';

  @override
  String get valuePayTitle => 'நியாயமான, வெளிப்படையான ஊதியம்';

  @override
  String get valuePaySub =>
      'நீங்கள் சம்பாதிக்கும் ஒவ்வொரு ரூபாயும் ஆப்பில் விவரமாகக் காட்டப்படும்.';

  @override
  String get valueSafetyTitle => 'ஒவ்வொரு பயணத்திலும் பாதுகாப்பு';

  @override
  String get valueSafetySub =>
      'பணியில் இருக்கும்போது ஒரு தட்டில் SOS மற்றும் விபத்துக் காப்பீடு.';

  @override
  String get linkTerms => 'கூட்டாளர் சேவை விதிமுறைகள்';

  @override
  String get linkPrivacy => 'தனியுரிமைக் கொள்கை';

  @override
  String get linkGrievance => 'குறைதீர் அதிகாரி';

  @override
  String get linkGrievanceSub => '15 நாட்களுக்குள் பதில்';

  @override
  String get linkLicences => 'திறந்த மூல உரிமங்கள்';

  @override
  String linkSoonToast(String link) {
    return '$link வெளியிடப்பட்டதும் இங்கே திறக்கும்';
  }

  @override
  String get ratePartnerAppBtn => 'கூட்டாளர் ஆப்பை மதிப்பிடு';

  @override
  String get rateAppTitle => 'கூட்டாளர் ஆப்பை மதிப்பிடு';

  @override
  String get rateAppQuestion => 'VP Nexues உடன் டெலிவரி எப்படி இருந்தது?';

  @override
  String get submitRatingBtn => 'மதிப்பீட்டைச் சமர்ப்பி';

  @override
  String thanksRating(num stars) {
    return '$stars-நட்சத்திர மதிப்பீட்டிற்கு நன்றி!';
  }

  @override
  String get errSubmitRating => 'மதிப்பீட்டைச் சமர்ப்பிக்க முடியவில்லை';

  @override
  String get resetPasswordTitle => 'கடவுச்சொல்லை மீட்டமை';

  @override
  String get forgotPassword => 'கடவுச்சொல் மறந்துவிட்டதா?';

  @override
  String get resetCodeSentNote =>
      'நாங்கள் அனுப்பிய குறியீட்டை இட்டு புதிய கடவுச்சொல்லைத் தேர்ந்தெடு.';

  @override
  String get resetCodeNote =>
      'மீட்டமைக்க 6 இலக்கக் குறியீட்டை குறுஞ்செய்தியாக அனுப்புவோம்.';

  @override
  String get enter10Digit => 'உங்கள் 10 இலக்க கைபேசி எண்ணை இடுங்கள்';

  @override
  String get tenDigitNumber => '10 இலக்க எண்';

  @override
  String get verificationCode => 'சரிபார்ப்புக் குறியீடு';

  @override
  String get sixDigitCode => '6 இலக்கக் குறியீடு';

  @override
  String get newPassword => 'புதிய கடவுச்சொல்';

  @override
  String trialCode(String code) {
    return 'சோதனைக் குறியீடு: $code';
  }

  @override
  String get pleaseWaitEllipsis => 'காத்திருங்கள்…';

  @override
  String get updatePasswordBtn => 'கடவுச்சொல்லைப் புதுப்பி';

  @override
  String get sendCodeBtn => 'குறியீட்டை அனுப்பு';

  @override
  String get useDifferentNumber => 'வேறு எண்ணைப் பயன்படுத்து';

  @override
  String get errSendCode => 'குறியீட்டை அனுப்ப முடியவில்லை';

  @override
  String get errEnterSixDigit => '6 இலக்கக் குறியீட்டை இடுங்கள்';

  @override
  String get passwordRule =>
      '8+ எழுத்துகள், ஒரு பெரிய எழுத்து, ஒரு எண் மற்றும் ஒரு குறியீடு பயன்படுத்துங்கள்';

  @override
  String get passwordUpdatedSignIn =>
      'கடவுச்சொல் புதுப்பிக்கப்பட்டது. புதிய கடவுச்சொல்லுடன் உள்நுழையுங்கள்.';

  @override
  String get errResetPassword => 'கடவுச்சொல்லை மீட்டமைக்க முடியவில்லை';

  @override
  String get firebaseVerifyTitle => 'Firebase மூலம் சரிபார்';

  @override
  String get phoneNumber => 'கைபேசி எண்';

  @override
  String get phoneHint => '+94771234567';

  @override
  String get sendFirebaseCodeBtn => 'FIREBASE குறியீட்டை அனுப்பு';

  @override
  String get enterSixDigitCode => '6 இலக்கக் குறியீட்டை இடுங்கள்';

  @override
  String get verifySignInBtn => 'சரிபார்த்து உள்நுழை';

  @override
  String get firebaseComplete => 'Firebase உள்நுழைவு முடிந்தது';

  @override
  String get idTokenObtained => 'ID டோக்கன் பெறப்பட்டது';

  @override
  String get signOutFirebaseBtn => 'FIREBASE-இலிருந்து வெளியேறு';

  @override
  String get errRequestCodeFirst =>
      'முதலில் சரிபார்ப்புக் குறியீட்டைக் கோருங்கள்.';

  @override
  String get errEnter6Digit => '6 இலக்க சரிபார்ப்புக் குறியீட்டை இடுங்கள்.';

  @override
  String get safetySosTitle => 'பாதுகாப்பு & SOS';

  @override
  String get coverActive => 'காப்பீடு செயலில்';

  @override
  String sosSendingIn(num seconds) {
    return '$seconds-இல் அனுப்பப்படும்…';
  }

  @override
  String get sosHold3 => '3 விநாடிகள் அழுத்திப் பிடி';

  @override
  String get sosHelpText =>
      'அழுத்திப் பிடித்தால் உங்கள் இருப்பிடம் VP Nexues பாதுகாப்புக் குழுவுக்கு அனுப்பப்படும். உடனடி ஆபத்து என்றால் 112-ஐயும் அழையுங்கள்.';

  @override
  String get call112 => '112 அழை';

  @override
  String get safetyTeam => 'பாதுகாப்புக் குழு';

  @override
  String get shareLiveLocation => 'நேரலை இருப்பிடத்தைப் பகிர்';

  @override
  String get reportIncident => 'சம்பவத்தைப் புகாரளி';

  @override
  String get reportIncidentSub =>
      'அவசரமில்லையா? என்ன நடந்தது என்று சொல்லுங்கள்.';

  @override
  String get sendReportBtn => 'புகாரை அனுப்பு';

  @override
  String get emergencyContacts => 'அவசரத் தொடர்புகள்';

  @override
  String get addShort => 'சேர்';

  @override
  String get addEmergencyContact => 'அவசரத் தொடர்பைச் சேர்';

  @override
  String get enterContactNameHint => 'தொடர்பு பெயரை இடுங்கள்';

  @override
  String get relationship => 'உறவு';

  @override
  String get enterPhoneHint => 'தொலைபேசி எண்ணை இடுங்கள்';

  @override
  String get saveContactBtn => 'தொடர்பைச் சேமி';

  @override
  String get contactNameRequired => 'தொடர்பு பெயரை இடுங்கள்';

  @override
  String get nameMin2 => 'பெயர் குறைந்தது 2 எழுத்துகள் இருக்க வேண்டும்';

  @override
  String get nameInvalid =>
      'முழுப் பெயரில் எண்கள் அல்லது சிறப்பு எழுத்துகள் இருக்கக் கூடாது';

  @override
  String get phoneInvalid => 'சரியான கைபேசி எண்ணை இடுங்கள் (10-15 இலக்கங்கள்)';

  @override
  String get errLoadContacts => 'அவசரத் தொடர்புகளை ஏற்ற முடியவில்லை';

  @override
  String get errSendAlert => 'எச்சரிக்கையை அனுப்ப முடியவில்லை';

  @override
  String get sosSentToast =>
      'SOS பாதுகாப்புக் குழுவுக்கு அனுப்பப்பட்டது. பாதுகாப்பாக இருந்தால் அங்கேயே இருங்கள்.';

  @override
  String get incidentReportedToast =>
      'சம்பவம் புகாரளிக்கப்பட்டது. பாதுகாப்புக் குழு உங்களைத் தொடர்பு கொள்ளும்.';

  @override
  String get contactSaved => 'அவசரத் தொடர்பு சேமிக்கப்பட்டது';

  @override
  String get errSaveContact => 'அவசரத் தொடர்பைச் சேமிக்க முடியவில்லை';

  @override
  String get contactRemoved => 'அவசரத் தொடர்பு நீக்கப்பட்டது';

  @override
  String get errRemoveContact => 'தொடர்பை நீக்க முடியவில்லை';

  @override
  String get errOpenDialler => 'டயலரைத் திறக்க முடியவில்லை';

  @override
  String get addContactHint =>
      'விபத்தில் இருந்தால் அழைக்க வேண்டிய ஒருவரைச் சேருங்கள்.';

  @override
  String get primaryLabel => 'முதன்மை';

  @override
  String get removeContact => 'தொடர்பை நீக்கு';

  @override
  String get incidentRoad => 'சாலை விபத்து';

  @override
  String get incidentBreakdown => 'வாகனக் கோளாறு';

  @override
  String get incidentHarassment => 'துன்புறுத்தல்';

  @override
  String get incidentMedical => 'மருத்துவம்';

  @override
  String get incidentOther => 'பாதுகாப்பற்ற பகுதி';

  @override
  String get relParent => 'பெற்றோர்';

  @override
  String get relSpouse => 'துணைவர்';

  @override
  String get relSibling => 'உடன்பிறப்பு';

  @override
  String get relFriend => 'நண்பர்';

  @override
  String get relRelative => 'உறவினர்';

  @override
  String get relOther => 'மற்றவர்';

  @override
  String get splashBrandTag => 'டெலிவரி கூட்டாளர் ஆப்';

  @override
  String get splashHeadline => 'புதிய டெலிவரிகள்';

  @override
  String get splashTitle => 'டெலிவரி கூட்டாளர் ஆப்';

  @override
  String get getStartedBtn => 'தொடங்கு';

  @override
  String get alreadyHaveAccountBtn => 'எனக்கு ஏற்கனவே கணக்கு உள்ளது';

  @override
  String get alreadyHaveAccountSemantics => 'எனக்கு ஏற்கனவே கணக்கு உள்ளது';

  @override
  String get vpNexuesPartner => 'VP NEXUES கூட்டாளர்';

  @override
  String get deliveryPartnerApp => 'டெலிவரி கூட்டாளர் ஆப்';

  @override
  String get welcomeBack => 'மீண்டும் வருக.';

  @override
  String get loginSubtitle =>
      'இன்றைய டெலிவரிகள் மற்றும் ஊதியங்களைக் காண உள்நுழையுங்கள்.';

  @override
  String get passwordTab => 'கடவுச்சொல்';

  @override
  String get oneTimeCode => 'ஒரு முறை குறியீடு';

  @override
  String get yourPassword => 'உங்கள் கடவுச்சொல்';

  @override
  String get searchCountryHint => 'நாடு அல்லது அழைப்புக் குறியீட்டைத் தேடு';

  @override
  String get showPassword => 'கடவுச்சொல்லைக் காட்டு';

  @override
  String get hidePassword => 'கடவுச்சொல்லை மறை';

  @override
  String get otpNotice =>
      'இந்த எண்ணுக்கு 6 இலக்க ஒரு முறை குறியீட்டை குறுஞ்செய்தியாக அனுப்புவோம்.';

  @override
  String get keepLoggedIn => 'இந்த ஃபோனில் என்னை உள்நுழைந்தே வைத்திரு';

  @override
  String get needHelp => 'உதவி தேவையா?';

  @override
  String get loginBtn => 'உள்நுழை';

  @override
  String get fingerprintSoon =>
      'கைரேகை உள்நுழைவு பின்னர் வரும். இப்போதைக்கு கடவுச்சொல்லைப் பயன்படுத்துங்கள்.';

  @override
  String get loginWithFingerprint => 'கைரேகையுடன் உள்நுழை';

  @override
  String get newToVpNexues => 'VP Nexues-க்கு புதியவரா?';

  @override
  String get createPartnerAccount => 'கூட்டாளர் கணக்கை உருவாக்கு';

  @override
  String get errValidInternational => 'சரியான சர்வதேச கைபேசி எண்ணை இடுங்கள்';

  @override
  String get errEnterPassword => 'உங்கள் கடவுச்சொல்லை இடுங்கள்';

  @override
  String get errLogin => 'உள்நுழைய முடியவில்லை';

  @override
  String get verifyMobileTitle => 'கைபேசியைச் சரிபார்';

  @override
  String sentTo(String phone) {
    return '$phone-க்கு அனுப்பப்பட்டது · ';
  }

  @override
  String get otpCallUnavailable =>
      'தொலைபேசி அழைப்பு சரிபார்ப்பு இன்னும் கிடைக்கவில்லை.';

  @override
  String get otpCallComingSoon =>
      'அழைப்பு மூலம் குறியீடு விரைவில் வரும். இப்போது மீண்டும் அனுப்பு பயன்படுத்துங்கள்.';

  @override
  String get otpDidntGet => 'கிடைக்கவில்லையா? அழைப்பில் குறியீட்டைப் பெறுங்கள்';

  @override
  String get verifyingEllipsis => 'சரிபார்க்கிறது…';

  @override
  String get verifyContinueBtn => 'சரிபார்த்துத் தொடர்';

  @override
  String get verifyLoginBtn => 'சரிபார்த்து உள்நுழை';

  @override
  String devOtpFilled(String code) {
    return 'உருவாக்க OTP: $code · தானாக நிரப்பப்பட்டது';
  }

  @override
  String get needAnotherCode => 'மற்றொரு குறியீடு தேவையா?';

  @override
  String resendIn(num seconds) {
    return '$seconds விநாடிகளில் மீண்டும் அனுப்பலாம்';
  }

  @override
  String get resend => 'மீண்டும் அனுப்பு';

  @override
  String get errEnterAll6 => '6 இலக்கங்களையும் இடுங்கள்';

  @override
  String get errSessionExpired =>
      'சரிபார்ப்பு அமர்வு காலாவதியானது. புதிய குறியீட்டைக் கோருங்கள்.';

  @override
  String errInvalidOtp(String code) {
    return 'தவறான OTP. $code பயன்படுத்துங்கள்';
  }

  @override
  String get errCodeIncorrect => 'சரிபார்ப்புக் குறியீடு தவறானது.';

  @override
  String get errCodeExpired =>
      'சரிபார்ப்புக் குறியீடு காலாவதியானது. புதியதைக் கோருங்கள்.';

  @override
  String get errPhoneVerification => 'தொலைபேசி சரிபார்ப்பு தோல்வியடைந்தது.';

  @override
  String demoOtpIs(String code) {
    return 'உங்கள் டெமோ OTP $code';
  }

  @override
  String newCodeCreated(String code) {
    return 'புதிய குறியீடு உருவாக்கப்பட்டது: $code';
  }

  @override
  String get newCodeSent => 'புதிய சரிபார்ப்புக் குறியீடு அனுப்பப்பட்டது.';

  @override
  String get errResendCode => 'குறியீட்டை மீண்டும் அனுப்ப முடியவில்லை.';

  @override
  String get secureAccountTitle => 'உங்கள் கணக்கைப் பாதுகாக்கவும்';

  @override
  String get savePasswordBtn => 'கடவுச்சொல்லைச் சேமி';

  @override
  String get saveContinueBtn => 'சேமித்துத் தொடர்';

  @override
  String get createPasswordTitle => 'கடவுச்சொல்லை உருவாக்குங்கள்';

  @override
  String get createPasswordSub =>
      'உங்கள் கைபேசி எண்ணுடன் இதை உள்நுழையப் பயன்படுத்துவீர்கள்.';

  @override
  String get createPasswordHint => 'கடவுச்சொல்லை உருவாக்குங்கள்';

  @override
  String get showNewPassword => 'புதிய கடவுச்சொல்லைக் காட்டு';

  @override
  String get hideNewPassword => 'புதிய கடவுச்சொல்லை மறை';

  @override
  String get strengthLabel => 'வலிமை: ';

  @override
  String get pwWeak => 'பலவீனம்';

  @override
  String get pwFair => 'நடுத்தரம்';

  @override
  String get pwGood => 'நல்லது';

  @override
  String get pwStrong => 'வலுவானது';

  @override
  String get pwRule8 => 'குறைந்தது 8 எழுத்துகள்';

  @override
  String get pwRuleUpper => 'ஒரு பெரிய எழுத்து';

  @override
  String get pwRuleNumber => 'ஒரு எண்';

  @override
  String get pwRuleSymbol => 'ஒரு குறியீடு (@ # ! %)';

  @override
  String get confirmPasswordLabel => 'கடவுச்சொல்லை உறுதிசெய்';

  @override
  String get reenterPasswordHint => 'கடவுச்சொல்லை மீண்டும் இடுங்கள்';

  @override
  String get showConfirmPassword => 'உறுதி கடவுச்சொல்லைக் காட்டு';

  @override
  String get hideConfirmPassword => 'உறுதி கடவுச்சொல்லை மறை';

  @override
  String get passwordsMatch => 'கடவுச்சொற்கள் பொருந்துகின்றன';

  @override
  String get passwordsDontMatch => 'கடவுச்சொற்கள் பொருந்தவில்லை';

  @override
  String get unlockFingerprint => 'கைரேகையால் திறக்கவும்';

  @override
  String get fasterLogin => 'இந்த ஃபோனில் வேகமாக உள்நுழையலாம்';

  @override
  String get errPwChecklist =>
      'உங்கள் கடவுச்சொல்லில் பட்டியலின் நான்கு உருப்படிகளும் தேவை';

  @override
  String get errPwMismatch => 'இரண்டு கடவுச்சொற்களும் பொருந்தவில்லை';

  @override
  String get passwordSaved => 'கடவுச்சொல் சேமிக்கப்பட்டது';

  @override
  String get signupCreateTitle => 'கணக்கை உருவாக்கு';

  @override
  String get sendOtp => 'OTP அனுப்பு';

  @override
  String get alreadyPartnerLogin => 'ஏற்கனவே கூட்டாளரா? உள்நுழைக';

  @override
  String get joinHarvestCrew => 'அறுவடைக் குழுவில் சேருங்கள்';

  @override
  String get rideWithUs => 'எங்களுடன் பயணியுங்கள். ';

  @override
  String get earnFresh => 'புதிய வருவாய்.';

  @override
  String get signupTimeNote =>
      'ஏறக்குறைய 5 நிமிடங்கள் ஆகும். உங்கள் ஆதார், ஓட்டுநர் உரிமம் மற்றும் வங்கி விவரங்களைத் தயாராக வைத்திருங்கள்.';

  @override
  String get enterFullLegalName => 'உங்கள் முழு சட்டப்பூர்வ பெயரை இடுங்கள்';

  @override
  String get errEnterFullName => 'உங்கள் முழுப் பெயரை இடுங்கள்';

  @override
  String get includeWithoutCode =>
      'நாட்டுக் குறியீடு இல்லாமல் உங்கள் எண்ணை இடுங்கள்.';

  @override
  String get errValidMobile8to15 =>
      'நாட்டுக் குறியீட்டுடன் 8–15 இலக்கங்கள் கொண்ட சரியான கைபேசி எண்ணை இடுங்கள்.';

  @override
  String get cityLabel => 'நகரம்';

  @override
  String get cityHint =>
      'உங்கள் நகரத்தைத் தட்டச்சு செய்யுங்கள் அல்லது தேர்ந்தெடுங்கள்';

  @override
  String get citiesRefreshFailed =>
      'நகரங்களைப் புதுப்பிக்க முடியவில்லை — சேமித்த பட்டியலைப் பயன்படுத்துகிறது.';

  @override
  String get useCustomCityPrefix => 'தனிப்பயன் நகரத்தைப் பயன்படுத்து: ';

  @override
  String get startTypingCity =>
      'உங்கள் நகரப் பெயரைத் தட்டச்சு செய்யத் தொடங்குங்கள்';

  @override
  String get howWillDeliver => 'எப்படி டெலிவரி செய்வீர்கள்?';

  @override
  String get referralOptional => 'பரிந்துரைக் குறியீடு (விருப்பம்)';

  @override
  String get referralExample => 'எ.கா. VPN-ANNA25';

  @override
  String get leaveBlankNoCode => 'குறியீடு இல்லையெனில் காலியாக விடுங்கள்.';

  @override
  String get agreeToPrefix => 'நான் ஒப்புக்கொள்கிறேன் ';

  @override
  String get partnerTerms => 'கூட்டாளர் விதிமுறைகள்';

  @override
  String get andWord => ' மற்றும் ';

  @override
  String get privacyPolicy => 'தனியுரிமைக் கொள்கை';

  @override
  String get errEnterOrChooseCity =>
      'உங்கள் நகரத்தை இடுங்கள் அல்லது தேர்ந்தெடுங்கள்';

  @override
  String get errSelectCityFromList =>
      'கிடைக்கும் நகரப் பட்டியலில் இருந்து ஒரு நகரத்தைத் தேர்ந்தெடுங்கள்';

  @override
  String get errAcceptTerms => 'தொடர கூட்டாளர் விதிமுறைகளை ஏற்றுக்கொள்ளுங்கள்';

  @override
  String get errInvalidIndianMobile =>
      'சரியான 10 இலக்க இந்திய கைபேசி எண்ணை (+91) இடுங்கள்';

  @override
  String get errInvalidPhoneNumber => 'சரியான கைபேசி எண்ணை இடுங்கள்.';

  @override
  String get errTooManyAttempts =>
      'அதிக முயற்சிகள். பின்னர் மீண்டும் முயற்சிக்கவும்.';

  @override
  String get errSmsLimit =>
      'SMS சரிபார்ப்பு வரம்பு எட்டப்பட்டது. பின்னர் மீண்டும் முயற்சிக்கவும்.';

  @override
  String get errAppNotAuthorized =>
      'இந்த ஆப் Firebase தொலைபேசி சரிபார்ப்புக்கு அங்கீகரிக்கப்படவில்லை.';

  @override
  String get errUnableSendCode =>
      'சரிபார்ப்புக் குறியீட்டை அனுப்ப முடியவில்லை.';

  @override
  String get errSendCodeRetry =>
      'சரிபார்ப்புக் குறியீட்டை அனுப்ப முடியவில்லை. மீண்டும் முயற்சிக்கவும்.';
}
