import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../core/api_client.dart';
import '../core/delivery_order_listener.dart';
import '../core/firebase_startup.dart';
import '../core/format.dart';
import '../core/token_vault.dart';

class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSessionExpired = _handleSessionExpired;
  }

  final ApiClient api;

  bool booting = true;
  bool offline = false;
  bool retrying = false;
  bool firebaseReady = false;
  String? firebaseNotice;
  Future<void>? _resuming;
  Map<String, dynamic>? partner;
  CachedPartnerProfile? cachedPartner;
  Map<String, dynamic> settings = {};

  // Frontend-only document selections shared by signup and My Documents.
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
      'status': 'in_review',
      'bytes': bytes,
      'fileName': fileName,
      'numberMasked': number == null || number.trim().isEmpty
          ? ''
          : '**** ${number.trim().length > 4 ? number.trim().substring(number.trim().length - 4) : number.trim()}',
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
  int homeTabIndex = 0;
  final Map<String, Map<String, dynamic>> earningsByRange = {};

  /// Ranges whose most recent refresh request failed. A range can have both
  /// cached data (`earningsByRange`) and a failed refresh (stale/cached), or
  /// no data at all (unavailable) — these are distinct from a confirmed zero.
  final Map<String, bool> _earningsFailed = {};

  // Online-status request sequencing (AUD-006).
  int _onlineRequestSeq = 0;
  int _onlineAppliedSeq = 0;
  int _onlinePending = 0;

  /// True while an online-status request is in flight.
  bool get onlinePending => _onlinePending > 0;

  // Bumped whenever locally stored demo orders change so OrdersTab can reload
  // only for relevant state changes instead of every notification.
  int _ordersRevision = 0;
  int get ordersRevision => _ordersRevision;

  // Demo/trial orders kept locally so the Orders tab can reflect demo progress.
  final List<Map<String, dynamic>> demoOrders = [];

  void upsertDemoOrder(Map<String, dynamic> order) {
    final id = asString(order['id']);
    final copy = Map<String, dynamic>.from(order);
    final index = id.isEmpty
        ? -1
        : demoOrders.indexWhere((o) => asString(o['id']) == id);
    if (index >= 0) {
      demoOrders[index] = copy;
    } else {
      demoOrders.insert(0, copy);
    }
    _ordersRevision++;
    _notify();
  }

  void setHomeTabIndex(int index) {
    homeTabIndex = index.clamp(0, 3).toInt();
    _notify();
  }

  DateTime? _demoDeliveredAt(Map<String, dynamic> order) {
    final raw = order['deliveredAt'] ?? order['completedAt'] ?? order['updatedAt'];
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
      if (asString(order['status']).toLowerCase() != 'delivered') return false;
      final deliveredAt = _demoDeliveredAt(order);
      if (deliveredAt == null) return false;
      final date = DateTime(deliveredAt.year, deliveredAt.month, deliveredAt.day);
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

  int demoEarningsFor(String range) => demoDeliveredOrdersFor(range)
      .fold<int>(0, (total, order) => total + demoOrderEarning(order));

  int demoBasePayFor(String range) => demoDeliveredOrdersFor(range)
      .fold<int>(0, (total, order) => total + asInt(order['payBasePaise']));

  int demoDistancePayFor(String range) => demoDeliveredOrdersFor(range)
      .fold<int>(0, (total, order) => total + asInt(order['payDistancePaise']));

  int demoExtrasFor(String range) => demoDeliveredOrdersFor(range)
      .fold<int>(0, (total, order) => total + asInt(order['tipPaise']));

  int get demoDeliveriesToday => demoDeliveredOrdersFor('today').length;
  int get demoEarningsToday => demoEarningsFor('today');
  int get demoAvailableEarnings => demoEarningsFor('all');

  Map<String, dynamic>? earningsFor(String range) => earningsByRange[range];
  int get todayEarningsPaise => asInt(earningsByRange['today']?['netPaise']);
  int get todayDeliveries => asInt(earningsByRange['today']?['deliveries']);

  /// Whether a summary has ever been loaded for [range]. Combined with
  /// [isEarningsUnavailableFor] this separates confirmed zero from missing data.
  bool hasEarningsFor(String range) => earningsByRange.containsKey(range);

  /// The last refresh for [range] failed. If [hasEarningsFor] is also true the
  /// shown values are cached (stale); otherwise earnings are unavailable.
  bool isEarningsFailedFor(String range) => _earningsFailed[range] == true;

  bool isEarningsUnavailableFor(String range) =>
      isEarningsFailedFor(range) && !hasEarningsFor(range);

  bool isEarningsCachedFor(String range) =>
      isEarningsFailedFor(range) && hasEarningsFor(range);

  int? get availableBalancePaiseOrNull {
    final today = earningsByRange['today'];
    if (today != null && today.containsKey('availableBalancePaise')) {
      return asInt(today['availableBalancePaise']);
    }
    for (final entry in earningsByRange.values) {
      if (entry.containsKey('availableBalancePaise')) {
        return asInt(entry['availableBalancePaise']);
      }
    }
    return null;
  }

  int get availableBalancePaise => availableBalancePaiseOrNull ?? 0;

  void setEarningsSummary(String range, Map<String, dynamic> summary) {
    earningsByRange[range] = Map<String, dynamic>.from(summary);
    _earningsFailed.remove(range);
    _notify();
  }

  Future<Map<String, dynamic>?> refreshEarnings({
    String range = 'today',
  }) async {
    if (!loggedIn) return earningsByRange[range];
    final epoch = api.sessionGeneration;
    try {
      final res = await api.get(
        '/v1/earnings/summary',
        query: {'range': range},
      );
      // Discard responses that arrive after the account/session changed.
      if (epoch != api.sessionGeneration) return null;
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        earningsByRange[range] = map;
        _earningsFailed.remove(range);
        _notify();
        return map;
      }
      _earningsFailed[range] = true;
      _notify();
    } catch (_) {
      if (epoch != api.sessionGeneration) return null;
      _earningsFailed[range] = true;
      _notify();
    }
    return earningsByRange[range];
  }

  Future<void> refreshAllEarnings() async {
    if (!loggedIn) return;
    final ranges = <String>{'today', ...earningsByRange.keys};
    await Future.wait(ranges.map((r) => refreshEarnings(range: r)));
  }

  bool _disposed = false;
  Future<void>? _bootFuture;
  int _authGeneration = 0;

  static String displayNameFrom(
    String? raw, {
    String? phone,
    String fallback = 'Partner',
  }) {
    final name = (raw ?? '').trim();
    if (name.isEmpty) return fallback;
    final nameDigits = name.replaceAll(RegExp(r'\D'), '');
    final phoneDigits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (nameDigits.length >= 10 &&
        (phoneDigits.isNotEmpty &&
            (nameDigits == phoneDigits ||
                phoneDigits.endsWith(nameDigits) ||
                nameDigits.endsWith(phoneDigits)))) {
      return fallback;
    }
    // If name is just digits and looks like a phone number, don't show it as a name.
    if (RegExp(r'^\+?[\d\s-]{8,}$').hasMatch(name)) return fallback;
    return name;
  }

  bool get loggedIn => partner != null;
  String? get partnerId {
    final id = partner?['id']?.toString();
    return id == null || id.isEmpty ? null : id;
  }

  bool get online => asBool(partner?['isOnline']);
  String get name => displayNameFrom(
    asString(partner?['fullName']),
    phone: asString(partner?['phone']),
  );
  String get kycStatus => asString(partner?['kycStatus'], 'not_started');
  String get accountStatus => asString(partner?['status'], 'onboarding');

  Map<String, dynamic> get signupDraft => api.getSignupDraft() ?? {};
  Future<void> saveSignupDraft(Map<String, dynamic> draft) =>
      api.saveSignupDraft(draft);
  bool payoutDraftPrimary = true;
  bool payoutDraftBackup = true;
  Future<void> saveLoginPhone(String phone) => api.saveLoginPhone(phone);

  bool get isDarkMode => asBool(settings['darkModeAtNight']);
  bool get isLocalizationTestMode => partner?['id'] == 999;

  Locale get locale {
    // The language picked on this phone wins over the server value.
    final String lang = asString(
      settings['appLanguage'],
      isLocalizationTestMode
          ? asString(settings['language'], 'en')
          : asString(
              partner?['language'],
              asString(settings['language'], 'en'),
            ),
    );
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

  void updateLocalSettings(Map<String, dynamic> patch) {
    settings = {...settings, ...patch};
    api.saveLocalSettings(settings);
    _notify();
  }

  Future<void> saveLanguage(String code) async {
    applyLocalLanguage(code);
    try {
      await api.patch('/v1/me', body: {'language': code});
      await loadMe();
    } on ApiException catch (e) {
      if (e.status != 0) rethrow;
    }
  }

  void applyLocalLanguage(String code) {
    if (partner != null) partner = {...partner!, 'language': code};
    settings = {...settings, 'language': code, 'appLanguage': code};
    api.saveLocalSettings(settings);
    _notify();
  }

  void _handleSessionExpired() {
    _authGeneration++;
    unawaited(
      DeliveryOrderListener.instance
          .setOnline(false, partnerId: '')
          .catchError((Object e) {
            debugPrint('Delivery order listener stop failed: $e');
          }),
    );
    _clearSessionState();
    earningsByRange.clear();
    localDocuments.clear();
    demoOrders.clear();
    offline = false;
    _notify();
  }

  static bool _invalidSession(ApiException e) =>
      e.status == 401 ||
      e.code == 'UNAUTHENTICATED' ||
      e.code == 'INVALID_SESSION' ||
      e.code == 'REVOKED' ||
      e.code == 'INVALID_PROFILE' ||
      e.code == 'SESSION_IDENTITY_MISMATCH';

  void _clearSessionState() {
    partner = null;
    cachedPartner = null;
    final lang = settings['appLanguage'];
    settings = {'appLanguage': ?lang};
    api.saveLocalSettings(settings);
    cities = [];
    citiesFailed = false;
    unread = 0;
    _earningsFailed.clear();
    _onlineRequestSeq = 0;
    _onlineAppliedSeq = 0;
    _onlinePending = 0;
  }

  Future<void> _handleAuthBootstrapFailure(
    Object error, {
    required int attempt,
    required int sessionEpoch,
  }) async {
    if (attempt != _authGeneration) return;
    // An error raised for an earlier session must not clear a newer session's
    // state. A negative epoch means no session was established by this attempt.
    if (sessionEpoch >= 0 && sessionEpoch != api.sessionGeneration) return;
    _clearSessionState();
    final definitive =
        error is ApiException &&
        (_invalidSession(error) ||
            error.code == 'INVALID_PROFILE' ||
            error.code == 'SESSION_IDENTITY_MISMATCH');
    if (sessionEpoch >= 0 && definitive) {
      await api.clearIfSessionGeneration(sessionEpoch);
    } else if (sessionEpoch >= 0 &&
        error is ApiException &&
        (error.status == 0 || error.status >= 500)) {
      offline = true;
    }
    _notify();
  }

  /// Records the non-fatal Firebase startup result for UI notice and gating.
  void applyFirebaseStartup(FirebaseStartupResult result) {
    firebaseReady = result.ready;
    firebaseNotice = result.ready ? null : result.message;
    _notify();
  }

  void dismissFirebaseNotice() {
    firebaseNotice = null;
    _notify();
  }

  /// Retries startup data after a network failure without discarding tokens.
  Future<void> retryAfterOffline() async {
    if (booting || retrying) return;
    final epoch = api.sessionGeneration;
    retrying = true;
    _notify();
    try {
      await api.flushPendingLogout();
      if (epoch != api.sessionGeneration) return;
      await loadCities();
      if (epoch != api.sessionGeneration) return;
      if (api.hasSession) {
        await api.ensureFreshToken();
        if (epoch != api.sessionGeneration) return;
        await loadMe();
      }
      offline = citiesFailed;
    } on ApiException catch (e) {
      if (epoch != api.sessionGeneration) return;
      if (_invalidSession(e)) {
        // expireSession() only clears the generation it was called for and
        // notifies the session-expired handler to reset in-memory state.
        await api.expireSession();
      } else {
        offline = true;
      }
    } catch (_) {
      if (epoch != api.sessionGeneration) return;
      offline = true;
    } finally {
      retrying = false;
      _notify();
    }
  }

  Future<void> boot() {
    return _bootFuture ??= _runBoot();
  }

  Future<void> _runBoot() async {
    final epoch = api.sessionGeneration;
    booting = true;
    try {
      await api.restore();
      settings = api.getLocalSettings();
      await api.flushPendingLogout();
      if (epoch != api.sessionGeneration) return;
      cachedPartner = await api.readCachedPartnerProfile();
      if (epoch != api.sessionGeneration) return;
      await loadCities();
      if (epoch != api.sessionGeneration) return;
      if (api.hasSession) {
        await api.ensureFreshToken();
        if (epoch != api.sessionGeneration) return;
        await loadMe();
        if (epoch != api.sessionGeneration) return;
        try {
          await DeliveryOrderListener.instance.setOnline(
            online,
            partnerId: asString(partner?['id']),
          );
        } catch (e) {
          debugPrint('Delivery order listener setup failed: $e');
        }
      }
      offline = citiesFailed ? true : false;
    } on ApiException catch (e) {
      // Errors from an earlier session must not touch the current session.
      if (epoch != api.sessionGeneration) return;
      if (_invalidSession(e)) {
        await api.expireSession();
      } else {
        // Network/server errors must not destroy a valid stored session.
        // Cached profile data stays display-only; `partner` is only set from a
        // profile the server has just validated for the current session.
        offline = true;
        if (api.hasSession && partner == null) {
          cachedPartner = await api.readCachedPartnerProfile();
          if (epoch != api.sessionGeneration) return;
        }
      }
    } catch (_) {
      if (epoch != api.sessionGeneration) return;
      offline = true;
    } finally {
      booting = false;
      _notify();
    }
  }

  /// Called when the app returns to the foreground. Shares the single-flight
  /// refresh with boot so startup and resume cannot double-spend a token.
  Future<void> resumeSession() {
    if (booting || !api.hasSession) return Future.value();
    return _resuming ??= _doResume().whenComplete(() => _resuming = null);
  }

  Future<void> _doResume() async {
    final epoch = api.sessionGeneration;
    try {
      await api.flushPendingLogout();
      if (epoch != api.sessionGeneration) return;
      await api.ensureFreshToken();
      if (epoch != api.sessionGeneration) return;
      await loadMe();
      if (epoch != api.sessionGeneration) return;
      offline = false;
    } on ApiException catch (e) {
      if (epoch != api.sessionGeneration) return;
      if (_invalidSession(e)) {
        await api.expireSession();
      } else {
        offline = true;
      }
    } catch (_) {
      if (epoch != api.sessionGeneration) return;
      offline = true;
    }
    _notify();
  }

  Future<void> loadCities() async {
    if (citiesLoading) return;
    citiesLoading = true;
    citiesFailed = false;
    _notify();
    try {
      cities = mapList(await api.get('/v1/cities'));
      citiesFailed = cities.isEmpty;
    } catch (e) {
      citiesFailed = true;
      debugPrint('Cities loading failed: $e');
    } finally {
      citiesLoading = false;
      _notify();
    }
  }

  Future<void> loadMe() async {
    final epoch = api.sessionGeneration;
    final res = await api.get('/v1/me');
    if (epoch != api.sessionGeneration) return;
    final profile = Map<String, dynamic>.from(res as Map);
    final id = profile['id']?.toString();
    if (id == null || id.isEmpty) {
      throw ApiException(
        502,
        'INVALID_PROFILE',
        'The server returned an invalid partner profile',
      );
    }
    // Drop all user-scoped state before applying another identity. This keeps
    // settings and notification counts from a previous account out of view.
    if (partnerId != id) {
      settings = {};
      unread = 0;
    }
    partner = profile;
    await api.saveValidatedPartnerProfile(profile);
    await api.saveLocalPartner(profile);
    if (epoch != api.sessionGeneration) return;
    cachedPartner = CachedPartnerProfile(
      partnerId: id,
      fullName: asString(profile['fullName'], 'Partner'),
      partnerCode: profile['partnerCode']?.toString(),
    );
    await _loadSettings();
    if (epoch != api.sessionGeneration) return;
    await refreshUnread();
    _notify();
  }

  Future<void> _loadSettings() async {
    try {
      final result = await api.get('/v1/me/settings');
      final local = api.getLocalSettings();
      final remote = result is Map
          ? Map<String, dynamic>.from(result)
          : <String, dynamic>{};
      settings = {...local, ...remote};
      await api.saveLocalSettings(settings);
      _notify();
    } catch (e) {
      debugPrint('Settings loading failed: $e');
    }
  }

  Future<void> refreshUnread() async {
    try {
      final n = await api.get('/v1/notifications', query: {'limit': '1'});
      unread = n is Map ? asInt(n['unreadCount']) : 0;
      _notify();
    } catch (_) {}
  }

  /// Exchanges a server-verified Firebase ID token for the existing backend
  /// session. The phone identity comes only from the token; the client sends
  /// no phone number and stores no Firebase credential.
  Future<void> loginWithFirebaseIdToken(String idToken) async {
    final attempt = ++_authGeneration;
    var epoch = -1;
    if (idToken.trim().isEmpty) {
      throw ApiException(
        401,
        'FIREBASE_TOKEN_INVALID',
        'Firebase verification failed. Sign in again',
      );
    }
    try {
      final res = await api.post(
        '/v1/auth/login/firebase',
        body: {'idToken': idToken},
        auth: false,
      );
      if (attempt != _authGeneration) return;
      epoch = await api.setTokens(Map<String, dynamic>.from(res as Map));
      if (attempt != _authGeneration) {
        await api.clearIfSessionGeneration(epoch);
        return;
      }
      _clearSessionState();
      earningsByRange.clear();
      localDocuments.clear();
      demoOrders.clear();
      offline = false;
      await loadMe();
    } catch (error) {
      if (attempt == _authGeneration && epoch < 0 && api.hasSession) {
        await api.clear(retainForRevocation: true);
      }
      await _handleAuthBootstrapFailure(
        error,
        attempt: attempt,
        sessionEpoch: epoch,
      );
      rethrow;
    }
  }

  /// Creates a partner only after the backend verifies the Firebase ID token.
  /// The phone is deliberately omitted; Spring derives it from the signed token.
  Future<void> signupWithFirebaseIdToken(
    String idToken, {
    required String fullName,
    required int? cityId,
    required String vehicleType,
    String? referralCode,
  }) async {
    final attempt = ++_authGeneration;
    var epoch = -1;
    if (idToken.trim().isEmpty) {
      throw ApiException(
        401,
        'FIREBASE_TOKEN_INVALID',
        'Firebase verification failed. Sign in again',
      );
    }
    try {
      final res = await api.post(
        '/v1/auth/signup/firebase',
        body: {
          'idToken': idToken,
          'fullName': fullName,
          'cityId': cityId,
          'vehicleType': vehicleType,
          'referralCode': (referralCode == null || referralCode.trim().isEmpty)
              ? null
              : referralCode.trim(),
          'acceptedTerms': true,
        },
        auth: false,
      );
      if (attempt != _authGeneration) return;
      epoch = await api.setTokens(Map<String, dynamic>.from(res as Map));
      if (attempt != _authGeneration) {
        await api.clearIfSessionGeneration(epoch);
        return;
      }
      _clearSessionState();
      earningsByRange.clear();
      localDocuments.clear();
      demoOrders.clear();
      offline = false;
      await loadMe();
    } catch (error) {
      if (attempt == _authGeneration && epoch < 0 && api.hasSession) {
        await api.clear(retainForRevocation: true);
      }
      await _handleAuthBootstrapFailure(
        error,
        attempt: attempt,
        sessionEpoch: epoch,
      );
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Legacy onboarding compatibility (origin/anjith auth screens).
  // The current backend is Firebase-OTP only, so Firebase login/signup route
  // through the hardened token-exchange methods above while legacy password
  // endpoints remain available for older deployments.
  // ---------------------------------------------------------------------------
  Future<void> login(String phone, String password) async {
    final res = await api.post(
      '/v1/auth/login',
      body: {'phone': phone, 'password': password},
    );
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await Future.wait([api.saveLoginPhone(phone), loadMe()]);
    offline = false;
    _notify();
  }

  Future<void> firebaseLogin({
    required String idToken,
    required String phone,
  }) async {
    await loginWithFirebaseIdToken(idToken);
    await api.saveLoginPhone(phone);
  }

  Future<void> firebaseSignup({required String idToken}) async {
    final draft = signupDraft;
    final cityId = int.tryParse(draft['cityId']?.toString() ?? '');
    final cityName = asString(draft['cityName']).trim();
    if (cityId == null && cityName.isEmpty) {
      throw Exception('Please select a city.');
    }
    final phone =
        draft['phoneE164']?.toString() ??
        '${draft['countryCode'] ?? ''}${draft['phone'] ?? ''}';
    if (!phone.startsWith('+')) {
      throw Exception(
        'The signup phone number is not in international format.',
      );
    }
    final fullName = asString(draft['fullName']).trim();
    final vehicleType = asString(draft['vehicleType']).trim();
    if (fullName.length < 2) throw Exception('Enter your full name.');
    if (vehicleType.isEmpty) throw Exception('Select a vehicle type.');
    if (draft['acceptedTerms'] != true) {
      throw Exception('Please accept the partner terms to continue.');
    }
    await signupWithFirebaseIdToken(
      idToken,
      fullName: fullName,
      cityId: cityId,
      vehicleType: vehicleType,
      referralCode: draft['referralCode']?.toString().trim(),
    );
  }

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

  Future<void> firebasePasswordReset({
    required String idToken,
    required String phone,
    required String password,
  }) async {
    await api.post(
      '/v1/auth/password/reset/firebase',
      body: {'idToken': idToken, 'phone': phone, 'password': password},
    );
  }

  /// Changes the partner's online status. Each request is sequenced so that
  /// responses arriving out of order cannot overwrite a newer confirmed
  /// selection: only a response at least as new as the last applied one wins.
  Future<bool> toggleOnline(bool value) async {
    final seq = ++_onlineRequestSeq;
    final epoch = api.sessionGeneration;
    _onlinePending++;
    _notify();
    try {
      final res = await api.put('/v1/me/online', body: {'online': value});
      final confirmed = res is Map && res['online'] is bool
          ? res['online'] as bool
          : value;
      // Ignore results belonging to a previous session/account.
      if (epoch != api.sessionGeneration || partner == null) return confirmed;
      if (seq >= _onlineAppliedSeq) {
        _onlineAppliedSeq = seq;
        partner?['isOnline'] = confirmed;
        try {
          await DeliveryOrderListener.instance.setOnline(
            confirmed,
            partnerId: asString(partner?['id']),
          );
        } catch (e) {
          debugPrint('Delivery order listener update failed: $e');
        }
        if (epoch == api.sessionGeneration) _notify();
      }
      return confirmed;
    } finally {
      if (epoch == api.sessionGeneration) {
        if (_onlinePending > 0) _onlinePending--;
        _notify();
      }
    }
  }

  Future<void> saveSettings(Map<String, dynamic> patch) async {
    final res = await api.patch('/v1/me/settings', body: patch);
    settings = {
      ...settings,
      ...patch,
      if (res is Map) ...Map<String, dynamic>.from(res),
    };
    await api.saveLocalSettings(settings);
    _notify();
  }

  /// Saves profile fields. The PATCH is authoritative: once it succeeds the
  /// local profile is updated immediately, and a later refresh failure (e.g.
  /// flaky network on the follow-up /v1/me) must not report the save as failed.
  Future<void> saveProfile(Map<String, dynamic> patch) async {
    await api.patch('/v1/me', body: patch);
    final epoch = api.sessionGeneration;
    if (partner != null) {
      partner = {...partner!, ...patch};
      _notify();
    }
    try {
      await loadMe();
    } catch (e) {
      if (epoch == api.sessionGeneration) {
        debugPrint('Profile refresh after save failed: $e');
      }
    }
  }

  Future<void> logout() async {
    final token = api.refreshToken;
    _authGeneration++;
    final clearing = api.clear(retainForRevocation: token != null);
    final stopping = DeliveryOrderListener.instance
        .setOnline(false, partnerId: '')
        .catchError((Object e) {
          debugPrint('Delivery order listener stop failed: $e');
        });
    _clearSessionState();
    earningsByRange.clear();
    localDocuments.clear();
    demoOrders.clear();
    offline = false;
    _notify();
    await clearing;
    await api.clearLocalPartner();
    await stopping;
    if (token != null) {
      try {
        await api.post(
          '/v1/auth/logout',
          body: {'refreshToken': token},
          auth: false,
          timeout: const Duration(seconds: 15),
        );
        await api.removePendingLogout(token);
      } on ApiException catch (e) {
        if (e.status == 0 || e.status >= 500) {
          offline = true;
          _notify();
          return;
        }
        // 401/404 means the session is already invalid on the server.
        if (e.status == 401 || e.status == 404) {
          await api.removePendingLogout(token);
        }
      } catch (_) {
        offline = true;
        _notify();
        return;
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
