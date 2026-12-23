import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../core/api_client.dart';
import '../core/delivery_order_listener.dart';
import '../core/document_status.dart';
import '../core/format.dart';

class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSessionExpired = () {
      unawaited(_stopOrderListener());
      _clearSessionState();
      if (!_disposed) notifyListeners();
    };
  }

  final ApiClient api;
  Future<DocumentStatus>? _documentStatusRequest;
  int _documentRevision = 0;

  Future<DocumentStatus> loadDocumentStatus() {
    final existing = _documentStatusRequest;
    if (existing != null) return existing;
    final epoch = _sessionEpoch;
    final revision = _documentRevision;
    late final Future<DocumentStatus> request;
    request =
        (() async {
          dynamic response;
          try {
            response = await api.get('/v1/documents');
          } on ApiException catch (e) {
            final category = e.code == 'TIMEOUT'
                ? 'timeout'
                : e.status == 0
                ? 'network'
                : 'http';
            debugPrint(
              'Document status GET failed: status=${e.status} category=$category exception=ApiException',
            );
            rethrow;
          }
          if (epoch != _sessionEpoch) {
            throw ApiException(
              0,
              'SESSION_CHANGED',
              'Your session changed. Sign in again.',
            );
          }
          if (revision != _documentRevision) {
            throw ApiException(
              0,
              'DOCUMENTS_CHANGED',
              'Refresh document status.',
            );
          }
          try {
            return DocumentStatus.parse(response);
          } on FormatException {
            // Log only contract field types. Never log response values or records.
            final shape = response is Map
                ? 'map documentsList=${response['documents'] is List} missingList=${response['missing'] is List} '
                      'verifiedCountPresent=${response.containsKey('verifiedCount')} requiredCountPresent=${response.containsKey('requiredCount')}'
                : 'non-map';
            debugPrint(
              'Document status GET invalid response: shape=$shape exception=FormatException',
            );
            throw ApiException(
              200,
              'INVALID_DOCUMENT_RESPONSE',
              'Invalid document status response.',
            );
          }
        })().whenComplete(() {
          if (identical(_documentStatusRequest, request)) {
            _documentStatusRequest = null;
          }
        });
    _documentStatusRequest = request;
    return request;
  }

  bool booting = true;
  bool offline = false;
  Future<void>? _resuming;
  Map<String, dynamic>? partner;
  Map<String, dynamic> settings = {};
  int _profileGeneration = 0;
  int _settingsRevision = 0;
  int _settingsLoadGeneration = 0;
  Future<void> _settingsCacheWrite = Future<void>.value();
  int get settingsRevision => _settingsRevision;
  int? _confirmedDeliveryRadiusKm;

  void updateConfirmedRadius(int km) {
    _profileGeneration++;
    _confirmedDeliveryRadiusKm = km;
    if (partner != null) partner = {...partner!, 'deliveryRadiusKm': km};
    if (!_disposed) notifyListeners();
  }

  int? get confirmedDeliveryRadiusKm => _confirmedDeliveryRadiusKm;

  // Frontend-only document selections shared by signup and My Documents.
  final Map<String, Map<String, dynamic>> localDocuments = {};
  final Map<String, Uint8List> documentPreviews = {};
  bool payoutDraftPrimary = true;
  bool payoutDraftBackup = true;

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
          : '**** ${number.trim().length > 4 ? number.trim().substring(number.trim().length - 4) : number.trim()}',
      'validUntil': validUntil?.toIso8601String(),
      'consent': consent,
      'submittedAt': DateTime.now().toIso8601String(),
    };
    notifyListeners();
  }

  void clearLocalDocument(String type) {
    final key = documentTypeKey(type);
    localDocuments.remove(key);
    documentPreviews.remove(key);
    notifyListeners();
  }

  static const int maxDocumentBytes = 10 * 1024 * 1024;

  static String documentContentType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    return 'image/jpeg';
  }

  /// Uploads one document through the backend contract and submits it for
  /// review: POST upload-url → PUT the bytes → POST submit.
  Future<Map<String, dynamic>> uploadDocument({
    required String type,
    required Uint8List bytes,
    required String fileName,
    String? number,
    DateTime? validUntil,
    bool consent = true,
    String side = 'single',
  }) async {
    if (bytes.isEmpty) {
      throw ApiException(400, 'EMPTY_FILE', 'The selected file is empty.');
    }
    if (bytes.length > maxDocumentBytes) {
      throw ApiException(
        400,
        'FILE_TOO_LARGE',
        'Choose a file smaller than 10 MB.',
      );
    }
    final typeKey = documentTypeKey(type);
    final epoch = _sessionEpoch;
    void checkSession() {
      if (epoch != _sessionEpoch) {
        throw ApiException(
          0,
          'SESSION_CHANGED',
          'Your session changed. Sign in again.',
        );
      }
    }

    final contentType = documentContentType(fileName);
    final upload = await api.post(
      '/v1/documents/$typeKey/upload-url',
      body: {'contentType': contentType, 'side': side},
    );
    checkSession();
    final uploadMap = upload is Map
        ? Map<String, dynamic>.from(upload)
        : <String, dynamic>{};
    final url = asString(uploadMap['url']).trim();
    final key = asString(uploadMap['key']).trim();
    if (url.isEmpty || key.isEmpty) {
      throw ApiException(
        502,
        'INVALID_UPLOAD_URL',
        'The server did not return an upload URL.',
      );
    }
    await api.upload(url, bytes, contentType);
    checkSession();
    final submitted = await api.post(
      '/v1/documents/$typeKey/submit',
      body: {
        's3Keys': [key],
        if (number != null && number.trim().isNotEmpty) 'number': number.trim(),
        if (validUntil != null)
          'validUntil': validUntil.toIso8601String().split('T').first,
        'consent': consent,
      },
    );
    checkSession();
    if (submitted is! Map ||
        !['in_review', 'uploaded', 'verified'].contains(submitted['status'])) {
      throw ApiException(
        502,
        'UNCONFIRMED_DOCUMENT',
        'The server did not confirm the document submission. Refresh documents before retrying.',
      );
    }
    localDocuments.remove(typeKey);
    if (submitted['documentId'] == null && submitted['document_id'] == null) {
      documentPreviews[typeKey] = Uint8List.fromList(bytes);
    }
    _documentRevision++;
    _documentStatusRequest = null;
    if (!_disposed) notifyListeners();
    return Map<String, dynamic>.from(submitted);
  }

  List<Map<String, dynamic>> cities = [];
  bool citiesLoading = false;
  bool citiesFailed = false;

  int unread = 0;
  int homeTabIndex = 0;
  final Map<String, Map<String, dynamic>> earningsByRange = {};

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
    _notify();
  }

  void setHomeTabIndex(int index) {
    homeTabIndex = index.clamp(0, 3).toInt();
    if (!_disposed) notifyListeners();
  }

  Map<String, dynamic>? earningsFor(String range) => earningsByRange[range];
  int get todayEarningsPaise => asInt(earningsByRange['today']?['netPaise']);
  int get todayDeliveries => asInt(earningsByRange['today']?['deliveries']);

  int get availableBalancePaise {
    final today = earningsByRange['today'];
    if (today != null && today.containsKey('availableBalancePaise')) {
      return asInt(today['availableBalancePaise']);
    }
    for (final entry in earningsByRange.values) {
      if (entry.containsKey('availableBalancePaise')) {
        return asInt(entry['availableBalancePaise']);
      }
    }
    return 0;
  }

  void setEarningsSummary(String range, Map<String, dynamic> summary) {
    earningsByRange[range] = Map<String, dynamic>.from(summary);
    if (!_disposed) notifyListeners();
  }

  final Map<String, Future<Map<String, dynamic>?>> _earningsRequests = {};

  Future<Map<String, dynamic>?> refreshEarnings({String range = 'today'}) {
    final existing = _earningsRequests[range];
    if (existing != null) return existing;
    late final Future<Map<String, dynamic>?> request;
    request = _fetchEarnings(range).whenComplete(() {
      if (identical(_earningsRequests[range], request)) {
        _earningsRequests.remove(range);
      }
    });
    _earningsRequests[range] = request;
    return request;
  }

  Future<Map<String, dynamic>?> _fetchEarnings(String range) async {
    if (!loggedIn) return earningsByRange[range];
    final epoch = _sessionEpoch;
    try {
      final res = await api.get(
        '/v1/earnings/summary',
        query: {'range': range},
      );
      if (epoch != _sessionEpoch) return null;
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        earningsByRange[range] = map;
        if (!_disposed) notifyListeners();
        return map;
      }
    } catch (_) {}
    return earningsByRange[range];
  }

  Future<void> refreshAllEarnings() async {
    if (!loggedIn) return;
    final ranges = <String>{'today', ...earningsByRange.keys};
    await Future.wait(ranges.map((r) => refreshEarnings(range: r)));
  }

  bool _disposed = false;
  Future<void>? _bootFuture;
  // Incremented whenever the signed-in account is cleared, so in-flight
  // requests cannot repopulate state after logout or session expiry.
  int _sessionEpoch = 0;
  int get sessionRevision => _sessionEpoch;
  int _unreadGeneration = 0;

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
  bool get online => asBool(partner?['isOnline']);
  String get name => displayNameFrom(
    asString(partner?['fullName']),
    phone: asString(partner?['phone']),
  );
  String get kycStatus => asString(partner?['kycStatus'], 'not_started');

  Map<String, dynamic> get signupDraft => api.getSignupDraft() ?? {};
  Future<void> saveSignupDraft(Map<String, dynamic> draft) =>
      api.saveSignupDraft(draft);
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

  Future<void> updateLocalSettings(Map<String, dynamic> patch) async {
    _settingsRevision++;
    settings = {...settings, ...patch};
    if (!_disposed) notifyListeners();
    await _cacheSettings();
  }

  Future<void> _cacheSettings() {
    final epoch = _sessionEpoch;
    final snapshot = Map<String, dynamic>.from(settings);
    // Serialize cache writes, and discard snapshots from a cleared account.
    // The server remains authoritative if local storage is unavailable.
    _settingsCacheWrite = _settingsCacheWrite.then((_) async {
      if (epoch != _sessionEpoch) return;
      try {
        await api.saveLocalSettings(snapshot);
      } catch (_) {
        debugPrint('Settings cache write failed.');
      }
    });
    return _settingsCacheWrite;
  }

  Future<void> saveLanguage(String code) async {
    final epoch = _sessionEpoch;
    final result = await api.patch('/v1/me', body: {'language': code});
    if (epoch != _sessionEpoch) {
      throw ApiException(0, 'SESSION_CHANGED', 'Your session changed.');
    }
    if (result is! Map ||
        (result['ok'] != true && result['language'] != code)) {
      throw ApiException(
        200,
        'SETTINGS_NOT_CONFIRMED',
        'Language save could not be confirmed.',
      );
    }
    await applyLocalLanguage(code);
  }

  Future<void> applyLocalLanguage(String code) async {
    _profileGeneration++;
    _settingsRevision++;
    if (partner != null) partner = {...partner!, 'language': code};
    settings = {...settings, 'language': code, 'appLanguage': code};
    _notify();
    unawaited(_cacheSettings());
  }

  static bool _invalidSession(ApiException e) =>
      e.status == 401 ||
      e.code == 'UNAUTHENTICATED' ||
      e.code == 'INVALID_SESSION' ||
      e.code == 'REVOKED';

  void _clearSessionState() {
    _sessionEpoch++;
    _documentStatusRequest = null;
    _documentRevision++;
    partner = null;
    _confirmedDeliveryRadiusKm = null;
    final lang = settings['appLanguage'];
    settings = {'appLanguage': ?lang};
    unawaited(_cacheSettings());
    unread = 0;
    homeTabIndex = 0;
    localDocuments.clear();
    documentPreviews.clear();
    payoutDraftPrimary = true;
    payoutDraftBackup = true;
    demoOrders.clear();
    earningsByRange.clear();
    _earningsRequests.clear();
  }

  Future<void> _stopOrderListener() async {
    try {
      await DeliveryOrderListener.instance.setOnline(false, partnerId: '');
    } catch (e) {
      debugPrint('Delivery order listener stop failed: $e');
    }
  }

  Future<void> boot() {
    return _bootFuture ??= _runBoot();
  }

  void startLocalDemo() {
    if (!api.isLocalSession) return;
    partner = api.localDemoPartner;
    settings = api.getLocalSettings();
    booting = false;
    offline = false;
    _notify();
    unawaited(loadCities());
    unawaited(refreshUnread());
  }

  Future<void> _runBoot() async {
    booting = true;
    if (api.isLocalSession) {
      startLocalDemo();
      return;
    }
    final epoch = _sessionEpoch;
    var openedFromCache = false;
    try {
      await api.restore();
      settings = api.getLocalSettings();

      // Non-blocking: these are not required to decide the initial route.
      unawaited(
        api.flushPendingLogout().catchError((Object e) {
          debugPrint('Pending logout flush failed: $e');
        }),
      );
      unawaited(loadCities());

      if (api.hasSession) {
        final cachedPartner = api.getLocalPartner();
        if (cachedPartner != null) {
          // Open immediately with the cached session/profile, then refresh
          // in the background so startup is not blocked by network calls.
          partner = cachedPartner;
          offline = false;
          booting = false;
          openedFromCache = true;
          if (!_disposed) notifyListeners();
          unawaited(_refreshSessionInBackground());
          return;
        }

        await api.ensureFreshToken();
        await loadMe();
        if (epoch != _sessionEpoch) return;
        try {
          await DeliveryOrderListener.instance.setOnline(
            online,
            partnerId: asString(partner?['id']),
          );
        } catch (e) {
          debugPrint('Delivery order listener setup failed: $e');
        }
        offline = false;
      } else {
        offline = false;
      }
    } on ApiException catch (e) {
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        offline = true;
      }
    } catch (e, stack) {
      debugPrint('App initialization failed: $e');
      debugPrintStack(stackTrace: stack);
      offline = true;
    } finally {
      if (!openedFromCache) {
        booting = false;
        if (!_disposed) notifyListeners();
      }
    }
  }

  Future<void> _refreshSessionInBackground() async {
    final epoch = _sessionEpoch;
    try {
      await api.ensureFreshToken();
      await loadMe();
      if (epoch != _sessionEpoch) return;
      try {
        await DeliveryOrderListener.instance.setOnline(
          online,
          partnerId: asString(partner?['id']),
        );
      } catch (e) {
        debugPrint('Delivery order listener setup failed: $e');
      }
      offline = false;
    } on ApiException catch (e) {
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        offline = true;
      }
    } catch (e) {
      debugPrint('Background session refresh failed: $e');
      offline = true;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> resumeSession() {
    if (api.isLocalSession) return Future.value();
    if (booting || !api.hasSession) return Future.value();
    return _resuming ??= _doResume().whenComplete(() => _resuming = null);
  }

  Future<void> _doResume() async {
    final epoch = _sessionEpoch;
    try {
      // Non-blocking: don't delay session refresh/user load on logout cleanup.
      unawaited(
        api.flushPendingLogout().catchError((Object e) {
          debugPrint('Pending logout flush failed: $e');
        }),
      );
      await api.ensureFreshToken();
      await loadMe();
      if (epoch != _sessionEpoch) return;
      offline = false;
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
    if (!_disposed) notifyListeners();
  }

  Future<void> loadCities() async {
    if (citiesLoading) return;
    citiesLoading = true;
    citiesFailed = false;
    if (!_disposed) notifyListeners();
    try {
      cities = mapList(await api.get('/v1/cities'));
      citiesFailed = cities.isEmpty;
    } catch (e) {
      citiesFailed = true;
      debugPrint('Cities loading failed: $e');
    } finally {
      citiesLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> loadMe() async {
    final epoch = _sessionEpoch;
    final generation = ++_profileGeneration;
    final res = await api.get('/v1/me');
    if (epoch != _sessionEpoch || generation != _profileGeneration) return;
    final loaded = Map<String, dynamic>.from(res as Map);
    final confirmedRadius = _confirmedDeliveryRadiusKm;
    if (confirmedRadius != null) {
      final serverRadius =
          loaded['deliveryRadiusKm'] ?? loaded['delivery_radius_km'];
      if (serverRadius != null && asInt(serverRadius) == confirmedRadius) {
        _confirmedDeliveryRadiusKm = null;
      } else {
        loaded['deliveryRadiusKm'] = confirmedRadius;
      }
    }
    partner = loaded;
    final serverLanguage = asString(loaded['language']);
    if (const {'en', 'ta', 'hi', 'ml', 'te', 'kn'}.contains(serverLanguage) &&
        settings['appLanguage'] != serverLanguage) {
      settings = {...settings, 'appLanguage': serverLanguage, 'language': serverLanguage};
      _settingsRevision++;
      unawaited(_cacheSettings());
    }
    if (!_disposed) notifyListeners();
    // Persist profile and load secondary data in parallel to reduce latency.
    await Future.wait([
      api.saveLocalPartner(loaded),
      _loadSettings(),
      refreshUnread(),
    ]);
  }

  Future<void> _loadSettings() async {
    final epoch = _sessionEpoch;
    final revision = _settingsRevision;
    final generation = ++_settingsLoadGeneration;
    try {
      final result = await api.get('/v1/me/settings');
      if (epoch != _sessionEpoch ||
          revision != _settingsRevision ||
          generation != _settingsLoadGeneration) {
        return;
      }
      final local = api.getLocalSettings();
      final remote = result is Map
          ? Map<String, dynamic>.from(result)
          : <String, dynamic>{};
      settings = {...local, ...remote};
      // An absent server value is unknown. A previous account's cached
      // voice preference must never stand in for the current account's value.
      if (!remote.containsKey('voiceNavigation')) {
        settings.remove('voiceNavigation');
        settings.remove('voice_navigation');
      }
      await _cacheSettings();
      if (!_disposed) notifyListeners();
    } catch (e) {
      debugPrint('Settings loading failed: $e');
    }
  }

  Future<void> refreshUnread() async {
    final epoch = _sessionEpoch;
    final generation = ++_unreadGeneration;
    try {
      final result = await api.get('/v1/notifications', query: {'limit': '1'});
      if (epoch != _sessionEpoch || generation != _unreadGeneration) return;
      unread = result is Map ? asInt(result['unreadCount']) : 0;
      if (!_disposed) notifyListeners();
    } catch (e) {
      debugPrint('Notification loading failed: $e');
    }
  }

  Future<void> login(String phone, String password) async {
    final res = await api.post(
      '/v1/auth/login',
      body: {'phone': phone, 'password': password},
    );
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await Future.wait([api.saveLoginPhone(phone), loadMe()]);
  }

  Future<void> firebaseLogin({
    required String idToken,
    required String phone,
  }) async {
    final res = await api.post(
      '/v1/auth/login/firebase',
      body: {'idToken': idToken, 'phone': phone},
    );
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await Future.wait([api.saveLoginPhone(phone), loadMe()]);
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

    final body = <String, dynamic>{
      'idToken': idToken,
      'fullName': fullName,
      'phone': phone,
      'vehicleType': vehicleType,
      'acceptedTerms': draft['acceptedTerms'] == true,
    };
    if (cityId != null) {
      body['cityId'] = cityId;
    } else {
      body['cityName'] = cityName;
    }
    final referral = draft['referralCode']?.toString().trim();
    if (referral != null && referral.isNotEmpty) {
      body['referralCode'] = referral;
    }

    final response = await api.post('/v1/auth/signup/firebase', body: body);
    await api.setTokens(Map<String, dynamic>.from(response as Map));
    offline = false;
    await loadMe();
    if (!_disposed) notifyListeners();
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

  Future<void> toggleOnline(bool value) async {
    final res = await api.put('/v1/me/online', body: {'online': value});
    partner?['isOnline'] = res is Map ? res['online'] : value;
    if (!api.isLocalSession) {
      await DeliveryOrderListener.instance.setOnline(
        asBool(partner?['isOnline']),
        partnerId: asString(partner?['id']),
      );
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> saveSettings(Map<String, dynamic> patch) async {
    final epoch = _sessionEpoch;
    final res = await api.patch('/v1/me/settings', body: patch);
    if (epoch != _sessionEpoch) {
      throw ApiException(0, 'SESSION_CHANGED', 'Your session changed.');
    }
    if (res is! Map ||
        patch.entries.any(
          (e) => !res.containsKey(e.key) || res[e.key] != e.value,
        )) {
      throw ApiException(
        200,
        'SETTINGS_NOT_CONFIRMED',
        'The server could not confirm the saved setting. Retry or contact support.',
      );
    }
    // Merge only the fields in this request. A concurrent partial response
    // may contain older values for unrelated settings.
    await updateLocalSettings(patch);
  }

  Future<void> saveProfile(Map<String, dynamic> patch) async {
    await api.patch('/v1/me', body: patch);
    await loadMe();
  }

  Future<void> logout() async {
    if (api.isLocalSession) {
      _clearSessionState();
      _notify();
      return;
    }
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
          await api.clear(retainForRevocation: true);
          await api.clearLocalPartner();
          _clearSessionState();
          await _stopOrderListener();
          offline = true;
          _notify();
          return;
        }
      } catch (e) {
        debugPrint('Remote logout failed: $e');
        await api.clear(retainForRevocation: true);
        await api.clearLocalPartner();
        _clearSessionState();
        await _stopOrderListener();
        offline = true;
        _notify();
        return;
      }
    }
    await api.clear();
    await api.clearLocalPartner();
    _clearSessionState();
    await _stopOrderListener();
    _notify();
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
