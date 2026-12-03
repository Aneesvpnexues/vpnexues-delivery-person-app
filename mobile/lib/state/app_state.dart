import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../core/api_client.dart';
import '../core/format.dart';

class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSessionExpired = () {
      partner = null;
      settings = {};
      unread = 0;

      if (!_disposed) {
        notifyListeners();
      }
    };
  }

  final ApiClient api;

  bool booting = true;
  bool offline = false;
  Future<void>? _resuming;
  Map<String, dynamic>? partner;
  Map<String, dynamic> settings = {};

  // Frontend-only document selections shared by signup and My Documents.
  // These remain in memory for the current app session; no files are sent to an API.
  final Map<String, Map<String, dynamic>> localDocuments = {};

  static String documentTypeKey(String type) {
    switch (type) {
      case 'dl':
      case 'driving_licence':
        return 'driving_licence';
      case 'rc':
      case 'vehicle_rc':
        return 'vehicle_rc';
      default:
        return type;
    }
  }

  Map<String, dynamic>? getLocalDocument(String type) =>
      localDocuments[documentTypeKey(type)];

  void saveLocalDocument({
    required String type,
    required Uint8List bytes,
    required String fileName,
    String? number,
    DateTime? validUntil,
    bool consent = true,
  }) {
    final key = documentTypeKey(type);
    localDocuments[key] = {
      'type': key,
      'status': 'uploaded',
      'bytes': bytes,
      'fileName': fileName,
      'numberMasked': number == null || number.trim().isEmpty
          ? ''
          : 'ΓÇóΓÇóΓÇóΓÇó ${number.trim().length > 4 ? number.trim().substring(number.trim().length - 4) : number.trim()}',
      'validUntil': validUntil?.toIso8601String(),
      'consent': consent,
      'submittedAt': DateTime.now().toIso8601String(),
    };
    notifyListeners();
  }

  void clearLocalDocument(String type) {
    localDocuments.remove(documentTypeKey(type));
    notifyListeners();
  }

  List<Map<String, dynamic>> cities = [];
  bool citiesLoading = false;
  bool citiesFailed = false;

  int unread = 0;

  // Shared bottom-navigation selection so deep screens can return to Home.
  int homeTabIndex = 0;

  // Demo orders live in memory only; they do not require the backend.
  final List<Map<String, dynamic>> demoOrders = [];

  void setHomeTabIndex(int index) {
    homeTabIndex = index.clamp(0, 3).toInt();
    if (!_disposed) notifyListeners();
  }

  void upsertDemoOrder(Map<String, dynamic> order) {
    final id = asString(order['id']);
    final index = demoOrders.indexWhere((item) => asString(item['id']) == id);
    final copy = Map<String, dynamic>.from(order);
    if (index >= 0) {
      demoOrders[index] = copy;
    } else {
      demoOrders.insert(0, copy);
    }
    if (!_disposed) notifyListeners();
  }

  // Demo earnings are calculated from delivered demo orders only.
  // The delivery timestamp is stored in the delivered timeline event.
  DateTime? _demoDeliveredAt(Map<String, dynamic> order) {
    final raw =
        order['deliveredAt'] ?? order['completedAt'] ?? order['updatedAt'];
    if (raw is DateTime) return raw;
    final parsed = DateTime.tryParse(asString(raw));
    if (parsed != null) return parsed;

    final timeline = mapList(order['timeline']);
    for (final event in timeline.reversed) {
      if (asString(event['status']).toLowerCase() == 'delivered') {
        final at = event['at'];
        if (at is DateTime) return at;
        return DateTime.tryParse(asString(at));
      }
    }
    return null;
  }

  List<Map<String, dynamic>> demoDeliveredOrdersFor(String range) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));

    return demoOrders.where((order) {
      if (asString(order['status']).toLowerCase() != 'delivered') {
        return false;
      }

      final deliveredAt = _demoDeliveredAt(order);
      if (deliveredAt == null) return false;
      final date = DateTime(
        deliveredAt.year,
        deliveredAt.month,
        deliveredAt.day,
      );

      switch (range) {
        case 'today':
          return date == today;
        case 'week':
          return !date.isBefore(weekStart) && !date.isAfter(today);
        case 'month':
          return date.year == now.year && date.month == now.month;
        case 'year':
          return date.year == now.year;
        case 'all':
          return true;
        default:
          return false;
      }
    }).toList();
  }

  int demoOrderEarning(Map<String, dynamic> order) {
    final saved = asInt(order['earningPaise']);
    return saved > 0
        ? saved
        : asInt(order['payBasePaise']) +
              asInt(order['payDistancePaise']) +
              asInt(order['tipPaise']);
  }

  int demoEarningsFor(String range) {
    return demoDeliveredOrdersFor(range)
        .fold<int>(0, (total, order) => total + demoOrderEarning(order));
  }

  int demoBasePayFor(String range) =>
      demoDeliveredOrdersFor(range)
          .fold<int>(0, (total, order) => total + asInt(order['payBasePaise']));

  int demoDistancePayFor(String range) => demoDeliveredOrdersFor(range)
      .fold<int>(0, (total, order) => total + asInt(order['payDistancePaise']));

  int demoExtrasFor(String range) =>
      demoDeliveredOrdersFor(range)
          .fold<int>(0, (total, order) => total + asInt(order['tipPaise']));

  int get demoDeliveriesToday => demoDeliveredOrdersFor('today').length;
  int get demoEarningsToday => demoEarningsFor('today');
  int get demoAvailableEarnings => demoEarningsFor('all');

  bool _disposed = false;
  Future<void>? _bootFuture;

  bool get loggedIn => partner != null;

  bool get online => asBool(partner?['isOnline']);

  String get name => asString(partner?['fullName'], 'Partner');

  String get kycStatus => asString(partner?['kycStatus'], 'not_started');

  /// Signup draft stored locally.
  Map<String, dynamic> get signupDraft => api.getSignupDraft() ?? {};

  Future<void> saveSignupDraft(Map<String, dynamic> draft) {
    return api.saveSignupDraft(draft);
  }

  Future<void> saveLoginPhone(String phone) {
    return api.saveLoginPhone(phone);
  }

  // --------------------------------------------------
  // DARK MODE
  // --------------------------------------------------

  /// Returns true when Dark Mode is enabled.
  ///
  /// The preference is stored in partner settings
  /// under the key 'darkModeAtNight'.
  bool get isDarkMode => asBool(settings['darkModeAtNight']);

  // --------------------------------------------------
  // LOCALIZATION TEST MODE
  // --------------------------------------------------

  // Temporary test-mode identifier.
  bool get isLocalizationTestMode => partner?['id'] == 999;

  // --------------------------------------------------
  // APP LANGUAGE / LOCALE
  // --------------------------------------------------

  /// Normal app mode:
  /// Read the saved language from the backend partner profile.
  ///
  /// Localization test mode:
  /// Read the temporary language from local settings.
  ///
  /// Supported backend languages:
  /// en, ta, hi, ml, te, kn
  Locale get locale {
    final String lang = isLocalizationTestMode
        ? asString(settings['language'], 'en')
        : asString(partner?['language'], asString(settings['language'], 'en'));

    switch (lang) {
      case 'en':
        return const Locale('en');

      case 'ta':
        return const Locale('ta');

      case 'hi':
        return const Locale('hi');

      case 'ml':
        return const Locale('ml');

      case 'te':
        return const Locale('te');

      case 'kn':
        return const Locale('kn');

      default:
        return const Locale('en');
    }
  }

  // --------------------------------------------------
  // LOCAL SETTINGS UPDATE
  // --------------------------------------------------

  /// Updates settings locally without calling the backend.
  /// Used for temporary localization testing and local UI updates.
  void updateLocalSettings(Map<String, dynamic> patch) {
    settings = {...settings, ...patch};

    // Persist locally as well as in memory: navigating away and reopening a
    // screen, or restarting the app, must keep the user's choices.
    api.saveLocalSettings(settings);

    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Applies a language immediately so the whole app switches without waiting
  /// for the network round-trip, then persists it to the partner profile.
  Future<void> saveLanguage(String code) async {
    applyLocalLanguage(code);
    if (api.isLocalSession) return;

    try {
      await api.patch('/v1/me', body: {'language': code});
      await loadMe();
    } on ApiException catch (e) {
      // Keep the locally applied language when only the connection failed.
      if (e.status != 0) rethrow;
    }
  }

  /// Updates the in-memory profile language and notifies the MaterialApp.
  void applyLocalLanguage(String code) {
    if (partner != null) {
      partner = {...partner!, 'language': code};
    }
    settings = {...settings, 'language': code};
    api.saveLocalSettings(settings);
    _notify();
  }

  // --------------------------------------------------
  // SESSION VALIDATION
  // --------------------------------------------------

  static bool _invalidSession(ApiException e) =>
      e.status == 401 ||
      e.code == 'UNAUTHENTICATED' ||
      e.code == 'INVALID_SESSION' ||
      e.code == 'REVOKED';

  void _clearSessionState() {
    partner = null;
    settings = {};
    unread = 0;
  }

  // --------------------------------------------------
  // APP INITIALIZATION
  // --------------------------------------------------

  Future<void> boot() {
    return _bootFuture ??= _runBoot();
  }

  Future<void> _runBoot() async {
    booting = true;

    try {
      // Restore credentials from platform-backed secure storage, flush any
      // logout that could not reach the server, then validate the session.
      await api.restore();
      await api.flushPendingLogout();

      // Show the last known preferences immediately; the server response
      // below replaces them with the authoritative values when available.
      settings = api.getLocalSettings();

      await loadCities();
      if (api.hasSession) {
        if (api.isLocalSession) {
          // Restore the locally saved profile instead of calling /v1/me.
          partner = api.getLocalPartner();
          if (partner == null) {
            final phone = api.accessToken?.replaceFirst('dev-', '') ?? '';
            partner = <String, dynamic>{
              'id': 'dev',
              'fullName': phone.isEmpty ? 'Partner' : phone,
              'phone': phone,
              'isOnline': false,
              'kycStatus': 'not_started',
            };
            await api.saveLocalPartner(partner!);
          }
          offline = true;
        } else {
          await api.ensureFreshToken();
          await loadMe();
          offline = false;
        }
      } else {
        offline = false;
      }
    } on ApiException catch (e) {
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        // Network/server errors must not destroy a valid stored session.
        offline = true;
      }
    } catch (e, stack) {
      debugPrint('App initialization failed: $e');
      debugPrintStack(stackTrace: stack);
      offline = true;
    } finally {
      booting = false;

      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Called when the app returns to the foreground. Shares the single-flight
  /// refresh with boot so startup and resume cannot double-spend a token.
  Future<void> resumeSession() {
    if (booting || !api.hasSession) return Future.value();
    return _resuming ??= _doResume().whenComplete(() => _resuming = null);
  }

  Future<void> _doResume() async {
    try {
      await api.flushPendingLogout();
      if (api.isLocalSession) {
        partner = api.getLocalPartner() ?? partner;
        offline = true;
      } else {
        await api.ensureFreshToken();
        await loadMe();
        offline = false;
      }
    } on ApiException catch (e) {
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        offline = true;
      }
    } catch (e) {
      debugPrint('Session resume failed: $e');
      offline = true;
    }

    if (!_disposed) {
      notifyListeners();
    }
  }

  // --------------------------------------------------
  // CITIES
  // --------------------------------------------------

  Future<void> loadCities() async {
    if (citiesLoading) return;

    citiesLoading = true;
    citiesFailed = false;

    if (!_disposed) {
      notifyListeners();
    }

    try {
      cities = mapList(await api.get('/v1/cities'));
      citiesFailed = cities.isEmpty;
    } catch (e) {
      citiesFailed = true;
      debugPrint('Cities loading failed: $e');
    } finally {
      citiesLoading = false;

      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  // --------------------------------------------------
  // LOAD PARTNER DETAILS AND SETTINGS
  // --------------------------------------------------

  Future<void> loadMe() async {
    if (api.isLocalSession) {
      partner = api.getLocalPartner() ?? partner;
      if (!_disposed) notifyListeners();
      return;
    }

    final res = await api.get('/v1/me');

    partner = Map<String, dynamic>.from(res as Map);

    // Notify immediately after authentication succeeds.
    if (!_disposed) {
      notifyListeners();
    }

    // Awaited so callers of boot()/login() observe a fully hydrated state
    // (settings + unread badge) before they continue.
    await _loadSettings();
    await refreshUnread();
  }

  Future<void> _loadSettings() async {
    try {
      final result = await api.get('/v1/me/settings');

      final local = api.getLocalSettings();
      final remote = result is Map
          ? Map<String, dynamic>.from(result)
          : <String, dynamic>{};

      // Merge so a temporarily empty response cannot wipe choices the user
      // already made; the server still wins for every key it returns.
      settings = {...local, ...remote};
      await api.saveLocalSettings(settings);

      if (!_disposed) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Settings loading failed: $e');
    }
  }

  // --------------------------------------------------
  // NOTIFICATIONS
  // --------------------------------------------------

  Future<void> refreshUnread() async {
    try {
      final result = await api.get('/v1/notifications', query: {'limit': '1'});

      unread = result is Map ? asInt(result['unreadCount']) : 0;

      if (!_disposed) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Notification loading failed: $e');
    }
  }

  // --------------------------------------------------
  // PHONE / PASSWORD LOGIN
  // --------------------------------------------------

  Future<void> login(String phone, String password) async {
    final res = await api.post(
      '/v1/auth/login',
      body: {'phone': phone, 'password': password},
    );

    await api.setTokens(Map<String, dynamic>.from(res as Map));

    await loadMe();
  }

  /// Dev-mode login: opens a local session without calling the backend, so
  /// the app can be used fully offline.
  Future<void> loginLocally(String phone) async {
    await api.setTokens({'accessToken': 'dev-$phone', 'refreshToken': 'dev'});

    partner = <String, dynamic>{
      'id': 'dev',
      'fullName': phone,
      'phone': phone,
      'isOnline': true,
      'kycStatus': 'not_started',
    };
    await api.saveLocalPartner(partner!);
    offline = true;

    if (!_disposed) {
      notifyListeners();
    }
  }

  // --------------------------------------------------
  // SIGNUP
  // --------------------------------------------------

  /// Temporary dev OTP accepted to verify a mobile number without the backend.
  static const String devOtpCode = '123456';

  Future<Map<String, dynamic>> signupStart({
    required String fullName,
    required String phone,
    required int cityId,
    required String vehicleType,
    String? referralCode,
  }) async {
    final body = <String, dynamic>{
      'fullName': fullName,
      'phone': phone,
      'cityId': cityId,
      'vehicleType': vehicleType,
      'acceptedTerms': true,
    };
    // Referral codes are optional: omit the key entirely when blank so the
    // backend does not reject an explicit null.
    final referral = referralCode?.trim();
    if (referral != null && referral.isNotEmpty) {
      body['referralCode'] = referral;
    }

    final res = await api.post('/v1/auth/signup/start', body: body);

    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> signupVerify(String phone, String code) async {
    try {
      final res = await api.post(
        '/v1/auth/signup/verify',
        body: {'phone': phone, 'code': code},
      );

      await api.setTokens(Map<String, dynamic>.from(res as Map));

      await loadMe();
      return;
    } on ApiException catch (e) {
      // The server answered (wrong/expired code, rate limit, ΓÇª): surface it.
      if (e.status != 0) rethrow;
      // status 0 = unreachable network ΓåÆ fall through to the dev bypass.
    }

    // Temporary dev bypass: accept the code and set a local session without
    // calling the backend. Only reached when the backend cannot be reached.
    await api.setTokens({'accessToken': 'dev-$phone', 'refreshToken': 'dev'});

    final draft = signupDraft;
    partner = <String, dynamic>{
      ...draft,
      'id': 'dev',
      'fullName': asString(draft['fullName'], 'Partner'),
      'phone': phone,
      'isOnline': false,
      'kycStatus': 'not_started',
    };
    await api.saveLocalPartner(partner!);
    offline = true;
    if (!_disposed) notifyListeners();
  }

  /// Creates a partner account after Firebase has verified the phone number.
  /// The backend verifies the Firebase ID token and returns the app session.
  Future<void> firebaseSignup({required String idToken}) async {
    final draft = signupDraft;
    final cityId = int.tryParse(draft['cityId']?.toString() ?? '');
    if (cityId == null) {
      throw Exception('Please select a valid city from the city list.');
    }

    final phone =
        draft['phoneE164']?.toString() ??
        '${draft['countryCode'] ?? ''}${draft['phone'] ?? ''}';
    if (!phone.startsWith('+')) {
      throw Exception(
        'The signup phone number is not in international format.',
      );
    }

    final body = <String, dynamic>{
      'idToken': idToken,
      'fullName': draft['fullName'],
      'phone': phone,
      'cityId': cityId,
      'vehicleType': draft['vehicleType'],
      'acceptedTerms': draft['acceptedTerms'] == true,
    };
    final referral = draft['referralCode']?.toString().trim();
    if (referral != null && referral.isNotEmpty) {
      body['referralCode'] = referral;
    }

    final response = await api.post(
      '/v1/auth/signup/firebase',
      auth: false,
      body: body,
    );

    await api.setTokens(Map<String, dynamic>.from(response as Map));
    offline = false;
    await loadMe();
    if (!_disposed) notifyListeners();
  }

  // --------------------------------------------------
  // OTP LOGIN
  // --------------------------------------------------

  Future<Map<String, dynamic>> loginOtpStart(String phone) async {
    final res = await api.post(
      '/v1/auth/login/otp/start',
      body: {'phone': phone},
    );

    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> loginOtpVerify(String phone, String code) async {
    final res = await api.post(
      '/v1/auth/login/otp/verify',
      body: {'phone': phone, 'code': code},
    );

    await api.setTokens(Map<String, dynamic>.from(res as Map));

    await loadMe();
  }

  // --------------------------------------------------
  // PASSWORD
  // --------------------------------------------------

  Future<void> setPassword(String password) async {
    await api.post('/v1/auth/password', body: {'password': password});
  }

  Future<Map<String, dynamic>> resetStart(String phone) async {
    final res = await api.post(
      '/v1/auth/password/reset/start',
      body: {'phone': phone},
    );

    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> resetVerify(String phone, String code, String password) async {
    await api.post(
      '/v1/auth/password/reset/verify',
      body: {'phone': phone, 'code': code, 'password': password},
    );
  }

  // --------------------------------------------------
  // ONLINE / OFFLINE
  // --------------------------------------------------

  Future<void> toggleOnline(bool value) async {
    final res = await api.put('/v1/me/online', body: {'online': value});

    partner?['isOnline'] = res is Map ? res['online'] : value;

    if (!_disposed) {
      notifyListeners();
    }
  }

  // --------------------------------------------------
  // SAVE SETTINGS
  // --------------------------------------------------

  /// Saves preferences to the backend settings endpoint.
  /// Do not use this method to save the application language.
  Future<void> saveSettings(Map<String, dynamic> patch) async {
    final res = await api.patch('/v1/me/settings', body: patch);

    settings = res is Map
        ? Map<String, dynamic>.from(res)
        : {...settings, ...patch};

    if (!_disposed) {
      notifyListeners();
    }
  }

  // --------------------------------------------------
  // SAVE PROFILE
  // --------------------------------------------------

  /// Updates partner profile fields, including application language.
  Future<void> saveProfile(Map<String, dynamic> patch) async {
    await api.patch('/v1/me', body: patch);

    await loadMe();
  }

  // --------------------------------------------------
  // LOGOUT
  // --------------------------------------------------

  Future<void> logout() async {
    final token = api.refreshToken;
    if (token != null) {
      try {
        await api.post(
          '/v1/auth/logout',
          body: {'refreshToken': token},
          auth: false,
          timeout: const Duration(seconds: 15),
        );
      } on ApiException catch (e) {
        if (e.status == 0 || e.status >= 500) {
          // Offline/server failure: keep a one-shot revocation token in secure
          // storage and flush it on the next boot or resume.
          await api.clear(retainForRevocation: true);
          await api.clearLocalPartner();
          _clearSessionState();
          offline = true;
          _notify();
          return;
        }
        // 401/404 means the session is already invalid on the server.
      } catch (e) {
        debugPrint('Remote logout failed: $e');
        await api.clear(retainForRevocation: true);
        await api.clearLocalPartner();
        _clearSessionState();
        offline = true;
        _notify();
        return;
      }
    }
    await api.clear();
    await api.clearLocalPartner();
    _clearSessionState();
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
