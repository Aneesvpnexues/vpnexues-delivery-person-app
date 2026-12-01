import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/firebase_startup.dart';
import '../core/format.dart';

class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSessionExpired = () {
      partner = null;
      settings = {};
      unread = 0;
      notifyListeners();
    };
  }

  final ApiClient api;

  bool booting = true;
  bool offline = false;
  bool retrying = false;
  bool firebaseReady = false;
  String? firebaseNotice;
  Future<void>? _resuming;
  Map<String, dynamic>? partner;
  Map<String, dynamic> settings = {};
  List<Map<String, dynamic>> cities = [];
  bool citiesLoading = false;
  bool citiesFailed = false;
  int unread = 0;
  bool _disposed = false;

  // Local-only document cache for the current app session.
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
          : '•••• ${number.trim().length > 4 ? number.trim().substring(number.trim().length - 4) : number.trim()}',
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

  int homeTabIndex = 0;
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
        : asInt(order['payBasePaise']) + asInt(order['payDistancePaise']) + asInt(order['tipPaise']);
  }

  int demoEarningsFor(String range) {
    return demoDeliveredOrdersFor(range).fold<int>(0, (total, order) => total + demoOrderEarning(order));
  }

  int demoBasePayFor(String range) =>
      demoDeliveredOrdersFor(range).fold<int>(0, (total, order) => total + asInt(order['payBasePaise']));
  int demoDistancePayFor(String range) =>
      demoDeliveredOrdersFor(range).fold<int>(0, (total, order) => total + asInt(order['payDistancePaise']));
  int demoExtrasFor(String range) =>
      demoDeliveredOrdersFor(range).fold<int>(0, (total, order) => total + asInt(order['tipPaise']));
  int get demoDeliveriesToday => demoDeliveredOrdersFor('today').length;
  int get demoEarningsToday => demoEarningsFor('today');
  int get demoAvailableEarnings => demoEarningsFor('all');

  Map<String, dynamic> get signupDraft => api.getSignupDraft() ?? {};
  Future<void> saveSignupDraft(Map<String, dynamic> draft) => api.saveSignupDraft(draft);

  bool payoutDraftPrimary = true;
  bool payoutDraftBackup = true;
  Future<void> saveLoginPhone(String phone) => api.saveLoginPhone(phone);

  bool get isLocalizationTestMode => partner?['id'] == 999;

  Locale get locale {
    final String lang = isLocalizationTestMode
        ? asString(settings['language'], 'en')
        : asString(partner?['language'], 'en');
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
    if (!_disposed) {
      notifyListeners();
    }
  }

  bool get loggedIn => partner != null;
  bool get online => asBool(partner?['isOnline']);
  String get name => asString(partner?['fullName'], 'Partner');
  String get kycStatus => asString(partner?['kycStatus'], 'not_started');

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

  /// Records the non-fatal Firebase startup result for UI notice and gating.
  void applyFirebaseStartup(FirebaseStartupResult result) {
    firebaseReady = result.ready;
    firebaseNotice = result.ready ? null : result.message;
    notifyListeners();
  }

  void dismissFirebaseNotice() {
    firebaseNotice = null;
    notifyListeners();
  }

  /// Retries startup data after a network failure without discarding tokens.
  Future<void> retryAfterOffline() async {
    if (booting || retrying) return;
    retrying = true;
    notifyListeners();
    try {
      await api.flushPendingLogout();
      await loadCities();
      if (api.hasSession) {
        await api.ensureFreshToken();
        await loadMe();
      }
      offline = citiesFailed;
    } on ApiException catch (e) {
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
        offline = false;
      } else {
        offline = true;
      }
    } catch (_) {
      offline = true;
    } finally {
      retrying = false;
      notifyListeners();
    }
  }

  Future<void> boot() async {
    try {
      await api.restore();
      await api.flushPendingLogout();
      await loadCities();
      if (api.hasSession) {
        if (api.isLocalSession) {
          // Restore the locally saved profile instead of calling /v1/me.
          partner = api.getLocalPartner();
          if (partner == null) {
            final phone = api.accessToken?.replaceFirst('dev-', '') ?? '';
            partner = <String, dynamic>{
              'id': 'dev',
              'fullName': 'Dev Partner',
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
    } catch (_) {
      offline = true;
    } finally {
      booting = false;
      notifyListeners();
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
      await api.ensureFreshToken();
      await loadMe();
      offline = false;
    } on ApiException catch (e) {
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        offline = true;
      }
    } catch (_) {
      offline = true;
    }
    notifyListeners();
  }

  Future<void> loadCities() async {
    if (citiesLoading) return;
    citiesLoading = true;
    citiesFailed = false;
    notifyListeners();
    try {
      cities = mapList(await api.get('/v1/cities'));
      citiesFailed = cities.isEmpty;
    } catch (_) {
      citiesFailed = true;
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
    final raw = Map<String, dynamic>.from(res as Map);

    // Accept both camelCase and snake_case from backend.
    final fullName = asString(raw['fullName'], asString(raw['full_name']));
    final phone = asString(raw['phone']);
    final digitsOnly = fullName.replaceAll(RegExp(r'\D'), '');
    final looksLikePhone = fullName.trim().isNotEmpty &&
        RegExp(r'^[\d\s+\-()]+$').hasMatch(fullName.trim()) &&
        digitsOnly.length >= 8;
    final resolvedName =
        (fullName.trim().isEmpty || looksLikePhone || fullName.trim() == phone.trim())
            ? 'Partner'
            : fullName.trim();

    raw['fullName'] = resolvedName;
    raw['full_name'] = resolvedName;

    partner = raw;

    try {
      final s = await api.get('/v1/me/settings');
      settings = s is Map ? Map<String, dynamic>.from(s) : {};
    } catch (_) {}
    await refreshUnread();

    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> refreshUnread() async {
    try {
      final n = await api.get('/v1/notifications', query: {'limit': '1'});
      unread = n is Map ? asInt(n['unreadCount']) : 0;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> login(String phone, String password) async {
    final res = await api.post('/v1/auth/login',
        body: {'phone': phone, 'password': password});
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await loadMe();
  }

  /// Dev-mode login: opens a local session without calling the backend, so
  /// the app can be used fully offline.
  Future<void> loginLocally(String phone, {String? fullName}) async {
    await api.setTokens({
      'accessToken': 'dev-$phone',
      'refreshToken': 'dev',
    });

    final existing = api.getLocalPartner();
    final resolvedName = (fullName != null && fullName.trim().isNotEmpty)
        ? fullName.trim()
        : asString(existing?['fullName'], 'Dev Partner');

    partner = <String, dynamic>{
      ...?existing,
      'id': 'dev',
      'fullName': resolvedName == phone ? 'Dev Partner' : resolvedName,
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
    final res = await api.post('/v1/auth/signup/start', body: {
      'fullName': fullName,
      'phone': phone,
      'cityId': cityId,
      'vehicleType': vehicleType,
      'referralCode':
          (referralCode == null || referralCode.trim().isEmpty)
              ? null
              : referralCode.trim(),
      'acceptedTerms': true,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> signupVerify(String phone, String code) async {
    final res = await api.post('/v1/auth/signup/verify',
        body: {'phone': phone, 'code': code});
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await loadMe();
  }

  Future<Map<String, dynamic>> loginOtpStart(String phone) async {
    final res =
        await api.post('/v1/auth/login/otp/start', body: {'phone': phone});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> loginOtpVerify(String phone, String code) async {
    final res = await api.post('/v1/auth/login/otp/verify',
        body: {'phone': phone, 'code': code});
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await loadMe();
  }

  /// Exchanges a server-verified Firebase ID token for the existing backend
  /// session. The phone identity comes only from the token; the client sends
  /// no phone number and stores no Firebase credential.
  Future<void> loginWithFirebaseIdToken(String idToken) async {
    if (idToken.trim().isEmpty) {
      throw ApiException(401, 'FIREBASE_TOKEN_INVALID',
          'Firebase verification failed. Sign in again');
    }
    final res = await api.post(
      '/v1/auth/login/firebase',
      body: {'idToken': idToken},
      auth: false,
    );
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await loadMe();
  }

  Future<void> setPassword(String password) async {
    await api.post('/v1/auth/password', body: {'password': password});
  }

  Future<Map<String, dynamic>> resetStart(String phone) async {
    final res =
        await api.post('/v1/auth/password/reset/start', body: {'phone': phone});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> resetVerify(
      String phone, String code, String password) async {
    await api.post('/v1/auth/password/reset/verify',
        body: {'phone': phone, 'code': code, 'password': password});
  }

  Future<void> toggleOnline(bool value) async {
    final res = await api.put('/v1/me/online', body: {'online': value});
    partner?['isOnline'] = res is Map ? res['online'] : value;
    notifyListeners();
  }

  Future<void> saveSettings(Map<String, dynamic> patch) async {
    final res = await api.patch('/v1/me/settings', body: patch);
    settings = res is Map ? Map<String, dynamic>.from(res) : settings;
    notifyListeners();
  }

  Future<void> saveProfile(Map<String, dynamic> patch) async {
    await api.patch('/v1/me', body: patch);
    await loadMe();
  }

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
          _clearSessionState();
          offline = true;
          notifyListeners();
          return;
        }
        // 401/404 means the session is already invalid on the server.
      } catch (_) {
        await api.clear(retainForRevocation: true);
        _clearSessionState();
        offline = true;
        notifyListeners();
        return;
      }
    }
    await api.clear();
    _clearSessionState();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
