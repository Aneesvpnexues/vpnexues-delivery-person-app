// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Malay (`ms`).
class AppLocalizationsMs extends AppLocalizations {
  AppLocalizationsMs([String locale = 'ms']) : super(locale);

  @override
  String get navHome => 'Laman Utama';

  @override
  String get navOrders => 'Pesanan';

  @override
  String get navEarnings => 'Pendapatan';

  @override
  String get navProfile => 'Profil';

  @override
  String stepOf5(num step) {
    return 'Langkah $step daripada 5';
  }

  @override
  String get languageTitle => 'Bahasa';

  @override
  String get langDefault => 'Lalai';

  @override
  String get langEn => 'Bahasa Inggeris';

  @override
  String get langTa => 'Bahasa Tamil';

  @override
  String get langSi => 'Bahasa Sinhala';

  @override
  String get notAdded => 'Belum ditambah';

  @override
  String get statusAssigned => 'Pesanan baharu';

  @override
  String get statusAccepted => 'Diterima';

  @override
  String get statusAtPickup => 'Di lokasi pengambilan';

  @override
  String get statusPickedUp => 'Telah diambil';

  @override
  String get statusArrived => 'Telah tiba';

  @override
  String get statusDelivered => 'Telah dihantar';

  @override
  String get statusCancelled => 'Dibatalkan';

  @override
  String get settingsTitle => 'Tetapan';

  @override
  String get secDeliveries => 'Penghantaran';

  @override
  String get autoAcceptTitle => 'Terima pesanan berdekatan secara automatik';

  @override
  String get autoAcceptSub => 'Dalam lingkungan 2 km dari lokasi anda';

  @override
  String get zoneTitle => 'Bandar, hab dan kawasan penghantaran';

  @override
  String get noHub => 'Tiada hab';

  @override
  String get navTitle => 'Navigasi';

  @override
  String get navInApp => 'Peta dalam aplikasi';

  @override
  String get navGoogleMaps => 'Google Maps · Panduan langkah demi langkah';

  @override
  String get secAlerts => 'Amaran';

  @override
  String get newOrderSoundTitle => 'Bunyi pesanan baharu';

  @override
  String get newOrderSoundSub =>
      'Bunyi akan dimainkan walaupun dalam mod senyap';

  @override
  String get payoutAlertsTitle => 'Amaran pembayaran dan bonus';

  @override
  String get offersTitle => 'Tawaran dan kempen';

  @override
  String get secApp => 'Aplikasi';

  @override
  String get darkModeTitle => 'Mod gelap untuk syif malam';

  @override
  String get dataSaverTitle => 'Penjimatan data';

  @override
  String get dataSaverSub => 'Peta ringan untuk 3G / isyarat lemah';

  @override
  String get secSecurity => 'Keselamatan';

  @override
  String get changePasswordTitle => 'Tukar kata laluan';

  @override
  String get fingerprintTitle => 'Buka kunci dengan cap jari';

  @override
  String get loadingSettings => 'Memuatkan tetapan…';

  @override
  String get errLoadSettings => 'Tetapan tidak dapat dimuatkan';

  @override
  String get errSaveSetting => 'Tetapan ini tidak dapat disimpan';

  @override
  String get appLanguageTitle => 'Bahasa aplikasi';

  @override
  String get appLanguageDesc =>
      'Pilih bahasa untuk menu, amaran dan navigasi suara.';

  @override
  String get voiceNavTitle => 'Navigasi suara dalam bahasa yang sama';

  @override
  String get voiceNavSub => 'Arahan langkah demi langkah';

  @override
  String get saving => 'Menyimpan…';

  @override
  String get apply => 'Gunakan';

  @override
  String languageSetTo(String name) {
    return 'Bahasa ditetapkan kepada $name';
  }

  @override
  String get errChangeLanguage => 'Bahasa tidak dapat ditukar';

  @override
  String get profileTitle => 'Profil';

  @override
  String get kycVerified => 'KYC disahkan';

  @override
  String get kycInReview => 'KYC sedang disemak';

  @override
  String get kycNotStarted => 'KYC belum dimulakan';

  @override
  String get kycNeedsAttention => 'KYC memerlukan perhatian';

  @override
  String partnerId(String code, String place) {
    return 'ID Rakan Kongsi $code · $place';
  }

  @override
  String get statRating => 'Penilaian';

  @override
  String get statDeliveries => 'Penghantaran';

  @override
  String get statPartnerSince => 'Rakan kongsi sejak';

  @override
  String get secAccount => 'Akaun';

  @override
  String get personalInfoTitle => 'Maklumat peribadi';

  @override
  String get documentsTitle => 'Dokumen';

  @override
  String docsToUpload(num count) {
    return '$count untuk dimuat naik';
  }

  @override
  String docsExpiring(num count) {
    return '$count akan tamat tempoh';
  }

  @override
  String get bankTitle => 'Bank dan UPI';

  @override
  String get vehicleTitle => 'Kenderaan';

  @override
  String get secAppSupport => 'Aplikasi dan sokongan';

  @override
  String get helpSupport => 'Bantuan dan sokongan';

  @override
  String get sosContacts => 'SOS dan kenalan kecemasan';

  @override
  String get aboutApp => 'Tentang VP Nexues';

  @override
  String get logoutRow => 'Log keluar';

  @override
  String get logoutTitle => 'Log keluar?';

  @override
  String get logoutBody =>
      'Anda tidak akan menerima pesanan baharu sehingga anda log masuk semula.';

  @override
  String get logoutBtn => 'Log keluar';

  @override
  String get cancelBtn => 'Batal';

  @override
  String get greetingMorning => 'Selamat pagi';

  @override
  String get greetingAfternoon => 'Selamat tengah hari';

  @override
  String get greetingEvening => 'Selamat petang';

  @override
  String get online => 'Dalam talian';

  @override
  String get offline => 'Luar talian';

  @override
  String get change => 'Tukar';

  @override
  String get newOrderPill => 'Pesanan baharu · Ketik untuk menerima';

  @override
  String nextPill(String status) {
    return 'Seterusnya · $status';
  }

  @override
  String orderOnWay(String code) {
    return '#$code sedang dalam perjalanan';
  }

  @override
  String orderAtHub(String code) {
    return '#$code sedang menunggu di hab';
  }

  @override
  String get viewOrder => 'Lihat pesanan';

  @override
  String get continueBtn => 'Teruskan';

  @override
  String crates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count peti',
      one: '$count peti',
    );
    return '$_temp0';
  }

  @override
  String get checkingOrders => 'Menyemak pesanan…';

  @override
  String get allCaughtUp => 'Semua sudah dikemas kini';

  @override
  String get loadingOrders => 'Memuatkan pesanan anda';

  @override
  String get noOrders => 'Tiada pesanan buat masa ini';

  @override
  String get stayOnline =>
      'Kekal dalam talian di kawasan anda. Pesanan baharu akan muncul di sini apabila diberikan oleh hab.';

  @override
  String get goOnline =>
      'Pergi dalam talian untuk menerima pesanan daripada hab anda.';

  @override
  String get creating => 'Sedang mencipta…';

  @override
  String get createDemo => 'Cipta pesanan demo (percubaan)';

  @override
  String get thenDeliverTo => 'Kemudian hantar ke sini';

  @override
  String get yourDaySoFar => 'Aktiviti anda hari ini';

  @override
  String deliveriesToday(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count penghantaran hari ini',
      one: '$count penghantaran hari ini',
    );
    return '$_temp0';
  }

  @override
  String get earningsCreditNote =>
      'Pendapatan dikreditkan ke akaun anda sebaik sahaja pesanan diserahkan';

  @override
  String get viewEarnings => 'Lihat pendapatan →';

  @override
  String todayEarned(String amount) {
    return 'Pendapatan hari ini: $amount';
  }

  @override
  String availableToWithdraw(String amount) {
    return 'Tersedia untuk dikeluarkan: $amount';
  }

  @override
  String moreQueued(num count) {
    return '$count lagi dalam barisan';
  }

  @override
  String get errStatus => 'Status anda tidak dapat ditukar';

  @override
  String demoCreated(String code, String demoCode) {
    return 'Pesanan demo $code telah dicipta · Kod penghantaran $demoCode';
  }

  @override
  String get errDemo => 'Pesanan demo tidak dapat dicipta';

  @override
  String get apiBaseUrlTitle => 'API server address';

  @override
  String get cancel => 'CANCEL';

  @override
  String get save => 'SAVE';

  @override
  String get handoverTitle => 'Hand over order';

  @override
  String get atDoorstep => 'At doorstep';

  @override
  String orderCratesLine(String code, String crates) {
    return '#$code · $crates';
  }

  @override
  String askDeliveryCode(String name) {
    return 'Ask $name for their 4-digit delivery code';
  }

  @override
  String get deliveryCodeHint =>
      'The customer sees this code in their app and by SMS.';

  @override
  String get errEnterDeliveryCode => 'Enter the 4-digit delivery code.';

  @override
  String get errWrongDeliveryCode =>
      'That code is not correct. Ask the customer to check their app.';

  @override
  String get errConfirmDelivery => 'Could not confirm delivery';

  @override
  String get errLoadOrder => 'Could not load this order';

  @override
  String get customerFallback => 'Customer';

  @override
  String get customerNotAnswering => 'CUSTOMER NOT ANSWERING?';

  @override
  String callCustomer(String name) {
    return 'Call $name';
  }

  @override
  String get leaveWithSecurity => 'Leave with security';

  @override
  String get contactSupport => 'Contact support';

  @override
  String get maskedPrivacy => 'Number is masked for privacy';

  @override
  String get photoProofApproval => 'Photo proof · needs support approval';

  @override
  String get avgReplyTwoMin => 'Average reply under 2 minutes';

  @override
  String maskedCallsSoon(String number) {
    return 'Calls connect through a masked number ($number). Coming soon.';
  }

  @override
  String get openSupportFromProfile => 'Open Help & support from your profile';

  @override
  String get confirmDelivery => 'CONFIRM DELIVERY';

  @override
  String get confirming => 'CONFIRMING…';

  @override
  String greetingName(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String hubRadiusKm(String hub, num km) {
    return '$hub · $km km';
  }

  @override
  String orderMeta(String distance, num eta, String crates) {
    return '$distance km · $eta min · $crates';
  }

  @override
  String orderMetaNoEta(String distance, String crates) {
    return '$distance km · $crates';
  }

  @override
  String get myZone => 'MY ZONE';

  @override
  String get loadingShort => 'Loading…';

  @override
  String get noHubAssigned => 'No hub assigned';

  @override
  String get yourHub => 'Your hub';

  @override
  String get zoneExplain =>
      'Orders are offered only inside your radius. A bigger radius means more orders but longer trips.';

  @override
  String cityHubChange(String city) {
    return '$city · Change city / hub';
  }

  @override
  String get deliveryRadius => 'Delivery radius';

  @override
  String kmValue(num km) {
    return '$km km';
  }

  @override
  String serviceRadius(num km) {
    return '$km km service radius';
  }

  @override
  String recommendedRadius(num km) {
    return 'Recommended for this hub: $km km.';
  }

  @override
  String get pickDistance => 'Pick the distance you’re comfortable riding.';

  @override
  String get areasCovered => 'Areas covered';

  @override
  String get areasUnavailable => 'Area list not available for this hub yet';

  @override
  String get saveRadius => 'SAVE RADIUS';

  @override
  String radiusSetTo(num km) {
    return 'Delivery radius set to $km km';
  }

  @override
  String get zoneRefreshed => 'Zone refreshed';

  @override
  String get errLoadZone => 'Could not load your zone';

  @override
  String get errSaveRadius => 'Could not save the radius';

  @override
  String get changeCityHub => 'Change city or request a different hub';

  @override
  String get changeCityTitle => 'Change city or hub';

  @override
  String get chooseCity => 'Choose your delivery city';

  @override
  String currentCity(String city) {
    return 'Current city: $city';
  }

  @override
  String get loadingCities => 'Loading cities…';

  @override
  String get deliveryHub => 'Delivery hub';

  @override
  String get thisCity => 'This city';

  @override
  String hubToConfirm(String city) {
    return '$city · hub to be confirmed';
  }

  @override
  String get changeHubNote =>
      'Changing your hub or city? Support will confirm coverage before the change takes effect.';

  @override
  String get keepZoneTitle => 'Keep your current zone active';

  @override
  String keepZoneNote(String city) {
    return 'Your current $city zone stays unchanged until support confirms the move.';
  }

  @override
  String get sendRequestSupport => 'SEND REQUEST TO SUPPORT';

  @override
  String get sending => 'SENDING…';

  @override
  String get keepCurrentLocation => 'Keep my current location';

  @override
  String get chooseCityToast => 'Choose a city';

  @override
  String get requestSent => 'Request sent. Support will confirm the change.';

  @override
  String get errLoadCities => 'Could not load cities';

  @override
  String get errSendRequest => 'Could not send the request';

  @override
  String zoneRowSub(String city, String hub, num km) {
    return '$city · $hub · $km km';
  }

  @override
  String get apiServer => 'API server';

  @override
  String get rangeToday => 'Today';

  @override
  String get rangeWeek => 'This week';

  @override
  String get rangeMonth => 'This month';

  @override
  String get rangeAll => 'All time';

  @override
  String get tabActive => 'Active';

  @override
  String get tabUpcoming => 'Upcoming';

  @override
  String get tabCompleted => 'Completed';

  @override
  String newOrderNearby(String code) {
    return 'New order nearby: #$code';
  }

  @override
  String get errGoOnline => 'Could not go online';

  @override
  String get keepItFreshPre => 'Let’s keep it ';

  @override
  String get keepItFreshAccent => 'fresh.';

  @override
  String get loadingYourOrders => 'Loading your orders…';

  @override
  String activeOrderCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active orders',
      one: '$count active order',
    );
    return '$_temp0';
  }

  @override
  String get noActiveOrders => 'No active orders right now';

  @override
  String get stayOnlineZone =>
      'Stay online inside your zone. New orders appear here the moment the hub assigns them.';

  @override
  String get youreOffline => 'You\'re offline.';

  @override
  String get goOnlineReceive => ' Go online to receive new orders.';

  @override
  String ordersStillOpen(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count orders still open',
      one: '$count order still open',
    );
    return '$_temp0';
  }

  @override
  String get goOnlineKeepWorking =>
      'Go online to keep working on your open orders.';

  @override
  String get goOnlineBtn => 'GO ONLINE';

  @override
  String get myZoneBtn => 'MY ZONE';

  @override
  String get nextInQueue => 'Next in your queue';

  @override
  String get scheduledNote =>
      'Scheduled orders show up here before they start.';

  @override
  String get nothingScheduled => 'Nothing scheduled yet';

  @override
  String get bookedForLater =>
      'Orders booked for later in the day will appear here.';

  @override
  String get searchOrderHint => 'Search order or customer';

  @override
  String get noSearchMatch => 'No orders match your search.';

  @override
  String get noCompletedPeriod => 'No completed orders in this period yet.';

  @override
  String orderCodeCustomer(String code, String name) {
    return '#$code · $name';
  }

  @override
  String deliveredAtLine(String date, String km) {
    return 'Delivered $date · $km km';
  }

  @override
  String scheduledLine(String date) {
    return 'Scheduled · $date';
  }

  @override
  String assignedLine(String date, String crates) {
    return 'Assigned $date · $crates';
  }

  @override
  String get newAcceptIt => 'New · accept it';

  @override
  String get pickupPoint => 'Pickup point';

  @override
  String distanceEta(String distance, num eta) {
    return '$distance km · $eta min';
  }

  @override
  String distanceOnly(String distance) {
    return '$distance km';
  }

  @override
  String get viewAccept => 'VIEW & ACCEPT';

  @override
  String get continueOrder => 'CONTINUE ORDER';

  @override
  String get viewOrderBtn => 'VIEW ORDER';

  @override
  String get odTitle => 'Order';

  @override
  String get orderUnavailable => 'Order unavailable';

  @override
  String get retryBtn => 'RETRY';

  @override
  String get stepAssignedSub => 'Accept to lock it in';

  @override
  String get stepAcceptedSub => 'Head to the hub';

  @override
  String get stepPickedSub => 'Scan every crate’s QR at the hub';

  @override
  String get stepArrivedSub => 'Swipe when you arrive';

  @override
  String get stepDeliveredSub => 'Seller confirms with the handover code';

  @override
  String stepPickedAt(String time, String crates) {
    return '$time · $crates';
  }

  @override
  String get odAccepting => 'ACCEPTING…';

  @override
  String get odAcceptOrder => 'ACCEPT ORDER';

  @override
  String get odScanPickup => 'SCAN PICKUP QR';

  @override
  String get odContinueTrip => 'CONTINUE TRIP';

  @override
  String get odHandOver => 'HAND OVER ORDER';

  @override
  String get odBackToOrders => 'BACK TO ORDERS';

  @override
  String get errAcceptOrder => 'Could not accept the order';

  @override
  String get orderAccepted => 'Order accepted. Head to the hub.';

  @override
  String get declineTitle => 'Decline this order?';

  @override
  String get declineBody =>
      'Choose a reason. The order will be hidden from your list for this session.';

  @override
  String get declineTooFar => 'Too far';

  @override
  String get declineVehicle => 'Vehicle issue';

  @override
  String get declineUnavailable => 'Not available now';

  @override
  String get declineOther => 'Other';

  @override
  String get declineOrderBtn => 'DECLINE ORDER';

  @override
  String get orderDeclined => 'Order declined';

  @override
  String get errOpenMaps => 'Could not open Maps';

  @override
  String get handoverOtp => 'Handover OTP';

  @override
  String get etaNa => 'ETA n/a';

  @override
  String distanceEtaNa(String distance) {
    return '$distance km · ETA n/a';
  }

  @override
  String get navigateBtn => 'NAVIGATE';

  @override
  String get orderUpper => 'ORDER';

  @override
  String get youEarn => 'You earn';

  @override
  String get customerNotePrefix => 'Customer note: ';

  @override
  String get noInstructions => 'No special instructions.';

  @override
  String get orderDetailsUpper => 'ORDER DETAILS';

  @override
  String detailsCratesWeight(num count, String weight) {
    return 'Crates: $count · Total weight: $weight kg';
  }

  @override
  String detailsPay(String base, String distance, String tip) {
    return 'Pay: base $base + distance $distance + tip $tip';
  }

  @override
  String detailsPickup(String name) {
    return 'Pickup: $name';
  }

  @override
  String get rejectBtn => 'REJECT';

  @override
  String get reportProblem => 'Report a problem with this order';

  @override
  String get scanPickupQr => 'Scan pickup QR';

  @override
  String get errLoadCrates => 'Could not load crates';

  @override
  String crateVerifiedToast(num position, num total, String label) {
    return 'Crate $position of $total verified · $label';
  }

  @override
  String get errVerifyCrate => 'Could not verify this crate';

  @override
  String errCodeSuffix(String message, String code) {
    return '$message ($code)';
  }

  @override
  String get allCratesScanned => 'All crates are scanned';

  @override
  String get pickupConfirmed => 'Pickup confirmed. Trip started.';

  @override
  String get errConfirmPickup => 'Could not confirm pickup';

  @override
  String get allCratesVerified => 'All crates verified';

  @override
  String get pointAtQr => 'Point at the QR label on each crate';

  @override
  String get qrVerified => 'QR verified';

  @override
  String get scanningCrates => 'Scanning crates';

  @override
  String orderMatched(String code) {
    return '#$code matched';
  }

  @override
  String get noCratesFound => 'No crates found for this order.';

  @override
  String crateOf(num position, num total) {
    return 'Crate $position of $total';
  }

  @override
  String crateMeta(String label, String weight, String state) {
    return '$label · $weight kg · $state';
  }

  @override
  String get crateVerified => 'verified';

  @override
  String get crateScanNext => 'scan next';

  @override
  String get crateNotScanned => 'not scanned';

  @override
  String get damagedCrateWarning =>
      'Seal broken or crate damaged? Don\'t pick it up — report it to the hub first.';

  @override
  String get pleaseWait => 'PLEASE WAIT...';

  @override
  String get confirmPickupStartTrip => 'CONFIRM PICKUP & START TRIP';

  @override
  String scanMoreCrates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'SCAN $count MORE CRATES',
      one: 'SCAN $count MORE CRATE',
    );
    return '$_temp0';
  }

  @override
  String get enterCrateCodeManually => 'Enter crate code manually';

  @override
  String get enterCrateCode => 'Enter crate code';

  @override
  String get typeCodeUnderQr => 'Type the code printed under the QR label.';

  @override
  String get verifyCrate => 'VERIFY CRATE';

  @override
  String get checking => 'CHECKING…';

  @override
  String get enterCrateCodeToast => 'Enter the crate code';

  @override
  String supportGreeting(String name) {
    return 'Hi $name, how can we help?';
  }

  @override
  String get searchSupportHint => 'Search: payout, OTP, insurance';

  @override
  String get chatLabel => 'Chat';

  @override
  String get callLabel => 'Call';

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
  String get chatSub => 'Reply in ~2 min';

  @override
  String get callSub => '24 x 7 partner line';

  @override
  String get sosSub => 'Emergency';

  @override
  String get helplineSoon =>
      'The partner helpline number will appear here once it\'s set up';

  @override
  String problemWithOrder(String code) {
    return 'Problem with #$code?';
  }

  @override
  String get issueUnreachable => 'Customer unreachable';

  @override
  String get issueWrongAddress => 'Wrong address';

  @override
  String get issueDamaged => 'Items damaged';

  @override
  String get issueHubDelay => 'Hub delay';

  @override
  String get noActiveOrder => 'No active order';

  @override
  String get supportNoOrderBody =>
      'Problems with a delivery can be reported from the order itself. For anything else, start a chat.';

  @override
  String get startChat => 'START A CHAT';

  @override
  String get popularTopics => 'POPULAR TOPICS';

  @override
  String noTopicsMatch(String query) {
    return 'No topics match \"$query\".';
  }

  @override
  String get supportReported => 'Reported. Support will reply in the chat.';

  @override
  String get errReport => 'Could not report that';

  @override
  String get faqPaidQ => 'When do I get paid?';

  @override
  String get faqPaidA =>
      'Earnings from Monday to Sunday are paid every Monday by 6 PM. Need it sooner? Use Instant payout from the Earnings tab.';

  @override
  String get faqDocQ => 'Why is my document still in review?';

  @override
  String get faqDocA =>
      'Reviews take 2-24 hours. You\'ll get a notification as each document is approved.';

  @override
  String get faqCodeQ => 'Customer has no delivery code';

  @override
  String get faqCodeA =>
      'Ask them to open the order in their app or check SMS. If it still fails, tap \"Contact support\" on the hand-over screen.';

  @override
  String get faqZoneQ => 'Changing my delivery zone';

  @override
  String get faqZoneA =>
      'Open Settings → City, hub & delivery radius. Radius changes apply at once; city or hub changes are confirmed by support.';

  @override
  String get faqCoverQ => 'What does accident cover include?';

  @override
  String get faqCoverA =>
      'You are covered while online and on an active order. Use Safety & SOS to reach the safety team.';

  @override
  String get supportChatTitle => 'Support chat';

  @override
  String get agentsReplySoon => 'AGENTS USUALLY REPLY WITHIN A FEW MINUTES';

  @override
  String get startConversation => 'START A CONVERSATION';

  @override
  String get typeYourMessage => 'Type your message.';

  @override
  String get sendBtn => 'SEND';

  @override
  String get verificationBtn => 'Verification';

  @override
  String get payoutsBtn => 'Payouts';

  @override
  String chatNeedHelp(String topic) {
    return 'I need help with $topic.';
  }

  @override
  String get errLoadConversation => 'Could not load the conversation';

  @override
  String get errSendMessage => 'Could not send the message';

  @override
  String supportBotGreeting(String name) {
    return 'Hi $name. Tell us what you need help with — a delivery, a payout or your documents — and a support agent will reply here.';
  }

  @override
  String get generalHelp => 'General help';

  @override
  String get earningsTitle => 'Earnings';

  @override
  String get periodToday => 'Today';

  @override
  String get periodYesterday => 'Yesterday';

  @override
  String get periodWeekly => 'Weekly';

  @override
  String get periodMonthly => 'Monthly';

  @override
  String get periodYearly => 'Yearly';

  @override
  String tagToday(String date) {
    return 'TODAY · $date';
  }

  @override
  String tagYesterday(String date) {
    return 'YESTERDAY · $date';
  }

  @override
  String get tagThisWeek => 'THIS WEEK';

  @override
  String tagMonthYear(String date) {
    return '$date';
  }

  @override
  String tagYear(num year) {
    return 'YEAR $year';
  }

  @override
  String get chartToday => 'Today by hour';

  @override
  String get chartYesterday => 'Yesterday by hour';

  @override
  String get chartWeek => 'This week by hour';

  @override
  String get chartMonth => 'This month by hour';

  @override
  String get chartYear => 'This year by hour';

  @override
  String get updating => 'Updating…';

  @override
  String deliveriesAfterDeductions(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deliveries · after deductions',
      one: '$count delivery · after deductions',
    );
    return '$_temp0';
  }

  @override
  String get statAvgDelivery => 'Avg. / delivery';

  @override
  String get statWithdrawable => 'Withdrawable';

  @override
  String get timeRange => '7 AM – 9 PM';

  @override
  String get everyRupeeExplained => 'Every rupee, explained';

  @override
  String get payDelivery => 'Delivery pay';

  @override
  String get payDistance => 'Distance pay';

  @override
  String get payTips => 'Tips & bonuses';

  @override
  String nextPayout(String date) {
    return 'Next weekly payout · $date';
  }

  @override
  String get weekdayMonday => 'Monday';

  @override
  String get withdrawNow => 'Withdraw now';

  @override
  String get instantPayout => 'Instant payout';

  @override
  String get payoutBlurb => 'Money reaches your verified account in minutes.';

  @override
  String get amountRupees => 'Amount (₹)';

  @override
  String availableFeeLine(String amount) {
    return 'Available: $amount · ₹10 instant fee · minimum ₹100';
  }

  @override
  String get withdrawing => 'WITHDRAWING…';

  @override
  String get withdrawBtn => 'WITHDRAW';

  @override
  String get instantPayoutRequested => 'Instant payout requested';

  @override
  String get minWithdrawal => 'Minimum withdrawal is ₹100';

  @override
  String get errStartPayout => 'Could not start the payout';

  @override
  String get statusNotStarted => 'Not started';

  @override
  String get statusInReview => 'In review';

  @override
  String get statusVerified => 'Verified';

  @override
  String get statusRejected => 'Rejected';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusOpen => 'Open';

  @override
  String get statusResolved => 'Resolved';

  @override
  String get statusClosed => 'Closed';

  @override
  String get statusActive => 'Active';

  @override
  String get statusSuspended => 'Suspended';

  @override
  String get statusDeactivated => 'Deactivated';

  @override
  String get statusPaid => 'Paid';

  @override
  String get statusProcessing => 'Processing';

  @override
  String get statusFailed => 'Failed';

  @override
  String get statusInstant => 'Instant';

  @override
  String get statusWeekly => 'Weekly';

  @override
  String get docAadhaar => 'Aadhaar card';

  @override
  String get docPan => 'PAN card';

  @override
  String get docDrivingLicence => 'Driving licence';

  @override
  String get docVehicleRc => 'Vehicle RC';

  @override
  String get docVehicleInsurance => 'Vehicle insurance';

  @override
  String get docPucc => 'Pollution certificate';

  @override
  String get docPoliceVerification => 'Police verification';

  @override
  String get docSelfie => 'Selfie';

  @override
  String get vehicleMotorbike => 'Motorbike';

  @override
  String get vehicleScooter => 'Scooter';

  @override
  String get vehicleElectricScooter => 'Electric scooter';

  @override
  String get vehicleBicycle => 'Bicycle';

  @override
  String get ledgerDeliveryBase => 'Delivery pay';

  @override
  String get ledgerDeliveryDistance => 'Distance pay';

  @override
  String get ledgerTip => 'Customer tip';

  @override
  String get ledgerBonus => 'Bonus';

  @override
  String get ledgerIncentive => 'Incentive';

  @override
  String get ledgerDeduction => 'Deduction';

  @override
  String get ledgerAdjustment => 'Adjustment';

  @override
  String get ledgerPayout => 'Payout';

  @override
  String get ledgerPayoutFee => 'Payout fee';

  @override
  String get langEnglish => 'English';

  @override
  String get langTamil => 'Tamil';

  @override
  String get langSinhala => 'Sinhala';

  @override
  String get langHindi => 'Hindi';

  @override
  String get langMalayalam => 'Malayalam';

  @override
  String get langTelugu => 'Telugu';

  @override
  String get langKannada => 'Kannada';

  @override
  String get langMalay => 'Malay';

  @override
  String get langMalaySingapore => 'Malay (Singapore)';

  @override
  String get transactionsTitle => 'Transactions';

  @override
  String get statementSoon => 'Statement downloads are coming soon';

  @override
  String get searchTxnHint => 'Search order ID or UTR';

  @override
  String get catAll => 'All';

  @override
  String get catEarnings => 'Earnings';

  @override
  String get catPayouts => 'Payouts';

  @override
  String get catBonuses => 'Bonuses';

  @override
  String get catDeductions => 'Deductions';

  @override
  String txnInMonth(String month) {
    return 'In · $month';
  }

  @override
  String txnPaidOutMonth(String month) {
    return 'Paid out · $month';
  }

  @override
  String get txnsSection => 'TRANSACTIONS';

  @override
  String get noTxnSearch => 'No transactions match your search.';

  @override
  String get noTxns =>
      'No transactions yet. Earnings appear here after each delivery.';

  @override
  String get downloadStatement => 'DOWNLOAD STATEMENT (PDF)';

  @override
  String get errLoadTransactions => 'Could not load transactions';

  @override
  String get bankPayoutTitle => 'Bank payout';

  @override
  String get availableToWithdrawLabel => 'Available to withdraw';

  @override
  String autoPayoutDate(String date) {
    return 'Auto-payout $date';
  }

  @override
  String get weeklyPayout => 'Weekly payout';

  @override
  String weeklyPayoutSub(String day) {
    return 'Free · lands $day by 6 PM';
  }

  @override
  String get freeBadge => '●  Free';

  @override
  String get instantPayoutSub => 'Within 30 min · min ₹100';

  @override
  String get instantFeeBadge => '●  ₹10 fee';

  @override
  String get amountLabel => 'Amount';

  @override
  String get allAmount => 'All';

  @override
  String get checkingPayoutAccount => 'Checking payout account';

  @override
  String get primaryPayoutAccount => 'Primary payout account';

  @override
  String get noPayoutAccount => 'No payout account yet';

  @override
  String get savedAccountDetails => 'Your saved account details';

  @override
  String get addOneToGetPaid => 'Add one to get paid';

  @override
  String get viewBtn => 'View';

  @override
  String get addBtn => 'Add';

  @override
  String get summaryAmount => 'Amount';

  @override
  String get instantFeeFromBalance => 'Instant fee (from balance)';

  @override
  String get payoutFee => 'Payout fee';

  @override
  String get youReceive => 'You receive';

  @override
  String get errAddPrimary =>
      'Please add and verify a primary payout account first.';

  @override
  String get errMinInstant => 'Minimum instant payout amount is ₹100.';

  @override
  String get errOverBalance =>
      'Amount cannot be higher than your available balance.';

  @override
  String get payoutSubmitted => 'Payout request submitted successfully.';

  @override
  String get errSubmitPayout =>
      'Could not submit the payout. Please try again.';

  @override
  String transferNow(String amount) {
    return 'TRANSFER $amount NOW';
  }

  @override
  String get weeklyPayoutSelected => 'WEEKLY PAYOUT SELECTED';

  @override
  String get payoutFootnote =>
      'Payouts go only to your verified primary account.';

  @override
  String get upiLabel => 'UPI';

  @override
  String get bankWord => 'Bank';

  @override
  String get bankAccount => 'Bank account';

  @override
  String get primaryPill => 'Primary';

  @override
  String get verificationPending => 'VERIFICATION PENDING';

  @override
  String get addPayoutAccountBlurb =>
      'Add a bank account or UPI ID to receive your weekly and instant payouts.';

  @override
  String get addAccountBtn => 'ADD ACCOUNT';

  @override
  String addedOn(String date) {
    return 'added $date';
  }

  @override
  String get primaryWord => 'primary';

  @override
  String get backupWord => 'backup';

  @override
  String get payoutSchedule => 'Payout schedule';

  @override
  String get everyMondayAuto => 'Every Monday · automatic';

  @override
  String get withdrawWord => 'Withdraw';

  @override
  String get panLinkedTds => 'PAN linked for TDS';

  @override
  String get addPanInDocs => 'Add your PAN in Documents';

  @override
  String maskedStatus(String masked, String status) {
    return '$masked · $status';
  }

  @override
  String get linkedPill => 'Linked';

  @override
  String get payoutHistory => 'Payout history';

  @override
  String get payoutHistorySub => 'Every payout with its bank reference';

  @override
  String get addBankAccountBtn => 'ADD BANK ACCOUNT';

  @override
  String get addUpiBtn => 'ADD UPI ID';

  @override
  String get primaryPayoutAccountDesc => 'This is your primary payout account.';

  @override
  String get makePrimaryDesc => 'Make this your primary account, or remove it.';

  @override
  String get makePrimaryBtn => 'MAKE PRIMARY';

  @override
  String get primaryCantRemove => 'PRIMARY CAN’T BE REMOVED';

  @override
  String get removeBtn => 'REMOVE';

  @override
  String get chooseAnotherPrimary => 'Choose another primary account first';

  @override
  String primaryNow(String name) {
    return '$name is now your primary account';
  }

  @override
  String get payoutMethodRemoved => 'Payout method removed';

  @override
  String get errLoadPayoutMethods => 'Could not load payout methods';

  @override
  String get errUpdateAccount => 'Could not update the account';

  @override
  String get errRemoveAccount => 'Could not remove the account';

  @override
  String get addPayoutMethodTitle => 'Add payout method';

  @override
  String get addBankAccountTitle => 'Add bank account';

  @override
  String get tabUpiId => 'UPI ID';

  @override
  String get sendEarningsQ => 'Where should we send your\nearnings?';

  @override
  String get becomesPrimary => 'This becomes your primary payout account.';

  @override
  String get accountHolderName => 'Account holder name';

  @override
  String get asOnPassbook => 'As on your bank passbook';

  @override
  String get mustMatchAadhaar => 'Must match the name on your Aadhaar.';

  @override
  String get accountNumber => 'Account number';

  @override
  String get digits9to18 => '9–18 digits';

  @override
  String get reenterAccount => 'Re-enter account number';

  @override
  String get ifscCode => 'IFSC code';

  @override
  String get ifscExample => 'e.g. HDFC0001234';

  @override
  String get validPill => 'Valid';

  @override
  String get bankNameHint => 'Bank name (e.g. HDFC Bank)';

  @override
  String branchCode(String code) {
    return 'Branch code $code';
  }

  @override
  String get ifscChequeBook => 'Enter the IFSC from your cheque book';

  @override
  String get accountType => 'Account type';

  @override
  String get savings => 'Savings';

  @override
  String get current => 'Current';

  @override
  String get savingEllipsis => 'SAVING…';

  @override
  String get saveBankAccountBtn => 'SAVE BANK ACCOUNT';

  @override
  String get getPaidToUpi => 'Get paid to UPI';

  @override
  String get upiBlurb =>
      'Instant payouts land in seconds, any day of the week.';

  @override
  String get upiId => 'UPI ID';

  @override
  String get upiPlaceholder => 'yourname@okhdfcbank';

  @override
  String get looksRight => 'Looks right';

  @override
  String get upiNameCheck =>
      'We check the name on this UPI ID against your Aadhaar after you save.';

  @override
  String get commonHandles => 'Common handles';

  @override
  String get setPrimaryMethod => 'Set as primary payout method';

  @override
  String get keepBankBackup => 'Keep my bank account as backup';

  @override
  String get weeklyInstantHere => 'Weekly and instant payouts go here';

  @override
  String get usedIfFail => 'Used if a UPI payout fails';

  @override
  String get payoutSafetyNote =>
      'For your safety, payouts only go to verified accounts. We’ll notify you when this UPI ID is verified.';

  @override
  String get saveUpiBtn => 'SAVE UPI ID';

  @override
  String get enterHolderName => 'Enter the account holder’s name';

  @override
  String get accountDigitsError => 'Account number must be 9–18 digits';

  @override
  String get accountsDontMatch => 'The account numbers don’t match';

  @override
  String get validIfscError => 'Enter a valid 11-character IFSC';

  @override
  String get validUpiError => 'Enter a valid UPI ID, like name@okhdfcbank';

  @override
  String get bankSavedToast =>
      'Bank account saved. Verification takes a few minutes.';

  @override
  String get upiSavedToast => 'UPI ID saved. Verification takes a few minutes.';

  @override
  String get errSaveAccount => 'Could not save the account';

  @override
  String get errSaveUpi => 'Could not save the UPI ID';

  @override
  String deliveredAt(String time) {
    return 'Delivered · $time';
  }

  @override
  String get freshAnd => 'Fresh, and ';

  @override
  String get rightOnTime => 'right on time';

  @override
  String orderHandedTo(String code, String name) {
    return '$code handed to $name';
  }

  @override
  String orderHandedToTrip(String code, String name, num min) {
    return '$code handed to $name · $min min trip';
  }

  @override
  String get youEarned => 'You earned';

  @override
  String get basePay => 'Base pay';

  @override
  String distancePayKm(String km) {
    return 'Distance pay · $km km';
  }

  @override
  String tipAmount(String amount) {
    return 'tip $amount';
  }

  @override
  String get todaySoFar => 'Today so far';

  @override
  String deliveriesAndAmount(num count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deliveries',
      one: '$count delivery',
    );
    return '$_temp0 · $amount';
  }

  @override
  String get weeklyOrInstant =>
      'Weekly payout every Monday, or withdraw instantly.';

  @override
  String get howWasDropoff => 'How was the drop-off?';

  @override
  String get feedbackSmooth => 'Smooth';

  @override
  String get feedbackHardToFind => 'Hard to find';

  @override
  String get feedbackLongWait => 'Long wait';

  @override
  String get backToOrders => 'BACK TO ORDERS';

  @override
  String get backToHome => 'Back to home';

  @override
  String get errWrapUpOrder => 'Could not wrap up this order';

  @override
  String get thanksFeedback => 'Thanks for the feedback';

  @override
  String get errSaveFeedback => 'Could not save feedback';

  @override
  String get tripTitle => 'Trip';

  @override
  String get tripUnavailable => 'Trip unavailable';

  @override
  String get openTurnByTurn => 'Open turn-by-turn in Maps';

  @override
  String get outForDelivery => 'Out for delivery';

  @override
  String minutesValue(num min) {
    return '$min min';
  }

  @override
  String tripPickedUp(String km, String time) {
    return '$km km trip · picked up $time';
  }

  @override
  String tripDistance(String km) {
    return '$km km trip';
  }

  @override
  String noteWith(String note) {
    return 'Note: $note';
  }

  @override
  String get markingArrived => 'MARKING ARRIVED...';

  @override
  String get swipeArrived => 'SWIPE - I\'VE ARRIVED';

  @override
  String get errLoadTrip => 'Could not load trip';

  @override
  String get errMarkArrival => 'Could not mark arrival';

  @override
  String get piTitle => 'Personal info';

  @override
  String get changePhotoToast =>
      'Profile photos are taken from your verified selfie';

  @override
  String get photoMustMatch => 'Photo must match your verified selfie';

  @override
  String get fullName => 'Full name';

  @override
  String get asOnAadhaar => 'As on Aadhaar';

  @override
  String get mobileNumber => 'Mobile number';

  @override
  String get emailForStatements => 'Email (for payout statements)';

  @override
  String get emailPlaceholder => 'you@example.com';

  @override
  String get dateOfBirth => 'Date of birth';

  @override
  String get selectDate => 'Select date';

  @override
  String get bloodGroup => 'Blood group';

  @override
  String get currentAddress => 'Current address';

  @override
  String get addressHint => 'House, street, area, city, PIN';

  @override
  String get emergencyContact => 'Emergency contact';

  @override
  String get notAddedYet => 'Not added yet';

  @override
  String get editWord => 'Edit';

  @override
  String get saveChanges => 'SAVE CHANGES';

  @override
  String get notAvailable => 'Not available';

  @override
  String contactLine(String name, String relation, String phone) {
    return '$name ($relation) · $phone';
  }

  @override
  String get validEmailError => 'Enter a valid email address';

  @override
  String get changesSaved => 'Changes saved';

  @override
  String get errSaveChanges => 'Could not save changes';

  @override
  String get myVehicleTitle => 'My vehicle';

  @override
  String get tapToAdd => 'Tap to add';

  @override
  String get addVehicleToStart => 'Add your vehicle to start delivering';

  @override
  String vehicleSummary(String type, String fuel, String status) {
    return '$type · $fuel · $status';
  }

  @override
  String get specMakeModel => 'MAKE & MODEL';

  @override
  String get specYear => 'YEAR';

  @override
  String get specColour => 'COLOUR';

  @override
  String get specFuel => 'FUEL';

  @override
  String get specOwner => 'OWNER';

  @override
  String get specType => 'TYPE';

  @override
  String get fuelPetrol => 'Petrol';

  @override
  String get fuelElectric => 'Electric';

  @override
  String get fuelCng => 'CNG';

  @override
  String get fuelNone => 'None';

  @override
  String get uploadInsuranceBtn => 'UPLOAD INSURANCE';

  @override
  String get renewInsuranceBtn => 'RENEW INSURANCE';

  @override
  String get addVehicleDetailsBtn => 'ADD VEHICLE DETAILS';

  @override
  String get editVehicleDetailsBtn => 'EDIT VEHICLE DETAILS';

  @override
  String get vehicleDetailsTitle => 'Vehicle details';

  @override
  String get registrationNumber => 'Registration number';

  @override
  String get registrationHint => 'TN 02 AB 4821';

  @override
  String get makeModelHint => 'e.g. TVS Raider 125';

  @override
  String get colourHint => 'Green';

  @override
  String get saveVehicleBtn => 'SAVE VEHICLE';

  @override
  String get activeForDeliveries => 'Active for deliveries';

  @override
  String get pendingApproval => 'Pending approval';

  @override
  String get errLoadVehicle => 'Could not load your vehicle';

  @override
  String get errEnterReg => 'Enter the registration number';

  @override
  String get vehicleSaved => 'Vehicle saved';

  @override
  String get errSaveVehicle => 'Could not save the vehicle';

  @override
  String get myDocsTitle => 'My documents';

  @override
  String docSavedToast(String doc) {
    return '$doc saved on this device session';
  }

  @override
  String get statusUploaded => 'Uploaded';

  @override
  String get statusExpired => 'Expired';

  @override
  String get statusExpiring => 'Expiring';

  @override
  String get statusReupload => 'Re-upload';

  @override
  String get tapToUpload => 'Tap to upload';

  @override
  String validTill(String date) {
    return 'Valid till $date';
  }

  @override
  String expiredOn(String date) {
    return 'Expired $date';
  }

  @override
  String submittedOn(String date) {
    return 'Submitted $date';
  }

  @override
  String docNotApproved(String doc) {
    return '$doc was not approved. Update it to keep receiving orders.';
  }

  @override
  String docHasExpired(String doc) {
    return '$doc has expired. Update it to keep receiving orders.';
  }

  @override
  String docExpiresSoon(String doc) {
    return '$doc expires soon. Update it to keep receiving orders.';
  }

  @override
  String docsStillToUpload(num count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents still to upload: $list.',
      one: '$count document still to upload: $list.',
    );
    return '$_temp0';
  }

  @override
  String docsStillToAdd(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents still to add.',
      one: '$count document still to add.',
    );
    return '$_temp0';
  }

  @override
  String get allDocsSelected => 'All your documents have been selected.';

  @override
  String get updateBtn => 'UPDATE';

  @override
  String get uploadBtn => 'UPLOAD';

  @override
  String get verificationDashboard => 'Verification dashboard';

  @override
  String get verificationDashboardSub =>
      'Status, expiry and renewals in one place';

  @override
  String get verificationDashboardSoon =>
      'Verification dashboard is coming soon';

  @override
  String get chooseHowToAdd => 'Choose how to add your document';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get errImageEmpty => 'The selected image is empty. Please try again.';

  @override
  String get errPickerFailed =>
      'Could not open the camera or gallery. Please try again.';

  @override
  String get errChoosePhotoFirst => 'Choose a photo of the document first';

  @override
  String get errConsentRequired => 'Consent is required for e-KYC';

  @override
  String get uploadClearPhoto => 'Upload a clear photo of the original.';

  @override
  String get documentSelectedReplace =>
      'Document selected. You can replace it with a new photo.';

  @override
  String get selectedDocument => 'Selected document';

  @override
  String get choosePhoto => 'Choose photo';

  @override
  String get photoFormats => 'JPG or PNG · up to 10 MB';

  @override
  String get replacePhoto => 'Replace photo';

  @override
  String get takePhotoGallery => 'Take photo / Gallery';

  @override
  String get removeSelectedPhoto => 'Remove selected photo';

  @override
  String get documentNumberOptional => 'Document number (optional)';

  @override
  String get last4Hint => 'Only the last 4 digits will be shown';

  @override
  String get expiryDateOptional => 'Expiry date (optional)';

  @override
  String get ekycConsent => 'I consent to e-KYC verification of this document';

  @override
  String get saveDocumentBtn => 'SAVE DOCUMENT';

  @override
  String get uploadDocsTitle => 'Verify your documents';

  @override
  String get kycProgress => 'KYC PROGRESS';

  @override
  String get uploadTheseToStart => 'Upload these to start delivering';

  @override
  String get verifyTimePrefix => 'Verification usually takes ';

  @override
  String get verifyTimeHours => '2–24 hours.';

  @override
  String get verifyTimeSuffix =>
      ' We\'ll notify you as each document is approved.';

  @override
  String get docAadhaarSub => 'Number + photo · e-KYC';

  @override
  String get docPanSub => 'Needed for payouts (TDS)';

  @override
  String get docDlSub => 'Two-wheeler class';

  @override
  String get docRcSub => 'Registration certificate';

  @override
  String get docSelfieSub => 'Matched with your Aadhaar photo';

  @override
  String get takeWord => 'TAKE';

  @override
  String get donePill => 'DONE';

  @override
  String get uploadedTapReplace => 'Uploaded · Tap to replace';

  @override
  String get takeLiveSelfie => 'Take a live selfie';

  @override
  String uploadDocTitle(String doc) {
    return 'Upload $doc';
  }

  @override
  String get selfieLightingNote =>
      'Make sure your face is clearly visible in good lighting.';

  @override
  String get docSharpNote =>
      'Ensure all details on the document are sharp and readable.';

  @override
  String get openFrontCamera => 'Open front camera';

  @override
  String get selfieSelected => 'Live selfie selected';

  @override
  String docSelectedToast(String doc) {
    return '$doc selected';
  }

  @override
  String get errSelectImage => 'Could not select the image. Please try again.';

  @override
  String get continuingEllipsis => 'CONTINUING…';

  @override
  String get continueToBankDetailsBtn => 'CONTINUE TO BANK DETAILS';

  @override
  String get finishLater => 'I\'ll finish this later';

  @override
  String get backLabel => 'Back';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String get catOrders => 'Orders';

  @override
  String get catAccount => 'Account';

  @override
  String allNewCount(num count) {
    return 'All · $count new';
  }

  @override
  String get notificationsSection => 'NOTIFICATIONS';

  @override
  String get noNotifications =>
      'No notifications yet. Order, payout and account updates will show up here.';

  @override
  String get errLoadNotifications => 'Could not load notifications';

  @override
  String get errMarkAllRead => 'Could not mark all as read';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(num count) {
    return '$count min ago';
  }

  @override
  String hoursAgo(num count) {
    return '$count h ago';
  }

  @override
  String get aboutTitle => 'About';

  @override
  String get taglineLine1 => 'From the farm to the doorstep,';

  @override
  String get taglineLine2 => 'the same day.';

  @override
  String get aboutBody =>
      'VP Nexues connects local growers with homes and businesses. Our delivery partners are the last, most important mile.';

  @override
  String get valueFreshnessTitle => 'Freshness first';

  @override
  String get valueFreshnessSub =>
      'Harvested, packed and delivered within hours.';

  @override
  String get valuePayTitle => 'Fair, transparent pay';

  @override
  String get valuePaySub => 'Every rupee you earn is itemised in the app.';

  @override
  String get valueSafetyTitle => 'Safety on every ride';

  @override
  String get valueSafetySub => 'One-tap SOS and accident cover while on duty.';

  @override
  String get linkTerms => 'Partner terms of service';

  @override
  String get linkPrivacy => 'Privacy policy';

  @override
  String get linkGrievance => 'Grievance officer';

  @override
  String get linkGrievanceSub => 'Response within 15 days';

  @override
  String get linkLicences => 'Open-source licences';

  @override
  String linkSoonToast(String link) {
    return '$link will open here once it\'s published';
  }

  @override
  String get ratePartnerAppBtn => 'RATE THE PARTNER APP';

  @override
  String get rateAppTitle => 'Rate the partner app';

  @override
  String get rateAppQuestion =>
      'How has delivering with VP Nexues been so far?';

  @override
  String get submitRatingBtn => 'SUBMIT RATING';

  @override
  String thanksRating(num stars) {
    return 'Thanks for the $stars-star rating!';
  }

  @override
  String get errSubmitRating => 'Could not submit the rating';

  @override
  String get resetPasswordTitle => 'Reset password';

  @override
  String get forgotPassword => 'Forgot your password?';

  @override
  String get resetCodeSentNote =>
      'Enter the code we sent and choose a new password.';

  @override
  String get resetCodeNote => 'We will text you a 6-digit code to reset it.';

  @override
  String get enter10Digit => 'Enter your 10-digit mobile number';

  @override
  String get tenDigitNumber => '10-digit number';

  @override
  String get verificationCode => 'Verification code';

  @override
  String get sixDigitCode => '6-digit code';

  @override
  String get newPassword => 'New password';

  @override
  String trialCode(String code) {
    return 'Trial code: $code';
  }

  @override
  String get pleaseWaitEllipsis => 'PLEASE WAIT…';

  @override
  String get updatePasswordBtn => 'UPDATE PASSWORD';

  @override
  String get sendCodeBtn => 'SEND CODE';

  @override
  String get useDifferentNumber => 'Use a different number';

  @override
  String get errSendCode => 'Could not send the code';

  @override
  String get errEnterSixDigit => 'Enter the 6-digit code';

  @override
  String get passwordRule =>
      'Use 8+ characters with an uppercase letter, a number and a symbol';

  @override
  String get passwordUpdatedSignIn =>
      'Password updated. Sign in with your new password.';

  @override
  String get errResetPassword => 'Could not reset the password';

  @override
  String get firebaseVerifyTitle => 'Verify with Firebase';

  @override
  String get phoneNumber => 'Phone number';

  @override
  String get phoneHint => '+94771234567';

  @override
  String get sendFirebaseCodeBtn => 'SEND FIREBASE CODE';

  @override
  String get enterSixDigitCode => 'Enter the 6-digit code';

  @override
  String get verifySignInBtn => 'VERIFY & SIGN IN';

  @override
  String get firebaseComplete => 'Firebase sign-in complete';

  @override
  String get idTokenObtained => 'ID token obtained';

  @override
  String get signOutFirebaseBtn => 'SIGN OUT OF FIREBASE';

  @override
  String get errRequestCodeFirst => 'Please request a verification code first.';

  @override
  String get errEnter6Digit => 'Enter the 6-digit verification code.';

  @override
  String get safetySosTitle => 'Safety & SOS';

  @override
  String get coverActive => 'Cover active';

  @override
  String sosSendingIn(num seconds) {
    return 'Sending in $seconds…';
  }

  @override
  String get sosHold3 => 'Hold 3 seconds';

  @override
  String get sosHelpText =>
      'Holding sends your location to the VP Nexues safety team. For immediate danger, also call 112.';

  @override
  String get call112 => 'Call 112';

  @override
  String get safetyTeam => 'Safety team';

  @override
  String get shareLiveLocation => 'Share live location';

  @override
  String get reportIncident => 'Report an incident';

  @override
  String get reportIncidentSub => 'Not an emergency? Tell us what happened.';

  @override
  String get sendReportBtn => 'SEND REPORT';

  @override
  String get emergencyContacts => 'EMERGENCY CONTACTS';

  @override
  String get addShort => 'Add';

  @override
  String get addEmergencyContact => 'Add emergency contact';

  @override
  String get enterContactNameHint => 'Enter contact name';

  @override
  String get relationship => 'Relationship';

  @override
  String get enterPhoneHint => 'Enter phone number';

  @override
  String get saveContactBtn => 'SAVE CONTACT';

  @override
  String get contactNameRequired => 'Enter the contact name';

  @override
  String get nameMin2 => 'Name must be at least 2 characters';

  @override
  String get nameInvalid =>
      'Full name cannot contain numbers or special characters';

  @override
  String get phoneInvalid => 'Enter a valid mobile number (10-15 digits)';

  @override
  String get errLoadContacts => 'Could not load emergency contacts';

  @override
  String get errSendAlert => 'Could not send the alert';

  @override
  String get sosSentToast =>
      'SOS sent to the safety team. Stay where you are if it\'s safe.';

  @override
  String get incidentReportedToast =>
      'Incident reported. The safety team will contact you.';

  @override
  String get contactSaved => 'Emergency contact saved';

  @override
  String get errSaveContact => 'Could not save the emergency contact';

  @override
  String get contactRemoved => 'Emergency contact removed';

  @override
  String get errRemoveContact => 'Could not remove the contact';

  @override
  String get errOpenDialler => 'Could not open the dialler';

  @override
  String get addContactHint =>
      'Add someone we should call if you\'re in an accident.';

  @override
  String get primaryLabel => 'Primary';

  @override
  String get removeContact => 'Remove contact';

  @override
  String get incidentRoad => 'Road accident';

  @override
  String get incidentBreakdown => 'Vehicle breakdown';

  @override
  String get incidentHarassment => 'Harassment';

  @override
  String get incidentMedical => 'Medical';

  @override
  String get incidentOther => 'Unsafe area';

  @override
  String get relParent => 'Parent';

  @override
  String get relSpouse => 'Spouse';

  @override
  String get relSibling => 'Sibling';

  @override
  String get relFriend => 'Friend';

  @override
  String get relRelative => 'Relative';

  @override
  String get relOther => 'Other';

  @override
  String get splashBrandTag => 'Delivery partner app';

  @override
  String get splashHeadline => 'Fresh Deliveries';

  @override
  String get splashTitle => 'Delivery Partner App';

  @override
  String get getStartedBtn => 'GET STARTED';

  @override
  String get alreadyHaveAccountBtn => 'I ALREADY HAVE AN ACCOUNT';

  @override
  String get alreadyHaveAccountSemantics => 'I already have an account';

  @override
  String get vpNexuesPartner => 'VP NEXUES PARTNER';

  @override
  String get deliveryPartnerApp => 'Delivery partner app';

  @override
  String get welcomeBack => 'Welcome back.';

  @override
  String get loginSubtitle => 'Log in to see today\'s deliveries and payouts.';

  @override
  String get passwordTab => 'Password';

  @override
  String get oneTimeCode => 'One-time code';

  @override
  String get yourPassword => 'Your password';

  @override
  String get searchCountryHint => 'Search country or calling code';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get otpNotice => 'We\'ll text a 6-digit one-time code to this number.';

  @override
  String get keepLoggedIn => 'Keep me logged in on this phone';

  @override
  String get needHelp => 'Need help?';

  @override
  String get loginBtn => 'LOG IN';

  @override
  String get fingerprintSoon =>
      'Fingerprint login arrives in a later version. Use your password for now.';

  @override
  String get loginWithFingerprint => 'Log in with fingerprint';

  @override
  String get newToVpNexues => 'New to VP Nexues?';

  @override
  String get createPartnerAccount => 'CREATE A PARTNER ACCOUNT';

  @override
  String get errValidInternational =>
      'Enter a valid international mobile number';

  @override
  String get errEnterPassword => 'Enter your password';

  @override
  String get errLogin => 'Could not log you in';

  @override
  String get verifyMobileTitle => 'Verify mobile';

  @override
  String sentTo(String phone) {
    return 'Sent to $phone · ';
  }

  @override
  String get otpCallUnavailable =>
      'Phone call verification is not available yet.';

  @override
  String get otpCallComingSoon =>
      'Call-based codes are coming soon. Use Resend for now.';

  @override
  String get otpDidntGet => 'Didn\'t get it? Get the code on a call';

  @override
  String get verifyingEllipsis => 'VERIFYING…';

  @override
  String get verifyContinueBtn => 'VERIFY & CONTINUE';

  @override
  String get verifyLoginBtn => 'VERIFY & LOG IN';

  @override
  String devOtpFilled(String code) {
    return 'Development OTP: $code · filled in for you';
  }

  @override
  String get needAnotherCode => 'Need another code?';

  @override
  String resendIn(num seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get resend => 'Resend';

  @override
  String get errEnterAll6 => 'Enter all 6 digits';

  @override
  String get errSessionExpired =>
      'Verification session expired. Please request a new code.';

  @override
  String errInvalidOtp(String code) {
    return 'Invalid OTP. Use $code';
  }

  @override
  String get errCodeIncorrect => 'The verification code is incorrect.';

  @override
  String get errCodeExpired =>
      'The verification code has expired. Please request a new one.';

  @override
  String get errPhoneVerification => 'Phone verification failed.';

  @override
  String demoOtpIs(String code) {
    return 'Your demo OTP is $code';
  }

  @override
  String newCodeCreated(String code) {
    return 'A new code was created: $code';
  }

  @override
  String get newCodeSent => 'A new verification code has been sent.';

  @override
  String get errResendCode => 'Could not resend the code.';

  @override
  String get secureAccountTitle => 'Secure your account';

  @override
  String get savePasswordBtn => 'SAVE PASSWORD';

  @override
  String get saveContinueBtn => 'SAVE & CONTINUE';

  @override
  String get createPasswordTitle => 'Create a password';

  @override
  String get createPasswordSub =>
      'You\'ll use it with your mobile number to log in.';

  @override
  String get createPasswordHint => 'Create a password';

  @override
  String get showNewPassword => 'Show new password';

  @override
  String get hideNewPassword => 'Hide new password';

  @override
  String get strengthLabel => 'Strength: ';

  @override
  String get pwWeak => 'Weak';

  @override
  String get pwFair => 'Fair';

  @override
  String get pwGood => 'Good';

  @override
  String get pwStrong => 'Strong';

  @override
  String get pwRule8 => 'At least 8 characters';

  @override
  String get pwRuleUpper => 'One uppercase letter';

  @override
  String get pwRuleNumber => 'One number';

  @override
  String get pwRuleSymbol => 'One symbol (@ # ! %)';

  @override
  String get confirmPasswordLabel => 'Confirm password';

  @override
  String get reenterPasswordHint => 'Re-enter password';

  @override
  String get showConfirmPassword => 'Show confirm password';

  @override
  String get hideConfirmPassword => 'Hide confirm password';

  @override
  String get passwordsMatch => 'Passwords match';

  @override
  String get passwordsDontMatch => 'Passwords do not match';

  @override
  String get unlockFingerprint => 'Unlock with fingerprint';

  @override
  String get fasterLogin => 'Faster log in on this phone';

  @override
  String get errPwChecklist =>
      'Your password needs all four items in the checklist';

  @override
  String get errPwMismatch => 'The two passwords don\'t match';

  @override
  String get passwordSaved => 'Password saved';

  @override
  String get signupCreateTitle => 'Create account';

  @override
  String get sendOtp => 'SEND OTP';

  @override
  String get alreadyPartnerLogin => 'Already a partner? Log in';

  @override
  String get joinHarvestCrew => 'JOIN THE HARVEST CREW';

  @override
  String get rideWithUs => 'Ride with us. ';

  @override
  String get earnFresh => 'Earn fresh.';

  @override
  String get signupTimeNote =>
      'Takes about 5 minutes. Keep your Aadhaar, driving licence and bank details ready.';

  @override
  String get enterFullLegalName => 'Enter your full legal name';

  @override
  String get errEnterFullName => 'Enter your full name';

  @override
  String get includeWithoutCode =>
      'Include your number without the country code.';

  @override
  String get errValidMobile8to15 =>
      'Enter a valid mobile number with 8–15 digits including the country code.';

  @override
  String get cityLabel => 'City';

  @override
  String get cityHint => 'Type or choose your city';

  @override
  String get citiesRefreshFailed =>
      'Couldn\'t refresh cities — using the saved list.';

  @override
  String get useCustomCityPrefix => 'Use custom city: ';

  @override
  String get startTypingCity => 'Start typing your city name';

  @override
  String get howWillDeliver => 'How will you deliver?';

  @override
  String get referralOptional => 'Referral code (optional)';

  @override
  String get referralExample => 'e.g. VPN-ANNA25';

  @override
  String get leaveBlankNoCode => 'Leave blank if you don\'t have a code.';

  @override
  String get agreeToPrefix => 'I agree to the ';

  @override
  String get partnerTerms => 'Partner terms';

  @override
  String get andWord => ' and ';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get errEnterOrChooseCity => 'Enter or choose your city';

  @override
  String get errSelectCityFromList =>
      'Please select a city from the available city list';

  @override
  String get errAcceptTerms => 'Please accept the partner terms to continue';

  @override
  String get errInvalidIndianMobile =>
      'Enter a valid 10-digit Indian mobile number (+91)';

  @override
  String get errInvalidPhoneNumber => 'Please enter a valid mobile number.';

  @override
  String get errTooManyAttempts => 'Too many attempts. Please try again later.';

  @override
  String get errSmsLimit =>
      'SMS verification limit reached. Please try again later.';

  @override
  String get errAppNotAuthorized =>
      'This app is not authorised for Firebase phone verification.';

  @override
  String get errUnableSendCode => 'Unable to send the verification code.';

  @override
  String get errSendCodeRetry =>
      'Could not send the verification code. Please try again.';
}

/// The translations for Malay, as used in Singapore (`ms_SG`).
class AppLocalizationsMsSg extends AppLocalizationsMs {
  AppLocalizationsMsSg() : super('ms_SG');

  @override
  String get navHome => 'Laman Utama';

  @override
  String get navOrders => 'Pesanan';

  @override
  String get navEarnings => 'Pendapatan';

  @override
  String get navProfile => 'Profil';

  @override
  String stepOf5(num step) {
    return 'Langkah $step daripada 5';
  }

  @override
  String get languageTitle => 'Bahasa';

  @override
  String get langDefault => 'Lalai';

  @override
  String get langEn => 'Inggeris';

  @override
  String get langTa => 'Tamil';

  @override
  String get langSi => 'Sinhala';

  @override
  String get notAdded => 'Belum ditambah';

  @override
  String get statusAssigned => 'Pesanan baharu';

  @override
  String get statusAccepted => 'Diterima';

  @override
  String get statusAtPickup => 'Di lokasi pengambilan';

  @override
  String get statusPickedUp => 'Telah diambil';

  @override
  String get statusArrived => 'Telah tiba';

  @override
  String get statusDelivered => 'Telah dihantar';

  @override
  String get statusCancelled => 'Dibatalkan';

  @override
  String get settingsTitle => 'Tetapan';

  @override
  String get secDeliveries => 'PENGHANTARAN';

  @override
  String get autoAcceptTitle => 'Terima pesanan berdekatan secara automatik';

  @override
  String get autoAcceptSub => 'Dalam lingkungan 2 km dari lokasi anda';

  @override
  String get zoneTitle => 'Bandar, hab & kawasan penghantaran';

  @override
  String get noHub => 'Tiada hab';

  @override
  String get navTitle => 'Navigasi';

  @override
  String get navInApp => 'Peta dalam aplikasi';

  @override
  String get navGoogleMaps => 'Google Maps · panduan langkah demi langkah';

  @override
  String get secAlerts => 'PEMBERITAHUAN';

  @override
  String get newOrderSoundTitle => 'Bunyi pesanan baharu';

  @override
  String get newOrderSoundSub => 'Berbunyi walaupun dalam mod senyap';

  @override
  String get payoutAlertsTitle => 'Pemberitahuan bayaran & bonus';

  @override
  String get offersTitle => 'Tawaran & kempen';

  @override
  String get secApp => 'APLIKASI';

  @override
  String get darkModeTitle => 'Mod gelap untuk syif malam';

  @override
  String get dataSaverTitle => 'Penjimatan data';

  @override
  String get dataSaverSub => 'Peta lebih ringan pada 3G / isyarat lemah';

  @override
  String get secSecurity => 'KESELAMATAN';

  @override
  String get changePasswordTitle => 'Tukar kata laluan';

  @override
  String get fingerprintTitle => 'Buka kunci dengan cap jari';

  @override
  String get loadingSettings => 'Memuatkan tetapan…';

  @override
  String get errLoadSettings => 'Tidak dapat memuatkan tetapan';

  @override
  String get errSaveSetting => 'Tidak dapat menyimpan tetapan tersebut';

  @override
  String get appLanguageTitle => 'Bahasa aplikasi';

  @override
  String get appLanguageDesc =>
      'Pilih bahasa untuk menu, pemberitahuan dan navigasi suara.';

  @override
  String get voiceNavTitle => 'Navigasi suara dalam bahasa yang sama';

  @override
  String get voiceNavSub => 'Arahan langkah demi langkah';

  @override
  String get saving => 'MENYIMPAN…';

  @override
  String get apply => 'GUNAKAN';

  @override
  String languageSetTo(String name) {
    return 'Bahasa ditetapkan kepada $name';
  }

  @override
  String get errChangeLanguage => 'Tidak dapat menukar bahasa';

  @override
  String get profileTitle => 'Profil';

  @override
  String get kycVerified => 'KYC disahkan';

  @override
  String get kycInReview => 'KYC sedang disemak';

  @override
  String get kycNotStarted => 'KYC belum dimulakan';

  @override
  String get kycNeedsAttention => 'KYC memerlukan perhatian';

  @override
  String partnerId(String code, String place) {
    return 'ID rakan kongsi $code · $place';
  }

  @override
  String get statRating => 'Penilaian';

  @override
  String get statDeliveries => 'Penghantaran';

  @override
  String get statPartnerSince => 'Rakan kongsi sejak';

  @override
  String get secAccount => 'AKAUN';

  @override
  String get personalInfoTitle => 'Maklumat peribadi';

  @override
  String get documentsTitle => 'Dokumen';

  @override
  String docsToUpload(num count) {
    return '$count untuk dimuat naik';
  }

  @override
  String docsExpiring(num count) {
    return '$count akan tamat tempoh';
  }

  @override
  String get bankTitle => 'Bank & UPI';

  @override
  String get vehicleTitle => 'Kenderaan';

  @override
  String get secAppSupport => 'APLIKASI & SOKONGAN';

  @override
  String get helpSupport => 'Bantuan & sokongan';

  @override
  String get sosContacts => 'SOS & kenalan kecemasan';

  @override
  String get aboutApp => 'Perihal VP Nexues';

  @override
  String get logoutRow => 'Log keluar';

  @override
  String get logoutTitle => 'Log keluar?';

  @override
  String get logoutBody =>
      'Anda tidak akan menerima pesanan baharu sehingga anda log masuk semula.';

  @override
  String get logoutBtn => 'LOG KELUAR';

  @override
  String get cancelBtn => 'BATAL';

  @override
  String get greetingMorning => 'Selamat pagi';

  @override
  String get greetingAfternoon => 'Selamat tengah hari';

  @override
  String get greetingEvening => 'Selamat petang';

  @override
  String get online => 'Dalam talian';

  @override
  String get offline => 'Luar talian';

  @override
  String get change => 'Tukar';

  @override
  String get newOrderPill => 'Pesanan baharu · ketik untuk menerima';

  @override
  String nextPill(String status) {
    return 'Seterusnya · $status';
  }

  @override
  String orderOnWay(String code) {
    return '#$code sedang dalam perjalanan';
  }

  @override
  String orderAtHub(String code) {
    return '#$code sedang menunggu di hab';
  }

  @override
  String get viewOrder => 'Lihat pesanan';

  @override
  String get continueBtn => 'Teruskan';

  @override
  String crates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count peti',
      one: '$count peti',
    );
    return '$_temp0';
  }

  @override
  String get checkingOrders => 'Menyemak pesanan…';

  @override
  String get allCaughtUp => 'Anda sudah mengikuti perkembangan terkini';

  @override
  String get loadingOrders => 'Memuatkan pesanan anda';

  @override
  String get noOrders => 'Tiada pesanan buat masa ini';

  @override
  String get stayOnline =>
      'Kekal dalam talian di dalam zon anda. Pesanan baharu akan muncul di sini sebaik sahaja hab menetapkannya.';

  @override
  String get goOnline =>
      'Pergi dalam talian untuk mula menerima pesanan daripada hab anda.';

  @override
  String get creating => 'SEDANG MENCIPTA…';

  @override
  String get createDemo => 'CIPTA PESANAN DEMO (PERCUBAAN)';

  @override
  String get thenDeliverTo => 'Kemudian hantar ke';

  @override
  String get yourDaySoFar => 'Aktiviti anda hari ini';

  @override
  String deliveriesToday(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count penghantaran hari ini',
      one: '$count penghantaran hari ini',
    );
    return '$_temp0';
  }

  @override
  String get earningsCreditNote =>
      'Pendapatan dikreditkan sebaik sahaja anda menyerahkan pesanan';

  @override
  String get viewEarnings => 'Lihat pendapatan →';

  @override
  String todayEarned(String amount) {
    return 'Pendapatan hari ini: $amount';
  }

  @override
  String availableToWithdraw(String amount) {
    return 'Tersedia untuk dikeluarkan: $amount';
  }

  @override
  String moreQueued(num count) {
    return '$count lagi dalam barisan';
  }

  @override
  String get errStatus => 'Tidak dapat menukar status anda';

  @override
  String demoCreated(String code, String demoCode) {
    return 'Pesanan demo $code dicipta · kod penghantaran $demoCode';
  }

  @override
  String get errDemo => 'Tidak dapat mencipta pesanan demo';
}
