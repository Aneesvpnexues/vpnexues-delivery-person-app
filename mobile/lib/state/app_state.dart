import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../core/api_client.dart';
import '../core/delivery_order_listener.dart';
import '../core/format.dart';

class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSessionExpired = () {
      unawaited(
        DeliveryOrderListener.instance
            .setOnline(false, partnerId: '')
            .catchError(
              (Object e) => debugPrint('Delivery order listener stop failed: $e'),
            ),
      );
      partner = null;
      settings = {};
      unread = 0;
      earningsByRange.clear();
      if (!_disposed) notifyListeners();
    };
  }

  final ApiClient api;

  bool booting = true;
  bool offline = false;
  Future<void>? _resuming;
  Map<String, dynamic>? partner;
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

  Map<String, dynamic>? getLocalDocument(String type) => localDocuments[documentTypeKey(type)];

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
    localDocuments.remove(documentTypeKey(type));
    notifyListeners();
  }

  List<Map<String, dynamic>> cities = [];
  bool citiesLoading = false;
  bool citiesFailed = false;

  int unread = 0;
  int homeTabIndex = 0;
  final Map<String, Map<String, dynamic>> earningsByRange = {};
  // Demo/trial orders kept locally so the Orders tab can reflect demo progress.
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
    final yesterday = today.subtract(const Duration(days: 1));
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    return demoOrders.where((order) {
      if (asString(order['status']).toLowerCase() != 'delivered') return false;
      final deliveredAt = _demoDeliveredAt(order);
      if (deliveredAt == null) return false;
      final date = DateTime(deliveredAt.year, deliveredAt.month, deliveredAt.day);
      switch (range) {
        case 'today':
          return date == today;
        case 'yesterday':
          return date == yesterday;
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

  Future<Map<String, dynamic>?> refreshEarnings({String range = 'today'}) async {
    if (!loggedIn) return earningsByRange[range];
    try {
      final res = await api.get('/v1/earnings/summary', query: {'range': range});
      if (res is Map) {
        final raw = Map<String, dynamic>.from(res);
        final returnedRange = asString(raw['range']);
        if (returnedRange.isEmpty || returnedRange == range) {
          final normalized = await _reconcileEarningsSummary(range, raw);
          earningsByRange[range] = normalized;
          if (!_disposed) notifyListeners();
          return normalized;
        }
        // If an older server ignored `range=yesterday` and fell back to `today`,
        // derive yesterday strictly from dated transactions instead of showing today.
        if (range == 'yesterday') {
          return await _refreshRangeFromTransactions(
            'yesterday',
            availableBalance: raw['availableBalancePaise'] ?? availableBalancePaise,
            nextWeeklyPayoutAt: raw['nextWeeklyPayoutAt'],
          );
        }
      }
    } catch (_) {
      if (range == 'yesterday') {
        return _refreshRangeFromTransactions(
          'yesterday',
          availableBalance: availableBalancePaise,
          nextWeeklyPayoutAt: earningsByRange['today']?['nextWeeklyPayoutAt'],
        );
      }
    }
    return earningsByRange[range];
  }

  Future<Map<String, dynamic>> _reconcileEarningsSummary(
    String range,
    Map<String, dynamic> raw,
  ) async {
    final map = Map<String, dynamic>.from(raw);
    var net = asInt(map['netPaise']);
    var base = asInt(map['basePaise'] ?? map['basePayPaise'] ?? map['deliveryPayPaise']);
    var dist = asInt(map['distancePaise'] ?? map['distancePayPaise']);
    var extras = asInt(map['extrasPaise'] ?? map['tipsBonusesPaise'] ?? map['tipsPaise']);
    var byHour = mapList(map['byHour'] ?? map['hourly'] ?? map['hourlyBreakdown']);
    var deliveries = asInt(map['deliveries']);

    final needsYesterdayAudit = range == 'yesterday' && (net > 0 || deliveries > 0);
    final needsSplitOrChart = (net > 0 || deliveries > 0) &&
        (base + dist + extras == 0 || (dist == 0 && extras == 0) || byHour.isEmpty);

    if (needsYesterdayAudit || needsSplitOrChart) {
      final scan = await _scanTransactionsForRange(
        range,
        availableBalance: map['availableBalancePaise'] ?? availableBalancePaise,
        nextWeeklyPayoutAt: map['nextWeeklyPayoutAt'],
      );
      final derived = scan.summary;
      final dNet = asInt(derived['netPaise']);
      final dDeliveries = asInt(derived['deliveries']);
      final dBase = asInt(derived['basePaise']);
      final dDist = asInt(derived['distancePaise']);
      final dExtras = asInt(derived['extrasPaise']);

      // BUG-078: If an older backend returned today's totals for `yesterday`
      // even though the full ledger scan found 0 entries in yesterday's window,
      // prefer the date-verified ledger totals (`0 deliveries`, `₹0`).
      if (range == 'yesterday' && scan.coveredRange && dNet == 0 && dDeliveries == 0 && scan.totalItems > 0) {
        return derived;
      }

      if (base + dist + extras == 0) {
        if (dBase + dDist + dExtras > 0) {
          base = dBase;
          dist = dDist;
          extras = dExtras;
        } else {
          final demoBase = demoBasePayFor(range);
          final demoDist = demoDistancePayFor(range);
          final demoExtras = demoExtrasFor(range);
          if (demoBase + demoDist + demoExtras > 0) {
            base = demoBase;
            dist = demoDist;
            extras = demoExtras;
          } else if (net > 0) {
            base = net;
          }
        }
      } else if (dist == 0 && extras == 0) {
        // BUG-085: Older servers may roll total pay into Delivery pay alone.
        // Restore Base / Distance / Tips split from ledger items when available.
        if (dDist > 0 || dExtras > 0) {
          base = dBase;
          dist = dDist;
          extras = dExtras;
        } else {
          final demoDist = demoDistancePayFor(range);
          final demoExtras = demoExtrasFor(range);
          if (demoDist > 0 || demoExtras > 0) {
            base = demoBasePayFor(range);
            dist = demoDist;
            extras = demoExtras;
          }
        }
      }
      if (byHour.isEmpty) {
        byHour = mapList(derived['byHour']);
      }
    }

    map['range'] = range;
    map['netPaise'] = net;
    map['deliveries'] = deliveries;
    map['basePaise'] = base;
    map['distancePaise'] = dist;
    map['extrasPaise'] = extras;
    map['byHour'] = byHour;
    return map;
  }

  (DateTime, DateTime?) _localRangeBounds(String range) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    return switch (range) {
      'yesterday' => (todayStart.subtract(const Duration(days: 1)), todayStart),
      'week' => (todayStart.subtract(Duration(days: todayStart.weekday - 1)), null),
      'month' => (DateTime(now.year, now.month, 1), null),
      'year' => (DateTime(now.year, 1, 1), null),
      _ => (todayStart, null),
    };
  }

  Future<({Map<String, dynamic> summary, bool coveredRange, int totalItems})> _scanTransactionsForRange(
    String range, {
    dynamic availableBalance,
    dynamic nextWeeklyPayoutAt,
  }) async {
    final (fromStart, toEnd) = _localRangeBounds(range);

    var netPaise = 0;
    var basePaise = 0;
    var distancePaise = 0;
    var extrasPaise = 0;
    var anonymousDeliveries = 0;
    var totalItems = 0;
    var coveredRange = false;
    DateTime? oldestSeen;
    final deliveryOrders = <String>{};
    final byHour = <int, int>{};

    try {
      final res = await api.get(
        '/v1/transactions',
        query: {'filter': 'all', 'limit': '100'},
      );
      final items = res is Map
          ? mapList(res['items'])
          : mapList(res);
      totalItems = items.length;
      for (final item in items) {
        final dt = parseDate(item['createdAt']);
        if (dt != null && (oldestSeen == null || dt.isBefore(oldestSeen))) {
          oldestSeen = dt;
        }
        if (dt == null || dt.isBefore(fromStart) || (toEnd != null && !dt.isBefore(toEnd))) {
          continue;
        }
        final type = asString(item['type']);
        final amount = asInt(item['amountPaise']);
        switch (type) {
          case 'delivery_base':
            basePaise += amount;
            netPaise += amount;
            byHour[dt.hour] = (byHour[dt.hour] ?? 0) + amount;
            final orderCode = asString(item['orderCode']).trim();
            if (orderCode.isNotEmpty) {
              deliveryOrders.add(orderCode);
            } else {
              anonymousDeliveries += 1;
            }
            break;
          case 'delivery_distance':
            distancePaise += amount;
            netPaise += amount;
            byHour[dt.hour] = (byHour[dt.hour] ?? 0) + amount;
            break;
          case 'tip':
            extrasPaise += amount;
            netPaise += amount;
            byHour[dt.hour] = (byHour[dt.hour] ?? 0) + amount;
            break;
          case 'bonus':
          case 'incentive':
            extrasPaise += amount;
            netPaise += amount;
            byHour[dt.hour] = (byHour[dt.hour] ?? 0) + amount;
            break;
          case 'deduction':
            netPaise += amount;
            break;
        }
      }
      coveredRange = totalItems < 100 || (oldestSeen != null && oldestSeen.isBefore(fromStart));
    } catch (_) {}

    final summary = <String, dynamic>{
      'range': range,
      'netPaise': netPaise,
      'basePaise': basePaise,
      'distancePaise': distancePaise,
      'extrasPaise': extrasPaise,
      'deliveries': deliveryOrders.length + anonymousDeliveries,
      'byHour': byHour.entries
          .map((e) => {'hour': e.key, 'paise': e.value})
          .toList(),
      'availableBalancePaise': availableBalance ?? 0,
      'nextWeeklyPayoutAt': nextWeeklyPayoutAt,
    };
    return (summary: summary, coveredRange: coveredRange, totalItems: totalItems);
  }

  Future<Map<String, dynamic>> _refreshRangeFromTransactions(
    String range, {
    dynamic availableBalance,
    dynamic nextWeeklyPayoutAt,
    bool storeResult = true,
  }) async {
    final scan = await _scanTransactionsForRange(
      range,
      availableBalance: availableBalance,
      nextWeeklyPayoutAt: nextWeeklyPayoutAt,
    );
    if (storeResult) {
      earningsByRange[range] = scan.summary;
      if (!_disposed) notifyListeners();
    }
    return scan.summary;
  }

  Future<void> refreshAllEarnings() async {
    if (!loggedIn) return;
    final ranges = <String>{'today', ...earningsByRange.keys};
    await Future.wait(ranges.map((r) => refreshEarnings(range: r)));
  }

  bool _disposed = false;
  Future<void>? _bootFuture;

  static String displayNameFrom(String? raw, {String? phone, String fallback = 'Partner'}) {
    final name = (raw ?? '').trim();
    if (name.isEmpty) return fallback;
    final nameDigits = name.replaceAll(RegExp(r'\D'), '');
    final phoneDigits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (nameDigits.length >= 10 &&
        (phoneDigits.isNotEmpty && (nameDigits == phoneDigits || phoneDigits.endsWith(nameDigits) || nameDigits.endsWith(phoneDigits)))) {
      return fallback;
    }
    // If name is just digits and looks like a phone number, don't show it as a name.
    if (RegExp(r'^\+?[\d\s-]{8,}$').hasMatch(name)) return fallback;
    return name;
  }

  bool get loggedIn => partner != null;
  bool get online => asBool(partner?['isOnline']);
  String get name => displayNameFrom(asString(partner?['fullName']), phone: asString(partner?['phone']));
  String get kycStatus => asString(partner?['kycStatus'], 'not_started');

  Map<String, dynamic> get signupDraft => api.getSignupDraft() ?? {};
  Future<void> saveSignupDraft(Map<String, dynamic> draft) => api.saveSignupDraft(draft);
  Future<void> saveLoginPhone(String phone) => api.saveLoginPhone(phone);

  bool get isDarkMode => asBool(settings['darkModeAtNight']);
  bool get isLocalizationTestMode => partner?['id'] == 999;

  Locale get locale {
    // The language picked on this phone wins over the server value.
    final String lang = asString(
        settings['appLanguage'],
        isLocalizationTestMode
            ? asString(settings['language'], 'en')
            : asString(partner?['language'], asString(settings['language'], 'en')));
    switch (lang) {
      case 'en': return const Locale('en');
      case 'ta': return const Locale('ta');
      case 'hi': return const Locale('hi');
      case 'ml': return const Locale('ml');
      case 'te': return const Locale('te');
      case 'kn': return const Locale('kn');
      default: return const Locale('en');
    }
  }

  void updateLocalSettings(Map<String, dynamic> patch) {
    settings = {...settings, ...patch};
    api.saveLocalSettings(settings);
    if (!_disposed) notifyListeners();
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

  static bool _invalidSession(ApiException e) =>
      e.status == 401 ||
      e.code == 'UNAUTHENTICATED' ||
      e.code == 'INVALID_SESSION' ||
      e.code == 'REVOKED';

  void _clearSessionState() {
    partner = null;
    final lang = settings['appLanguage'];
    settings = {'appLanguage': ?lang};
    api.saveLocalSettings(settings);
    unread = 0;
  }

  Future<void> boot() {
    return _bootFuture ??= _runBoot();
  }

  Future<void> _runBoot() async {
    booting = true;
    var openedFromCache = false;
    try {
      await api.restore();
      settings = api.getLocalSettings();

      // Non-blocking: these are not required to decide the initial route.
      unawaited(api.flushPendingLogout().catchError((Object e) {
        debugPrint('Pending logout flush failed: $e');
      }));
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
    try {
      await api.ensureFreshToken();
      await loadMe();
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
    if (booting || !api.hasSession) return Future.value();
    return _resuming ??= _doResume().whenComplete(() => _resuming = null);
  }

  Future<void> _doResume() async {
    try {
      // Non-blocking: don't delay session refresh/user load on logout cleanup.
      unawaited(api.flushPendingLogout().catchError((Object e) {
        debugPrint('Pending logout flush failed: $e');
      }));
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
    final res = await api.get('/v1/me');
    partner = Map<String, dynamic>.from(res as Map);
    if (!_disposed) notifyListeners();
    // Persist profile and load secondary data in parallel to reduce latency.
    await Future.wait([
      api.saveLocalPartner(partner!),
      _loadSettings(),
      refreshUnread(),
    ]);
  }

  Future<void> _loadSettings() async {
    try {
      final result = await api.get('/v1/me/settings');
      final local = api.getLocalSettings();
      final remote = result is Map ? Map<String, dynamic>.from(result) : <String, dynamic>{};
      settings = {...local, ...remote};
      await api.saveLocalSettings(settings);
      if (!_disposed) notifyListeners();
    } catch (e) {
      debugPrint('Settings loading failed: $e');
    }
  }

  Future<void> refreshUnread() async {
    try {
      final result = await api.get('/v1/notifications', query: {'limit': '1'});
      unread = result is Map ? asInt(result['unreadCount']) : 0;
      if (!_disposed) notifyListeners();
    } catch (e) {
      debugPrint('Notification loading failed: $e');
    }
  }

  Future<void> login(String phone, String password) async {
    final res = await api.post('/v1/auth/login', body: {'phone': phone, 'password': password});
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await Future.wait([
      api.saveLoginPhone(phone),
      loadMe(),
    ]);
  }

  Future<void> firebaseLogin({required String idToken, required String phone}) async {
    final res = await api.post('/v1/auth/login/firebase', body: {'idToken': idToken, 'phone': phone});
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    await Future.wait([
      api.saveLoginPhone(phone),
      loadMe(),
    ]);
  }

  Future<void> firebaseSignup({required String idToken}) async {
    final draft = signupDraft;
    final cityId = int.tryParse(draft['cityId']?.toString() ?? '');
    final cityName = asString(draft['cityName']).trim();
    if (cityId == null && cityName.isEmpty) {
      throw Exception('Please select a city.');
    }
    final phone = draft['phoneE164']?.toString() ?? '${draft['countryCode'] ?? ''}${draft['phone'] ?? ''}';
    if (!phone.startsWith('+')) {
      throw Exception('The signup phone number is not in international format.');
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
    final referral = draft['referralCode']?.toString().trim().toUpperCase();
    if (referral != null && referral.isNotEmpty) body['referralCode'] = referral;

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
      body: {
        'phone': phone,
        'code': code,
        'password': password,
      },
    );
  }

  Future<void> firebasePasswordReset({required String idToken, required String phone, required String password}) async {
    await api.post('/v1/auth/password/reset/firebase', body: {'idToken': idToken, 'phone': phone, 'password': password});
  }

  Future<void> toggleOnline(bool value) async {
    final res = await api.put('/v1/me/online', body: {'online': value});
    partner?['isOnline'] = res is Map ? res['online'] : value;
    await DeliveryOrderListener.instance.setOnline(
      asBool(partner?['isOnline']),
      partnerId: asString(partner?['id']),
    );
    if (!_disposed) notifyListeners();
  }

  Future<void> saveSettings(Map<String, dynamic> patch) async {
    final res = await api.patch('/v1/me/settings', body: patch);
    settings = {
      ...settings,
      ...patch,
      if (res is Map) ...Map<String, dynamic>.from(res),
    };
    await api.saveLocalSettings(settings);
    if (!_disposed) notifyListeners();
  }

  Future<void> saveProfile(Map<String, dynamic> patch) async {
    await api.patch('/v1/me', body: patch);
    await loadMe();
  }

  Future<void> logout() async {
    final token = api.refreshToken;
    if (token != null) {
      try {
        await api.post('/v1/auth/logout', body: {'refreshToken': token}, auth: false, timeout: const Duration(seconds: 15));
      } on ApiException catch (e) {
        if (e.status == 0 || e.status >= 500) {
          await api.clear(retainForRevocation: true);
          await api.clearLocalPartner();
          _clearSessionState();
          offline = true;
          _notify();
          return;
        }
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
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
