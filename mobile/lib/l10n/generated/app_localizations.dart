import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_kn.dart';
import 'app_localizations_ml.dart';
import 'app_localizations_ms.dart';
import 'app_localizations_si.dart';
import 'app_localizations_ta.dart';
import 'app_localizations_te.dart';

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
    Locale('hi'),
    Locale('kn'),
    Locale('ml'),
    Locale('ms'),
    Locale('ms', 'SG'),
    Locale('si'),
    Locale('ta'),
    Locale('te'),
  ];

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get navOrders;

  /// No description provided for @navEarnings.
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get navEarnings;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @stepOf5.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of 5'**
  String stepOf5(num step);

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @langDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get langDefault;

  /// No description provided for @langEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langEn;

  /// No description provided for @langTa.
  ///
  /// In en, this message translates to:
  /// **'தமிழ்'**
  String get langTa;

  /// No description provided for @langSi.
  ///
  /// In en, this message translates to:
  /// **'සිංහල'**
  String get langSi;

  /// No description provided for @notAdded.
  ///
  /// In en, this message translates to:
  /// **'Not added'**
  String get notAdded;

  /// No description provided for @statusAssigned.
  ///
  /// In en, this message translates to:
  /// **'New order'**
  String get statusAssigned;

  /// No description provided for @statusAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get statusAccepted;

  /// No description provided for @statusAtPickup.
  ///
  /// In en, this message translates to:
  /// **'At pickup'**
  String get statusAtPickup;

  /// No description provided for @statusPickedUp.
  ///
  /// In en, this message translates to:
  /// **'Picked up'**
  String get statusPickedUp;

  /// No description provided for @statusArrived.
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get statusArrived;

  /// No description provided for @statusDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get statusDelivered;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @secDeliveries.
  ///
  /// In en, this message translates to:
  /// **'DELIVERIES'**
  String get secDeliveries;

  /// No description provided for @autoAcceptTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-accept nearby orders'**
  String get autoAcceptTitle;

  /// No description provided for @autoAcceptSub.
  ///
  /// In en, this message translates to:
  /// **'Within 2 km of your location'**
  String get autoAcceptSub;

  /// No description provided for @zoneTitle.
  ///
  /// In en, this message translates to:
  /// **'City, hub & delivery radius'**
  String get zoneTitle;

  /// No description provided for @noHub.
  ///
  /// In en, this message translates to:
  /// **'No hub'**
  String get noHub;

  /// No description provided for @navTitle.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get navTitle;

  /// No description provided for @navInApp.
  ///
  /// In en, this message translates to:
  /// **'In-app maps'**
  String get navInApp;

  /// No description provided for @navGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Google Maps · turn-by-turn'**
  String get navGoogleMaps;

  /// No description provided for @secAlerts.
  ///
  /// In en, this message translates to:
  /// **'ALERTS'**
  String get secAlerts;

  /// No description provided for @newOrderSoundTitle.
  ///
  /// In en, this message translates to:
  /// **'New order sound'**
  String get newOrderSoundTitle;

  /// No description provided for @newOrderSoundSub.
  ///
  /// In en, this message translates to:
  /// **'Plays even on silent'**
  String get newOrderSoundSub;

  /// No description provided for @payoutAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Payout & bonus alerts'**
  String get payoutAlertsTitle;

  /// No description provided for @offersTitle.
  ///
  /// In en, this message translates to:
  /// **'Offers & campaigns'**
  String get offersTitle;

  /// No description provided for @secApp.
  ///
  /// In en, this message translates to:
  /// **'APP'**
  String get secApp;

  /// No description provided for @darkModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Dark mode for night shifts'**
  String get darkModeTitle;

  /// No description provided for @dataSaverTitle.
  ///
  /// In en, this message translates to:
  /// **'Data saver'**
  String get dataSaverTitle;

  /// No description provided for @dataSaverSub.
  ///
  /// In en, this message translates to:
  /// **'Lighter maps on 3G / weak signal'**
  String get dataSaverSub;

  /// No description provided for @secSecurity.
  ///
  /// In en, this message translates to:
  /// **'SECURITY'**
  String get secSecurity;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePasswordTitle;

  /// No description provided for @fingerprintTitle.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint unlock'**
  String get fingerprintTitle;

  /// No description provided for @loadingSettings.
  ///
  /// In en, this message translates to:
  /// **'Loading settings…'**
  String get loadingSettings;

  /// No description provided for @errLoadSettings.
  ///
  /// In en, this message translates to:
  /// **'Could not load settings'**
  String get errLoadSettings;

  /// No description provided for @errSaveSetting.
  ///
  /// In en, this message translates to:
  /// **'Could not save that setting'**
  String get errSaveSetting;

  /// No description provided for @appLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguageTitle;

  /// No description provided for @appLanguageDesc.
  ///
  /// In en, this message translates to:
  /// **'Choose the language for menus, alerts and voice navigation.'**
  String get appLanguageDesc;

  /// No description provided for @voiceNavTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice navigation in same language'**
  String get voiceNavTitle;

  /// No description provided for @voiceNavSub.
  ///
  /// In en, this message translates to:
  /// **'Turn-by-turn directions'**
  String get voiceNavSub;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'SAVING…'**
  String get saving;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'APPLY'**
  String get apply;

  /// No description provided for @languageSetTo.
  ///
  /// In en, this message translates to:
  /// **'Language set to {name}'**
  String languageSetTo(String name);

  /// No description provided for @errChangeLanguage.
  ///
  /// In en, this message translates to:
  /// **'Could not change the language'**
  String get errChangeLanguage;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @kycVerified.
  ///
  /// In en, this message translates to:
  /// **'KYC verified'**
  String get kycVerified;

  /// No description provided for @kycInReview.
  ///
  /// In en, this message translates to:
  /// **'KYC in review'**
  String get kycInReview;

  /// No description provided for @kycNotStarted.
  ///
  /// In en, this message translates to:
  /// **'KYC not started'**
  String get kycNotStarted;

  /// No description provided for @kycNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'KYC needs attention'**
  String get kycNeedsAttention;

  /// No description provided for @partnerId.
  ///
  /// In en, this message translates to:
  /// **'Partner ID {code} · {place}'**
  String partnerId(String code, String place);

  /// No description provided for @statRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get statRating;

  /// No description provided for @statDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Deliveries'**
  String get statDeliveries;

  /// No description provided for @statPartnerSince.
  ///
  /// In en, this message translates to:
  /// **'Partner since'**
  String get statPartnerSince;

  /// No description provided for @secAccount.
  ///
  /// In en, this message translates to:
  /// **'ACCOUNT'**
  String get secAccount;

  /// No description provided for @personalInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal info'**
  String get personalInfoTitle;

  /// No description provided for @documentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documentsTitle;

  /// No description provided for @docsToUpload.
  ///
  /// In en, this message translates to:
  /// **'{count} to upload'**
  String docsToUpload(num count);

  /// No description provided for @docsExpiring.
  ///
  /// In en, this message translates to:
  /// **'{count} expiring'**
  String docsExpiring(num count);

  /// No description provided for @bankTitle.
  ///
  /// In en, this message translates to:
  /// **'Bank & UPI'**
  String get bankTitle;

  /// No description provided for @vehicleTitle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get vehicleTitle;

  /// No description provided for @secAppSupport.
  ///
  /// In en, this message translates to:
  /// **'APP & SUPPORT'**
  String get secAppSupport;

  /// No description provided for @helpSupport.
  ///
  /// In en, this message translates to:
  /// **'Help & support'**
  String get helpSupport;

  /// No description provided for @sosContacts.
  ///
  /// In en, this message translates to:
  /// **'SOS & emergency contacts'**
  String get sosContacts;

  /// No description provided for @aboutApp.
  ///
  /// In en, this message translates to:
  /// **'About VP Nexues'**
  String get aboutApp;

  /// No description provided for @logoutRow.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logoutRow;

  /// No description provided for @logoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logoutTitle;

  /// No description provided for @logoutBody.
  ///
  /// In en, this message translates to:
  /// **'You’ll stop receiving new orders until you log in again.'**
  String get logoutBody;

  /// No description provided for @logoutBtn.
  ///
  /// In en, this message translates to:
  /// **'LOG OUT'**
  String get logoutBtn;

  /// No description provided for @cancelBtn.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get cancelBtn;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @newOrderPill.
  ///
  /// In en, this message translates to:
  /// **'New order · tap to accept'**
  String get newOrderPill;

  /// No description provided for @nextPill.
  ///
  /// In en, this message translates to:
  /// **'Next · {status}'**
  String nextPill(String status);

  /// No description provided for @orderOnWay.
  ///
  /// In en, this message translates to:
  /// **'#{code} is on its way'**
  String orderOnWay(String code);

  /// No description provided for @orderAtHub.
  ///
  /// In en, this message translates to:
  /// **'#{code} is waiting at the hub'**
  String orderAtHub(String code);

  /// No description provided for @viewOrder.
  ///
  /// In en, this message translates to:
  /// **'View order'**
  String get viewOrder;

  /// No description provided for @continueBtn.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueBtn;

  /// No description provided for @crates.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{{count} crate} other{{count} crates}}'**
  String crates(num count);

  /// No description provided for @checkingOrders.
  ///
  /// In en, this message translates to:
  /// **'Checking orders…'**
  String get checkingOrders;

  /// No description provided for @allCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get allCaughtUp;

  /// No description provided for @loadingOrders.
  ///
  /// In en, this message translates to:
  /// **'Loading your orders'**
  String get loadingOrders;

  /// No description provided for @noOrders.
  ///
  /// In en, this message translates to:
  /// **'No orders right now'**
  String get noOrders;

  /// No description provided for @stayOnline.
  ///
  /// In en, this message translates to:
  /// **'Stay online inside your zone. New orders appear here the moment the hub assigns them.'**
  String get stayOnline;

  /// No description provided for @goOnline.
  ///
  /// In en, this message translates to:
  /// **'Go online to start receiving orders from your hub.'**
  String get goOnline;

  /// No description provided for @creating.
  ///
  /// In en, this message translates to:
  /// **'CREATING…'**
  String get creating;

  /// No description provided for @createDemo.
  ///
  /// In en, this message translates to:
  /// **'CREATE A DEMO ORDER (TRIAL)'**
  String get createDemo;

  /// No description provided for @thenDeliverTo.
  ///
  /// In en, this message translates to:
  /// **'Then deliver to'**
  String get thenDeliverTo;

  /// No description provided for @yourDaySoFar.
  ///
  /// In en, this message translates to:
  /// **'Your day so far'**
  String get yourDaySoFar;

  /// No description provided for @deliveriesToday.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{{count} delivery today} other{{count} deliveries today}}'**
  String deliveriesToday(num count);

  /// No description provided for @earningsCreditNote.
  ///
  /// In en, this message translates to:
  /// **'Earnings are credited the moment you hand over'**
  String get earningsCreditNote;

  /// No description provided for @viewEarnings.
  ///
  /// In en, this message translates to:
  /// **'View earnings →'**
  String get viewEarnings;

  /// No description provided for @todayEarned.
  ///
  /// In en, this message translates to:
  /// **'Today: {amount} earned'**
  String todayEarned(String amount);

  /// No description provided for @availableToWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Available to withdraw: {amount}'**
  String availableToWithdraw(String amount);

  /// No description provided for @moreQueued.
  ///
  /// In en, this message translates to:
  /// **'{count} more queued'**
  String moreQueued(num count);

  /// No description provided for @errStatus.
  ///
  /// In en, this message translates to:
  /// **'Could not change your status'**
  String get errStatus;

  /// No description provided for @demoCreated.
  ///
  /// In en, this message translates to:
  /// **'Demo order {code} created · delivery code {demoCode}'**
  String demoCreated(String code, String demoCode);

  /// No description provided for @errDemo.
  ///
  /// In en, this message translates to:
  /// **'Could not create a demo order'**
  String get errDemo;

  /// No description provided for @apiBaseUrlTitle.
  ///
  /// In en, this message translates to:
  /// **'API server address'**
  String get apiBaseUrlTitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'SAVE'**
  String get save;

  /// No description provided for @handoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Hand over order'**
  String get handoverTitle;

  /// No description provided for @atDoorstep.
  ///
  /// In en, this message translates to:
  /// **'At doorstep'**
  String get atDoorstep;

  /// No description provided for @orderCratesLine.
  ///
  /// In en, this message translates to:
  /// **'#{code} · {crates}'**
  String orderCratesLine(String code, String crates);

  /// No description provided for @askDeliveryCode.
  ///
  /// In en, this message translates to:
  /// **'Ask {name} for their 4-digit delivery code'**
  String askDeliveryCode(String name);

  /// No description provided for @deliveryCodeHint.
  ///
  /// In en, this message translates to:
  /// **'The customer sees this code in their app and by SMS.'**
  String get deliveryCodeHint;

  /// No description provided for @errEnterDeliveryCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the 4-digit delivery code.'**
  String get errEnterDeliveryCode;

  /// No description provided for @errWrongDeliveryCode.
  ///
  /// In en, this message translates to:
  /// **'That code is not correct. Ask the customer to check their app.'**
  String get errWrongDeliveryCode;

  /// No description provided for @errConfirmDelivery.
  ///
  /// In en, this message translates to:
  /// **'Could not confirm delivery'**
  String get errConfirmDelivery;

  /// No description provided for @errLoadOrder.
  ///
  /// In en, this message translates to:
  /// **'Could not load this order'**
  String get errLoadOrder;

  /// No description provided for @customerFallback.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get customerFallback;

  /// No description provided for @customerNotAnswering.
  ///
  /// In en, this message translates to:
  /// **'CUSTOMER NOT ANSWERING?'**
  String get customerNotAnswering;

  /// No description provided for @callCustomer.
  ///
  /// In en, this message translates to:
  /// **'Call {name}'**
  String callCustomer(String name);

  /// No description provided for @leaveWithSecurity.
  ///
  /// In en, this message translates to:
  /// **'Leave with security'**
  String get leaveWithSecurity;

  /// No description provided for @contactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get contactSupport;

  /// No description provided for @maskedPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Number is masked for privacy'**
  String get maskedPrivacy;

  /// No description provided for @photoProofApproval.
  ///
  /// In en, this message translates to:
  /// **'Photo proof · needs support approval'**
  String get photoProofApproval;

  /// No description provided for @avgReplyTwoMin.
  ///
  /// In en, this message translates to:
  /// **'Average reply under 2 minutes'**
  String get avgReplyTwoMin;

  /// No description provided for @maskedCallsSoon.
  ///
  /// In en, this message translates to:
  /// **'Calls connect through a masked number ({number}). Coming soon.'**
  String maskedCallsSoon(String number);

  /// No description provided for @openSupportFromProfile.
  ///
  /// In en, this message translates to:
  /// **'Open Help & support from your profile'**
  String get openSupportFromProfile;

  /// No description provided for @confirmDelivery.
  ///
  /// In en, this message translates to:
  /// **'CONFIRM DELIVERY'**
  String get confirmDelivery;

  /// No description provided for @confirming.
  ///
  /// In en, this message translates to:
  /// **'CONFIRMING…'**
  String get confirming;

  /// No description provided for @greetingName.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}'**
  String greetingName(String greeting, String name);

  /// No description provided for @hubRadiusKm.
  ///
  /// In en, this message translates to:
  /// **'{hub} · {km} km'**
  String hubRadiusKm(String hub, num km);

  /// No description provided for @orderMeta.
  ///
  /// In en, this message translates to:
  /// **'{distance} km · {eta} min · {crates}'**
  String orderMeta(String distance, num eta, String crates);

  /// No description provided for @orderMetaNoEta.
  ///
  /// In en, this message translates to:
  /// **'{distance} km · {crates}'**
  String orderMetaNoEta(String distance, String crates);

  /// No description provided for @myZone.
  ///
  /// In en, this message translates to:
  /// **'MY ZONE'**
  String get myZone;

  /// No description provided for @loadingShort.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loadingShort;

  /// No description provided for @noHubAssigned.
  ///
  /// In en, this message translates to:
  /// **'No hub assigned'**
  String get noHubAssigned;

  /// No description provided for @yourHub.
  ///
  /// In en, this message translates to:
  /// **'Your hub'**
  String get yourHub;

  /// No description provided for @zoneExplain.
  ///
  /// In en, this message translates to:
  /// **'Orders are offered only inside your radius. A bigger radius means more orders but longer trips.'**
  String get zoneExplain;

  /// No description provided for @cityHubChange.
  ///
  /// In en, this message translates to:
  /// **'{city} · Change city / hub'**
  String cityHubChange(String city);

  /// No description provided for @deliveryRadius.
  ///
  /// In en, this message translates to:
  /// **'Delivery radius'**
  String get deliveryRadius;

  /// No description provided for @kmValue.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String kmValue(num km);

  /// No description provided for @serviceRadius.
  ///
  /// In en, this message translates to:
  /// **'{km} km service radius'**
  String serviceRadius(num km);

  /// No description provided for @recommendedRadius.
  ///
  /// In en, this message translates to:
  /// **'Recommended for this hub: {km} km.'**
  String recommendedRadius(num km);

  /// No description provided for @pickDistance.
  ///
  /// In en, this message translates to:
  /// **'Pick the distance you’re comfortable riding.'**
  String get pickDistance;

  /// No description provided for @areasCovered.
  ///
  /// In en, this message translates to:
  /// **'Areas covered'**
  String get areasCovered;

  /// No description provided for @areasUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Area list not available for this hub yet'**
  String get areasUnavailable;

  /// No description provided for @saveRadius.
  ///
  /// In en, this message translates to:
  /// **'SAVE RADIUS'**
  String get saveRadius;

  /// No description provided for @radiusSetTo.
  ///
  /// In en, this message translates to:
  /// **'Delivery radius set to {km} km'**
  String radiusSetTo(num km);

  /// No description provided for @zoneRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Zone refreshed'**
  String get zoneRefreshed;

  /// No description provided for @errLoadZone.
  ///
  /// In en, this message translates to:
  /// **'Could not load your zone'**
  String get errLoadZone;

  /// No description provided for @errSaveRadius.
  ///
  /// In en, this message translates to:
  /// **'Could not save the radius'**
  String get errSaveRadius;

  /// No description provided for @changeCityHub.
  ///
  /// In en, this message translates to:
  /// **'Change city or request a different hub'**
  String get changeCityHub;

  /// No description provided for @changeCityTitle.
  ///
  /// In en, this message translates to:
  /// **'Change city or hub'**
  String get changeCityTitle;

  /// No description provided for @chooseCity.
  ///
  /// In en, this message translates to:
  /// **'Choose your delivery city'**
  String get chooseCity;

  /// No description provided for @currentCity.
  ///
  /// In en, this message translates to:
  /// **'Current city: {city}'**
  String currentCity(String city);

  /// No description provided for @loadingCities.
  ///
  /// In en, this message translates to:
  /// **'Loading cities…'**
  String get loadingCities;

  /// No description provided for @deliveryHub.
  ///
  /// In en, this message translates to:
  /// **'Delivery hub'**
  String get deliveryHub;

  /// No description provided for @thisCity.
  ///
  /// In en, this message translates to:
  /// **'This city'**
  String get thisCity;

  /// No description provided for @hubToConfirm.
  ///
  /// In en, this message translates to:
  /// **'{city} · hub to be confirmed'**
  String hubToConfirm(String city);

  /// No description provided for @changeHubNote.
  ///
  /// In en, this message translates to:
  /// **'Changing your hub or city? Support will confirm coverage before the change takes effect.'**
  String get changeHubNote;

  /// No description provided for @keepZoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep your current zone active'**
  String get keepZoneTitle;

  /// No description provided for @keepZoneNote.
  ///
  /// In en, this message translates to:
  /// **'Your current {city} zone stays unchanged until support confirms the move.'**
  String keepZoneNote(String city);

  /// No description provided for @sendRequestSupport.
  ///
  /// In en, this message translates to:
  /// **'SEND REQUEST TO SUPPORT'**
  String get sendRequestSupport;

  /// No description provided for @sending.
  ///
  /// In en, this message translates to:
  /// **'SENDING…'**
  String get sending;

  /// No description provided for @keepCurrentLocation.
  ///
  /// In en, this message translates to:
  /// **'Keep my current location'**
  String get keepCurrentLocation;

  /// No description provided for @chooseCityToast.
  ///
  /// In en, this message translates to:
  /// **'Choose a city'**
  String get chooseCityToast;

  /// No description provided for @requestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent. Support will confirm the change.'**
  String get requestSent;

  /// No description provided for @errLoadCities.
  ///
  /// In en, this message translates to:
  /// **'Could not load cities'**
  String get errLoadCities;

  /// No description provided for @errSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Could not send the request'**
  String get errSendRequest;

  /// No description provided for @zoneRowSub.
  ///
  /// In en, this message translates to:
  /// **'{city} · {hub} · {km} km'**
  String zoneRowSub(String city, String hub, num km);

  /// No description provided for @apiServer.
  ///
  /// In en, this message translates to:
  /// **'API server'**
  String get apiServer;

  /// No description provided for @rangeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get rangeToday;

  /// No description provided for @rangeWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get rangeWeek;

  /// No description provided for @rangeMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get rangeMonth;

  /// No description provided for @rangeAll.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get rangeAll;

  /// No description provided for @tabActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get tabActive;

  /// No description provided for @tabUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get tabUpcoming;

  /// No description provided for @tabCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get tabCompleted;

  /// No description provided for @newOrderNearby.
  ///
  /// In en, this message translates to:
  /// **'New order nearby: #{code}'**
  String newOrderNearby(String code);

  /// No description provided for @errGoOnline.
  ///
  /// In en, this message translates to:
  /// **'Could not go online'**
  String get errGoOnline;

  /// No description provided for @keepItFreshPre.
  ///
  /// In en, this message translates to:
  /// **'Let’s keep it '**
  String get keepItFreshPre;

  /// No description provided for @keepItFreshAccent.
  ///
  /// In en, this message translates to:
  /// **'fresh.'**
  String get keepItFreshAccent;

  /// No description provided for @loadingYourOrders.
  ///
  /// In en, this message translates to:
  /// **'Loading your orders…'**
  String get loadingYourOrders;

  /// No description provided for @activeOrderCount.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{{count} active order} other{{count} active orders}}'**
  String activeOrderCount(num count);

  /// No description provided for @noActiveOrders.
  ///
  /// In en, this message translates to:
  /// **'No active orders right now'**
  String get noActiveOrders;

  /// No description provided for @stayOnlineZone.
  ///
  /// In en, this message translates to:
  /// **'Stay online inside your zone. New orders appear here the moment the hub assigns them.'**
  String get stayOnlineZone;

  /// No description provided for @youreOffline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline.'**
  String get youreOffline;

  /// No description provided for @goOnlineReceive.
  ///
  /// In en, this message translates to:
  /// **' Go online to receive new orders.'**
  String get goOnlineReceive;

  /// No description provided for @ordersStillOpen.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{{count} order still open} other{{count} orders still open}}'**
  String ordersStillOpen(num count);

  /// No description provided for @goOnlineKeepWorking.
  ///
  /// In en, this message translates to:
  /// **'Go online to keep working on your open orders.'**
  String get goOnlineKeepWorking;

  /// No description provided for @goOnlineBtn.
  ///
  /// In en, this message translates to:
  /// **'GO ONLINE'**
  String get goOnlineBtn;

  /// No description provided for @myZoneBtn.
  ///
  /// In en, this message translates to:
  /// **'MY ZONE'**
  String get myZoneBtn;

  /// No description provided for @nextInQueue.
  ///
  /// In en, this message translates to:
  /// **'Next in your queue'**
  String get nextInQueue;

  /// No description provided for @scheduledNote.
  ///
  /// In en, this message translates to:
  /// **'Scheduled orders show up here before they start.'**
  String get scheduledNote;

  /// No description provided for @nothingScheduled.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled yet'**
  String get nothingScheduled;

  /// No description provided for @bookedForLater.
  ///
  /// In en, this message translates to:
  /// **'Orders booked for later in the day will appear here.'**
  String get bookedForLater;

  /// No description provided for @searchOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Search order or customer'**
  String get searchOrderHint;

  /// No description provided for @noSearchMatch.
  ///
  /// In en, this message translates to:
  /// **'No orders match your search.'**
  String get noSearchMatch;

  /// No description provided for @noCompletedPeriod.
  ///
  /// In en, this message translates to:
  /// **'No completed orders in this period yet.'**
  String get noCompletedPeriod;

  /// No description provided for @orderCodeCustomer.
  ///
  /// In en, this message translates to:
  /// **'#{code} · {name}'**
  String orderCodeCustomer(String code, String name);

  /// No description provided for @deliveredAtLine.
  ///
  /// In en, this message translates to:
  /// **'Delivered {date} · {km} km'**
  String deliveredAtLine(String date, String km);

  /// No description provided for @scheduledLine.
  ///
  /// In en, this message translates to:
  /// **'Scheduled · {date}'**
  String scheduledLine(String date);

  /// No description provided for @assignedLine.
  ///
  /// In en, this message translates to:
  /// **'Assigned {date} · {crates}'**
  String assignedLine(String date, String crates);

  /// No description provided for @newAcceptIt.
  ///
  /// In en, this message translates to:
  /// **'New · accept it'**
  String get newAcceptIt;

  /// No description provided for @pickupPoint.
  ///
  /// In en, this message translates to:
  /// **'Pickup point'**
  String get pickupPoint;

  /// No description provided for @distanceEta.
  ///
  /// In en, this message translates to:
  /// **'{distance} km · {eta} min'**
  String distanceEta(String distance, num eta);

  /// No description provided for @distanceOnly.
  ///
  /// In en, this message translates to:
  /// **'{distance} km'**
  String distanceOnly(String distance);

  /// No description provided for @viewAccept.
  ///
  /// In en, this message translates to:
  /// **'VIEW & ACCEPT'**
  String get viewAccept;

  /// No description provided for @continueOrder.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE ORDER'**
  String get continueOrder;

  /// No description provided for @viewOrderBtn.
  ///
  /// In en, this message translates to:
  /// **'VIEW ORDER'**
  String get viewOrderBtn;

  /// No description provided for @odTitle.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get odTitle;

  /// No description provided for @orderUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Order unavailable'**
  String get orderUnavailable;

  /// No description provided for @retryBtn.
  ///
  /// In en, this message translates to:
  /// **'RETRY'**
  String get retryBtn;

  /// No description provided for @stepAssignedSub.
  ///
  /// In en, this message translates to:
  /// **'Accept to lock it in'**
  String get stepAssignedSub;

  /// No description provided for @stepAcceptedSub.
  ///
  /// In en, this message translates to:
  /// **'Head to the hub'**
  String get stepAcceptedSub;

  /// No description provided for @stepPickedSub.
  ///
  /// In en, this message translates to:
  /// **'Scan every crate’s QR at the hub'**
  String get stepPickedSub;

  /// No description provided for @stepArrivedSub.
  ///
  /// In en, this message translates to:
  /// **'Swipe when you arrive'**
  String get stepArrivedSub;

  /// No description provided for @stepDeliveredSub.
  ///
  /// In en, this message translates to:
  /// **'Seller confirms with the handover code'**
  String get stepDeliveredSub;

  /// No description provided for @stepPickedAt.
  ///
  /// In en, this message translates to:
  /// **'{time} · {crates}'**
  String stepPickedAt(String time, String crates);

  /// No description provided for @odAccepting.
  ///
  /// In en, this message translates to:
  /// **'ACCEPTING…'**
  String get odAccepting;

  /// No description provided for @odAcceptOrder.
  ///
  /// In en, this message translates to:
  /// **'ACCEPT ORDER'**
  String get odAcceptOrder;

  /// No description provided for @odScanPickup.
  ///
  /// In en, this message translates to:
  /// **'SCAN PICKUP QR'**
  String get odScanPickup;

  /// No description provided for @odContinueTrip.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE TRIP'**
  String get odContinueTrip;

  /// No description provided for @odHandOver.
  ///
  /// In en, this message translates to:
  /// **'HAND OVER ORDER'**
  String get odHandOver;

  /// No description provided for @odBackToOrders.
  ///
  /// In en, this message translates to:
  /// **'BACK TO ORDERS'**
  String get odBackToOrders;

  /// No description provided for @errAcceptOrder.
  ///
  /// In en, this message translates to:
  /// **'Could not accept the order'**
  String get errAcceptOrder;

  /// No description provided for @orderAccepted.
  ///
  /// In en, this message translates to:
  /// **'Order accepted. Head to the hub.'**
  String get orderAccepted;

  /// No description provided for @declineTitle.
  ///
  /// In en, this message translates to:
  /// **'Decline this order?'**
  String get declineTitle;

  /// No description provided for @declineBody.
  ///
  /// In en, this message translates to:
  /// **'Choose a reason. The order will be hidden from your list for this session.'**
  String get declineBody;

  /// No description provided for @declineTooFar.
  ///
  /// In en, this message translates to:
  /// **'Too far'**
  String get declineTooFar;

  /// No description provided for @declineVehicle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle issue'**
  String get declineVehicle;

  /// No description provided for @declineUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not available now'**
  String get declineUnavailable;

  /// No description provided for @declineOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get declineOther;

  /// No description provided for @declineOrderBtn.
  ///
  /// In en, this message translates to:
  /// **'DECLINE ORDER'**
  String get declineOrderBtn;

  /// No description provided for @orderDeclined.
  ///
  /// In en, this message translates to:
  /// **'Order declined'**
  String get orderDeclined;

  /// No description provided for @errOpenMaps.
  ///
  /// In en, this message translates to:
  /// **'Could not open Maps'**
  String get errOpenMaps;

  /// No description provided for @handoverOtp.
  ///
  /// In en, this message translates to:
  /// **'Handover OTP'**
  String get handoverOtp;

  /// No description provided for @etaNa.
  ///
  /// In en, this message translates to:
  /// **'ETA n/a'**
  String get etaNa;

  /// No description provided for @distanceEtaNa.
  ///
  /// In en, this message translates to:
  /// **'{distance} km · ETA n/a'**
  String distanceEtaNa(String distance);

  /// No description provided for @navigateBtn.
  ///
  /// In en, this message translates to:
  /// **'NAVIGATE'**
  String get navigateBtn;

  /// No description provided for @orderUpper.
  ///
  /// In en, this message translates to:
  /// **'ORDER'**
  String get orderUpper;

  /// No description provided for @youEarn.
  ///
  /// In en, this message translates to:
  /// **'You earn'**
  String get youEarn;

  /// No description provided for @customerNotePrefix.
  ///
  /// In en, this message translates to:
  /// **'Customer note: '**
  String get customerNotePrefix;

  /// No description provided for @noInstructions.
  ///
  /// In en, this message translates to:
  /// **'No special instructions.'**
  String get noInstructions;

  /// No description provided for @orderDetailsUpper.
  ///
  /// In en, this message translates to:
  /// **'ORDER DETAILS'**
  String get orderDetailsUpper;

  /// No description provided for @detailsCratesWeight.
  ///
  /// In en, this message translates to:
  /// **'Crates: {count} · Total weight: {weight} kg'**
  String detailsCratesWeight(num count, String weight);

  /// No description provided for @detailsPay.
  ///
  /// In en, this message translates to:
  /// **'Pay: base {base} + distance {distance} + tip {tip}'**
  String detailsPay(String base, String distance, String tip);

  /// No description provided for @detailsPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup: {name}'**
  String detailsPickup(String name);

  /// No description provided for @rejectBtn.
  ///
  /// In en, this message translates to:
  /// **'REJECT'**
  String get rejectBtn;

  /// No description provided for @reportProblem.
  ///
  /// In en, this message translates to:
  /// **'Report a problem with this order'**
  String get reportProblem;

  /// No description provided for @scanPickupQr.
  ///
  /// In en, this message translates to:
  /// **'Scan pickup QR'**
  String get scanPickupQr;

  /// No description provided for @errLoadCrates.
  ///
  /// In en, this message translates to:
  /// **'Could not load crates'**
  String get errLoadCrates;

  /// No description provided for @crateVerifiedToast.
  ///
  /// In en, this message translates to:
  /// **'Crate {position} of {total} verified · {label}'**
  String crateVerifiedToast(num position, num total, String label);

  /// No description provided for @errVerifyCrate.
  ///
  /// In en, this message translates to:
  /// **'Could not verify this crate'**
  String get errVerifyCrate;

  /// No description provided for @errCodeSuffix.
  ///
  /// In en, this message translates to:
  /// **'{message} ({code})'**
  String errCodeSuffix(String message, String code);

  /// No description provided for @allCratesScanned.
  ///
  /// In en, this message translates to:
  /// **'All crates are scanned'**
  String get allCratesScanned;

  /// No description provided for @pickupConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Pickup confirmed. Trip started.'**
  String get pickupConfirmed;

  /// No description provided for @errConfirmPickup.
  ///
  /// In en, this message translates to:
  /// **'Could not confirm pickup'**
  String get errConfirmPickup;

  /// No description provided for @allCratesVerified.
  ///
  /// In en, this message translates to:
  /// **'All crates verified'**
  String get allCratesVerified;

  /// No description provided for @pointAtQr.
  ///
  /// In en, this message translates to:
  /// **'Point at the QR label on each crate'**
  String get pointAtQr;

  /// No description provided for @qrVerified.
  ///
  /// In en, this message translates to:
  /// **'QR verified'**
  String get qrVerified;

  /// No description provided for @scanningCrates.
  ///
  /// In en, this message translates to:
  /// **'Scanning crates'**
  String get scanningCrates;

  /// No description provided for @orderMatched.
  ///
  /// In en, this message translates to:
  /// **'#{code} matched'**
  String orderMatched(String code);

  /// No description provided for @noCratesFound.
  ///
  /// In en, this message translates to:
  /// **'No crates found for this order.'**
  String get noCratesFound;

  /// No description provided for @crateOf.
  ///
  /// In en, this message translates to:
  /// **'Crate {position} of {total}'**
  String crateOf(num position, num total);

  /// No description provided for @crateMeta.
  ///
  /// In en, this message translates to:
  /// **'{label} · {weight} kg · {state}'**
  String crateMeta(String label, String weight, String state);

  /// No description provided for @crateVerified.
  ///
  /// In en, this message translates to:
  /// **'verified'**
  String get crateVerified;

  /// No description provided for @crateScanNext.
  ///
  /// In en, this message translates to:
  /// **'scan next'**
  String get crateScanNext;

  /// No description provided for @crateNotScanned.
  ///
  /// In en, this message translates to:
  /// **'not scanned'**
  String get crateNotScanned;

  /// No description provided for @damagedCrateWarning.
  ///
  /// In en, this message translates to:
  /// **'Seal broken or crate damaged? Don\'t pick it up — report it to the hub first.'**
  String get damagedCrateWarning;

  /// No description provided for @pleaseWait.
  ///
  /// In en, this message translates to:
  /// **'PLEASE WAIT...'**
  String get pleaseWait;

  /// No description provided for @confirmPickupStartTrip.
  ///
  /// In en, this message translates to:
  /// **'CONFIRM PICKUP & START TRIP'**
  String get confirmPickupStartTrip;

  /// No description provided for @scanMoreCrates.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{SCAN {count} MORE CRATE} other{SCAN {count} MORE CRATES}}'**
  String scanMoreCrates(num count);

  /// No description provided for @enterCrateCodeManually.
  ///
  /// In en, this message translates to:
  /// **'Enter crate code manually'**
  String get enterCrateCodeManually;

  /// No description provided for @enterCrateCode.
  ///
  /// In en, this message translates to:
  /// **'Enter crate code'**
  String get enterCrateCode;

  /// No description provided for @typeCodeUnderQr.
  ///
  /// In en, this message translates to:
  /// **'Type the code printed under the QR label.'**
  String get typeCodeUnderQr;

  /// No description provided for @verifyCrate.
  ///
  /// In en, this message translates to:
  /// **'VERIFY CRATE'**
  String get verifyCrate;

  /// No description provided for @checking.
  ///
  /// In en, this message translates to:
  /// **'CHECKING…'**
  String get checking;

  /// No description provided for @enterCrateCodeToast.
  ///
  /// In en, this message translates to:
  /// **'Enter the crate code'**
  String get enterCrateCodeToast;

  /// No description provided for @supportGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hi {name}, how can we help?'**
  String supportGreeting(String name);

  /// No description provided for @searchSupportHint.
  ///
  /// In en, this message translates to:
  /// **'Search: payout, OTP, insurance'**
  String get searchSupportHint;

  /// No description provided for @chatLabel.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chatLabel;

  /// No description provided for @callLabel.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callLabel;

  /// No description provided for @sosLabel.
  ///
  /// In en, this message translates to:
  /// **'SOS'**
  String get sosLabel;

  /// No description provided for @brandName.
  ///
  /// In en, this message translates to:
  /// **'VP NEXUES'**
  String get brandName;

  /// No description provided for @ind.
  ///
  /// In en, this message translates to:
  /// **'IND'**
  String get ind;

  /// No description provided for @dash.
  ///
  /// In en, this message translates to:
  /// **'–'**
  String get dash;

  /// No description provided for @ellipsis.
  ///
  /// In en, this message translates to:
  /// **'…'**
  String get ellipsis;

  /// No description provided for @apiBaseHint.
  ///
  /// In en, this message translates to:
  /// **'http://192.168.1.1:4000'**
  String get apiBaseHint;

  /// No description provided for @scanCodeHint.
  ///
  /// In en, this message translates to:
  /// **'VPN-CRATE-1234'**
  String get scanCodeHint;

  /// No description provided for @utrLabel.
  ///
  /// In en, this message translates to:
  /// **'UTR'**
  String get utrLabel;

  /// No description provided for @panNumber.
  ///
  /// In en, this message translates to:
  /// **'PAN'**
  String get panNumber;

  /// No description provided for @rupee.
  ///
  /// In en, this message translates to:
  /// **'₹'**
  String get rupee;

  /// No description provided for @chatSub.
  ///
  /// In en, this message translates to:
  /// **'Reply in ~2 min'**
  String get chatSub;

  /// No description provided for @callSub.
  ///
  /// In en, this message translates to:
  /// **'24 x 7 partner line'**
  String get callSub;

  /// No description provided for @sosSub.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get sosSub;

  /// No description provided for @helplineSoon.
  ///
  /// In en, this message translates to:
  /// **'The partner helpline number will appear here once it\'s set up'**
  String get helplineSoon;

  /// No description provided for @problemWithOrder.
  ///
  /// In en, this message translates to:
  /// **'Problem with #{code}?'**
  String problemWithOrder(String code);

  /// No description provided for @issueUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Customer unreachable'**
  String get issueUnreachable;

  /// No description provided for @issueWrongAddress.
  ///
  /// In en, this message translates to:
  /// **'Wrong address'**
  String get issueWrongAddress;

  /// No description provided for @issueDamaged.
  ///
  /// In en, this message translates to:
  /// **'Items damaged'**
  String get issueDamaged;

  /// No description provided for @issueHubDelay.
  ///
  /// In en, this message translates to:
  /// **'Hub delay'**
  String get issueHubDelay;

  /// No description provided for @noActiveOrder.
  ///
  /// In en, this message translates to:
  /// **'No active order'**
  String get noActiveOrder;

  /// No description provided for @supportNoOrderBody.
  ///
  /// In en, this message translates to:
  /// **'Problems with a delivery can be reported from the order itself. For anything else, start a chat.'**
  String get supportNoOrderBody;

  /// No description provided for @startChat.
  ///
  /// In en, this message translates to:
  /// **'START A CHAT'**
  String get startChat;

  /// No description provided for @popularTopics.
  ///
  /// In en, this message translates to:
  /// **'POPULAR TOPICS'**
  String get popularTopics;

  /// No description provided for @noTopicsMatch.
  ///
  /// In en, this message translates to:
  /// **'No topics match \"{query}\".'**
  String noTopicsMatch(String query);

  /// No description provided for @supportReported.
  ///
  /// In en, this message translates to:
  /// **'Reported. Support will reply in the chat.'**
  String get supportReported;

  /// No description provided for @errReport.
  ///
  /// In en, this message translates to:
  /// **'Could not report that'**
  String get errReport;

  /// No description provided for @faqPaidQ.
  ///
  /// In en, this message translates to:
  /// **'When do I get paid?'**
  String get faqPaidQ;

  /// No description provided for @faqPaidA.
  ///
  /// In en, this message translates to:
  /// **'Earnings from Monday to Sunday are paid every Monday by 6 PM. Need it sooner? Use Instant payout from the Earnings tab.'**
  String get faqPaidA;

  /// No description provided for @faqDocQ.
  ///
  /// In en, this message translates to:
  /// **'Why is my document still in review?'**
  String get faqDocQ;

  /// No description provided for @faqDocA.
  ///
  /// In en, this message translates to:
  /// **'Reviews take 2-24 hours. You\'ll get a notification as each document is approved.'**
  String get faqDocA;

  /// No description provided for @faqCodeQ.
  ///
  /// In en, this message translates to:
  /// **'Customer has no delivery code'**
  String get faqCodeQ;

  /// No description provided for @faqCodeA.
  ///
  /// In en, this message translates to:
  /// **'Ask them to open the order in their app or check SMS. If it still fails, tap \"Contact support\" on the hand-over screen.'**
  String get faqCodeA;

  /// No description provided for @faqZoneQ.
  ///
  /// In en, this message translates to:
  /// **'Changing my delivery zone'**
  String get faqZoneQ;

  /// No description provided for @faqZoneA.
  ///
  /// In en, this message translates to:
  /// **'Open Settings → City, hub & delivery radius. Radius changes apply at once; city or hub changes are confirmed by support.'**
  String get faqZoneA;

  /// No description provided for @faqCoverQ.
  ///
  /// In en, this message translates to:
  /// **'What does accident cover include?'**
  String get faqCoverQ;

  /// No description provided for @faqCoverA.
  ///
  /// In en, this message translates to:
  /// **'You are covered while online and on an active order. Use Safety & SOS to reach the safety team.'**
  String get faqCoverA;

  /// No description provided for @supportChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Support chat'**
  String get supportChatTitle;

  /// No description provided for @agentsReplySoon.
  ///
  /// In en, this message translates to:
  /// **'AGENTS USUALLY REPLY WITHIN A FEW MINUTES'**
  String get agentsReplySoon;

  /// No description provided for @startConversation.
  ///
  /// In en, this message translates to:
  /// **'START A CONVERSATION'**
  String get startConversation;

  /// No description provided for @typeYourMessage.
  ///
  /// In en, this message translates to:
  /// **'Type your message.'**
  String get typeYourMessage;

  /// No description provided for @sendBtn.
  ///
  /// In en, this message translates to:
  /// **'SEND'**
  String get sendBtn;

  /// No description provided for @verificationBtn.
  ///
  /// In en, this message translates to:
  /// **'Verification'**
  String get verificationBtn;

  /// No description provided for @payoutsBtn.
  ///
  /// In en, this message translates to:
  /// **'Payouts'**
  String get payoutsBtn;

  /// No description provided for @chatNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'I need help with {topic}.'**
  String chatNeedHelp(String topic);

  /// No description provided for @errLoadConversation.
  ///
  /// In en, this message translates to:
  /// **'Could not load the conversation'**
  String get errLoadConversation;

  /// No description provided for @errSendMessage.
  ///
  /// In en, this message translates to:
  /// **'Could not send the message'**
  String get errSendMessage;

  /// No description provided for @supportBotGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hi {name}. Tell us what you need help with — a delivery, a payout or your documents — and a support agent will reply here.'**
  String supportBotGreeting(String name);

  /// No description provided for @generalHelp.
  ///
  /// In en, this message translates to:
  /// **'General help'**
  String get generalHelp;

  /// No description provided for @earningsTitle.
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get earningsTitle;

  /// No description provided for @periodToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get periodToday;

  /// No description provided for @periodYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get periodYesterday;

  /// No description provided for @periodWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get periodWeekly;

  /// No description provided for @periodMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get periodMonthly;

  /// No description provided for @periodYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get periodYearly;

  /// No description provided for @tagToday.
  ///
  /// In en, this message translates to:
  /// **'TODAY · {date}'**
  String tagToday(String date);

  /// No description provided for @tagYesterday.
  ///
  /// In en, this message translates to:
  /// **'YESTERDAY · {date}'**
  String tagYesterday(String date);

  /// No description provided for @tagThisWeek.
  ///
  /// In en, this message translates to:
  /// **'THIS WEEK'**
  String get tagThisWeek;

  /// No description provided for @tagMonthYear.
  ///
  /// In en, this message translates to:
  /// **'{date}'**
  String tagMonthYear(String date);

  /// No description provided for @tagYear.
  ///
  /// In en, this message translates to:
  /// **'YEAR {year}'**
  String tagYear(num year);

  /// No description provided for @chartToday.
  ///
  /// In en, this message translates to:
  /// **'Today by hour'**
  String get chartToday;

  /// No description provided for @chartYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday by hour'**
  String get chartYesterday;

  /// No description provided for @chartWeek.
  ///
  /// In en, this message translates to:
  /// **'This week by hour'**
  String get chartWeek;

  /// No description provided for @chartMonth.
  ///
  /// In en, this message translates to:
  /// **'This month by hour'**
  String get chartMonth;

  /// No description provided for @chartYear.
  ///
  /// In en, this message translates to:
  /// **'This year by hour'**
  String get chartYear;

  /// No description provided for @updating.
  ///
  /// In en, this message translates to:
  /// **'Updating…'**
  String get updating;

  /// No description provided for @deliveriesAfterDeductions.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{{count} delivery · after deductions} other{{count} deliveries · after deductions}}'**
  String deliveriesAfterDeductions(num count);

  /// No description provided for @statAvgDelivery.
  ///
  /// In en, this message translates to:
  /// **'Avg. / delivery'**
  String get statAvgDelivery;

  /// No description provided for @statWithdrawable.
  ///
  /// In en, this message translates to:
  /// **'Withdrawable'**
  String get statWithdrawable;

  /// No description provided for @timeRange.
  ///
  /// In en, this message translates to:
  /// **'7 AM – 9 PM'**
  String get timeRange;

  /// No description provided for @everyRupeeExplained.
  ///
  /// In en, this message translates to:
  /// **'Every rupee, explained'**
  String get everyRupeeExplained;

  /// No description provided for @payDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery pay'**
  String get payDelivery;

  /// No description provided for @payDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance pay'**
  String get payDistance;

  /// No description provided for @payTips.
  ///
  /// In en, this message translates to:
  /// **'Tips & bonuses'**
  String get payTips;

  /// No description provided for @nextPayout.
  ///
  /// In en, this message translates to:
  /// **'Next weekly payout · {date}'**
  String nextPayout(String date);

  /// No description provided for @weekdayMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get weekdayMonday;

  /// No description provided for @withdrawNow.
  ///
  /// In en, this message translates to:
  /// **'Withdraw now'**
  String get withdrawNow;

  /// No description provided for @instantPayout.
  ///
  /// In en, this message translates to:
  /// **'Instant payout'**
  String get instantPayout;

  /// No description provided for @payoutBlurb.
  ///
  /// In en, this message translates to:
  /// **'Money reaches your verified account in minutes.'**
  String get payoutBlurb;

  /// No description provided for @amountRupees.
  ///
  /// In en, this message translates to:
  /// **'Amount (₹)'**
  String get amountRupees;

  /// No description provided for @availableFeeLine.
  ///
  /// In en, this message translates to:
  /// **'Available: {amount} · ₹10 instant fee · minimum ₹100'**
  String availableFeeLine(String amount);

  /// No description provided for @withdrawing.
  ///
  /// In en, this message translates to:
  /// **'WITHDRAWING…'**
  String get withdrawing;

  /// No description provided for @withdrawBtn.
  ///
  /// In en, this message translates to:
  /// **'WITHDRAW'**
  String get withdrawBtn;

  /// No description provided for @instantPayoutRequested.
  ///
  /// In en, this message translates to:
  /// **'Instant payout requested'**
  String get instantPayoutRequested;

  /// No description provided for @minWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Minimum withdrawal is ₹100'**
  String get minWithdrawal;

  /// No description provided for @errStartPayout.
  ///
  /// In en, this message translates to:
  /// **'Could not start the payout'**
  String get errStartPayout;

  /// No description provided for @statusNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get statusNotStarted;

  /// No description provided for @statusInReview.
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get statusInReview;

  /// No description provided for @statusVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get statusVerified;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get statusOpen;

  /// No description provided for @statusResolved.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get statusResolved;

  /// No description provided for @statusClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get statusClosed;

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// No description provided for @statusSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get statusSuspended;

  /// No description provided for @statusDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get statusDeactivated;

  /// No description provided for @statusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get statusPaid;

  /// No description provided for @statusProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get statusProcessing;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get statusFailed;

  /// No description provided for @statusInstant.
  ///
  /// In en, this message translates to:
  /// **'Instant'**
  String get statusInstant;

  /// No description provided for @statusWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get statusWeekly;

  /// No description provided for @docAadhaar.
  ///
  /// In en, this message translates to:
  /// **'Aadhaar card'**
  String get docAadhaar;

  /// No description provided for @docPan.
  ///
  /// In en, this message translates to:
  /// **'PAN card'**
  String get docPan;

  /// No description provided for @docDrivingLicence.
  ///
  /// In en, this message translates to:
  /// **'Driving licence'**
  String get docDrivingLicence;

  /// No description provided for @docVehicleRc.
  ///
  /// In en, this message translates to:
  /// **'Vehicle RC'**
  String get docVehicleRc;

  /// No description provided for @docVehicleInsurance.
  ///
  /// In en, this message translates to:
  /// **'Vehicle insurance'**
  String get docVehicleInsurance;

  /// No description provided for @docPucc.
  ///
  /// In en, this message translates to:
  /// **'Pollution certificate'**
  String get docPucc;

  /// No description provided for @docPoliceVerification.
  ///
  /// In en, this message translates to:
  /// **'Police verification'**
  String get docPoliceVerification;

  /// No description provided for @docSelfie.
  ///
  /// In en, this message translates to:
  /// **'Selfie'**
  String get docSelfie;

  /// No description provided for @vehicleMotorbike.
  ///
  /// In en, this message translates to:
  /// **'Motorbike'**
  String get vehicleMotorbike;

  /// No description provided for @vehicleScooter.
  ///
  /// In en, this message translates to:
  /// **'Scooter'**
  String get vehicleScooter;

  /// No description provided for @vehicleElectricScooter.
  ///
  /// In en, this message translates to:
  /// **'Electric scooter'**
  String get vehicleElectricScooter;

  /// No description provided for @vehicleBicycle.
  ///
  /// In en, this message translates to:
  /// **'Bicycle'**
  String get vehicleBicycle;

  /// No description provided for @ledgerDeliveryBase.
  ///
  /// In en, this message translates to:
  /// **'Delivery pay'**
  String get ledgerDeliveryBase;

  /// No description provided for @ledgerDeliveryDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance pay'**
  String get ledgerDeliveryDistance;

  /// No description provided for @ledgerTip.
  ///
  /// In en, this message translates to:
  /// **'Customer tip'**
  String get ledgerTip;

  /// No description provided for @ledgerBonus.
  ///
  /// In en, this message translates to:
  /// **'Bonus'**
  String get ledgerBonus;

  /// No description provided for @ledgerIncentive.
  ///
  /// In en, this message translates to:
  /// **'Incentive'**
  String get ledgerIncentive;

  /// No description provided for @ledgerDeduction.
  ///
  /// In en, this message translates to:
  /// **'Deduction'**
  String get ledgerDeduction;

  /// No description provided for @ledgerAdjustment.
  ///
  /// In en, this message translates to:
  /// **'Adjustment'**
  String get ledgerAdjustment;

  /// No description provided for @ledgerPayout.
  ///
  /// In en, this message translates to:
  /// **'Payout'**
  String get ledgerPayout;

  /// No description provided for @ledgerPayoutFee.
  ///
  /// In en, this message translates to:
  /// **'Payout fee'**
  String get ledgerPayoutFee;

  /// No description provided for @langEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langEnglish;

  /// No description provided for @langTamil.
  ///
  /// In en, this message translates to:
  /// **'Tamil'**
  String get langTamil;

  /// No description provided for @langSinhala.
  ///
  /// In en, this message translates to:
  /// **'Sinhala'**
  String get langSinhala;

  /// No description provided for @langHindi.
  ///
  /// In en, this message translates to:
  /// **'Hindi'**
  String get langHindi;

  /// No description provided for @langMalayalam.
  ///
  /// In en, this message translates to:
  /// **'Malayalam'**
  String get langMalayalam;

  /// No description provided for @langTelugu.
  ///
  /// In en, this message translates to:
  /// **'Telugu'**
  String get langTelugu;

  /// No description provided for @langKannada.
  ///
  /// In en, this message translates to:
  /// **'Kannada'**
  String get langKannada;

  /// No description provided for @langMalay.
  ///
  /// In en, this message translates to:
  /// **'Malay'**
  String get langMalay;

  /// No description provided for @langMalaySingapore.
  ///
  /// In en, this message translates to:
  /// **'Malay (Singapore)'**
  String get langMalaySingapore;

  /// No description provided for @transactionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactionsTitle;

  /// No description provided for @statementSoon.
  ///
  /// In en, this message translates to:
  /// **'Statement downloads are coming soon'**
  String get statementSoon;

  /// No description provided for @searchTxnHint.
  ///
  /// In en, this message translates to:
  /// **'Search order ID or UTR'**
  String get searchTxnHint;

  /// No description provided for @catAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get catAll;

  /// No description provided for @catEarnings.
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get catEarnings;

  /// No description provided for @catPayouts.
  ///
  /// In en, this message translates to:
  /// **'Payouts'**
  String get catPayouts;

  /// No description provided for @catBonuses.
  ///
  /// In en, this message translates to:
  /// **'Bonuses'**
  String get catBonuses;

  /// No description provided for @catDeductions.
  ///
  /// In en, this message translates to:
  /// **'Deductions'**
  String get catDeductions;

  /// No description provided for @txnInMonth.
  ///
  /// In en, this message translates to:
  /// **'In · {month}'**
  String txnInMonth(String month);

  /// No description provided for @txnPaidOutMonth.
  ///
  /// In en, this message translates to:
  /// **'Paid out · {month}'**
  String txnPaidOutMonth(String month);

  /// No description provided for @txnsSection.
  ///
  /// In en, this message translates to:
  /// **'TRANSACTIONS'**
  String get txnsSection;

  /// No description provided for @noTxnSearch.
  ///
  /// In en, this message translates to:
  /// **'No transactions match your search.'**
  String get noTxnSearch;

  /// No description provided for @noTxns.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet. Earnings appear here after each delivery.'**
  String get noTxns;

  /// No description provided for @downloadStatement.
  ///
  /// In en, this message translates to:
  /// **'DOWNLOAD STATEMENT (PDF)'**
  String get downloadStatement;

  /// No description provided for @errLoadTransactions.
  ///
  /// In en, this message translates to:
  /// **'Could not load transactions'**
  String get errLoadTransactions;

  /// No description provided for @bankPayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Bank payout'**
  String get bankPayoutTitle;

  /// No description provided for @availableToWithdrawLabel.
  ///
  /// In en, this message translates to:
  /// **'Available to withdraw'**
  String get availableToWithdrawLabel;

  /// No description provided for @autoPayoutDate.
  ///
  /// In en, this message translates to:
  /// **'Auto-payout {date}'**
  String autoPayoutDate(String date);

  /// No description provided for @weeklyPayout.
  ///
  /// In en, this message translates to:
  /// **'Weekly payout'**
  String get weeklyPayout;

  /// No description provided for @weeklyPayoutSub.
  ///
  /// In en, this message translates to:
  /// **'Free · lands {day} by 6 PM'**
  String weeklyPayoutSub(String day);

  /// No description provided for @freeBadge.
  ///
  /// In en, this message translates to:
  /// **'●  Free'**
  String get freeBadge;

  /// No description provided for @instantPayoutSub.
  ///
  /// In en, this message translates to:
  /// **'Within 30 min · min ₹100'**
  String get instantPayoutSub;

  /// No description provided for @instantFeeBadge.
  ///
  /// In en, this message translates to:
  /// **'●  ₹10 fee'**
  String get instantFeeBadge;

  /// No description provided for @amountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amountLabel;

  /// No description provided for @allAmount.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allAmount;

  /// No description provided for @checkingPayoutAccount.
  ///
  /// In en, this message translates to:
  /// **'Checking payout account'**
  String get checkingPayoutAccount;

  /// No description provided for @primaryPayoutAccount.
  ///
  /// In en, this message translates to:
  /// **'Primary payout account'**
  String get primaryPayoutAccount;

  /// No description provided for @noPayoutAccount.
  ///
  /// In en, this message translates to:
  /// **'No payout account yet'**
  String get noPayoutAccount;

  /// No description provided for @savedAccountDetails.
  ///
  /// In en, this message translates to:
  /// **'Your saved account details'**
  String get savedAccountDetails;

  /// No description provided for @addOneToGetPaid.
  ///
  /// In en, this message translates to:
  /// **'Add one to get paid'**
  String get addOneToGetPaid;

  /// No description provided for @viewBtn.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get viewBtn;

  /// No description provided for @addBtn.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addBtn;

  /// No description provided for @summaryAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get summaryAmount;

  /// No description provided for @instantFeeFromBalance.
  ///
  /// In en, this message translates to:
  /// **'Instant fee (from balance)'**
  String get instantFeeFromBalance;

  /// No description provided for @payoutFee.
  ///
  /// In en, this message translates to:
  /// **'Payout fee'**
  String get payoutFee;

  /// No description provided for @youReceive.
  ///
  /// In en, this message translates to:
  /// **'You receive'**
  String get youReceive;

  /// No description provided for @errAddPrimary.
  ///
  /// In en, this message translates to:
  /// **'Please add and verify a primary payout account first.'**
  String get errAddPrimary;

  /// No description provided for @errMinInstant.
  ///
  /// In en, this message translates to:
  /// **'Minimum instant payout amount is ₹100.'**
  String get errMinInstant;

  /// No description provided for @errOverBalance.
  ///
  /// In en, this message translates to:
  /// **'Amount cannot be higher than your available balance.'**
  String get errOverBalance;

  /// No description provided for @payoutSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Payout request submitted successfully.'**
  String get payoutSubmitted;

  /// No description provided for @errSubmitPayout.
  ///
  /// In en, this message translates to:
  /// **'Could not submit the payout. Please try again.'**
  String get errSubmitPayout;

  /// No description provided for @transferNow.
  ///
  /// In en, this message translates to:
  /// **'TRANSFER {amount} NOW'**
  String transferNow(String amount);

  /// No description provided for @weeklyPayoutSelected.
  ///
  /// In en, this message translates to:
  /// **'WEEKLY PAYOUT SELECTED'**
  String get weeklyPayoutSelected;

  /// No description provided for @payoutFootnote.
  ///
  /// In en, this message translates to:
  /// **'Payouts go only to your verified primary account.'**
  String get payoutFootnote;

  /// No description provided for @upiLabel.
  ///
  /// In en, this message translates to:
  /// **'UPI'**
  String get upiLabel;

  /// No description provided for @bankWord.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get bankWord;

  /// No description provided for @bankAccount.
  ///
  /// In en, this message translates to:
  /// **'Bank account'**
  String get bankAccount;

  /// No description provided for @primaryPill.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get primaryPill;

  /// No description provided for @verificationPending.
  ///
  /// In en, this message translates to:
  /// **'VERIFICATION PENDING'**
  String get verificationPending;

  /// No description provided for @addPayoutAccountBlurb.
  ///
  /// In en, this message translates to:
  /// **'Add a bank account or UPI ID to receive your weekly and instant payouts.'**
  String get addPayoutAccountBlurb;

  /// No description provided for @addAccountBtn.
  ///
  /// In en, this message translates to:
  /// **'ADD ACCOUNT'**
  String get addAccountBtn;

  /// No description provided for @addedOn.
  ///
  /// In en, this message translates to:
  /// **'added {date}'**
  String addedOn(String date);

  /// No description provided for @primaryWord.
  ///
  /// In en, this message translates to:
  /// **'primary'**
  String get primaryWord;

  /// No description provided for @backupWord.
  ///
  /// In en, this message translates to:
  /// **'backup'**
  String get backupWord;

  /// No description provided for @payoutSchedule.
  ///
  /// In en, this message translates to:
  /// **'Payout schedule'**
  String get payoutSchedule;

  /// No description provided for @everyMondayAuto.
  ///
  /// In en, this message translates to:
  /// **'Every Monday · automatic'**
  String get everyMondayAuto;

  /// No description provided for @withdrawWord.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdrawWord;

  /// No description provided for @panLinkedTds.
  ///
  /// In en, this message translates to:
  /// **'PAN linked for TDS'**
  String get panLinkedTds;

  /// No description provided for @addPanInDocs.
  ///
  /// In en, this message translates to:
  /// **'Add your PAN in Documents'**
  String get addPanInDocs;

  /// No description provided for @maskedStatus.
  ///
  /// In en, this message translates to:
  /// **'{masked} · {status}'**
  String maskedStatus(String masked, String status);

  /// No description provided for @linkedPill.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get linkedPill;

  /// No description provided for @payoutHistory.
  ///
  /// In en, this message translates to:
  /// **'Payout history'**
  String get payoutHistory;

  /// No description provided for @payoutHistorySub.
  ///
  /// In en, this message translates to:
  /// **'Every payout with its bank reference'**
  String get payoutHistorySub;

  /// No description provided for @addBankAccountBtn.
  ///
  /// In en, this message translates to:
  /// **'ADD BANK ACCOUNT'**
  String get addBankAccountBtn;

  /// No description provided for @addUpiBtn.
  ///
  /// In en, this message translates to:
  /// **'ADD UPI ID'**
  String get addUpiBtn;

  /// No description provided for @primaryPayoutAccountDesc.
  ///
  /// In en, this message translates to:
  /// **'This is your primary payout account.'**
  String get primaryPayoutAccountDesc;

  /// No description provided for @makePrimaryDesc.
  ///
  /// In en, this message translates to:
  /// **'Make this your primary account, or remove it.'**
  String get makePrimaryDesc;

  /// No description provided for @makePrimaryBtn.
  ///
  /// In en, this message translates to:
  /// **'MAKE PRIMARY'**
  String get makePrimaryBtn;

  /// No description provided for @primaryCantRemove.
  ///
  /// In en, this message translates to:
  /// **'PRIMARY CAN’T BE REMOVED'**
  String get primaryCantRemove;

  /// No description provided for @removeBtn.
  ///
  /// In en, this message translates to:
  /// **'REMOVE'**
  String get removeBtn;

  /// No description provided for @chooseAnotherPrimary.
  ///
  /// In en, this message translates to:
  /// **'Choose another primary account first'**
  String get chooseAnotherPrimary;

  /// No description provided for @primaryNow.
  ///
  /// In en, this message translates to:
  /// **'{name} is now your primary account'**
  String primaryNow(String name);

  /// No description provided for @payoutMethodRemoved.
  ///
  /// In en, this message translates to:
  /// **'Payout method removed'**
  String get payoutMethodRemoved;

  /// No description provided for @errLoadPayoutMethods.
  ///
  /// In en, this message translates to:
  /// **'Could not load payout methods'**
  String get errLoadPayoutMethods;

  /// No description provided for @errUpdateAccount.
  ///
  /// In en, this message translates to:
  /// **'Could not update the account'**
  String get errUpdateAccount;

  /// No description provided for @errRemoveAccount.
  ///
  /// In en, this message translates to:
  /// **'Could not remove the account'**
  String get errRemoveAccount;

  /// No description provided for @addPayoutMethodTitle.
  ///
  /// In en, this message translates to:
  /// **'Add payout method'**
  String get addPayoutMethodTitle;

  /// No description provided for @addBankAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Add bank account'**
  String get addBankAccountTitle;

  /// No description provided for @tabUpiId.
  ///
  /// In en, this message translates to:
  /// **'UPI ID'**
  String get tabUpiId;

  /// No description provided for @sendEarningsQ.
  ///
  /// In en, this message translates to:
  /// **'Where should we send your\nearnings?'**
  String get sendEarningsQ;

  /// No description provided for @becomesPrimary.
  ///
  /// In en, this message translates to:
  /// **'This becomes your primary payout account.'**
  String get becomesPrimary;

  /// No description provided for @accountHolderName.
  ///
  /// In en, this message translates to:
  /// **'Account holder name'**
  String get accountHolderName;

  /// No description provided for @asOnPassbook.
  ///
  /// In en, this message translates to:
  /// **'As on your bank passbook'**
  String get asOnPassbook;

  /// No description provided for @mustMatchAadhaar.
  ///
  /// In en, this message translates to:
  /// **'Must match the name on your Aadhaar.'**
  String get mustMatchAadhaar;

  /// No description provided for @accountNumber.
  ///
  /// In en, this message translates to:
  /// **'Account number'**
  String get accountNumber;

  /// No description provided for @digits9to18.
  ///
  /// In en, this message translates to:
  /// **'9–18 digits'**
  String get digits9to18;

  /// No description provided for @reenterAccount.
  ///
  /// In en, this message translates to:
  /// **'Re-enter account number'**
  String get reenterAccount;

  /// No description provided for @ifscCode.
  ///
  /// In en, this message translates to:
  /// **'IFSC code'**
  String get ifscCode;

  /// No description provided for @ifscExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. HDFC0001234'**
  String get ifscExample;

  /// No description provided for @validPill.
  ///
  /// In en, this message translates to:
  /// **'Valid'**
  String get validPill;

  /// No description provided for @bankNameHint.
  ///
  /// In en, this message translates to:
  /// **'Bank name (e.g. HDFC Bank)'**
  String get bankNameHint;

  /// No description provided for @branchCode.
  ///
  /// In en, this message translates to:
  /// **'Branch code {code}'**
  String branchCode(String code);

  /// No description provided for @ifscChequeBook.
  ///
  /// In en, this message translates to:
  /// **'Enter the IFSC from your cheque book'**
  String get ifscChequeBook;

  /// No description provided for @accountType.
  ///
  /// In en, this message translates to:
  /// **'Account type'**
  String get accountType;

  /// No description provided for @savings.
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get savings;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get current;

  /// No description provided for @savingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'SAVING…'**
  String get savingEllipsis;

  /// No description provided for @saveBankAccountBtn.
  ///
  /// In en, this message translates to:
  /// **'SAVE BANK ACCOUNT'**
  String get saveBankAccountBtn;

  /// No description provided for @getPaidToUpi.
  ///
  /// In en, this message translates to:
  /// **'Get paid to UPI'**
  String get getPaidToUpi;

  /// No description provided for @upiBlurb.
  ///
  /// In en, this message translates to:
  /// **'Instant payouts land in seconds, any day of the week.'**
  String get upiBlurb;

  /// No description provided for @upiId.
  ///
  /// In en, this message translates to:
  /// **'UPI ID'**
  String get upiId;

  /// No description provided for @upiPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'yourname@okhdfcbank'**
  String get upiPlaceholder;

  /// No description provided for @looksRight.
  ///
  /// In en, this message translates to:
  /// **'Looks right'**
  String get looksRight;

  /// No description provided for @upiNameCheck.
  ///
  /// In en, this message translates to:
  /// **'We check the name on this UPI ID against your Aadhaar after you save.'**
  String get upiNameCheck;

  /// No description provided for @commonHandles.
  ///
  /// In en, this message translates to:
  /// **'Common handles'**
  String get commonHandles;

  /// No description provided for @setPrimaryMethod.
  ///
  /// In en, this message translates to:
  /// **'Set as primary payout method'**
  String get setPrimaryMethod;

  /// No description provided for @keepBankBackup.
  ///
  /// In en, this message translates to:
  /// **'Keep my bank account as backup'**
  String get keepBankBackup;

  /// No description provided for @weeklyInstantHere.
  ///
  /// In en, this message translates to:
  /// **'Weekly and instant payouts go here'**
  String get weeklyInstantHere;

  /// No description provided for @usedIfFail.
  ///
  /// In en, this message translates to:
  /// **'Used if a UPI payout fails'**
  String get usedIfFail;

  /// No description provided for @payoutSafetyNote.
  ///
  /// In en, this message translates to:
  /// **'For your safety, payouts only go to verified accounts. We’ll notify you when this UPI ID is verified.'**
  String get payoutSafetyNote;

  /// No description provided for @saveUpiBtn.
  ///
  /// In en, this message translates to:
  /// **'SAVE UPI ID'**
  String get saveUpiBtn;

  /// No description provided for @enterHolderName.
  ///
  /// In en, this message translates to:
  /// **'Enter the account holder’s name'**
  String get enterHolderName;

  /// No description provided for @accountDigitsError.
  ///
  /// In en, this message translates to:
  /// **'Account number must be 9–18 digits'**
  String get accountDigitsError;

  /// No description provided for @accountsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'The account numbers don’t match'**
  String get accountsDontMatch;

  /// No description provided for @validIfscError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 11-character IFSC'**
  String get validIfscError;

  /// No description provided for @validUpiError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid UPI ID, like name@okhdfcbank'**
  String get validUpiError;

  /// No description provided for @bankSavedToast.
  ///
  /// In en, this message translates to:
  /// **'Bank account saved. Verification takes a few minutes.'**
  String get bankSavedToast;

  /// No description provided for @upiSavedToast.
  ///
  /// In en, this message translates to:
  /// **'UPI ID saved. Verification takes a few minutes.'**
  String get upiSavedToast;

  /// No description provided for @errSaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Could not save the account'**
  String get errSaveAccount;

  /// No description provided for @errSaveUpi.
  ///
  /// In en, this message translates to:
  /// **'Could not save the UPI ID'**
  String get errSaveUpi;

  /// No description provided for @deliveredAt.
  ///
  /// In en, this message translates to:
  /// **'Delivered · {time}'**
  String deliveredAt(String time);

  /// No description provided for @freshAnd.
  ///
  /// In en, this message translates to:
  /// **'Fresh, and '**
  String get freshAnd;

  /// No description provided for @rightOnTime.
  ///
  /// In en, this message translates to:
  /// **'right on time'**
  String get rightOnTime;

  /// No description provided for @orderHandedTo.
  ///
  /// In en, this message translates to:
  /// **'{code} handed to {name}'**
  String orderHandedTo(String code, String name);

  /// No description provided for @orderHandedToTrip.
  ///
  /// In en, this message translates to:
  /// **'{code} handed to {name} · {min} min trip'**
  String orderHandedToTrip(String code, String name, num min);

  /// No description provided for @youEarned.
  ///
  /// In en, this message translates to:
  /// **'You earned'**
  String get youEarned;

  /// No description provided for @basePay.
  ///
  /// In en, this message translates to:
  /// **'Base pay'**
  String get basePay;

  /// No description provided for @distancePayKm.
  ///
  /// In en, this message translates to:
  /// **'Distance pay · {km} km'**
  String distancePayKm(String km);

  /// No description provided for @tipAmount.
  ///
  /// In en, this message translates to:
  /// **'tip {amount}'**
  String tipAmount(String amount);

  /// No description provided for @todaySoFar.
  ///
  /// In en, this message translates to:
  /// **'Today so far'**
  String get todaySoFar;

  /// No description provided for @deliveriesAndAmount.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{{count} delivery} other{{count} deliveries}} · {amount}'**
  String deliveriesAndAmount(num count, String amount);

  /// No description provided for @weeklyOrInstant.
  ///
  /// In en, this message translates to:
  /// **'Weekly payout every Monday, or withdraw instantly.'**
  String get weeklyOrInstant;

  /// No description provided for @howWasDropoff.
  ///
  /// In en, this message translates to:
  /// **'How was the drop-off?'**
  String get howWasDropoff;

  /// No description provided for @feedbackSmooth.
  ///
  /// In en, this message translates to:
  /// **'Smooth'**
  String get feedbackSmooth;

  /// No description provided for @feedbackHardToFind.
  ///
  /// In en, this message translates to:
  /// **'Hard to find'**
  String get feedbackHardToFind;

  /// No description provided for @feedbackLongWait.
  ///
  /// In en, this message translates to:
  /// **'Long wait'**
  String get feedbackLongWait;

  /// No description provided for @backToOrders.
  ///
  /// In en, this message translates to:
  /// **'BACK TO ORDERS'**
  String get backToOrders;

  /// No description provided for @backToHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get backToHome;

  /// No description provided for @errWrapUpOrder.
  ///
  /// In en, this message translates to:
  /// **'Could not wrap up this order'**
  String get errWrapUpOrder;

  /// No description provided for @thanksFeedback.
  ///
  /// In en, this message translates to:
  /// **'Thanks for the feedback'**
  String get thanksFeedback;

  /// No description provided for @errSaveFeedback.
  ///
  /// In en, this message translates to:
  /// **'Could not save feedback'**
  String get errSaveFeedback;

  /// No description provided for @tripTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get tripTitle;

  /// No description provided for @tripUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Trip unavailable'**
  String get tripUnavailable;

  /// No description provided for @openTurnByTurn.
  ///
  /// In en, this message translates to:
  /// **'Open turn-by-turn in Maps'**
  String get openTurnByTurn;

  /// No description provided for @outForDelivery.
  ///
  /// In en, this message translates to:
  /// **'Out for delivery'**
  String get outForDelivery;

  /// No description provided for @minutesValue.
  ///
  /// In en, this message translates to:
  /// **'{min} min'**
  String minutesValue(num min);

  /// No description provided for @tripPickedUp.
  ///
  /// In en, this message translates to:
  /// **'{km} km trip · picked up {time}'**
  String tripPickedUp(String km, String time);

  /// No description provided for @tripDistance.
  ///
  /// In en, this message translates to:
  /// **'{km} km trip'**
  String tripDistance(String km);

  /// No description provided for @noteWith.
  ///
  /// In en, this message translates to:
  /// **'Note: {note}'**
  String noteWith(String note);

  /// No description provided for @markingArrived.
  ///
  /// In en, this message translates to:
  /// **'MARKING ARRIVED...'**
  String get markingArrived;

  /// No description provided for @swipeArrived.
  ///
  /// In en, this message translates to:
  /// **'SWIPE - I\'VE ARRIVED'**
  String get swipeArrived;

  /// No description provided for @errLoadTrip.
  ///
  /// In en, this message translates to:
  /// **'Could not load trip'**
  String get errLoadTrip;

  /// No description provided for @errMarkArrival.
  ///
  /// In en, this message translates to:
  /// **'Could not mark arrival'**
  String get errMarkArrival;

  /// No description provided for @piTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal info'**
  String get piTitle;

  /// No description provided for @changePhotoToast.
  ///
  /// In en, this message translates to:
  /// **'Profile photos are taken from your verified selfie'**
  String get changePhotoToast;

  /// No description provided for @photoMustMatch.
  ///
  /// In en, this message translates to:
  /// **'Photo must match your verified selfie'**
  String get photoMustMatch;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @asOnAadhaar.
  ///
  /// In en, this message translates to:
  /// **'As on Aadhaar'**
  String get asOnAadhaar;

  /// No description provided for @mobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get mobileNumber;

  /// No description provided for @emailForStatements.
  ///
  /// In en, this message translates to:
  /// **'Email (for payout statements)'**
  String get emailForStatements;

  /// No description provided for @emailPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get emailPlaceholder;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get dateOfBirth;

  /// No description provided for @selectDate.
  ///
  /// In en, this message translates to:
  /// **'Select date'**
  String get selectDate;

  /// No description provided for @bloodGroup.
  ///
  /// In en, this message translates to:
  /// **'Blood group'**
  String get bloodGroup;

  /// No description provided for @currentAddress.
  ///
  /// In en, this message translates to:
  /// **'Current address'**
  String get currentAddress;

  /// No description provided for @addressHint.
  ///
  /// In en, this message translates to:
  /// **'House, street, area, city, PIN'**
  String get addressHint;

  /// No description provided for @emergencyContact.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact'**
  String get emergencyContact;

  /// No description provided for @notAddedYet.
  ///
  /// In en, this message translates to:
  /// **'Not added yet'**
  String get notAddedYet;

  /// No description provided for @editWord.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editWord;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'SAVE CHANGES'**
  String get saveChanges;

  /// No description provided for @notAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get notAvailable;

  /// No description provided for @contactLine.
  ///
  /// In en, this message translates to:
  /// **'{name} ({relation}) · {phone}'**
  String contactLine(String name, String relation, String phone);

  /// No description provided for @validEmailError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get validEmailError;

  /// No description provided for @changesSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes saved'**
  String get changesSaved;

  /// No description provided for @errSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Could not save changes'**
  String get errSaveChanges;

  /// No description provided for @myVehicleTitle.
  ///
  /// In en, this message translates to:
  /// **'My vehicle'**
  String get myVehicleTitle;

  /// No description provided for @tapToAdd.
  ///
  /// In en, this message translates to:
  /// **'Tap to add'**
  String get tapToAdd;

  /// No description provided for @addVehicleToStart.
  ///
  /// In en, this message translates to:
  /// **'Add your vehicle to start delivering'**
  String get addVehicleToStart;

  /// No description provided for @vehicleSummary.
  ///
  /// In en, this message translates to:
  /// **'{type} · {fuel} · {status}'**
  String vehicleSummary(String type, String fuel, String status);

  /// No description provided for @specMakeModel.
  ///
  /// In en, this message translates to:
  /// **'MAKE & MODEL'**
  String get specMakeModel;

  /// No description provided for @specYear.
  ///
  /// In en, this message translates to:
  /// **'YEAR'**
  String get specYear;

  /// No description provided for @specColour.
  ///
  /// In en, this message translates to:
  /// **'COLOUR'**
  String get specColour;

  /// No description provided for @specFuel.
  ///
  /// In en, this message translates to:
  /// **'FUEL'**
  String get specFuel;

  /// No description provided for @specOwner.
  ///
  /// In en, this message translates to:
  /// **'OWNER'**
  String get specOwner;

  /// No description provided for @specType.
  ///
  /// In en, this message translates to:
  /// **'TYPE'**
  String get specType;

  /// No description provided for @fuelPetrol.
  ///
  /// In en, this message translates to:
  /// **'Petrol'**
  String get fuelPetrol;

  /// No description provided for @fuelElectric.
  ///
  /// In en, this message translates to:
  /// **'Electric'**
  String get fuelElectric;

  /// No description provided for @fuelCng.
  ///
  /// In en, this message translates to:
  /// **'CNG'**
  String get fuelCng;

  /// No description provided for @fuelNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get fuelNone;

  /// No description provided for @uploadInsuranceBtn.
  ///
  /// In en, this message translates to:
  /// **'UPLOAD INSURANCE'**
  String get uploadInsuranceBtn;

  /// No description provided for @renewInsuranceBtn.
  ///
  /// In en, this message translates to:
  /// **'RENEW INSURANCE'**
  String get renewInsuranceBtn;

  /// No description provided for @addVehicleDetailsBtn.
  ///
  /// In en, this message translates to:
  /// **'ADD VEHICLE DETAILS'**
  String get addVehicleDetailsBtn;

  /// No description provided for @editVehicleDetailsBtn.
  ///
  /// In en, this message translates to:
  /// **'EDIT VEHICLE DETAILS'**
  String get editVehicleDetailsBtn;

  /// No description provided for @vehicleDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle details'**
  String get vehicleDetailsTitle;

  /// No description provided for @registrationNumber.
  ///
  /// In en, this message translates to:
  /// **'Registration number'**
  String get registrationNumber;

  /// No description provided for @registrationHint.
  ///
  /// In en, this message translates to:
  /// **'TN 02 AB 4821'**
  String get registrationHint;

  /// No description provided for @makeModelHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. TVS Raider 125'**
  String get makeModelHint;

  /// No description provided for @colourHint.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colourHint;

  /// No description provided for @saveVehicleBtn.
  ///
  /// In en, this message translates to:
  /// **'SAVE VEHICLE'**
  String get saveVehicleBtn;

  /// No description provided for @activeForDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Active for deliveries'**
  String get activeForDeliveries;

  /// No description provided for @pendingApproval.
  ///
  /// In en, this message translates to:
  /// **'Pending approval'**
  String get pendingApproval;

  /// No description provided for @errLoadVehicle.
  ///
  /// In en, this message translates to:
  /// **'Could not load your vehicle'**
  String get errLoadVehicle;

  /// No description provided for @errEnterReg.
  ///
  /// In en, this message translates to:
  /// **'Enter the registration number'**
  String get errEnterReg;

  /// No description provided for @vehicleSaved.
  ///
  /// In en, this message translates to:
  /// **'Vehicle saved'**
  String get vehicleSaved;

  /// No description provided for @errSaveVehicle.
  ///
  /// In en, this message translates to:
  /// **'Could not save the vehicle'**
  String get errSaveVehicle;

  /// No description provided for @myDocsTitle.
  ///
  /// In en, this message translates to:
  /// **'My documents'**
  String get myDocsTitle;

  /// No description provided for @docSavedToast.
  ///
  /// In en, this message translates to:
  /// **'{doc} saved on this device session'**
  String docSavedToast(String doc);

  /// No description provided for @statusUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get statusUploaded;

  /// No description provided for @statusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get statusExpired;

  /// No description provided for @statusExpiring.
  ///
  /// In en, this message translates to:
  /// **'Expiring'**
  String get statusExpiring;

  /// No description provided for @statusReupload.
  ///
  /// In en, this message translates to:
  /// **'Re-upload'**
  String get statusReupload;

  /// No description provided for @tapToUpload.
  ///
  /// In en, this message translates to:
  /// **'Tap to upload'**
  String get tapToUpload;

  /// No description provided for @validTill.
  ///
  /// In en, this message translates to:
  /// **'Valid till {date}'**
  String validTill(String date);

  /// No description provided for @expiredOn.
  ///
  /// In en, this message translates to:
  /// **'Expired {date}'**
  String expiredOn(String date);

  /// No description provided for @submittedOn.
  ///
  /// In en, this message translates to:
  /// **'Submitted {date}'**
  String submittedOn(String date);

  /// No description provided for @docNotApproved.
  ///
  /// In en, this message translates to:
  /// **'{doc} was not approved. Update it to keep receiving orders.'**
  String docNotApproved(String doc);

  /// No description provided for @docHasExpired.
  ///
  /// In en, this message translates to:
  /// **'{doc} has expired. Update it to keep receiving orders.'**
  String docHasExpired(String doc);

  /// No description provided for @docExpiresSoon.
  ///
  /// In en, this message translates to:
  /// **'{doc} expires soon. Update it to keep receiving orders.'**
  String docExpiresSoon(String doc);

  /// No description provided for @docsStillToUpload.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{{count} document still to upload: {list}.} other{{count} documents still to upload: {list}.}}'**
  String docsStillToUpload(num count, String list);

  /// No description provided for @docsStillToAdd.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{{count} document still to add.} other{{count} documents still to add.}}'**
  String docsStillToAdd(num count);

  /// No description provided for @allDocsSelected.
  ///
  /// In en, this message translates to:
  /// **'All your documents have been selected.'**
  String get allDocsSelected;

  /// No description provided for @updateBtn.
  ///
  /// In en, this message translates to:
  /// **'UPDATE'**
  String get updateBtn;

  /// No description provided for @uploadBtn.
  ///
  /// In en, this message translates to:
  /// **'UPLOAD'**
  String get uploadBtn;

  /// No description provided for @verificationDashboard.
  ///
  /// In en, this message translates to:
  /// **'Verification dashboard'**
  String get verificationDashboard;

  /// No description provided for @verificationDashboardSub.
  ///
  /// In en, this message translates to:
  /// **'Status, expiry and renewals in one place'**
  String get verificationDashboardSub;

  /// No description provided for @verificationDashboardSoon.
  ///
  /// In en, this message translates to:
  /// **'Verification dashboard is coming soon'**
  String get verificationDashboardSoon;

  /// No description provided for @chooseHowToAdd.
  ///
  /// In en, this message translates to:
  /// **'Choose how to add your document'**
  String get chooseHowToAdd;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseFromGallery;

  /// No description provided for @errImageEmpty.
  ///
  /// In en, this message translates to:
  /// **'The selected image is empty. Please try again.'**
  String get errImageEmpty;

  /// No description provided for @errPickerFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the camera or gallery. Please try again.'**
  String get errPickerFailed;

  /// No description provided for @errChoosePhotoFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo of the document first'**
  String get errChoosePhotoFirst;

  /// No description provided for @errConsentRequired.
  ///
  /// In en, this message translates to:
  /// **'Consent is required for e-KYC'**
  String get errConsentRequired;

  /// No description provided for @uploadClearPhoto.
  ///
  /// In en, this message translates to:
  /// **'Upload a clear photo of the original.'**
  String get uploadClearPhoto;

  /// No description provided for @documentSelectedReplace.
  ///
  /// In en, this message translates to:
  /// **'Document selected. You can replace it with a new photo.'**
  String get documentSelectedReplace;

  /// No description provided for @selectedDocument.
  ///
  /// In en, this message translates to:
  /// **'Selected document'**
  String get selectedDocument;

  /// No description provided for @choosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get choosePhoto;

  /// No description provided for @photoFormats.
  ///
  /// In en, this message translates to:
  /// **'JPG or PNG · up to 10 MB'**
  String get photoFormats;

  /// No description provided for @replacePhoto.
  ///
  /// In en, this message translates to:
  /// **'Replace photo'**
  String get replacePhoto;

  /// No description provided for @takePhotoGallery.
  ///
  /// In en, this message translates to:
  /// **'Take photo / Gallery'**
  String get takePhotoGallery;

  /// No description provided for @removeSelectedPhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove selected photo'**
  String get removeSelectedPhoto;

  /// No description provided for @documentNumberOptional.
  ///
  /// In en, this message translates to:
  /// **'Document number (optional)'**
  String get documentNumberOptional;

  /// No description provided for @last4Hint.
  ///
  /// In en, this message translates to:
  /// **'Only the last 4 digits will be shown'**
  String get last4Hint;

  /// No description provided for @expiryDateOptional.
  ///
  /// In en, this message translates to:
  /// **'Expiry date (optional)'**
  String get expiryDateOptional;

  /// No description provided for @ekycConsent.
  ///
  /// In en, this message translates to:
  /// **'I consent to e-KYC verification of this document'**
  String get ekycConsent;

  /// No description provided for @saveDocumentBtn.
  ///
  /// In en, this message translates to:
  /// **'SAVE DOCUMENT'**
  String get saveDocumentBtn;

  /// No description provided for @uploadDocsTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your documents'**
  String get uploadDocsTitle;

  /// No description provided for @kycProgress.
  ///
  /// In en, this message translates to:
  /// **'KYC PROGRESS'**
  String get kycProgress;

  /// No description provided for @uploadTheseToStart.
  ///
  /// In en, this message translates to:
  /// **'Upload these to start delivering'**
  String get uploadTheseToStart;

  /// No description provided for @verifyTimePrefix.
  ///
  /// In en, this message translates to:
  /// **'Verification usually takes '**
  String get verifyTimePrefix;

  /// No description provided for @verifyTimeHours.
  ///
  /// In en, this message translates to:
  /// **'2–24 hours.'**
  String get verifyTimeHours;

  /// No description provided for @verifyTimeSuffix.
  ///
  /// In en, this message translates to:
  /// **' We\'ll notify you as each document is approved.'**
  String get verifyTimeSuffix;

  /// No description provided for @docAadhaarSub.
  ///
  /// In en, this message translates to:
  /// **'Number + photo · e-KYC'**
  String get docAadhaarSub;

  /// No description provided for @docPanSub.
  ///
  /// In en, this message translates to:
  /// **'Needed for payouts (TDS)'**
  String get docPanSub;

  /// No description provided for @docDlSub.
  ///
  /// In en, this message translates to:
  /// **'Two-wheeler class'**
  String get docDlSub;

  /// No description provided for @docRcSub.
  ///
  /// In en, this message translates to:
  /// **'Registration certificate'**
  String get docRcSub;

  /// No description provided for @docSelfieSub.
  ///
  /// In en, this message translates to:
  /// **'Matched with your Aadhaar photo'**
  String get docSelfieSub;

  /// No description provided for @takeWord.
  ///
  /// In en, this message translates to:
  /// **'TAKE'**
  String get takeWord;

  /// No description provided for @donePill.
  ///
  /// In en, this message translates to:
  /// **'DONE'**
  String get donePill;

  /// No description provided for @uploadedTapReplace.
  ///
  /// In en, this message translates to:
  /// **'Uploaded · Tap to replace'**
  String get uploadedTapReplace;

  /// No description provided for @takeLiveSelfie.
  ///
  /// In en, this message translates to:
  /// **'Take a live selfie'**
  String get takeLiveSelfie;

  /// No description provided for @uploadDocTitle.
  ///
  /// In en, this message translates to:
  /// **'Upload {doc}'**
  String uploadDocTitle(String doc);

  /// No description provided for @selfieLightingNote.
  ///
  /// In en, this message translates to:
  /// **'Make sure your face is clearly visible in good lighting.'**
  String get selfieLightingNote;

  /// No description provided for @docSharpNote.
  ///
  /// In en, this message translates to:
  /// **'Ensure all details on the document are sharp and readable.'**
  String get docSharpNote;

  /// No description provided for @openFrontCamera.
  ///
  /// In en, this message translates to:
  /// **'Open front camera'**
  String get openFrontCamera;

  /// No description provided for @selfieSelected.
  ///
  /// In en, this message translates to:
  /// **'Live selfie selected'**
  String get selfieSelected;

  /// No description provided for @docSelectedToast.
  ///
  /// In en, this message translates to:
  /// **'{doc} selected'**
  String docSelectedToast(String doc);

  /// No description provided for @errSelectImage.
  ///
  /// In en, this message translates to:
  /// **'Could not select the image. Please try again.'**
  String get errSelectImage;

  /// No description provided for @continuingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'CONTINUING…'**
  String get continuingEllipsis;

  /// No description provided for @continueToBankDetailsBtn.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE TO BANK DETAILS'**
  String get continueToBankDetailsBtn;

  /// No description provided for @finishLater.
  ///
  /// In en, this message translates to:
  /// **'I\'ll finish this later'**
  String get finishLater;

  /// No description provided for @backLabel.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backLabel;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllRead;

  /// No description provided for @catOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get catOrders;

  /// No description provided for @catAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get catAccount;

  /// No description provided for @allNewCount.
  ///
  /// In en, this message translates to:
  /// **'All · {count} new'**
  String allNewCount(num count);

  /// No description provided for @notificationsSection.
  ///
  /// In en, this message translates to:
  /// **'NOTIFICATIONS'**
  String get notificationsSection;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet. Order, payout and account updates will show up here.'**
  String get noNotifications;

  /// No description provided for @errLoadNotifications.
  ///
  /// In en, this message translates to:
  /// **'Could not load notifications'**
  String get errLoadNotifications;

  /// No description provided for @errMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Could not mark all as read'**
  String get errMarkAllRead;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String minutesAgo(num count);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago'**
  String hoursAgo(num count);

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// No description provided for @taglineLine1.
  ///
  /// In en, this message translates to:
  /// **'From the farm to the doorstep,'**
  String get taglineLine1;

  /// No description provided for @taglineLine2.
  ///
  /// In en, this message translates to:
  /// **'the same day.'**
  String get taglineLine2;

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'VP Nexues connects local growers with homes and businesses. Our delivery partners are the last, most important mile.'**
  String get aboutBody;

  /// No description provided for @valueFreshnessTitle.
  ///
  /// In en, this message translates to:
  /// **'Freshness first'**
  String get valueFreshnessTitle;

  /// No description provided for @valueFreshnessSub.
  ///
  /// In en, this message translates to:
  /// **'Harvested, packed and delivered within hours.'**
  String get valueFreshnessSub;

  /// No description provided for @valuePayTitle.
  ///
  /// In en, this message translates to:
  /// **'Fair, transparent pay'**
  String get valuePayTitle;

  /// No description provided for @valuePaySub.
  ///
  /// In en, this message translates to:
  /// **'Every rupee you earn is itemised in the app.'**
  String get valuePaySub;

  /// No description provided for @valueSafetyTitle.
  ///
  /// In en, this message translates to:
  /// **'Safety on every ride'**
  String get valueSafetyTitle;

  /// No description provided for @valueSafetySub.
  ///
  /// In en, this message translates to:
  /// **'One-tap SOS and accident cover while on duty.'**
  String get valueSafetySub;

  /// No description provided for @linkTerms.
  ///
  /// In en, this message translates to:
  /// **'Partner terms of service'**
  String get linkTerms;

  /// No description provided for @linkPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get linkPrivacy;

  /// No description provided for @linkGrievance.
  ///
  /// In en, this message translates to:
  /// **'Grievance officer'**
  String get linkGrievance;

  /// No description provided for @linkGrievanceSub.
  ///
  /// In en, this message translates to:
  /// **'Response within 15 days'**
  String get linkGrievanceSub;

  /// No description provided for @linkLicences.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get linkLicences;

  /// No description provided for @linkSoonToast.
  ///
  /// In en, this message translates to:
  /// **'{link} will open here once it\'s published'**
  String linkSoonToast(String link);

  /// No description provided for @ratePartnerAppBtn.
  ///
  /// In en, this message translates to:
  /// **'RATE THE PARTNER APP'**
  String get ratePartnerAppBtn;

  /// No description provided for @rateAppTitle.
  ///
  /// In en, this message translates to:
  /// **'Rate the partner app'**
  String get rateAppTitle;

  /// No description provided for @rateAppQuestion.
  ///
  /// In en, this message translates to:
  /// **'How has delivering with VP Nexues been so far?'**
  String get rateAppQuestion;

  /// No description provided for @submitRatingBtn.
  ///
  /// In en, this message translates to:
  /// **'SUBMIT RATING'**
  String get submitRatingBtn;

  /// No description provided for @thanksRating.
  ///
  /// In en, this message translates to:
  /// **'Thanks for the {stars}-star rating!'**
  String thanksRating(num stars);

  /// No description provided for @errSubmitRating.
  ///
  /// In en, this message translates to:
  /// **'Could not submit the rating'**
  String get errSubmitRating;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPasswordTitle;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot your password?'**
  String get forgotPassword;

  /// No description provided for @resetCodeSentNote.
  ///
  /// In en, this message translates to:
  /// **'Enter the code we sent and choose a new password.'**
  String get resetCodeSentNote;

  /// No description provided for @resetCodeNote.
  ///
  /// In en, this message translates to:
  /// **'We will text you a 6-digit code to reset it.'**
  String get resetCodeNote;

  /// No description provided for @enter10Digit.
  ///
  /// In en, this message translates to:
  /// **'Enter your 10-digit mobile number'**
  String get enter10Digit;

  /// No description provided for @tenDigitNumber.
  ///
  /// In en, this message translates to:
  /// **'10-digit number'**
  String get tenDigitNumber;

  /// No description provided for @verificationCode.
  ///
  /// In en, this message translates to:
  /// **'Verification code'**
  String get verificationCode;

  /// No description provided for @sixDigitCode.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get sixDigitCode;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @trialCode.
  ///
  /// In en, this message translates to:
  /// **'Trial code: {code}'**
  String trialCode(String code);

  /// No description provided for @pleaseWaitEllipsis.
  ///
  /// In en, this message translates to:
  /// **'PLEASE WAIT…'**
  String get pleaseWaitEllipsis;

  /// No description provided for @updatePasswordBtn.
  ///
  /// In en, this message translates to:
  /// **'UPDATE PASSWORD'**
  String get updatePasswordBtn;

  /// No description provided for @sendCodeBtn.
  ///
  /// In en, this message translates to:
  /// **'SEND CODE'**
  String get sendCodeBtn;

  /// No description provided for @useDifferentNumber.
  ///
  /// In en, this message translates to:
  /// **'Use a different number'**
  String get useDifferentNumber;

  /// No description provided for @errSendCode.
  ///
  /// In en, this message translates to:
  /// **'Could not send the code'**
  String get errSendCode;

  /// No description provided for @errEnterSixDigit.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get errEnterSixDigit;

  /// No description provided for @passwordRule.
  ///
  /// In en, this message translates to:
  /// **'Use 8+ characters with an uppercase letter, a number and a symbol'**
  String get passwordRule;

  /// No description provided for @passwordUpdatedSignIn.
  ///
  /// In en, this message translates to:
  /// **'Password updated. Sign in with your new password.'**
  String get passwordUpdatedSignIn;

  /// No description provided for @errResetPassword.
  ///
  /// In en, this message translates to:
  /// **'Could not reset the password'**
  String get errResetPassword;

  /// No description provided for @firebaseVerifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify with Firebase'**
  String get firebaseVerifyTitle;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneNumber;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'+94771234567'**
  String get phoneHint;

  /// No description provided for @sendFirebaseCodeBtn.
  ///
  /// In en, this message translates to:
  /// **'SEND FIREBASE CODE'**
  String get sendFirebaseCodeBtn;

  /// No description provided for @enterSixDigitCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get enterSixDigitCode;

  /// No description provided for @verifySignInBtn.
  ///
  /// In en, this message translates to:
  /// **'VERIFY & SIGN IN'**
  String get verifySignInBtn;

  /// No description provided for @firebaseComplete.
  ///
  /// In en, this message translates to:
  /// **'Firebase sign-in complete'**
  String get firebaseComplete;

  /// No description provided for @idTokenObtained.
  ///
  /// In en, this message translates to:
  /// **'ID token obtained'**
  String get idTokenObtained;

  /// No description provided for @signOutFirebaseBtn.
  ///
  /// In en, this message translates to:
  /// **'SIGN OUT OF FIREBASE'**
  String get signOutFirebaseBtn;

  /// No description provided for @errRequestCodeFirst.
  ///
  /// In en, this message translates to:
  /// **'Please request a verification code first.'**
  String get errRequestCodeFirst;

  /// No description provided for @errEnter6Digit.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit verification code.'**
  String get errEnter6Digit;

  /// No description provided for @safetySosTitle.
  ///
  /// In en, this message translates to:
  /// **'Safety & SOS'**
  String get safetySosTitle;

  /// No description provided for @coverActive.
  ///
  /// In en, this message translates to:
  /// **'Cover active'**
  String get coverActive;

  /// No description provided for @sosSendingIn.
  ///
  /// In en, this message translates to:
  /// **'Sending in {seconds}…'**
  String sosSendingIn(num seconds);

  /// No description provided for @sosHold3.
  ///
  /// In en, this message translates to:
  /// **'Hold 3 seconds'**
  String get sosHold3;

  /// No description provided for @sosHelpText.
  ///
  /// In en, this message translates to:
  /// **'Holding sends your location to the VP Nexues safety team. For immediate danger, also call 112.'**
  String get sosHelpText;

  /// No description provided for @call112.
  ///
  /// In en, this message translates to:
  /// **'Call 112'**
  String get call112;

  /// No description provided for @safetyTeam.
  ///
  /// In en, this message translates to:
  /// **'Safety team'**
  String get safetyTeam;

  /// No description provided for @shareLiveLocation.
  ///
  /// In en, this message translates to:
  /// **'Share live location'**
  String get shareLiveLocation;

  /// No description provided for @reportIncident.
  ///
  /// In en, this message translates to:
  /// **'Report an incident'**
  String get reportIncident;

  /// No description provided for @reportIncidentSub.
  ///
  /// In en, this message translates to:
  /// **'Not an emergency? Tell us what happened.'**
  String get reportIncidentSub;

  /// No description provided for @sendReportBtn.
  ///
  /// In en, this message translates to:
  /// **'SEND REPORT'**
  String get sendReportBtn;

  /// No description provided for @emergencyContacts.
  ///
  /// In en, this message translates to:
  /// **'EMERGENCY CONTACTS'**
  String get emergencyContacts;

  /// No description provided for @addShort.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addShort;

  /// No description provided for @addEmergencyContact.
  ///
  /// In en, this message translates to:
  /// **'Add emergency contact'**
  String get addEmergencyContact;

  /// No description provided for @enterContactNameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter contact name'**
  String get enterContactNameHint;

  /// No description provided for @relationship.
  ///
  /// In en, this message translates to:
  /// **'Relationship'**
  String get relationship;

  /// No description provided for @enterPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'Enter phone number'**
  String get enterPhoneHint;

  /// No description provided for @saveContactBtn.
  ///
  /// In en, this message translates to:
  /// **'SAVE CONTACT'**
  String get saveContactBtn;

  /// No description provided for @contactNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the contact name'**
  String get contactNameRequired;

  /// No description provided for @nameMin2.
  ///
  /// In en, this message translates to:
  /// **'Name must be at least 2 characters'**
  String get nameMin2;

  /// No description provided for @nameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Full name cannot contain numbers or special characters'**
  String get nameInvalid;

  /// No description provided for @phoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid mobile number (10-15 digits)'**
  String get phoneInvalid;

  /// No description provided for @errLoadContacts.
  ///
  /// In en, this message translates to:
  /// **'Could not load emergency contacts'**
  String get errLoadContacts;

  /// No description provided for @errSendAlert.
  ///
  /// In en, this message translates to:
  /// **'Could not send the alert'**
  String get errSendAlert;

  /// No description provided for @sosSentToast.
  ///
  /// In en, this message translates to:
  /// **'SOS sent to the safety team. Stay where you are if it\'s safe.'**
  String get sosSentToast;

  /// No description provided for @incidentReportedToast.
  ///
  /// In en, this message translates to:
  /// **'Incident reported. The safety team will contact you.'**
  String get incidentReportedToast;

  /// No description provided for @contactSaved.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact saved'**
  String get contactSaved;

  /// No description provided for @errSaveContact.
  ///
  /// In en, this message translates to:
  /// **'Could not save the emergency contact'**
  String get errSaveContact;

  /// No description provided for @contactRemoved.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact removed'**
  String get contactRemoved;

  /// No description provided for @errRemoveContact.
  ///
  /// In en, this message translates to:
  /// **'Could not remove the contact'**
  String get errRemoveContact;

  /// No description provided for @errOpenDialler.
  ///
  /// In en, this message translates to:
  /// **'Could not open the dialler'**
  String get errOpenDialler;

  /// No description provided for @addContactHint.
  ///
  /// In en, this message translates to:
  /// **'Add someone we should call if you\'re in an accident.'**
  String get addContactHint;

  /// No description provided for @primaryLabel.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get primaryLabel;

  /// No description provided for @removeContact.
  ///
  /// In en, this message translates to:
  /// **'Remove contact'**
  String get removeContact;

  /// No description provided for @incidentRoad.
  ///
  /// In en, this message translates to:
  /// **'Road accident'**
  String get incidentRoad;

  /// No description provided for @incidentBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Vehicle breakdown'**
  String get incidentBreakdown;

  /// No description provided for @incidentHarassment.
  ///
  /// In en, this message translates to:
  /// **'Harassment'**
  String get incidentHarassment;

  /// No description provided for @incidentMedical.
  ///
  /// In en, this message translates to:
  /// **'Medical'**
  String get incidentMedical;

  /// No description provided for @incidentOther.
  ///
  /// In en, this message translates to:
  /// **'Unsafe area'**
  String get incidentOther;

  /// No description provided for @relParent.
  ///
  /// In en, this message translates to:
  /// **'Parent'**
  String get relParent;

  /// No description provided for @relSpouse.
  ///
  /// In en, this message translates to:
  /// **'Spouse'**
  String get relSpouse;

  /// No description provided for @relSibling.
  ///
  /// In en, this message translates to:
  /// **'Sibling'**
  String get relSibling;

  /// No description provided for @relFriend.
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get relFriend;

  /// No description provided for @relRelative.
  ///
  /// In en, this message translates to:
  /// **'Relative'**
  String get relRelative;

  /// No description provided for @relOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get relOther;

  /// No description provided for @splashBrandTag.
  ///
  /// In en, this message translates to:
  /// **'Delivery partner app'**
  String get splashBrandTag;

  /// No description provided for @splashHeadline.
  ///
  /// In en, this message translates to:
  /// **'Fresh Deliveries'**
  String get splashHeadline;

  /// No description provided for @splashTitle.
  ///
  /// In en, this message translates to:
  /// **'Delivery Partner App'**
  String get splashTitle;

  /// No description provided for @getStartedBtn.
  ///
  /// In en, this message translates to:
  /// **'GET STARTED'**
  String get getStartedBtn;

  /// No description provided for @alreadyHaveAccountBtn.
  ///
  /// In en, this message translates to:
  /// **'I ALREADY HAVE AN ACCOUNT'**
  String get alreadyHaveAccountBtn;

  /// No description provided for @alreadyHaveAccountSemantics.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get alreadyHaveAccountSemantics;

  /// No description provided for @vpNexuesPartner.
  ///
  /// In en, this message translates to:
  /// **'VP NEXUES PARTNER'**
  String get vpNexuesPartner;

  /// No description provided for @deliveryPartnerApp.
  ///
  /// In en, this message translates to:
  /// **'Delivery partner app'**
  String get deliveryPartnerApp;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back.'**
  String get welcomeBack;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log in to see today\'s deliveries and payouts.'**
  String get loginSubtitle;

  /// No description provided for @passwordTab.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordTab;

  /// No description provided for @oneTimeCode.
  ///
  /// In en, this message translates to:
  /// **'One-time code'**
  String get oneTimeCode;

  /// No description provided for @yourPassword.
  ///
  /// In en, this message translates to:
  /// **'Your password'**
  String get yourPassword;

  /// No description provided for @searchCountryHint.
  ///
  /// In en, this message translates to:
  /// **'Search country or calling code'**
  String get searchCountryHint;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @otpNotice.
  ///
  /// In en, this message translates to:
  /// **'We\'ll text a 6-digit one-time code to this number.'**
  String get otpNotice;

  /// No description provided for @keepLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Keep me logged in on this phone'**
  String get keepLoggedIn;

  /// No description provided for @needHelp.
  ///
  /// In en, this message translates to:
  /// **'Need help?'**
  String get needHelp;

  /// No description provided for @loginBtn.
  ///
  /// In en, this message translates to:
  /// **'LOG IN'**
  String get loginBtn;

  /// No description provided for @fingerprintSoon.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint login arrives in a later version. Use your password for now.'**
  String get fingerprintSoon;

  /// No description provided for @loginWithFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Log in with fingerprint'**
  String get loginWithFingerprint;

  /// No description provided for @newToVpNexues.
  ///
  /// In en, this message translates to:
  /// **'New to VP Nexues?'**
  String get newToVpNexues;

  /// No description provided for @createPartnerAccount.
  ///
  /// In en, this message translates to:
  /// **'CREATE A PARTNER ACCOUNT'**
  String get createPartnerAccount;

  /// No description provided for @errValidInternational.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid international mobile number'**
  String get errValidInternational;

  /// No description provided for @errEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get errEnterPassword;

  /// No description provided for @errLogin.
  ///
  /// In en, this message translates to:
  /// **'Could not log you in'**
  String get errLogin;

  /// No description provided for @verifyMobileTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify mobile'**
  String get verifyMobileTitle;

  /// No description provided for @sentTo.
  ///
  /// In en, this message translates to:
  /// **'Sent to {phone} · '**
  String sentTo(String phone);

  /// No description provided for @otpCallUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Phone call verification is not available yet.'**
  String get otpCallUnavailable;

  /// No description provided for @otpCallComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Call-based codes are coming soon. Use Resend for now.'**
  String get otpCallComingSoon;

  /// No description provided for @otpDidntGet.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t get it? Get the code on a call'**
  String get otpDidntGet;

  /// No description provided for @verifyingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'VERIFYING…'**
  String get verifyingEllipsis;

  /// No description provided for @verifyContinueBtn.
  ///
  /// In en, this message translates to:
  /// **'VERIFY & CONTINUE'**
  String get verifyContinueBtn;

  /// No description provided for @verifyLoginBtn.
  ///
  /// In en, this message translates to:
  /// **'VERIFY & LOG IN'**
  String get verifyLoginBtn;

  /// No description provided for @devOtpFilled.
  ///
  /// In en, this message translates to:
  /// **'Development OTP: {code} · filled in for you'**
  String devOtpFilled(String code);

  /// No description provided for @needAnotherCode.
  ///
  /// In en, this message translates to:
  /// **'Need another code?'**
  String get needAnotherCode;

  /// No description provided for @resendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String resendIn(num seconds);

  /// No description provided for @resend.
  ///
  /// In en, this message translates to:
  /// **'Resend'**
  String get resend;

  /// No description provided for @errEnterAll6.
  ///
  /// In en, this message translates to:
  /// **'Enter all 6 digits'**
  String get errEnterAll6;

  /// No description provided for @errSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Verification session expired. Please request a new code.'**
  String get errSessionExpired;

  /// No description provided for @errInvalidOtp.
  ///
  /// In en, this message translates to:
  /// **'Invalid OTP. Use {code}'**
  String errInvalidOtp(String code);

  /// No description provided for @errCodeIncorrect.
  ///
  /// In en, this message translates to:
  /// **'The verification code is incorrect.'**
  String get errCodeIncorrect;

  /// No description provided for @errCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'The verification code has expired. Please request a new one.'**
  String get errCodeExpired;

  /// No description provided for @errPhoneVerification.
  ///
  /// In en, this message translates to:
  /// **'Phone verification failed.'**
  String get errPhoneVerification;

  /// No description provided for @demoOtpIs.
  ///
  /// In en, this message translates to:
  /// **'Your demo OTP is {code}'**
  String demoOtpIs(String code);

  /// No description provided for @newCodeCreated.
  ///
  /// In en, this message translates to:
  /// **'A new code was created: {code}'**
  String newCodeCreated(String code);

  /// No description provided for @newCodeSent.
  ///
  /// In en, this message translates to:
  /// **'A new verification code has been sent.'**
  String get newCodeSent;

  /// No description provided for @errResendCode.
  ///
  /// In en, this message translates to:
  /// **'Could not resend the code.'**
  String get errResendCode;

  /// No description provided for @secureAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Secure your account'**
  String get secureAccountTitle;

  /// No description provided for @savePasswordBtn.
  ///
  /// In en, this message translates to:
  /// **'SAVE PASSWORD'**
  String get savePasswordBtn;

  /// No description provided for @saveContinueBtn.
  ///
  /// In en, this message translates to:
  /// **'SAVE & CONTINUE'**
  String get saveContinueBtn;

  /// No description provided for @createPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a password'**
  String get createPasswordTitle;

  /// No description provided for @createPasswordSub.
  ///
  /// In en, this message translates to:
  /// **'You\'ll use it with your mobile number to log in.'**
  String get createPasswordSub;

  /// No description provided for @createPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Create a password'**
  String get createPasswordHint;

  /// No description provided for @showNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Show new password'**
  String get showNewPassword;

  /// No description provided for @hideNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Hide new password'**
  String get hideNewPassword;

  /// No description provided for @strengthLabel.
  ///
  /// In en, this message translates to:
  /// **'Strength: '**
  String get strengthLabel;

  /// No description provided for @pwWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get pwWeak;

  /// No description provided for @pwFair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get pwFair;

  /// No description provided for @pwGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get pwGood;

  /// No description provided for @pwStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get pwStrong;

  /// No description provided for @pwRule8.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get pwRule8;

  /// No description provided for @pwRuleUpper.
  ///
  /// In en, this message translates to:
  /// **'One uppercase letter'**
  String get pwRuleUpper;

  /// No description provided for @pwRuleNumber.
  ///
  /// In en, this message translates to:
  /// **'One number'**
  String get pwRuleNumber;

  /// No description provided for @pwRuleSymbol.
  ///
  /// In en, this message translates to:
  /// **'One symbol (@ # ! %)'**
  String get pwRuleSymbol;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPasswordLabel;

  /// No description provided for @reenterPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Re-enter password'**
  String get reenterPasswordHint;

  /// No description provided for @showConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Show confirm password'**
  String get showConfirmPassword;

  /// No description provided for @hideConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Hide confirm password'**
  String get hideConfirmPassword;

  /// No description provided for @passwordsMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords match'**
  String get passwordsMatch;

  /// No description provided for @passwordsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDontMatch;

  /// No description provided for @unlockFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint'**
  String get unlockFingerprint;

  /// No description provided for @fasterLogin.
  ///
  /// In en, this message translates to:
  /// **'Faster log in on this phone'**
  String get fasterLogin;

  /// No description provided for @errPwChecklist.
  ///
  /// In en, this message translates to:
  /// **'Your password needs all four items in the checklist'**
  String get errPwChecklist;

  /// No description provided for @errPwMismatch.
  ///
  /// In en, this message translates to:
  /// **'The two passwords don\'t match'**
  String get errPwMismatch;

  /// No description provided for @passwordSaved.
  ///
  /// In en, this message translates to:
  /// **'Password saved'**
  String get passwordSaved;

  /// No description provided for @signupCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signupCreateTitle;

  /// No description provided for @sendOtp.
  ///
  /// In en, this message translates to:
  /// **'SEND OTP'**
  String get sendOtp;

  /// No description provided for @alreadyPartnerLogin.
  ///
  /// In en, this message translates to:
  /// **'Already a partner? Log in'**
  String get alreadyPartnerLogin;

  /// No description provided for @joinHarvestCrew.
  ///
  /// In en, this message translates to:
  /// **'JOIN THE HARVEST CREW'**
  String get joinHarvestCrew;

  /// No description provided for @rideWithUs.
  ///
  /// In en, this message translates to:
  /// **'Ride with us. '**
  String get rideWithUs;

  /// No description provided for @earnFresh.
  ///
  /// In en, this message translates to:
  /// **'Earn fresh.'**
  String get earnFresh;

  /// No description provided for @signupTimeNote.
  ///
  /// In en, this message translates to:
  /// **'Takes about 5 minutes. Keep your Aadhaar, driving licence and bank details ready.'**
  String get signupTimeNote;

  /// No description provided for @enterFullLegalName.
  ///
  /// In en, this message translates to:
  /// **'Enter your full legal name'**
  String get enterFullLegalName;

  /// No description provided for @errEnterFullName.
  ///
  /// In en, this message translates to:
  /// **'Enter your full name'**
  String get errEnterFullName;

  /// No description provided for @includeWithoutCode.
  ///
  /// In en, this message translates to:
  /// **'Include your number without the country code.'**
  String get includeWithoutCode;

  /// No description provided for @errValidMobile8to15.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid mobile number with 8–15 digits including the country code.'**
  String get errValidMobile8to15;

  /// No description provided for @cityLabel.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get cityLabel;

  /// No description provided for @cityHint.
  ///
  /// In en, this message translates to:
  /// **'Type or choose your city'**
  String get cityHint;

  /// No description provided for @citiesRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh cities — using the saved list.'**
  String get citiesRefreshFailed;

  /// No description provided for @useCustomCityPrefix.
  ///
  /// In en, this message translates to:
  /// **'Use custom city: '**
  String get useCustomCityPrefix;

  /// No description provided for @startTypingCity.
  ///
  /// In en, this message translates to:
  /// **'Start typing your city name'**
  String get startTypingCity;

  /// No description provided for @howWillDeliver.
  ///
  /// In en, this message translates to:
  /// **'How will you deliver?'**
  String get howWillDeliver;

  /// No description provided for @referralOptional.
  ///
  /// In en, this message translates to:
  /// **'Referral code (optional)'**
  String get referralOptional;

  /// No description provided for @referralExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. VPN-ANNA25'**
  String get referralExample;

  /// No description provided for @leaveBlankNoCode.
  ///
  /// In en, this message translates to:
  /// **'Leave blank if you don\'t have a code.'**
  String get leaveBlankNoCode;

  /// No description provided for @agreeToPrefix.
  ///
  /// In en, this message translates to:
  /// **'I agree to the '**
  String get agreeToPrefix;

  /// No description provided for @partnerTerms.
  ///
  /// In en, this message translates to:
  /// **'Partner terms'**
  String get partnerTerms;

  /// No description provided for @andWord.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get andWord;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @errEnterOrChooseCity.
  ///
  /// In en, this message translates to:
  /// **'Enter or choose your city'**
  String get errEnterOrChooseCity;

  /// No description provided for @errSelectCityFromList.
  ///
  /// In en, this message translates to:
  /// **'Please select a city from the available city list'**
  String get errSelectCityFromList;

  /// No description provided for @errAcceptTerms.
  ///
  /// In en, this message translates to:
  /// **'Please accept the partner terms to continue'**
  String get errAcceptTerms;

  /// No description provided for @errInvalidIndianMobile.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 10-digit Indian mobile number (+91)'**
  String get errInvalidIndianMobile;

  /// No description provided for @errInvalidPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid mobile number.'**
  String get errInvalidPhoneNumber;

  /// No description provided for @errTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get errTooManyAttempts;

  /// No description provided for @errSmsLimit.
  ///
  /// In en, this message translates to:
  /// **'SMS verification limit reached. Please try again later.'**
  String get errSmsLimit;

  /// No description provided for @errAppNotAuthorized.
  ///
  /// In en, this message translates to:
  /// **'This app is not authorised for Firebase phone verification.'**
  String get errAppNotAuthorized;

  /// No description provided for @errUnableSendCode.
  ///
  /// In en, this message translates to:
  /// **'Unable to send the verification code.'**
  String get errUnableSendCode;

  /// No description provided for @errSendCodeRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not send the verification code. Please try again.'**
  String get errSendCodeRetry;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'en',
    'hi',
    'kn',
    'ml',
    'ms',
    'si',
    'ta',
    'te',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'ms':
      {
        switch (locale.countryCode) {
          case 'SG':
            return AppLocalizationsMsSg();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'kn':
      return AppLocalizationsKn();
    case 'ml':
      return AppLocalizationsMl();
    case 'ms':
      return AppLocalizationsMs();
    case 'si':
      return AppLocalizationsSi();
    case 'ta':
      return AppLocalizationsTa();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
