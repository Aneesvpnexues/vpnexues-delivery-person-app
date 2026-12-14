// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get navHome => 'होम';

  @override
  String get navOrders => 'ऑर्डर';

  @override
  String get navEarnings => 'कमाई';

  @override
  String get navProfile => 'प्रोफ़ाइल';

  @override
  String stepOf5(num step) {
    return '5 में से चरण $step';
  }

  @override
  String get languageTitle => 'भाषा';

  @override
  String get langDefault => 'डिफ़ॉल्ट';

  @override
  String get langEn => 'अंग्रेज़ी';

  @override
  String get langTa => 'तमिल';

  @override
  String get langSi => 'सिंहली';

  @override
  String get notAdded => 'जोड़ा नहीं गया';

  @override
  String get statusAssigned => 'नया ऑर्डर';

  @override
  String get statusAccepted => 'स्वीकार किया गया';

  @override
  String get statusAtPickup => 'पिकअप स्थान पर';

  @override
  String get statusPickedUp => 'पिकअप किया गया';

  @override
  String get statusArrived => 'पहुंच गया';

  @override
  String get statusDelivered => 'डिलीवर किया गया';

  @override
  String get statusCancelled => 'रद्द किया गया';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get secDeliveries => 'डिलीवरी';

  @override
  String get autoAcceptTitle => 'पास के ऑर्डर अपने आप स्वीकार करें';

  @override
  String get autoAcceptSub => 'आपकी लोकेशन से 2 किमी के भीतर';

  @override
  String get zoneTitle => 'शहर, हब और डिलीवरी क्षेत्र';

  @override
  String get noHub => 'कोई हब नहीं';

  @override
  String get navTitle => 'नेविगेशन';

  @override
  String get navInApp => 'ऐप के अंदर के मैप';

  @override
  String get navGoogleMaps => 'Google Maps · चरण-दर-चरण';

  @override
  String get secAlerts => 'अलर्ट';

  @override
  String get newOrderSoundTitle => 'नए ऑर्डर की आवाज़';

  @override
  String get newOrderSoundSub => 'साइलेंट मोड में भी बजेगा';

  @override
  String get payoutAlertsTitle => 'भुगतान और बोनस अलर्ट';

  @override
  String get offersTitle => 'ऑफ़र और अभियान';

  @override
  String get secApp => 'ऐप';

  @override
  String get darkModeTitle => 'रात की शिफ्ट के लिए डार्क मोड';

  @override
  String get dataSaverTitle => 'डेटा सेवर';

  @override
  String get dataSaverSub => '3G / कमजोर सिग्नल पर हल्के मैप';

  @override
  String get secSecurity => 'सुरक्षा';

  @override
  String get changePasswordTitle => 'पासवर्ड बदलें';

  @override
  String get fingerprintTitle => 'फ़िंगरप्रिंट से अनलॉक';

  @override
  String get loadingSettings => 'सेटिंग्स लोड हो रही हैं…';

  @override
  String get errLoadSettings => 'सेटिंग्स लोड नहीं हो सकीं';

  @override
  String get errSaveSetting => 'यह सेटिंग सेव नहीं हो सकी';

  @override
  String get appLanguageTitle => 'ऐप की भाषा';

  @override
  String get appLanguageDesc =>
      'मेनू, अलर्ट और वॉइस नेविगेशन के लिए भाषा चुनें।';

  @override
  String get voiceNavTitle => 'उसी भाषा में वॉइस नेविगेशन';

  @override
  String get voiceNavSub => 'चरण-दर-चरण निर्देश';

  @override
  String get saving => 'सेव हो रहा है…';

  @override
  String get apply => 'लागू करें';

  @override
  String languageSetTo(String name) {
    return 'भाषा $name पर सेट की गई';
  }

  @override
  String get errChangeLanguage => 'भाषा नहीं बदली जा सकी';

  @override
  String get profileTitle => 'प्रोफ़ाइल';

  @override
  String get kycVerified => 'KYC सत्यापित';

  @override
  String get kycInReview => 'KYC की समीक्षा जारी है';

  @override
  String get kycNotStarted => 'KYC शुरू नहीं हुआ';

  @override
  String get kycNeedsAttention => 'KYC पर ध्यान देना आवश्यक है';

  @override
  String partnerId(String code, String place) {
    return 'पार्टनर ID $code · $place';
  }

  @override
  String get statRating => 'रेटिंग';

  @override
  String get statDeliveries => 'डिलीवरी';

  @override
  String get statPartnerSince => 'पार्टनर बने';

  @override
  String get secAccount => 'खाता';

  @override
  String get personalInfoTitle => 'व्यक्तिगत जानकारी';

  @override
  String get documentsTitle => 'दस्तावेज़';

  @override
  String docsToUpload(num count) {
    return 'अपलोड करने के लिए $count';
  }

  @override
  String docsExpiring(num count) {
    return '$count की समय-सीमा समाप्त हो रही है';
  }

  @override
  String get bankTitle => 'बैंक और UPI';

  @override
  String get vehicleTitle => 'वाहन';

  @override
  String get secAppSupport => 'ऐप और सहायता';

  @override
  String get helpSupport => 'मदद और सहायता';

  @override
  String get sosContacts => 'SOS और आपातकालीन संपर्क';

  @override
  String get aboutApp => 'VP Nexues के बारे में';

  @override
  String get logoutRow => 'लॉग आउट';

  @override
  String get logoutTitle => 'लॉग आउट करें?';

  @override
  String get logoutBody => 'दोबारा लॉग इन करने तक आपको नए ऑर्डर नहीं मिलेंगे।';

  @override
  String get logoutBtn => 'लॉग आउट';

  @override
  String get cancelBtn => 'रद्द करें';

  @override
  String get greetingMorning => 'सुप्रभात';

  @override
  String get greetingAfternoon => 'नमस्कार';

  @override
  String get greetingEvening => 'शुभ संध्या';

  @override
  String get online => 'ऑनलाइन';

  @override
  String get offline => 'ऑफ़लाइन';

  @override
  String get change => 'बदलें';

  @override
  String get newOrderPill => 'नया ऑर्डर · स्वीकार करने के लिए टैप करें';

  @override
  String nextPill(String status) {
    return 'अगला · $status';
  }

  @override
  String orderOnWay(String code) {
    return '#$code रास्ते में है';
  }

  @override
  String orderAtHub(String code) {
    return '#$code हब पर इंतज़ार कर रहा है';
  }

  @override
  String get viewOrder => 'ऑर्डर देखें';

  @override
  String get continueBtn => 'जारी रखें';

  @override
  String crates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count क्रेट',
      one: '$count क्रेट',
    );
    return '$_temp0';
  }

  @override
  String get checkingOrders => 'ऑर्डर जाँचे जा रहे हैं…';

  @override
  String get allCaughtUp => 'सब कुछ अपडेट है';

  @override
  String get loadingOrders => 'आपके ऑर्डर लोड हो रहे हैं';

  @override
  String get noOrders => 'अभी कोई ऑर्डर नहीं है';

  @override
  String get stayOnline =>
      'अपने क्षेत्र में ऑनलाइन रहें। हब द्वारा असाइन किए जाते ही नए ऑर्डर यहाँ दिखेंगे।';

  @override
  String get goOnline => 'अपने हब से ऑर्डर पाने के लिए ऑनलाइन जाएँ।';

  @override
  String get creating => 'बनाया जा रहा है…';

  @override
  String get createDemo => 'डेमो ऑर्डर बनाएँ (ट्रायल)';

  @override
  String get thenDeliverTo => 'इसके बाद यहाँ डिलीवर करें';

  @override
  String get yourDaySoFar => 'आज का आपका काम';

  @override
  String deliveriesToday(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिलीवरी आज',
      one: '$count डिलीवरी आज',
    );
    return '$_temp0';
  }

  @override
  String get earningsCreditNote =>
      'ऑर्डर सौंपते ही कमाई खाते में जमा हो जाती है';

  @override
  String get viewEarnings => 'कमाई देखें →';

  @override
  String todayEarned(String amount) {
    return 'आज की कमाई: $amount';
  }

  @override
  String availableToWithdraw(String amount) {
    return 'निकासी के लिए उपलब्ध: $amount';
  }

  @override
  String moreQueued(num count) {
    return '$count और कतार में';
  }

  @override
  String get errStatus => 'आपका स्टेटस बदला नहीं जा सका';

  @override
  String demoCreated(String code, String demoCode) {
    return 'डेमो ऑर्डर $code बनाया गया · डिलीवरी कोड $demoCode';
  }

  @override
  String get errDemo => 'डेमो ऑर्डर नहीं बनाया जा सका';

  @override
  String get apiBaseUrlTitle => 'API सर्वर முகவரி';

  @override
  String get cancel => 'रद्द';

  @override
  String get save => 'साइट्';

  @override
  String get handoverTitle => 'ऑर्डर सौंपें';

  @override
  String get atDoorstep => 'दरवाज़े पर';

  @override
  String orderCratesLine(String code, String crates) {
    return '#$code · $crates';
  }

  @override
  String askDeliveryCode(String name) {
    return '$name से उनका 4 अंकों का डिलीवरी कोड पूछें';
  }

  @override
  String get deliveryCodeHint => 'ग्राहक यह कोड अपने ऐप और SMS में देखता है।';

  @override
  String get errEnterDeliveryCode => '4 अंकों का डिलीवरी कोड दर्ज करें।';

  @override
  String get errWrongDeliveryCode =>
      'यह कोड सही नहीं है। ग्राहक से ऐप में जाँच करने को कहें।';

  @override
  String get errConfirmDelivery => 'डिलीवरी की पुष्टि नहीं हो सकी';

  @override
  String get errLoadOrder => 'यह ऑर्डर लोड नहीं हो सका';

  @override
  String get customerFallback => 'ग्राहक';

  @override
  String get customerNotAnswering => 'ग्राहक जवाब नहीं दे रहे?';

  @override
  String callCustomer(String name) {
    return '$name को कॉल करें';
  }

  @override
  String get leaveWithSecurity => 'सुरक्षा गार्ड के साथ छोड़ें';

  @override
  String get contactSupport => 'सहायता से संपर्क करें';

  @override
  String get maskedPrivacy => 'गोपनीयता के लिए नंबर छिपाया गया है';

  @override
  String get photoProofApproval => 'फ़ोटो प्रमाण · सहायता की मंज़ूरी ज़रूरी';

  @override
  String get avgReplyTwoMin => 'औसत जवाब 2 मिनट से कम समय में';

  @override
  String maskedCallsSoon(String number) {
    return 'कॉल छिपे नंबर ($number) के ज़रिए जुड़ेंगे। जल्द आ रहा है।';
  }

  @override
  String get openSupportFromProfile => 'प्रोफ़ाइल से मदद और सहायता खोलें';

  @override
  String get confirmDelivery => 'डिलीवरी की पुष्टि करें';

  @override
  String get confirming => 'पुष्टि हो रही है…';

  @override
  String greetingName(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String hubRadiusKm(String hub, num km) {
    return '$hub · $km किमी';
  }

  @override
  String orderMeta(String distance, num eta, String crates) {
    return '$distance किमी · $eta मिनट · $crates';
  }

  @override
  String orderMetaNoEta(String distance, String crates) {
    return '$distance किमी · $crates';
  }

  @override
  String get myZone => 'मेरा क्षेत्र';

  @override
  String get loadingShort => 'लोड हो रहा है…';

  @override
  String get noHubAssigned => 'कोई हब असाइन नहीं';

  @override
  String get yourHub => 'आपका हब';

  @override
  String get zoneExplain =>
      'ऑर्डर सिर्फ़ आपके दायरे में दिए जाते हैं। बड़ा दायरा ज़्यादा ऑर्डर देता है, पर सफ़र लंबा होता है।';

  @override
  String cityHubChange(String city) {
    return '$city · शहर / हब बदलें';
  }

  @override
  String get deliveryRadius => 'डिलीवरी दायरा';

  @override
  String kmValue(num km) {
    return '$km किमी';
  }

  @override
  String serviceRadius(num km) {
    return '$km किमी सेवा दायरा';
  }

  @override
  String recommendedRadius(num km) {
    return 'इस हब के लिए सुझाव: $km किमी।';
  }

  @override
  String get pickDistance => 'जितनी दूरी आराम से तय कर सकें, वह चुनें।';

  @override
  String get areasCovered => 'शामिल क्षेत्र';

  @override
  String get areasUnavailable => 'इस हब के लिए क्षेत्र सूची अभी उपलब्ध नहीं';

  @override
  String get saveRadius => 'दायरा सेव करें';

  @override
  String radiusSetTo(num km) {
    return 'डिलीवरी दायरा $km किमी पर सेट किया गया';
  }

  @override
  String get zoneRefreshed => 'क्षेत्र रीफ़्रेश हुआ';

  @override
  String get errLoadZone => 'आपका क्षेत्र लोड नहीं हो सका';

  @override
  String get errSaveRadius => 'दायरा सेव नहीं हो सका';

  @override
  String get changeCityHub => 'शहर बदलें या दूसरा हब माँगें';

  @override
  String get changeCityTitle => 'शहर या हब बदलें';

  @override
  String get chooseCity => 'अपना डिलीवरी शहर चुनें';

  @override
  String currentCity(String city) {
    return 'मौजूदा शहर: $city';
  }

  @override
  String get loadingCities => 'शहर लोड हो रहे हैं…';

  @override
  String get deliveryHub => 'डिलीवरी हब';

  @override
  String get thisCity => 'यह शहर';

  @override
  String hubToConfirm(String city) {
    return '$city · हब की पुष्टि बाकी';
  }

  @override
  String get changeHubNote =>
      'हब या शहर बदल रहे हैं? बदलाव लागू होने से पहले सहायता कवरेज की पुष्टि करेगी।';

  @override
  String get keepZoneTitle => 'अपना मौजूदा क्षेत्र सक्रिय रखें';

  @override
  String keepZoneNote(String city) {
    return 'सहायता द्वारा पुष्टि होने तक आपका मौजूदा $city क्षेत्र वैसा ही रहेगा।';
  }

  @override
  String get sendRequestSupport => 'सहायता को अनुरोध भेजें';

  @override
  String get sending => 'भेजा जा रहा है…';

  @override
  String get keepCurrentLocation => 'मेरी मौजूदा लोकेशन रखें';

  @override
  String get chooseCityToast => 'शहर चुनें';

  @override
  String get requestSent => 'अनुरोध भेजा गया। सहायता बदलाव की पुष्टि करेगी।';

  @override
  String get errLoadCities => 'शहर लोड नहीं हो सके';

  @override
  String get errSendRequest => 'अनुरोध नहीं भेजा जा सका';

  @override
  String zoneRowSub(String city, String hub, num km) {
    return '$city · $hub · $km किमी';
  }

  @override
  String get apiServer => 'API सर्वर';

  @override
  String get rangeToday => 'आज';

  @override
  String get rangeWeek => 'इस हफ़्ते';

  @override
  String get rangeMonth => 'इस महीने';

  @override
  String get rangeAll => 'सभी समय';

  @override
  String get tabActive => 'सक्रिय';

  @override
  String get tabUpcoming => 'आगामी';

  @override
  String get tabCompleted => 'पूरे हुए';

  @override
  String newOrderNearby(String code) {
    return 'पास में नया ऑर्डर: #$code';
  }

  @override
  String get errGoOnline => 'ऑनलाइन नहीं हो सके';

  @override
  String get keepItFreshPre => 'आज का काम ';

  @override
  String get keepItFreshAccent => 'ताज़ा रखें।';

  @override
  String get loadingYourOrders => 'आपके ऑर्डर लोड हो रहे हैं…';

  @override
  String activeOrderCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count सक्रिय ऑर्डर',
      one: '$count सक्रिय ऑर्डर',
    );
    return '$_temp0';
  }

  @override
  String get noActiveOrders => 'अभी कोई सक्रिय ऑर्डर नहीं';

  @override
  String get stayOnlineZone =>
      'अपने क्षेत्र में ऑनलाइन रहें। हब जैसे ही ऑर्डर देगा, वे यहाँ दिखेंगे।';

  @override
  String get youreOffline => 'आप ऑफ़लाइन हैं।';

  @override
  String get goOnlineReceive => ' नए ऑर्डर पाने के लिए ऑनलाइन हों।';

  @override
  String ordersStillOpen(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ऑर्डर अभी खुले हैं',
      one: '$count ऑर्डर अभी खुला है',
    );
    return '$_temp0';
  }

  @override
  String get goOnlineKeepWorking =>
      'अपने खुले ऑर्डर पर काम जारी रखने के लिए ऑनलाइन हों।';

  @override
  String get goOnlineBtn => 'ऑनलाइन हों';

  @override
  String get myZoneBtn => 'मेरा क्षेत्र';

  @override
  String get nextInQueue => 'आपकी कतार में अगला';

  @override
  String get scheduledNote => 'तय ऑर्डर शुरू होने से पहले यहाँ दिखेंगे।';

  @override
  String get nothingScheduled => 'अभी कुछ तय नहीं';

  @override
  String get bookedForLater => 'दिन में बाद के लिए बुक ऑर्डर यहाँ दिखेंगे।';

  @override
  String get searchOrderHint => 'ऑर्डर या ग्राहक खोजें';

  @override
  String get noSearchMatch => 'आपकी खोज से कोई ऑर्डर नहीं मिला।';

  @override
  String get noCompletedPeriod => 'इस अवधि में कोई पूरा ऑर्डर नहीं।';

  @override
  String orderCodeCustomer(String code, String name) {
    return '#$code · $name';
  }

  @override
  String deliveredAtLine(String date, String km) {
    return '$date को डिलीवर · $km किमी';
  }

  @override
  String scheduledLine(String date) {
    return 'तय · $date';
  }

  @override
  String assignedLine(String date, String crates) {
    return 'सौंपा गया $date · $crates';
  }

  @override
  String get newAcceptIt => 'नया · स्वीकारें';

  @override
  String get pickupPoint => 'पिकअप स्थान';

  @override
  String distanceEta(String distance, num eta) {
    return '$distance किमी · $eta मिनट';
  }

  @override
  String distanceOnly(String distance) {
    return '$distance किमी';
  }

  @override
  String get viewAccept => 'देखें और स्वीकारें';

  @override
  String get continueOrder => 'ऑर्डर जारी रखें';

  @override
  String get viewOrderBtn => 'ऑर्डर देखें';

  @override
  String get odTitle => 'ऑर्डर';

  @override
  String get orderUnavailable => 'ऑर्डर उपलब्ध नहीं';

  @override
  String get retryBtn => 'फिर कोशिश करें';

  @override
  String get stepAssignedSub => 'पक्का करने के लिए स्वीकारें';

  @override
  String get stepAcceptedSub => 'हब की ओर बढ़ें';

  @override
  String get stepPickedSub => 'हब पर हर क्रेट का QR स्कैन करें';

  @override
  String get stepArrivedSub => 'पहुँचने पर स्वाइप करें';

  @override
  String get stepDeliveredSub => 'विक्रेता हैंडओवर कोड से पुष्टि करता है';

  @override
  String stepPickedAt(String time, String crates) {
    return '$time · $crates';
  }

  @override
  String get odAccepting => 'स्वीकार हो रहा है…';

  @override
  String get odAcceptOrder => 'ऑर्डर स्वीकारें';

  @override
  String get odScanPickup => 'पिकअप QR स्कैन करें';

  @override
  String get odContinueTrip => 'यात्रा जारी रखें';

  @override
  String get odHandOver => 'ऑर्डर सौंपें';

  @override
  String get odBackToOrders => 'ऑर्डर पर लौटें';

  @override
  String get errAcceptOrder => 'ऑर्डर स्वीकार नहीं हो सका';

  @override
  String get orderAccepted => 'ऑर्डर स्वीकार हुआ। हब की ओर बढ़ें।';

  @override
  String get declineTitle => 'यह ऑर्डर अस्वीकार करें?';

  @override
  String get declineBody =>
      'कारण चुनें। इस सत्र के लिए ऑर्डर आपकी सूची से छिप जाएगा।';

  @override
  String get declineTooFar => 'बहुत दूर';

  @override
  String get declineVehicle => 'वाहन की समस्या';

  @override
  String get declineUnavailable => 'अभी उपलब्ध नहीं';

  @override
  String get declineOther => 'अन्य';

  @override
  String get declineOrderBtn => 'ऑर्डर अस्वीकारें';

  @override
  String get orderDeclined => 'ऑर्डर अस्वीकार हुआ';

  @override
  String get errOpenMaps => 'Maps नहीं खुल सका';

  @override
  String get handoverOtp => 'हैंडओवर OTP';

  @override
  String get etaNa => 'ETA उपलब्ध नहीं';

  @override
  String distanceEtaNa(String distance) {
    return '$distance किमी · ETA उपलब्ध नहीं';
  }

  @override
  String get navigateBtn => 'रास्ता दिखाएँ';

  @override
  String get orderUpper => 'ऑर्डर';

  @override
  String get youEarn => 'आपकी कमाई';

  @override
  String get customerNotePrefix => 'ग्राहक की टिप्पणी: ';

  @override
  String get noInstructions => 'कोई खास निर्देश नहीं।';

  @override
  String get orderDetailsUpper => 'ऑर्डर विवरण';

  @override
  String detailsCratesWeight(num count, String weight) {
    return 'क्रेट: $count · कुल वज़न: $weight किग्रा';
  }

  @override
  String detailsPay(String base, String distance, String tip) {
    return 'भुगतान: बेस $base + दूरी $distance + टिप $tip';
  }

  @override
  String detailsPickup(String name) {
    return 'पिकअप: $name';
  }

  @override
  String get rejectBtn => 'अस्वीकारें';

  @override
  String get reportProblem => 'इस ऑर्डर में समस्या बताएँ';

  @override
  String get scanPickupQr => 'पिकअप QR स्कैन करें';

  @override
  String get errLoadCrates => 'क्रेट लोड नहीं हो सके';

  @override
  String crateVerifiedToast(num position, num total, String label) {
    return 'क्रेट $position / $total सत्यापित · $label';
  }

  @override
  String get errVerifyCrate => 'यह क्रेट सत्यापित नहीं हो सका';

  @override
  String errCodeSuffix(String message, String code) {
    return '$message ($code)';
  }

  @override
  String get allCratesScanned => 'सभी क्रेट स्कैन हो गए';

  @override
  String get pickupConfirmed => 'पिकअप पक्का हुआ। यात्रा शुरू।';

  @override
  String get errConfirmPickup => 'पिकअप पक्का नहीं हो सका';

  @override
  String get allCratesVerified => 'सभी क्रेट सत्यापित';

  @override
  String get pointAtQr => 'हर क्रेट के QR लेबल की ओर रखें';

  @override
  String get qrVerified => 'QR सत्यापित';

  @override
  String get scanningCrates => 'क्रेट स्कैन हो रहे हैं';

  @override
  String orderMatched(String code) {
    return '#$code मिल गया';
  }

  @override
  String get noCratesFound => 'इस ऑर्डर के लिए कोई क्रेट नहीं मिला।';

  @override
  String crateOf(num position, num total) {
    return 'क्रेट $position / $total';
  }

  @override
  String crateMeta(String label, String weight, String state) {
    return '$label · $weight किग्रा · $state';
  }

  @override
  String get crateVerified => 'सत्यापित';

  @override
  String get crateScanNext => 'अगला स्कैन करें';

  @override
  String get crateNotScanned => 'स्कैन नहीं हुआ';

  @override
  String get damagedCrateWarning =>
      'सील टूटी या क्रेट खराब? इसे न उठाएँ — पहले हब को बताएँ।';

  @override
  String get pleaseWait => 'कृपया रुकें...';

  @override
  String get confirmPickupStartTrip => 'पिकअप पक्का करें और यात्रा शुरू करें';

  @override
  String scanMoreCrates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count और क्रेट स्कैन करें',
      one: '$count और क्रेट स्कैन करें',
    );
    return '$_temp0';
  }

  @override
  String get enterCrateCodeManually => 'क्रेट कोड हाथ से डालें';

  @override
  String get enterCrateCode => 'क्रेट कोड डालें';

  @override
  String get typeCodeUnderQr => 'QR लेबल के नीचे छपा कोड टाइप करें।';

  @override
  String get verifyCrate => 'क्रेट सत्यापित करें';

  @override
  String get checking => 'जाँच हो रही है…';

  @override
  String get enterCrateCodeToast => 'क्रेट कोड डालें';

  @override
  String supportGreeting(String name) {
    return 'नमस्ते $name, हम कैसे मदद करें?';
  }

  @override
  String get searchSupportHint => 'खोजें: भुगतान, OTP, बीमा';

  @override
  String get chatLabel => 'चैट';

  @override
  String get callLabel => 'कॉल';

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
  String get chatSub => '~2 मिनट में जवाब';

  @override
  String get callSub => '24x7 पार्टनर लाइन';

  @override
  String get sosSub => 'आपातकाल';

  @override
  String get helplineSoon => 'पार्टनर हेल्पलाइन नंबर सेट होने पर यहाँ दिखेगा';

  @override
  String problemWithOrder(String code) {
    return '#$code ऑर्डर में समस्या?';
  }

  @override
  String get issueUnreachable => 'ग्राहक से संपर्क नहीं';

  @override
  String get issueWrongAddress => 'गलत पता';

  @override
  String get issueDamaged => 'सामान खराब';

  @override
  String get issueHubDelay => 'हब देरी';

  @override
  String get noActiveOrder => 'कोई सक्रिय ऑर्डर नहीं';

  @override
  String get supportNoOrderBody =>
      'डिलीवरी की समस्याएँ ऑर्डर से ही बताई जा सकती हैं। बाकी किसी भी चीज़ के लिए चैट शुरू करें।';

  @override
  String get startChat => 'चैट शुरू करें';

  @override
  String get popularTopics => 'लोकप्रिय विषय';

  @override
  String noTopicsMatch(String query) {
    return '\"$query\" से कोई विषय नहीं मिला।';
  }

  @override
  String get supportReported => 'रिपोर्ट हो गया। सहायता चैट में जवाब देगी।';

  @override
  String get errReport => 'यह रिपोर्ट नहीं हो सका';

  @override
  String get faqPaidQ => 'मुझे भुगतान कब मिलेगा?';

  @override
  String get faqPaidA =>
      'सोमवार से रविवार तक की कमाई हर सोमवार शाम 6 बजे तक दी जाती है। जल्दी चाहिए? कमाई टैब से तुरंत भुगतान का उपयोग करें।';

  @override
  String get faqDocQ => 'मेरा दस्तावेज़ अभी भी समीक्षा में क्यों है?';

  @override
  String get faqDocA =>
      'समीक्षा में 2–24 घंटे लगते हैं। हर दस्तावेज़ मंज़ूर होने पर आपको सूचना मिलेगी।';

  @override
  String get faqCodeQ => 'ग्राहक के पास डिलीवरी कोड नहीं है';

  @override
  String get faqCodeA =>
      'उनसे अपने ऐप में ऑर्डर खोलने या SMS देखने को कहें। फिर भी न हो तो हैंडओवर स्क्रीन पर \"सहायता से संपर्क करें\" दबाएँ।';

  @override
  String get faqZoneQ => 'अपना डिलीवरी क्षेत्र बदलना';

  @override
  String get faqZoneA =>
      'सेटिंग्स → शहर, हब और डिलीवरी दायरा खोलें। दायरे के बदलाव तुरंत लागू होते हैं; शहर या हब बदलाव सहायता टीम पक्का करती है।';

  @override
  String get faqCoverQ => 'दुर्घटना कवर में क्या शामिल है?';

  @override
  String get faqCoverA =>
      'ऑनलाइन और सक्रिय ऑर्डर पर होने पर आप कवर हैं। सुरक्षा टीम से जुड़ने के लिए Safety & SOS का उपयोग करें।';

  @override
  String get supportChatTitle => 'सहायता चैट';

  @override
  String get agentsReplySoon => 'एजेंट आमतौर पर कुछ मिनटों में जवाब देते हैं';

  @override
  String get startConversation => 'बातचीत शुरू करें';

  @override
  String get typeYourMessage => 'अपना संदेश लिखें।';

  @override
  String get sendBtn => 'भेजें';

  @override
  String get verificationBtn => 'सत्यापन';

  @override
  String get payoutsBtn => 'भुगतान';

  @override
  String chatNeedHelp(String topic) {
    return '$topic में मदद चाहिए।';
  }

  @override
  String get errLoadConversation => 'बातचीत लोड नहीं हो सकी';

  @override
  String get errSendMessage => 'संदेश नहीं भेजा जा सका';

  @override
  String supportBotGreeting(String name) {
    return 'नमस्ते $name. बताइए किसमें मदद चाहिए — डिलीवरी, भुगतान या दस्तावेज़ — सहायता एजेंट यहाँ जवाब देगा।';
  }

  @override
  String get generalHelp => 'सामान्य मदद';

  @override
  String get earningsTitle => 'कमाई';

  @override
  String get periodToday => 'आज';

  @override
  String get periodYesterday => 'कल';

  @override
  String get periodWeekly => 'साप्ताहिक';

  @override
  String get periodMonthly => 'मासिक';

  @override
  String get periodYearly => 'वार्षिक';

  @override
  String tagToday(String date) {
    return 'आज · $date';
  }

  @override
  String tagYesterday(String date) {
    return 'कल · $date';
  }

  @override
  String get tagThisWeek => 'इस हफ़्ते';

  @override
  String tagMonthYear(String date) {
    return '$date';
  }

  @override
  String tagYear(num year) {
    return 'वर्ष $year';
  }

  @override
  String get chartToday => 'आज घंटे के हिसाब से';

  @override
  String get chartYesterday => 'कल घंटे के हिसाब से';

  @override
  String get chartWeek => 'इस हफ़्ते घंटे के हिसाब से';

  @override
  String get chartMonth => 'इस महीने घंटे के हिसाब से';

  @override
  String get chartYear => 'इस साल घंटे के हिसाब से';

  @override
  String get updating => 'अपडेट हो रहा है…';

  @override
  String deliveriesAfterDeductions(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिलीवरी · कटौती के बाद',
      one: '$count डिलीवरी · कटौती के बाद',
    );
    return '$_temp0';
  }

  @override
  String get statAvgDelivery => 'औसत / डिलीवरी';

  @override
  String get statWithdrawable => 'निकालने योग्य';

  @override
  String get timeRange => 'सुबह 7 – रात 9';

  @override
  String get everyRupeeExplained => 'हर रुपये का हिसाब';

  @override
  String get payDelivery => 'डिलीवरी भुगतान';

  @override
  String get payDistance => 'दूरी भुगतान';

  @override
  String get payTips => 'टिप और बोनस';

  @override
  String nextPayout(String date) {
    return 'अगला साप्ताहिक भुगतान · $date';
  }

  @override
  String get weekdayMonday => 'सोमवार';

  @override
  String get withdrawNow => 'अभी निकालें';

  @override
  String get instantPayout => 'तुरंत भुगतान';

  @override
  String get payoutBlurb =>
      'पैसा कुछ ही मिनटों में आपके सत्यापित खाते में पहुँचता है।';

  @override
  String get amountRupees => 'राशि (₹)';

  @override
  String availableFeeLine(String amount) {
    return 'उपलब्ध: $amount · ₹10 तुरंत शुल्क · कम से कम ₹100';
  }

  @override
  String get withdrawing => 'निकाला जा रहा है…';

  @override
  String get withdrawBtn => 'निकालें';

  @override
  String get instantPayoutRequested => 'तुरंत भुगतान का अनुरोध हुआ';

  @override
  String get minWithdrawal => 'कम से कम निकासी ₹100 है';

  @override
  String get errStartPayout => 'भुगतान शुरू नहीं हो सका';

  @override
  String get statusNotStarted => 'शुरू नहीं';

  @override
  String get statusInReview => 'समीक्षा में';

  @override
  String get statusVerified => 'सत्यापित';

  @override
  String get statusRejected => 'अस्वीकृत';

  @override
  String get statusPending => 'लंबित';

  @override
  String get statusOpen => 'खुला';

  @override
  String get statusResolved => 'सुलझा';

  @override
  String get statusClosed => 'बंद';

  @override
  String get statusActive => 'सक्रिय';

  @override
  String get statusSuspended => 'निलंबित';

  @override
  String get statusDeactivated => 'निष्क्रिय';

  @override
  String get statusPaid => 'भुगतान हुआ';

  @override
  String get statusProcessing => 'प्रक्रिया में';

  @override
  String get statusFailed => 'विफल';

  @override
  String get statusInstant => 'तुरंत';

  @override
  String get statusWeekly => 'साप्ताहिक';

  @override
  String get docAadhaar => 'आधार कार्ड';

  @override
  String get docPan => 'पैन कार्ड';

  @override
  String get docDrivingLicence => 'ड्राइविंग लाइसेंस';

  @override
  String get docVehicleRc => 'वाहन RC';

  @override
  String get docVehicleInsurance => 'वाहन बीमा';

  @override
  String get docPucc => 'प्रदूषण प्रमाणपत्र';

  @override
  String get docPoliceVerification => 'पुलिस सत्यापन';

  @override
  String get docSelfie => 'सेल्फी';

  @override
  String get vehicleMotorbike => 'मोटरबाइक';

  @override
  String get vehicleScooter => 'स्कूटर';

  @override
  String get vehicleElectricScooter => 'इलेक्ट्रिक स्कूटर';

  @override
  String get vehicleBicycle => 'साइकिल';

  @override
  String get ledgerDeliveryBase => 'डिलीवरी भुगतान';

  @override
  String get ledgerDeliveryDistance => 'दूरी भुगतान';

  @override
  String get ledgerTip => 'ग्राहक टिप';

  @override
  String get ledgerBonus => 'बोनस';

  @override
  String get ledgerIncentive => 'प्रोत्साहन';

  @override
  String get ledgerDeduction => 'कटौती';

  @override
  String get ledgerAdjustment => 'समायोजन';

  @override
  String get ledgerPayout => 'भुगतान';

  @override
  String get ledgerPayoutFee => 'भुगतान शुल्क';

  @override
  String get langEnglish => 'अंग्रेज़ी';

  @override
  String get langTamil => 'तमिल';

  @override
  String get langSinhala => 'सिंहला';

  @override
  String get langHindi => 'हिंदी';

  @override
  String get langMalayalam => 'मलयालम';

  @override
  String get langTelugu => 'तेलुगु';

  @override
  String get langKannada => 'कन्नड़';

  @override
  String get langMalay => 'मलय';

  @override
  String get langMalaySingapore => 'मलय (सिंगापुर)';

  @override
  String get transactionsTitle => 'लेन-देन';

  @override
  String get statementSoon => 'स्टेटमेंट डाउनलोड जल्द आएगा';

  @override
  String get searchTxnHint => 'ऑर्डर ID या UTR खोजें';

  @override
  String get catAll => 'सभी';

  @override
  String get catEarnings => 'कमाई';

  @override
  String get catPayouts => 'भुगतान';

  @override
  String get catBonuses => 'बोनस';

  @override
  String get catDeductions => 'कटौती';

  @override
  String txnInMonth(String month) {
    return 'में आया · $month';
  }

  @override
  String txnPaidOutMonth(String month) {
    return 'भुगतान · $month';
  }

  @override
  String get txnsSection => 'लेन-देन';

  @override
  String get noTxnSearch => 'आपकी खोज से कोई लेन-देन नहीं मिला।';

  @override
  String get noTxns =>
      'अभी कोई लेन-देन नहीं। हर डिलीवरी के बाद कमाई यहाँ दिखेगी।';

  @override
  String get downloadStatement => 'स्टेटमेंट डाउनलोड करें (PDF)';

  @override
  String get errLoadTransactions => 'लेन-देन लोड नहीं हो सके';

  @override
  String get bankPayoutTitle => 'बैंक भुगतान';

  @override
  String get availableToWithdrawLabel => 'निकालने के लिए उपलब्ध';

  @override
  String autoPayoutDate(String date) {
    return 'ऑटो-भुगतान $date';
  }

  @override
  String get weeklyPayout => 'साप्ताहिक भुगतान';

  @override
  String weeklyPayoutSub(String day) {
    return 'मुफ़्त · $day शाम 6 बजे';
  }

  @override
  String get freeBadge => '●  मुफ़्त';

  @override
  String get instantPayoutSub => '30 मिनट में · कम से कम ₹100';

  @override
  String get instantFeeBadge => '●  ₹10 शुल्क';

  @override
  String get amountLabel => 'राशि';

  @override
  String get allAmount => 'सभी';

  @override
  String get checkingPayoutAccount => 'भुगतान खाता जाँचा जा रहा है';

  @override
  String get primaryPayoutAccount => 'प्राथमिक भुगतान खाता';

  @override
  String get noPayoutAccount => 'अभी कोई भुगतान खाता नहीं';

  @override
  String get savedAccountDetails => 'आपके सहेजे गए खाते का विवरण';

  @override
  String get addOneToGetPaid => 'भुगतान पाने के लिए एक जोड़ें';

  @override
  String get viewBtn => 'देखें';

  @override
  String get addBtn => 'जोड़ें';

  @override
  String get summaryAmount => 'राशि';

  @override
  String get instantFeeFromBalance => 'तुरंत शुल्क (बैलेंस से)';

  @override
  String get payoutFee => 'भुगतान शुल्क';

  @override
  String get youReceive => 'आपको मिलेगा';

  @override
  String get errAddPrimary =>
      'पहले प्राथमिक भुगतान खाता जोड़ें और सत्यापित करें।';

  @override
  String get errMinInstant => 'कम से कम तुरंत भुगतान ₹100 है।';

  @override
  String get errOverBalance => 'राशि आपके उपलब्ध बैलेंस से अधिक नहीं हो सकती।';

  @override
  String get payoutSubmitted => 'भुगतान अनुरोध सफलतापूर्वक भेजा गया।';

  @override
  String get errSubmitPayout => 'भुगतान नहीं भेजा जा सका। फिर कोशिश करें।';

  @override
  String transferNow(String amount) {
    return '$amount अभी भेजें';
  }

  @override
  String get weeklyPayoutSelected => 'साप्ताहिक भुगतान चुना गया';

  @override
  String get payoutFootnote =>
      'भुगतान केवल आपके सत्यापित प्राथमिक खाते में जाएगा।';

  @override
  String get upiLabel => 'UPI';

  @override
  String get bankWord => 'बैंक';

  @override
  String get bankAccount => 'बैंक खाता';

  @override
  String get primaryPill => 'प्राथमिक';

  @override
  String get verificationPending => 'सत्यापन लंबित';

  @override
  String get addPayoutAccountBlurb =>
      'साप्ताहिक और तुरंत भुगतान पाने के लिए बैंक खाता या UPI ID जोड़ें।';

  @override
  String get addAccountBtn => 'खाता जोड़ें';

  @override
  String addedOn(String date) {
    return '$date को जोड़ा';
  }

  @override
  String get primaryWord => 'प्राथमिक';

  @override
  String get backupWord => 'बैकअप';

  @override
  String get payoutSchedule => 'भुगतान अनुसूची';

  @override
  String get everyMondayAuto => 'हर सोमवार · स्वचालित';

  @override
  String get withdrawWord => 'निकालें';

  @override
  String get panLinkedTds => 'TDS के लिए PAN जुड़ा';

  @override
  String get addPanInDocs => 'दस्तावेज़ों में PAN जोड़ें';

  @override
  String maskedStatus(String masked, String status) {
    return '$masked · $status';
  }

  @override
  String get linkedPill => 'जुड़ा';

  @override
  String get payoutHistory => 'भुगतान इतिहास';

  @override
  String get payoutHistorySub => 'हर भुगतान अपने बैंक संदर्भ के साथ';

  @override
  String get addBankAccountBtn => 'बैंक खाता जोड़ें';

  @override
  String get addUpiBtn => 'UPI ID जोड़ें';

  @override
  String get primaryPayoutAccountDesc => 'यह आपका प्राथमिक भुगतान खाता है।';

  @override
  String get makePrimaryDesc => 'इसे अपना प्राथमिक खाता बनाएँ या हटाएँ।';

  @override
  String get makePrimaryBtn => 'प्राथमिक बनाएँ';

  @override
  String get primaryCantRemove => 'प्राथमिक खाता हटाया नहीं जा सकता';

  @override
  String get removeBtn => 'हटाएँ';

  @override
  String get chooseAnotherPrimary => 'पहले कोई दूसरा प्राथमिक खाता चुनें';

  @override
  String primaryNow(String name) {
    return '$name अब आपका प्राथमिक खाता है';
  }

  @override
  String get payoutMethodRemoved => 'भुगतान माध्यम हटाया गया';

  @override
  String get errLoadPayoutMethods => 'भुगतान माध्यम लोड नहीं हो सके';

  @override
  String get errUpdateAccount => 'खाता अपडेट नहीं हो सका';

  @override
  String get errRemoveAccount => 'खाता हटाया नहीं जा सका';

  @override
  String get addPayoutMethodTitle => 'भुगतान माध्यम जोड़ें';

  @override
  String get addBankAccountTitle => 'बैंक खाता जोड़ें';

  @override
  String get tabUpiId => 'UPI ID';

  @override
  String get sendEarningsQ => 'अपनी कमाई\nकहाँ भेजें?';

  @override
  String get becomesPrimary => 'यह आपका प्राथमिक भुगतान खाता बनेगा।';

  @override
  String get accountHolderName => 'खाताधारक का नाम';

  @override
  String get asOnPassbook => 'जैसा बैंक पासबुक में है';

  @override
  String get mustMatchAadhaar => 'आधार पर लिखे नाम से मेल खाना चाहिए।';

  @override
  String get accountNumber => 'खाता संख्या';

  @override
  String get digits9to18 => '9–18 अंक';

  @override
  String get reenterAccount => 'खाता संख्या फिर से डालें';

  @override
  String get ifscCode => 'IFSC कोड';

  @override
  String get ifscExample => 'जैसे HDFC0001234';

  @override
  String get validPill => 'सही';

  @override
  String get bankNameHint => 'बैंक का नाम (जैसे HDFC Bank)';

  @override
  String branchCode(String code) {
    return 'शाखा कोड $code';
  }

  @override
  String get ifscChequeBook => 'अपनी चेक बुक से IFSC डालें';

  @override
  String get accountType => 'खाता प्रकार';

  @override
  String get savings => 'बचत';

  @override
  String get current => 'चालू';

  @override
  String get savingEllipsis => 'सहेजा जा रहा है…';

  @override
  String get saveBankAccountBtn => 'बैंक खाता सहेजें';

  @override
  String get getPaidToUpi => 'UPI पर भुगतान पाएँ';

  @override
  String get upiBlurb => 'तुरंत भुगतान कुछ सेकंड में, हफ़्ते के किसी भी दिन।';

  @override
  String get upiId => 'UPI ID';

  @override
  String get upiPlaceholder => 'yourname@okhdfcbank';

  @override
  String get looksRight => 'सही लगता है';

  @override
  String get upiNameCheck =>
      'सहेजने के बाद हम इस UPI ID का नाम आधार से मिलाते हैं।';

  @override
  String get commonHandles => 'आम हैंडल';

  @override
  String get setPrimaryMethod => 'मुख्य बनाएँ';

  @override
  String get keepBankBackup => 'बैंक खाता बैकअप रखें';

  @override
  String get weeklyInstantHere => 'साप्ताहिक/तुरंत भुगतान यहाँ';

  @override
  String get usedIfFail => 'UPI भुगतान विफल होने पर उपयोग होगा';

  @override
  String get payoutSafetyNote =>
      'सुरक्षा के लिए भुगतान केवल सत्यापित खातों में जाता है। UPI ID सत्यापित होने पर हम सूचित करेंगे।';

  @override
  String get saveUpiBtn => 'UPI ID सहेजें';

  @override
  String get enterHolderName => 'खाताधारक का नाम डालें';

  @override
  String get accountDigitsError => 'खाता संख्या 9–18 अंकों की होनी चाहिए';

  @override
  String get accountsDontMatch => 'खाता संख्याएँ मेल नहीं खातीं';

  @override
  String get validIfscError => 'सही 11-अक्षर का IFSC डालें';

  @override
  String get validUpiError => 'सही UPI ID डालें, जैसे name@okhdfcbank';

  @override
  String get bankSavedToast =>
      'बैंक खाता सहेजा गया। सत्यापन में कुछ मिनट लगेंगे।';

  @override
  String get upiSavedToast => 'UPI ID सहेजा गया। सत्यापन में कुछ मिनट लगेंगे।';

  @override
  String get errSaveAccount => 'खाता सहेजा नहीं जा सका';

  @override
  String get errSaveUpi => 'UPI ID सहेजी नहीं जा सकी';

  @override
  String deliveredAt(String time) {
    return 'डिलीवर हुआ · $time';
  }

  @override
  String get freshAnd => 'ताज़ा, और ';

  @override
  String get rightOnTime => 'समय पर';

  @override
  String orderHandedTo(String code, String name) {
    return '$code $name को सौंपा गया';
  }

  @override
  String orderHandedToTrip(String code, String name, num min) {
    return '$code $name को सौंपा गया · $min मिनट की यात्रा';
  }

  @override
  String get youEarned => 'आपने कमाया';

  @override
  String get basePay => 'मूल भुगतान';

  @override
  String distancePayKm(String km) {
    return 'दूरी भुगतान · $km किमी';
  }

  @override
  String tipAmount(String amount) {
    return 'टिप $amount';
  }

  @override
  String get todaySoFar => 'आज अब तक';

  @override
  String deliveriesAndAmount(num count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिलीवरी',
      one: '$count डिलीवरी',
    );
    return '$_temp0 · $amount';
  }

  @override
  String get weeklyOrInstant => 'हर सोमवार साप्ताहिक भुगतान, या तुरंत निकालें।';

  @override
  String get howWasDropoff => 'डिलीवरी कैसी रही?';

  @override
  String get feedbackSmooth => 'आसान';

  @override
  String get feedbackHardToFind => 'ढूँढना मुश्किल';

  @override
  String get feedbackLongWait => 'लंबा इंतज़ार';

  @override
  String get backToOrders => 'ऑर्डर पर वापस';

  @override
  String get backToHome => 'होम पर वापस';

  @override
  String get errWrapUpOrder => 'यह ऑर्डर पूरा नहीं हो सका';

  @override
  String get thanksFeedback => 'प्रतिक्रिया के लिए धन्यवाद';

  @override
  String get errSaveFeedback => 'प्रतिक्रिया सहेजी नहीं जा सकी';

  @override
  String get tripTitle => 'यात्रा';

  @override
  String get tripUnavailable => 'यात्रा उपलब्ध नहीं';

  @override
  String get openTurnByTurn => 'Maps में टर्न-बाय-टर्न खोलें';

  @override
  String get outForDelivery => 'डिलीवरी के लिए निकला';

  @override
  String minutesValue(num min) {
    return '$min मिनट';
  }

  @override
  String tripPickedUp(String km, String time) {
    return '$km किमी यात्रा · $time को उठाया';
  }

  @override
  String tripDistance(String km) {
    return '$km किमी यात्रा';
  }

  @override
  String noteWith(String note) {
    return 'नोट: $note';
  }

  @override
  String get markingArrived => 'पहुँचना दर्ज हो रहा है...';

  @override
  String get swipeArrived => 'स्वाइप करें - मैं पहुँच गया';

  @override
  String get errLoadTrip => 'यात्रा लोड नहीं हो सकी';

  @override
  String get errMarkArrival => 'पहुँचना दर्ज नहीं हो सका';

  @override
  String get piTitle => 'व्यक्तिगत जानकारी';

  @override
  String get changePhotoToast =>
      'प्रोफ़ाइल फ़ोटो आपकी सत्यापित सेल्फ़ी से ली जाती है';

  @override
  String get photoMustMatch => 'फ़ोटो आपकी सत्यापित सेल्फ़ी से मेल खानी चाहिए';

  @override
  String get fullName => 'पूरा नाम';

  @override
  String get asOnAadhaar => 'आधार के अनुसार';

  @override
  String get mobileNumber => 'मोबाइल नंबर';

  @override
  String get emailForStatements => 'ईमेल (भुगतान स्टेटमेंट के लिए)';

  @override
  String get emailPlaceholder => 'you@example.com';

  @override
  String get dateOfBirth => 'जन्म तिथि';

  @override
  String get selectDate => 'तारीख चुनें';

  @override
  String get bloodGroup => 'ब्लड ग्रुप';

  @override
  String get currentAddress => 'वर्तमान पता';

  @override
  String get addressHint => 'घर, गली, इलाका, शहर, PIN';

  @override
  String get emergencyContact => 'आपातकालीन संपर्क';

  @override
  String get notAddedYet => 'अभी नहीं जोड़ा';

  @override
  String get editWord => 'बदलें';

  @override
  String get saveChanges => 'बदलाव सहेजें';

  @override
  String get notAvailable => 'उपलब्ध नहीं';

  @override
  String contactLine(String name, String relation, String phone) {
    return '$name ($relation) · $phone';
  }

  @override
  String get validEmailError => 'सही ईमेल पता डालें';

  @override
  String get changesSaved => 'बदलाव सहेजे गए';

  @override
  String get errSaveChanges => 'बदलाव सहेजे नहीं जा सके';

  @override
  String get myVehicleTitle => 'मेरा वाहन';

  @override
  String get tapToAdd => 'जोड़ने के लिए टैप करें';

  @override
  String get addVehicleToStart => 'डिलीवरी शुरू करने के लिए अपना वाहन जोड़ें';

  @override
  String vehicleSummary(String type, String fuel, String status) {
    return '$type · $fuel · $status';
  }

  @override
  String get specMakeModel => 'मेक और मॉडल';

  @override
  String get specYear => 'साल';

  @override
  String get specColour => 'रंग';

  @override
  String get specFuel => 'ईंधन';

  @override
  String get specOwner => 'मालिक';

  @override
  String get specType => 'प्रकार';

  @override
  String get fuelPetrol => 'पेट्रोल';

  @override
  String get fuelElectric => 'इलेक्ट्रिक';

  @override
  String get fuelCng => 'CNG';

  @override
  String get fuelNone => 'कोई नहीं';

  @override
  String get uploadInsuranceBtn => 'बीमा अपलोड करें';

  @override
  String get renewInsuranceBtn => 'बीमा नवीनीकृत करें';

  @override
  String get addVehicleDetailsBtn => 'वाहन विवरण जोड़ें';

  @override
  String get editVehicleDetailsBtn => 'वाहन विवरण बदलें';

  @override
  String get vehicleDetailsTitle => 'वाहन विवरण';

  @override
  String get registrationNumber => 'पंजीकरण संख्या';

  @override
  String get registrationHint => 'TN 02 AB 4821';

  @override
  String get makeModelHint => 'जैसे TVS Raider 125';

  @override
  String get colourHint => 'हरा';

  @override
  String get saveVehicleBtn => 'वाहन सहेजें';

  @override
  String get activeForDeliveries => 'डिलीवरी के लिए सक्रिय';

  @override
  String get pendingApproval => 'स्वीकृति लंबित';

  @override
  String get errLoadVehicle => 'आपका वाहन लोड नहीं हो सका';

  @override
  String get errEnterReg => 'पंजीकरण संख्या डालें';

  @override
  String get vehicleSaved => 'वाहन सहेजा गया';

  @override
  String get errSaveVehicle => 'वाहन सहेजा नहीं जा सका';

  @override
  String get myDocsTitle => 'मेरे दस्तावेज़';

  @override
  String docSavedToast(String doc) {
    return '$doc इस डिवाइस सत्र में सहेजा गया';
  }

  @override
  String get statusUploaded => 'अपलोड हुआ';

  @override
  String get statusExpired => 'समाप्त';

  @override
  String get statusExpiring => 'समाप्त होने वाला';

  @override
  String get statusReupload => 'फिर अपलोड करें';

  @override
  String get tapToUpload => 'अपलोड करने के लिए टैप करें';

  @override
  String validTill(String date) {
    return '$date तक मान्य';
  }

  @override
  String expiredOn(String date) {
    return '$date को समाप्त';
  }

  @override
  String submittedOn(String date) {
    return '$date को जमा';
  }

  @override
  String docNotApproved(String doc) {
    return '$doc स्वीकृत नहीं हुआ। ऑर्डर पाते रहने के लिए इसे अपडेट करें।';
  }

  @override
  String docHasExpired(String doc) {
    return '$doc समाप्त हो गया। ऑर्डर पाते रहने के लिए इसे अपडेट करें।';
  }

  @override
  String docExpiresSoon(String doc) {
    return '$doc जल्द समाप्त होगा। ऑर्डर पाते रहने के लिए इसे अपडेट करें।';
  }

  @override
  String docsStillToUpload(num count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दस्तावेज़ अभी अपलोड करने हैं: $list.',
      one: '$count दस्तावेज़ अभी अपलोड करना है: $list.',
    );
    return '$_temp0';
  }

  @override
  String docsStillToAdd(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दस्तावेज़ अभी जोड़ने हैं.',
      one: '$count दस्तावेज़ अभी जोड़ना है.',
    );
    return '$_temp0';
  }

  @override
  String get allDocsSelected => 'आपके सभी दस्तावेज़ चुन लिए गए हैं।';

  @override
  String get updateBtn => 'अपडेट';

  @override
  String get uploadBtn => 'अपलोड';

  @override
  String get verificationDashboard => 'सत्यापन डैशबोर्ड';

  @override
  String get verificationDashboardSub => 'स्थिति, समाप्ति और नवीनीकरण एक जगह';

  @override
  String get verificationDashboardSoon => 'सत्यापन डैशबोर्ड जल्द आ रहा है';

  @override
  String get chooseHowToAdd => 'अपना दस्तावेज़ कैसे जोड़ें चुनें';

  @override
  String get takePhoto => 'फ़ोटो लें';

  @override
  String get chooseFromGallery => 'गैलरी से चुनें';

  @override
  String get errImageEmpty => 'चुनी गई छवि खाली है। फिर कोशिश करें।';

  @override
  String get errPickerFailed => 'कैमरा या गैलरी नहीं खुल सकी। फिर कोशिश करें।';

  @override
  String get errChoosePhotoFirst => 'पहले दस्तावेज़ की फ़ोटो चुनें';

  @override
  String get errConsentRequired => 'e-KYC के लिए सहमति ज़रूरी है';

  @override
  String get uploadClearPhoto => 'मूल दस्तावेज़ की साफ़ फ़ोटो अपलोड करें।';

  @override
  String get documentSelectedReplace =>
      'दस्तावेज़ चुना गया। आप इसे नई फ़ोटो से बदल सकते हैं।';

  @override
  String get selectedDocument => 'चुना गया दस्तावेज़';

  @override
  String get choosePhoto => 'फ़ोटो चुनें';

  @override
  String get photoFormats => 'JPG या PNG · 10 MB तक';

  @override
  String get replacePhoto => 'फ़ोटो बदलें';

  @override
  String get takePhotoGallery => 'फ़ोटो / गैलरी';

  @override
  String get removeSelectedPhoto => 'चुनी गई फ़ोटो हटाएँ';

  @override
  String get documentNumberOptional => 'दस्तावेज़ संख्या (वैकल्पिक)';

  @override
  String get last4Hint => 'केवल अंतिम 4 अंक दिखेंगे';

  @override
  String get expiryDateOptional => 'समाप्ति तिथि (वैकल्पिक)';

  @override
  String get ekycConsent => 'मैं इस दस्तावेज़ के e-KYC सत्यापन के लिए सहमत हूँ';

  @override
  String get saveDocumentBtn => 'दस्तावेज़ सहेजें';

  @override
  String get uploadDocsTitle => 'अपने दस्तावेज़ सत्यापित करें';

  @override
  String get kycProgress => 'KYC प्रगति';

  @override
  String get uploadTheseToStart => 'डिलीवरी शुरू करने के लिए इन्हें अपलोड करें';

  @override
  String get verifyTimePrefix => 'सत्यापन में आम तौर पर ';

  @override
  String get verifyTimeHours => '2–24 घंटे.';

  @override
  String get verifyTimeSuffix =>
      ' हर दस्तावेज़ स्वीकृत होने पर हम आपको सूचित करेंगे।';

  @override
  String get docAadhaarSub => 'संख्या + फ़ोटो · e-KYC';

  @override
  String get docPanSub => 'भुगतान के लिए ज़रूरी (TDS)';

  @override
  String get docDlSub => 'दोपहिया वर्ग';

  @override
  String get docRcSub => 'पंजीकरण प्रमाणपत्र';

  @override
  String get docSelfieSub => 'आपकी आधार फ़ोटो से मिलान';

  @override
  String get takeWord => 'लें';

  @override
  String get donePill => 'हो गया';

  @override
  String get uploadedTapReplace => 'अपलोड हुआ · बदलने के लिए टैप करें';

  @override
  String get takeLiveSelfie => 'लाइव सेल्फ़ी लें';

  @override
  String uploadDocTitle(String doc) {
    return '$doc अपलोड करें';
  }

  @override
  String get selfieLightingNote => 'अच्छी रोशनी में आपका चेहरा साफ़ दिखे।';

  @override
  String get docSharpNote => 'दस्तावेज़ के सभी विवरण साफ़ और पढ़ने योग्य हों।';

  @override
  String get openFrontCamera => 'फ़्रंट कैमरा खोलें';

  @override
  String get selfieSelected => 'लाइव सेल्फ़ी चुनी गई';

  @override
  String docSelectedToast(String doc) {
    return '$doc चुना गया';
  }

  @override
  String get errSelectImage => 'छवि नहीं चुनी जा सकी। फिर कोशिश करें।';

  @override
  String get continuingEllipsis => 'जारी है…';

  @override
  String get continueToBankDetailsBtn => 'बैंक विवरण पर जाएँ';

  @override
  String get finishLater => 'मैं इसे बाद में पूरा करूँगा';

  @override
  String get backLabel => 'वापस';

  @override
  String get notificationsTitle => 'सूचनाएँ';

  @override
  String get markAllRead => 'सभी पढ़ी हुई करें';

  @override
  String get catOrders => 'ऑर्डर';

  @override
  String get catAccount => 'खाता';

  @override
  String allNewCount(num count) {
    return 'सभी · $count नई';
  }

  @override
  String get notificationsSection => 'सूचनाएँ';

  @override
  String get noNotifications =>
      'अभी कोई सूचना नहीं। ऑर्डर, भुगतान और खाता अपडेट यहाँ दिखेंगे।';

  @override
  String get errLoadNotifications => 'सूचनाएँ लोड नहीं हो सकीं';

  @override
  String get errMarkAllRead => 'सभी को पढ़ा हुआ नहीं किया जा सका';

  @override
  String get justNow => 'अभी';

  @override
  String minutesAgo(num count) {
    return '$count मिनट पहले';
  }

  @override
  String hoursAgo(num count) {
    return '$count घंटे पहले';
  }

  @override
  String get aboutTitle => 'परिचय';

  @override
  String get taglineLine1 => 'खेत से दरवाज़े तक,';

  @override
  String get taglineLine2 => 'उसी दिन।';

  @override
  String get aboutBody =>
      'VP Nexues स्थानीय किसानों को घरों और व्यवसायों से जोड़ता है। हमारे डिलीवरी पार्टनर आख़िरी और सबसे ज़रूरी मील हैं।';

  @override
  String get valueFreshnessTitle => 'ताज़गी पहले';

  @override
  String get valueFreshnessSub =>
      'काटकर, पैक करके कुछ ही घंटों में पहुँचाया जाता है।';

  @override
  String get valuePayTitle => 'उचित, पारदर्शी भुगतान';

  @override
  String get valuePaySub => 'आपकी कमाई का हर रुपया ऐप में अलग-अलग दिखता है।';

  @override
  String get valueSafetyTitle => 'हर सवारी में सुरक्षा';

  @override
  String get valueSafetySub => 'ड्यूटी पर एक-टैप SOS और दुर्घटना बीमा।';

  @override
  String get linkTerms => 'पार्टनर सेवा की शर्तें';

  @override
  String get linkPrivacy => 'गोपनीयता नीति';

  @override
  String get linkGrievance => 'शिकायत अधिकारी';

  @override
  String get linkGrievanceSub => '15 दिनों में जवाब';

  @override
  String get linkLicences => 'ओपन-सोर्स लाइसेंस';

  @override
  String linkSoonToast(String link) {
    return '$link प्रकाशित होने पर यहाँ खुलेगा';
  }

  @override
  String get ratePartnerAppBtn => 'पार्टनर ऐप को रेट करें';

  @override
  String get rateAppTitle => 'पार्टनर ऐप को रेट करें';

  @override
  String get rateAppQuestion => 'VP Nexues के साथ डिलीवरी कैसी रही?';

  @override
  String get submitRatingBtn => 'रेटिंग जमा करें';

  @override
  String thanksRating(num stars) {
    return '$stars-स्टार रेटिंग के लिए धन्यवाद!';
  }

  @override
  String get errSubmitRating => 'रेटिंग जमा नहीं हो सकी';

  @override
  String get resetPasswordTitle => 'पासवर्ड रीसेट करें';

  @override
  String get forgotPassword => 'पासवर्ड भूल गए?';

  @override
  String get resetCodeSentNote => 'हमने भेजा कोड डालें और नया पासवर्ड चुनें।';

  @override
  String get resetCodeNote => 'रीसेट करने के लिए हम 6 अंकों का कोड भेजेंगे।';

  @override
  String get enter10Digit => 'अपना 10 अंकों का मोबाइल नंबर डालें';

  @override
  String get tenDigitNumber => '10 अंकों का नंबर';

  @override
  String get verificationCode => 'सत्यापन कोड';

  @override
  String get sixDigitCode => '6 अंकों का कोड';

  @override
  String get newPassword => 'नया पासवर्ड';

  @override
  String trialCode(String code) {
    return 'ट्रायल कोड: $code';
  }

  @override
  String get pleaseWaitEllipsis => 'कृपया प्रतीक्षा करें…';

  @override
  String get updatePasswordBtn => 'पासवर्ड अपडेट करें';

  @override
  String get sendCodeBtn => 'कोड भेजें';

  @override
  String get useDifferentNumber => 'दूसरा नंबर इस्तेमाल करें';

  @override
  String get errSendCode => 'कोड नहीं भेजा जा सका';

  @override
  String get errEnterSixDigit => '6 अंकों का कोड डालें';

  @override
  String get passwordRule =>
      '8+ वर्ण, एक बड़ा अक्षर, एक अंक और एक चिह्न इस्तेमाल करें';

  @override
  String get passwordUpdatedSignIn =>
      'पासवर्ड अपडेट हुआ। नए पासवर्ड से साइन इन करें।';

  @override
  String get errResetPassword => 'पासवर्ड रीसेट नहीं हो सका';

  @override
  String get firebaseVerifyTitle => 'Firebase से सत्यापित करें';

  @override
  String get phoneNumber => 'फ़ोन नंबर';

  @override
  String get phoneHint => '+94771234567';

  @override
  String get sendFirebaseCodeBtn => 'FIREBASE कोड भेजें';

  @override
  String get enterSixDigitCode => '6 अंकों का कोड डालें';

  @override
  String get verifySignInBtn => 'सत्यापित करें और साइन इन करें';

  @override
  String get firebaseComplete => 'Firebase साइन-इन पूरा';

  @override
  String get idTokenObtained => 'ID टोकन मिला';

  @override
  String get signOutFirebaseBtn => 'FIREBASE से साइन आउट';

  @override
  String get errRequestCodeFirst => 'पहले सत्यापन कोड माँगें।';

  @override
  String get errEnter6Digit => '6 अंकों का सत्यापन कोड डालें।';

  @override
  String get safetySosTitle => 'सुरक्षा और SOS';

  @override
  String get coverActive => 'कवर सक्रिय';

  @override
  String sosSendingIn(num seconds) {
    return '$seconds में भेजा जाएगा…';
  }

  @override
  String get sosHold3 => '3 सेकंड दबाए रखें';

  @override
  String get sosHelpText =>
      'दबाए रखने पर आपकी लोकेशन VP Nexues सुरक्षा टीम को भेजी जाती है। तुरंत खतरा हो तो 112 भी कॉल करें।';

  @override
  String get call112 => '112 पर कॉल';

  @override
  String get safetyTeam => 'सुरक्षा टीम';

  @override
  String get shareLiveLocation => 'लाइव लोकेशन साझा करें';

  @override
  String get reportIncident => 'घटना की रिपोर्ट करें';

  @override
  String get reportIncidentSub => 'आपातकाल नहीं है? बताएं क्या हुआ।';

  @override
  String get sendReportBtn => 'रिपोर्ट भेजें';

  @override
  String get emergencyContacts => 'आपातकालीन संपर्क';

  @override
  String get addShort => 'जोड़ें';

  @override
  String get addEmergencyContact => 'आपातकालीन संपर्क जोड़ें';

  @override
  String get enterContactNameHint => 'संपर्क का नाम डालें';

  @override
  String get relationship => 'रिश्ता';

  @override
  String get enterPhoneHint => 'फ़ोन नंबर डालें';

  @override
  String get saveContactBtn => 'संपर्क सहेजें';

  @override
  String get contactNameRequired => 'संपर्क का नाम डालें';

  @override
  String get nameMin2 => 'नाम कम से कम 2 अक्षरों का होना चाहिए';

  @override
  String get nameInvalid => 'पूरे नाम में अंक या विशेष चिह्न नहीं हो सकते';

  @override
  String get phoneInvalid => 'मान्य मोबाइल नंबर डालें (10-15 अंक)';

  @override
  String get errLoadContacts => 'आपातकालीन संपर्क लोड नहीं हो सके';

  @override
  String get errSendAlert => 'अलर्ट नहीं भेजा जा सका';

  @override
  String get sosSentToast =>
      'SOS सुरक्षा टीम को भेजा गया। सुरक्षित हों तो वहीं रहें।';

  @override
  String get incidentReportedToast =>
      'घटना दर्ज हुई। सुरक्षा टीम आपसे संपर्क करेगी।';

  @override
  String get contactSaved => 'आपातकालीन संपर्क सहेजा गया';

  @override
  String get errSaveContact => 'आपातकालीन संपर्क सहेजा नहीं जा सका';

  @override
  String get contactRemoved => 'आपातकालीन संपर्क हटाया गया';

  @override
  String get errRemoveContact => 'संपर्क नहीं हटाया जा सका';

  @override
  String get errOpenDialler => 'डायलर नहीं खुल सका';

  @override
  String get addContactHint =>
      'किसी ऐसे व्यक्ति को जोड़ें जिसे दुर्घटना में कॉल करें।';

  @override
  String get primaryLabel => 'प्राथमिक';

  @override
  String get removeContact => 'संपर्क हटाएँ';

  @override
  String get incidentRoad => 'सड़क दुर्घटना';

  @override
  String get incidentBreakdown => 'वाहन खराबी';

  @override
  String get incidentHarassment => 'उत्पीड़न';

  @override
  String get incidentMedical => 'चिकित्सा';

  @override
  String get incidentOther => 'असुरक्षित क्षेत्र';

  @override
  String get relParent => 'माता-पिता';

  @override
  String get relSpouse => 'जीवनसाथी';

  @override
  String get relSibling => 'भाई-बहन';

  @override
  String get relFriend => 'मित्र';

  @override
  String get relRelative => 'रिश्तेदार';

  @override
  String get relOther => 'अन्य';

  @override
  String get splashBrandTag => 'डिलीवरी पार्टनर ऐप';

  @override
  String get splashHeadline => 'ताज़ा डिलीवरी';

  @override
  String get splashTitle => 'डिलीवरी पार्टनर ऐप';

  @override
  String get getStartedBtn => 'शुरू करें';

  @override
  String get alreadyHaveAccountBtn => 'मेरे पास पहले से खाता है';

  @override
  String get alreadyHaveAccountSemantics => 'मेरे पास पहले से खाता है';

  @override
  String get vpNexuesPartner => 'VP NEXUES पार्टनर';

  @override
  String get deliveryPartnerApp => 'डिलीवरी पार्टनर ऐप';

  @override
  String get welcomeBack => 'वापसी पर स्वागत है।';

  @override
  String get loginSubtitle =>
      'आज की डिलीवरी और भुगतान देखने के लिए साइन इन करें।';

  @override
  String get passwordTab => 'पासवर्ड';

  @override
  String get oneTimeCode => 'वन-टाइम कोड';

  @override
  String get yourPassword => 'आपका पासवर्ड';

  @override
  String get searchCountryHint => 'देश या कॉलिंग कोड खोजें';

  @override
  String get showPassword => 'पासवर्ड दिखाएँ';

  @override
  String get hidePassword => 'पासवर्ड छिपाएँ';

  @override
  String get otpNotice => 'इस नंबर पर हम 6 अंकों का वन-टाइम कोड भेजेंगे।';

  @override
  String get keepLoggedIn => 'मुझे इस फ़ोन पर साइन इन रखें';

  @override
  String get needHelp => 'मदद चाहिए?';

  @override
  String get loginBtn => 'साइन इन करें';

  @override
  String get fingerprintSoon =>
      'फ़िंगरप्रिंट लॉगिन बाद के संस्करण में आएगा। अभी पासवर्ड इस्तेमाल करें।';

  @override
  String get loginWithFingerprint => 'फ़िंगरप्रिंट से साइन इन करें';

  @override
  String get newToVpNexues => 'VP Nexues पर नए हैं?';

  @override
  String get createPartnerAccount => 'पार्टनर खाता बनाएँ';

  @override
  String get errValidInternational => 'मान्य अंतरराष्ट्रीय मोबाइल नंबर डालें';

  @override
  String get errEnterPassword => 'अपना पासवर्ड डालें';

  @override
  String get errLogin => 'साइन इन नहीं हो सका';

  @override
  String get verifyMobileTitle => 'मोबाइल सत्यापित करें';

  @override
  String sentTo(String phone) {
    return '$phone पर भेजा गया · ';
  }

  @override
  String get otpCallUnavailable => 'फ़ोन कॉल सत्यापन अभी उपलब्ध नहीं है।';

  @override
  String get otpCallComingSoon =>
      'कॉल से कोड जल्द आएगा। अभी रीसेट/फिर भेजें इस्तेमाल करें।';

  @override
  String get otpDidntGet => 'नहीं मिला? कॉल पर कोड पाएँ';

  @override
  String get verifyingEllipsis => 'सत्यापित हो रहा है…';

  @override
  String get verifyContinueBtn => 'सत्यापित करें और आगे बढ़ें';

  @override
  String get verifyLoginBtn => 'सत्यापित करें और साइन इन करें';

  @override
  String devOtpFilled(String code) {
    return 'डेवलपमेंट OTP: $code · अपने आप भरा गया';
  }

  @override
  String get needAnotherCode => 'दूसरा कोड चाहिए?';

  @override
  String resendIn(num seconds) {
    return '$seconds सेकंड में फिर भेजें';
  }

  @override
  String get resend => 'फिर भेजें';

  @override
  String get errEnterAll6 => 'सभी 6 अंक डालें';

  @override
  String get errSessionExpired => 'सत्यापन सत्र समाप्त हो गया। नया कोड माँगें।';

  @override
  String errInvalidOtp(String code) {
    return 'अमान्य OTP। $code इस्तेमाल करें';
  }

  @override
  String get errCodeIncorrect => 'सत्यापन कोड गलत है।';

  @override
  String get errCodeExpired => 'सत्यापन कोड समाप्त हो गया। नया कोड माँगें।';

  @override
  String get errPhoneVerification => 'फ़ोन सत्यापन विफल रहा।';

  @override
  String demoOtpIs(String code) {
    return 'आपका डेमो OTP $code है';
  }

  @override
  String newCodeCreated(String code) {
    return 'नया कोड बना: $code';
  }

  @override
  String get newCodeSent => 'नया सत्यापन कोड भेजा गया।';

  @override
  String get errResendCode => 'कोड फिर नहीं भेजा जा सका।';

  @override
  String get secureAccountTitle => 'अपना खाता सुरक्षित करें';

  @override
  String get savePasswordBtn => 'पासवर्ड सहेजें';

  @override
  String get saveContinueBtn => 'सहेजें और आगे बढ़ें';

  @override
  String get createPasswordTitle => 'पासवर्ड बनाएँ';

  @override
  String get createPasswordSub =>
      'साइन इन करने के लिए इसे अपने मोबाइल नंबर के साथ इस्तेमाल करेंगे।';

  @override
  String get createPasswordHint => 'पासवर्ड बनाएँ';

  @override
  String get showNewPassword => 'नया पासवर्ड दिखाएँ';

  @override
  String get hideNewPassword => 'नया पासवर्ड छिपाएँ';

  @override
  String get strengthLabel => 'मज़बूती: ';

  @override
  String get pwWeak => 'कमज़ोर';

  @override
  String get pwFair => 'ठीक';

  @override
  String get pwGood => 'अच्छा';

  @override
  String get pwStrong => 'मज़बूत';

  @override
  String get pwRule8 => 'कम से कम 8 अक्षर';

  @override
  String get pwRuleUpper => 'एक बड़ा अक्षर';

  @override
  String get pwRuleNumber => 'एक संख्या';

  @override
  String get pwRuleSymbol => 'एक चिह्न (@ # ! %)';

  @override
  String get confirmPasswordLabel => 'पासवर्ड की पुष्टि करें';

  @override
  String get reenterPasswordHint => 'पासवर्ड फिर से डालें';

  @override
  String get showConfirmPassword => 'पुष्टि पासवर्ड दिखाएँ';

  @override
  String get hideConfirmPassword => 'पुष्टि पासवर्ड छिपाएँ';

  @override
  String get passwordsMatch => 'पासवर्ड मेल खाते हैं';

  @override
  String get passwordsDontMatch => 'पासवर्ड मेल नहीं खाते';

  @override
  String get unlockFingerprint => 'फ़िंगरप्रिंट से अनलॉक करें';

  @override
  String get fasterLogin => 'इस फ़ोन पर तेज़ साइन इन';

  @override
  String get errPwChecklist =>
      'आपके पासवर्ड में सूची की चारों चीज़ें होनी चाहिए';

  @override
  String get errPwMismatch => 'दोनों पासवर्ड मेल नहीं खाते';

  @override
  String get passwordSaved => 'पासवर्ड सहेजा गया';

  @override
  String get signupCreateTitle => 'खाता बनाएँ';

  @override
  String get sendOtp => 'OTP भेजें';

  @override
  String get alreadyPartnerLogin => 'पहले से पार्टनर हैं? साइन इन करें';

  @override
  String get joinHarvestCrew => 'हार्वेस्ट क्रू से जुड़ें';

  @override
  String get rideWithUs => 'हमारे साथ चलें। ';

  @override
  String get earnFresh => 'नई कमाई।';

  @override
  String get signupTimeNote =>
      'लगभग 5 मिनट लगेंगे। अपना आधार, ड्राइविंग लाइसेंस और बैंक विवरण तैयार रखें।';

  @override
  String get enterFullLegalName => 'अपना पूरा कानूनी नाम डालें';

  @override
  String get errEnterFullName => 'अपना पूरा नाम डालें';

  @override
  String get includeWithoutCode => 'अपना नंबर देश कोड के बिना डालें।';

  @override
  String get errValidMobile8to15 =>
      'देश कोड सहित 8–15 अंकों वाला मान्य मोबाइल नंबर डालें।';

  @override
  String get cityLabel => 'शहर';

  @override
  String get cityHint => 'अपना शहर टाइप करें या चुनें';

  @override
  String get citiesRefreshFailed =>
      'शहर रीफ़्रेश नहीं हो सके — सहेजी गई सूची इस्तेमाल हो रही है।';

  @override
  String get useCustomCityPrefix => 'कस्टम शहर इस्तेमाल करें: ';

  @override
  String get startTypingCity => 'अपने शहर का नाम टाइप करना शुरू करें';

  @override
  String get howWillDeliver => 'आप डिलीवरी कैसे करेंगे?';

  @override
  String get referralOptional => 'रेफ़रल कोड (वैकल्पिक)';

  @override
  String get referralExample => 'जैसे VPN-ANNA25';

  @override
  String get leaveBlankNoCode => 'कोड न हो तो खाली छोड़ें।';

  @override
  String get agreeToPrefix => 'मैं सहमत हूँ ';

  @override
  String get partnerTerms => 'पार्टनर शर्तें';

  @override
  String get andWord => ' और ';

  @override
  String get privacyPolicy => 'गोपनीयता नीति';

  @override
  String get errEnterOrChooseCity => 'अपना शहर डालें या चुनें';

  @override
  String get errSelectCityFromList => 'उपलब्ध शहर सूची में से शहर चुनें';

  @override
  String get errAcceptTerms => 'जारी रखने के लिए पार्टनर शर्तें स्वीकारें';

  @override
  String get errInvalidIndianMobile =>
      'मान्य 10 अंकों का भारतीय मोबाइल नंबर (+91) डालें';

  @override
  String get errInvalidPhoneNumber => 'मान्य मोबाइल नंबर डालें।';

  @override
  String get errTooManyAttempts => 'बहुत अधिक प्रयास। बाद में फिर कोशिश करें।';

  @override
  String get errSmsLimit =>
      'SMS सत्यापन सीमा पूरी हो गई। बाद में फिर कोशिश करें।';

  @override
  String get errAppNotAuthorized =>
      'यह ऐप Firebase फ़ोन सत्यापन के लिए अधिकृत नहीं है।';

  @override
  String get errUnableSendCode => 'सत्यापन कोड नहीं भेजा जा सका।';

  @override
  String get errSendCodeRetry =>
      'सत्यापन कोड नहीं भेजा जा सका। फिर कोशिश करें।';
}
