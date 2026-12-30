import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../core/api_client.dart';
import '../core/delivery_order_listener.dart';
import '../core/document_status.dart';
import '../core/firebase_startup.dart';
import '../core/format.dart';
import '../core/token_vault.dart';

class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSessionExpired = _handleSessionExpired;
  }

  final ApiClient api;
  Future<DocumentStatus>? _documentStatusRequest;
  int _documentRevision = 0;

  String get _documentCacheScope {
    final phone = api.getLoginPhone()?.trim() ?? '';
    if (phone.isNotEmpty) return phone;
    final id = asString(partner?['id']).trim();
    if (id.isNotEmpty) return id;
    return 'default';
  }

  Future<void> _cacheDocuments(List<Map<String, dynamic>> docs) async {
    try {
      await api.saveCachedDocuments(_documentCacheScope, docs);
    } catch (_) {
      // Local cache is best-effort; the server remains authoritative.
    }
  }

  DocumentStatus? _cachedDocumentStatus() {
    final cached = api.getCachedDocuments(_documentCacheScope);
    if (cached.isEmpty) return null;
    return DocumentStatus.fromLocalCache(cached, vehicleType: vehicleType);
  }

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
            if (e.status != 401 && epoch == _sessionEpoch) {
              final cached = _cachedDocumentStatus();
              if (cached != null) {
                debugPrint(
                  'Document status GET using local submissions fallback.',
                );
                return cached;
              }
            }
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
            final status = DocumentStatus.parse(response);
            unawaited(_cacheDocuments(status.documents));
            return status;
          } on FormatException {
            // Log only contract field types. Never log response values or records.
            final shape = response is Map
                ? 'map documentsList=${response['documents'] is List} missingList=${response['missing'] is List} '
                      'verifiedCountPresent=${response.containsKey('verifiedCount')} requiredCountPresent=${response.containsKey('requiredCount')}'
                : 'non-map';
            debugPrint(
              'Document status GET invalid response: shape=$shape exception=FormatException',
            );
            final cached = _cachedDocumentStatus();
            if (cached != null) {
              debugPrint(
                'Document status GET using local submissions fallback.',
              );
              return cached;
            }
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
  bool retrying = false;
  bool firebaseReady = false;
  String? firebaseNotice;
  Future<void>? _resuming;
  Map<String, dynamic>? partner;
  CachedPartnerProfile? cachedPartner;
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

  String get vehicleType {
    final saved = asString(partner?['vehicleType']).trim().toLowerCase();
    if (saved.isNotEmpty) return saved;
    return asString(signupDraft['vehicleType']).trim().toLowerCase();
  }

  bool get isBicycleVehicle => vehicleType == 'bicycle';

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
    // Accept either field name; some backend versions return only uploadUrl.
    final url = asString(uploadMap['url']).trim().isNotEmpty
        ? asString(uploadMap['url']).trim()
        : asString(uploadMap['uploadUrl']).trim();
    final key = asString(uploadMap['key']).trim();
    final uploadUnsupported = uploadMap['unsupported'] == true;
    if (key.isEmpty || (url.isEmpty && !uploadUnsupported)) {
      throw ApiException(
        502,
        'INVALID_UPLOAD_URL',
        'The server did not return an upload URL.',
      );
    }
    // Older central-backend builds expose a submit-only fallback: they return
    // `unsupported: true`, an empty URL and a storage key. There is no byte
    // upload endpoint in that build, so submit the key directly for review.
    if (url.isNotEmpty && !uploadUnsupported) {
      await api.upload(url, bytes, contentType);
      checkSession();
    }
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
    final saved = Map<String, dynamic>.from(submitted);
    final trimmedNumber = number?.trim() ?? '';
    final entry = <String, dynamic>{
      ...saved,
      'type': typeKey,
      if (saved['submittedAt'] == null)
        'submittedAt': DateTime.now().toUtc().toIso8601String(),
      if (saved['numberMasked'] == null && trimmedNumber.isNotEmpty)
        'numberMasked':
            '**** ${trimmedNumber.length > 4 ? trimmedNumber.substring(trimmedNumber.length - 4) : trimmedNumber}',
      if (saved['validUntil'] == null && validUntil != null)
        'validUntil': validUntil.toIso8601String().split('T').first,
    };
    final cached = api.getCachedDocuments(_documentCacheScope)
      ..removeWhere((d) => asString(d['type']) == typeKey)
      ..insert(0, entry);
    await _cacheDocuments(cached);
    _documentRevision++;
    _documentStatusRequest = null;
    if (!_disposed) notifyListeners();
    return saved;
  }

  List<Map<String, dynamic>> cities = [];
  bool citiesLoading = false;
  bool citiesFailed = false;

  int unread = 0;
  int homeTabIndex = 0;
  String ordersTab = 'active';
  final Map<String, Map<String, dynamic>> earningsByRange = {};

  /// Real deliveries whose credits have not yet appeared in the server's
  /// earnings summary, keyed by order id. Keeps Home and Earnings correct the
  /// instant an order is handed over even if the summary request fails, races,
  /// or hits an older backend that has not written wallet_ledger rows yet.
  final Map<String, Map<String, dynamic>> _pendingDeliveryCredits = {};

  /// Records the pay from a completed real order and shows it immediately in
  /// every loaded earnings range. Once a fresh server summary includes the
  /// credit, the pending entry is removed so nothing is ever double-counted.
  void recordDeliveryCredit(Map<String, dynamic> order) {
    final id = asString(order['id']);
    if (id.isEmpty) return;
    final at = _demoDeliveredAt(order) ?? DateTime.now().toUtc();
    final base = asInt(order['payBasePaise']);
    final distance = asInt(order['payDistancePaise']);
    final tip = asInt(order['tipPaise']);
    final earning = base + distance + tip;
    if (earning <= 0) return;
    // Remember the server totals before this delivery for every loaded range
    // so we can tell whether a fresh summary has already credited this order.
    final before = <String, int>{
      'today': asInt(_earningsBase['today']?['netPaise']),
    };
    for (final entry in _earningsBase.entries) {
      before[entry.key] = asInt(entry.value['netPaise']);
    }
    _pendingDeliveryCredits[id] = {
      'deliveredAt': at.toUtc().toIso8601String(),
      'basePaise': base,
      'distancePaise': distance,
      'tipPaise': tip,
      'earningPaise': earning,
      'baseBeforeRange': before,
    };
    _applyDemoOrdersToEarnings();
    _notify();
  }

  bool _creditInRange(Map<String, dynamic> credit, String range) {
    final parsed = DateTime.tryParse(asString(credit['deliveredAt']));
    if (parsed == null) return false;
    final date = getIstDate(parsed);
    final today = getIstDate(DateTime.now());
    switch (range) {
      case 'today':
        return date == today;
      case 'yesterday':
        return date == DateTime(today.year, today.month, today.day - 1);
      case 'week':
        final weekStart = DateTime(
          today.year,
          today.month,
          today.day - (today.weekday - 1),
        );
        return !date.isBefore(weekStart) && !date.isAfter(today);
      case 'month':
        return date.year == today.year && date.month == today.month;
      case 'year':
        return date.year == today.year;
      case 'all':
        return true;
      default:
        return false;
    }
  }

  int _expectedServerNet(Map<String, dynamic> credit, String range) {
    final before = credit['baseBeforeRange'];
    final base = before is Map ? asInt(before[range]) : 0;
    return base + asInt(credit['earningPaise']);
  }

  /// Drop pending credits once a fresh server summary reflects them.
  void _reconcilePendingCredits(
    String range,
    Map<String, dynamic> serverSummary,
  ) {
    if (_pendingDeliveryCredits.isEmpty) return;
    final serverNet = asInt(serverSummary['netPaise']);
    _pendingDeliveryCredits.removeWhere(
      (_, credit) =>
          _creditInRange(credit, range) &&
          serverNet >= _expectedServerNet(credit, range),
    );
  }

  // Demo/trial orders kept locally so the Orders tab can reflect demo progress.
  final List<Map<String, dynamic>> demoOrders = [];
  // Latest known order payloads (real + demo) for cross-screen status sync.
  final Map<String, Map<String, dynamic>> orderCache = {};

  void upsertOrder(Map<String, dynamic> order) {
    final id = asString(order['id']);
    if (id.isEmpty) return;
    final copy = Map<String, dynamic>.from(order);
    orderCache[id] = copy;
    final demoIndex = demoOrders.indexWhere((o) => asString(o['id']) == id);
    if (demoIndex >= 0) {
      demoOrders[demoIndex] = copy;
      _applyDemoOrdersToEarnings();
    }
    _notify();
  }

  Map<String, dynamic>? cachedOrder(String id) {
    final cached = orderCache[id];
    return cached == null ? null : Map<String, dynamic>.from(cached);
  }

  /// Only on-device demo orders are backed by [demoOrders]. Server orders
  /// (including server-created trial orders) must always be read from the API.
  bool isLocalDemoOrder(Map<String, dynamic> order) {
    final id = asString(order['id']).trim();
    return order['isDemo'] == true || id.startsWith('demo-');
  }

  int _orderRevision = 0;
  String? _lastOrderChangeId;

  /// Monotonic signal bumped whenever an order changes so mounted screens can
  /// refresh from the authoritative backend (or local demo store).
  int get orderRevision => _orderRevision;

  /// The order that caused [orderRevision] to change, when known.
  String? get lastOrderChangeId => _lastOrderChangeId;

  /// Bit of authoritative server scan progress seen in detail/scan responses.
  /// List endpoints without progress fields can still show accurate counters.
  final Map<String, int> _serverScannedCounts = {};
  final Map<String, Map<String, dynamic>> _serverOrderSnapshots = {};

  void markOrderChanged({String? orderId}) {
    _lastOrderChangeId = orderId == null || orderId.trim().isEmpty
        ? null
        : orderId.trim();
    _orderRevision++;
    _notify();
  }

  void rememberServerOrder(Map<String, dynamic> order) {
    if (isLocalDemoOrder(order)) return;
    final id = asString(order['id']).trim();
    if (id.isEmpty) return;
    final copy = Map<String, dynamic>.from(order);
    _serverOrderSnapshots[id] = copy;
    if (_serverOrderSnapshots.length > 20) {
      _serverOrderSnapshots.remove(_serverOrderSnapshots.keys.first);
    }
    final crates = mapList(copy['crates']);
    if (crates.isNotEmpty && crates.any((c) => c.containsKey('scanned'))) {
      recordServerScannedCount(
        id,
        crates.where((c) => asBool(c['scanned'])).length,
      );
    }
  }

  Map<String, dynamic>? serverOrderSnapshot(String id) {
    final snapshot = _serverOrderSnapshots[id.trim()];
    return snapshot == null ? null : Map<String, dynamic>.from(snapshot);
  }

  void recordServerScannedCount(String orderId, int scanned) {
    final id = orderId.trim();
    if (id.isEmpty) return;
    final current = _serverScannedCounts[id] ?? 0;
    if (scanned > current) _serverScannedCounts[id] = scanned;
  }

  /// Scanned crate count from authoritative data: per-crate detail rows, list
  /// progress fields, a previously seen server response, or (once picked up)
  /// the fact that pickup required every crate to be scanned.
  int? scannedCrateCountFor(Map<String, dynamic> order) {
    final crates = mapList(order['crates']);
    if (crates.isNotEmpty && crates.any((c) => c.containsKey('scanned'))) {
      return crates.where((c) => asBool(c['scanned'])).length;
    }
    final direct = order['scannedCrateCount'] ??
        order['scannedCrates'] ??
        order['scannedCount'];
    final id = asString(order['id']).trim();
    final remembered = id.isEmpty ? null : _serverScannedCounts[id];
    if (direct != null) {
      final parsed = asInt(direct);
      if (remembered == null) return parsed;
      return parsed > remembered ? parsed : remembered;
    }
    if (remembered != null) return remembered;
    final status = asString(order['status']).toLowerCase();
    if (status == 'picked_up' ||
        status == 'arrived' ||
        status == 'delivered') {
      final total = asInt(order['crateCount']);
      if (total > 0) return total;
      final snapshot = id.isEmpty ? null : _serverOrderSnapshots[id];
      if (snapshot != null) {
        final snapCrates = mapList(snapshot['crates']);
        if (snapCrates.isNotEmpty) {
          return snapCrates.where((c) => asBool(c['scanned'])).length;
        }
      }
    }
    return null;
  }

  void upsertDemoOrder(Map<String, dynamic> order) {
    final id = asString(order['id']);
    final copy = Map<String, dynamic>.from(order);
    if (id.isNotEmpty) orderCache[id] = copy;
    final index = id.isEmpty
        ? -1
        : demoOrders.indexWhere((o) => asString(o['id']) == id);
    if (index >= 0) {
      demoOrders[index] = copy;
    } else {
      demoOrders.insert(0, copy);
    }
    _applyDemoOrdersToEarnings();
    markOrderChanged(orderId: id);
  }

  /// Creates a trial order entirely on the device. The deployed backend's
  /// /v1/demo-order endpoint currently returns only a stub message, so the
  /// client falls back to this local order to keep the trial flow working.
  Map<String, dynamic> createLocalDemoOrder() {
    final now = DateTime.now().toUtc();
    final stamp = now.microsecondsSinceEpoch;
    final id = 'demo-$stamp';
    final code =
        'TRIAL-${stamp.toString().substring(stamp.toString().length - 5)}';
    final order = <String, dynamic>{
      'id': id,
      'orderCode': code,
      'status': 'assigned',
      'isDemo': true,
      'customerName': 'Priya Sharma',
      'customerPhone': '+919876543210',
      'customerPhoneMasked': '+91 ••••• 43210',
      'dropAddress': '24, 2nd Avenue, Anna Nagar East, Chennai 600102',
      'dropLat': 13.0905,
      'dropLng': 80.2152,
      'dropInstructions': 'Ring the bell twice. This is a trial order.',
      'distanceKm': 3.2,
      'etaMinutes': 18,
      'payBasePaise': 6000,
      'payDistancePaise': 2500,
      'tipPaise': 0,
      'earningPaise': 8500,
      'crateCount': 2,
      'hubName': 'Demo Hub',
      'pickup': {'name': 'Demo Hub', 'lat': 13.0827, 'lng': 80.2707},
      'crates': [
        {
          'position': 1,
          'label': 'Vegetables',
          'weightGrams': 4000,
          'qrCode': 'DEMO-VEG-001',
          'trialQr': 'DEMO-VEG-001',
          'scanned': false,
        },
        {
          'position': 2,
          'label': 'Fruits & greens',
          'weightGrams': 2500,
          'qrCode': 'DEMO-FRUITS-002',
          'trialQr': 'DEMO-FRUITS-002',
          'scanned': false,
        },
      ],
      'timeline': [
        {'status': 'assigned', 'at': now.toIso8601String()},
      ],
      'createdAt': now.toIso8601String(),
    };
    upsertDemoOrder(order);
    return order;
  }

  void setHomeTabIndex(int index) {
    homeTabIndex = index.clamp(0, 3).toInt();
    _notify();
  }

  void openOrders({String tab = 'active'}) {
    ordersTab = tab;
    homeTabIndex = 1;
    _notify();
  }

  void setOrdersTab(String tab) {
    const allowed = {'active', 'upcoming', 'completed'};
    ordersTab = allowed.contains(tab) ? tab : 'active';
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

  /// Current IST wall-clock date, matching the backend's day boundaries.
  DateTime getIstDate(DateTime at) {
    final ist = at.toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateTime(ist.year, ist.month, ist.day);
  }

  List<Map<String, dynamic>> demoDeliveredOrdersFor(String range) {
    final now = DateTime.now();
    final today = getIstDate(now);
    final yesterday = getIstDate(DateTime(now.year, now.month, now.day - 1));
    final weekStart =
        DateTime(today.year, today.month, today.day - (today.weekday - 1));
    return demoOrders.where((order) {
      if (asString(order['status']).toLowerCase() != 'delivered') return false;
      final deliveredAt = _demoDeliveredAt(order);
      if (deliveredAt == null) return false;
      final date = getIstDate(deliveredAt);
      switch (range) {
        case 'today':
          return date == today;
        case 'yesterday':
          return date == yesterday;
        case 'week':
          return !date.isBefore(weekStart) && !date.isAfter(today);
        case 'month':
          return date.year == today.year && date.month == today.month;
        case 'year':
          return date.year == today.year;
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
  int get todayEarningsPaise =>
      asInt(earningsByRange['today']?['netPaise'] ?? earningsByRange['today']?['net_paise']);
  int get todayDeliveries => asInt(earningsByRange['today']?['deliveries']);

  int get availableBalancePaise {
    // Prefer the broadest loaded range so withdrawable balance stays stable
    // across Today / Weekly / Monthly / Yearly tabs (even on older backends
    // that returned the selected range's netPaise as availableBalancePaise).
    const order = ['year', 'month', 'week', 'yesterday', 'today'];
    int? best;
    for (final key in order) {
      final entry = earningsByRange[key];
      if (entry != null &&
          (entry.containsKey('availableBalancePaise') ||
              entry.containsKey('available_balance_paise'))) {
        final v = asInt(
          entry['availableBalancePaise'] ?? entry['available_balance_paise'],
        );
        if (best == null || v > best) best = v;
      }
    }
    if (best != null) return best;
    for (final entry in earningsByRange.values) {
      if (entry.containsKey('availableBalancePaise') ||
          entry.containsKey('available_balance_paise')) {
        return asInt(
          entry['availableBalancePaise'] ?? entry['available_balance_paise'],
        );
      }
    }
    return 0;
  }

  final Map<String, Map<String, dynamic>> _earningsBase = {};

  /// Re-applies local/demo and pending delivered orders on top of the last
  /// server summary for every range already loaded.
  void _applyDemoOrdersToEarnings() {
    for (final entry in _earningsBase.entries) {
      earningsByRange[entry.key] = _withDemoOrderEarnings(
        entry.key,
        entry.value,
      );
    }
  }

  /// Adds on-device demo deliveries and just-completed real orders to a server
  /// (or local-demo) earnings summary so totals, the hourly graph and the
  /// breakdown all update immediately.
  Map<String, dynamic> _withDemoOrderEarnings(
    String range,
    Map<String, dynamic> base,
  ) {
    final out = Map<String, dynamic>.from(base);
    // Only on-device trial orders are added here: server demo orders are
    // credited to wallet_ledger and already included in the server summary.
    final orders = demoDeliveredOrdersFor(range)
        .where(
          (o) =>
              o['isDemo'] == true || asString(o['id']).startsWith('demo-'),
        )
        .toList();
    final localDemoAll = demoOrders
        .where(
          (o) =>
              asString(o['status']).toLowerCase() == 'delivered' &&
              (o['isDemo'] == true || asString(o['id']).startsWith('demo-')),
        )
        .toList();
    final pendingInRange = _pendingDeliveryCredits.values
        .where((c) => _creditInRange(c, range))
        .toList();
    if (orders.isEmpty && pendingInRange.isEmpty && localDemoAll.isEmpty) {
      return out;
    }
    var basePaise = 0;
    var distancePaise = 0;
    var extrasPaise = 0;
    var netPaise = 0;
    final byHour = <int, int>{};
    for (final row in mapList(base['byHour'])) {
      final hour = asInt(row['hour']);
      byHour[hour] = (byHour[hour] ?? 0) + asInt(row['paise']);
    }
    void addCredit(
      int basePay,
      int distancePay,
      int extrasPay,
      DateTime? at,
    ) {
      basePaise += basePay;
      distancePaise += distancePay;
      extrasPaise += extrasPay;
      netPaise += basePay + distancePay + extrasPay;
      if (at != null) {
        final ist = at.toUtc().add(const Duration(hours: 5, minutes: 30));
        byHour[ist.hour] =
            (byHour[ist.hour] ?? 0) + basePay + distancePay + extrasPay;
      }
    }

    for (final order in orders) {
      addCredit(
        asInt(order['payBasePaise']),
        asInt(order['payDistancePaise']),
        asInt(order['tipPaise']),
        _demoDeliveredAt(order),
      );
    }
    for (final credit in pendingInRange) {
      addCredit(
        asInt(credit['basePaise']),
        asInt(credit['distancePaise']),
        asInt(credit['tipPaise']),
        DateTime.tryParse(asString(credit['deliveredAt'])),
      );
    }
    final lifetimeDemo = localDemoAll.fold<int>(
      0,
      (sum, o) => sum + demoOrderEarning(o),
    );
    final lifetimePending = _pendingDeliveryCredits.values.fold<int>(
      0,
      (sum, c) => sum + asInt(c['earningPaise']),
    );
    out['netPaise'] = asInt(base['netPaise']) + netPaise;
    out['basePaise'] = asInt(base['basePaise']) + basePaise;
    out['distancePaise'] = asInt(base['distancePaise']) + distancePaise;
    out['extrasPaise'] = asInt(base['extrasPaise']) + extrasPaise;
    out['deliveries'] =
        asInt(base['deliveries']) + orders.length + pendingInRange.length;
    out['availableBalancePaise'] =
        asInt(base['availableBalancePaise']) + lifetimeDemo + lifetimePending;
    final hours = byHour.keys.toList()..sort();
    out['byHour'] = [
      for (final hour in hours) {'hour': hour, 'paise': byHour[hour]},
    ];
    return out;
  }

  void setEarningsSummary(String range, Map<String, dynamic> summary) {
    final base = Map<String, dynamic>.from(summary);
    _reconcilePendingCredits(range, base);
    _earningsBase[range] = base;
    earningsByRange[range] = _withDemoOrderEarnings(range, base);
    _notify();
  }

  final Map<String, Future<Map<String, dynamic>?>> _earningsRequests = {};
  final Map<String, int> _earningsRequestSeq = {};

  Future<Map<String, dynamic>?> refreshEarnings({
    String range = 'today',
    bool force = false,
  }) {
    final existing = _earningsRequests[range];
    if (!force && existing != null) return existing;
    // `force` starts a fresh request; an older in-flight response (for example
    // one started before a delivery finished) must not overwrite newer figures.
    final seq = (_earningsRequestSeq[range] ?? 0) + 1;
    _earningsRequestSeq[range] = seq;
    late final Future<Map<String, dynamic>?> request;
    request = _fetchEarnings(range, seq).whenComplete(() {
      if (identical(_earningsRequests[range], request)) {
        _earningsRequests.remove(range);
      }
    });
    _earningsRequests[range] = request;
    return request;
  }

  Future<Map<String, dynamic>?> _fetchEarnings(String range, int seq) async {
    if (!loggedIn) return earningsByRange[range];
    final epoch = _sessionEpoch;
    try {
      final res = await api.get(
        '/v1/earnings/summary',
        query: {'range': range},
      );
      if (epoch != _sessionEpoch) return null;
      if (seq != _earningsRequestSeq[range]) return earningsByRange[range];
      if (res is Map) {
        final base = Map<String, dynamic>.from(res);
        _reconcilePendingCredits(range, base);
        _earningsBase[range] = base;
        final merged = _withDemoOrderEarnings(range, base);
        earningsByRange[range] = merged;
        _notify();
        return merged;
      }
    } catch (_) {}
    if (epoch != _sessionEpoch) return null;
    if (seq != _earningsRequestSeq[range]) return earningsByRange[range];
    final base = _earningsBase[range];
    if (base != null) {
      final merged = _withDemoOrderEarnings(range, base);
      earningsByRange[range] = merged;
      return merged;
    }
    return earningsByRange[range];
  }

  Future<void> refreshAllEarnings({bool force = false}) async {
    if (!loggedIn) return;
    final ranges = <String>{'today', ...earningsByRange.keys};
    await Future.wait(
      ranges.map((r) => refreshEarnings(range: r, force: force)),
    );
  }

  bool _disposed = false;
  Future<void>? _bootFuture;
  int _authGeneration = 0;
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
  Future<void> saveLoginPhone(String phone) => api.saveLoginPhone(phone);

  bool get isDarkMode => asBool(settings['darkModeAtNight']);
  bool get isLocalizationTestMode => partner?['id'] == 999;

  Locale get locale {
    // The language picked on this phone wins over the server value.
    // English is the safe default (never assume Malayalam).
    final settingsCode = asString(
      settings['appLanguage'],
      asString(settings['language']),
    ).trim();
    final partnerCode = asString(partner?['language']).trim();
    final lang = settingsCode.isNotEmpty
        ? settingsCode
        : (partnerCode.isNotEmpty ? partnerCode : 'en');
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
    _notify();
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

  String? sessionNotice;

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
    _earningsBase.clear();
    localDocuments.clear();
    orderCache.clear();
    demoOrders.clear();
    sessionNotice = 'Your session expired. Please login again.';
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
    _sessionEpoch++;
    _documentStatusRequest = null;
    _documentRevision++;
    partner = null;
    cachedPartner = null;
    _confirmedDeliveryRadiusKm = null;
    final lang = settings['appLanguage'];
    settings = {'appLanguage': ?lang};
    unawaited(_cacheSettings());
    cities = [];
    citiesFailed = false;
    unread = 0;
    homeTabIndex = 0;
    ordersTab = 'active';
    localDocuments.clear();
    documentPreviews.clear();
    payoutDraftPrimary = true;
    payoutDraftBackup = true;
    orderCache.clear();
    demoOrders.clear();
    _serverOrderSnapshots.clear();
    _serverScannedCounts.clear();
    _lastOrderChangeId = null;
    _pendingDeliveryCredits.clear();
    earningsByRange.clear();
    _earningsBase.clear();
    _earningsRequests.clear();
  }

  Future<void> _handleAuthBootstrapFailure(
    Object error, {
    required int attempt,
    required int sessionEpoch,
  }) async {
    if (attempt != _authGeneration) return;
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
        await api.expireSession();
        _clearSessionState();
        offline = false;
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
    try {
      await api.restore();
      settings = api.getLocalSettings();
      cachedPartner = await api.readCachedPartnerProfile();

      // Non-blocking: these are not required to decide the initial route.
      unawaited(
        api.flushPendingLogout().catchError((Object e) {
          debugPrint('Pending logout flush failed: $e');
        }),
      );
      unawaited(loadCities());

      if (api.hasSession) {
        await api.ensureFreshToken();
        if (epoch != _sessionEpoch) return;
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
      }
      offline = citiesFailed ? true : false;
    } on ApiException catch (e) {
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        // Network/server errors must not destroy a valid stored session.
        offline = true;
        if (api.hasSession && partner == null) {
          cachedPartner = await api.readCachedPartnerProfile();
        }
      }
    } catch (_) {
      offline = true;
      if (api.hasSession && partner == null) {
        cachedPartner = await api.readCachedPartnerProfile();
      }
    } finally {
      booting = false;
      _notify();
    }
  }

  /// Called when the app returns to the foreground. Shares the single-flight
  /// refresh with boot so startup and resume cannot double-spend a token.
  Future<void> resumeSession() {
    if (api.isLocalSession) return Future.value();
    if (booting || !api.hasSession) return Future.value();
    return _resuming ??= _doResume().whenComplete(() => _resuming = null);
  }

  Future<void> _doResume() async {
    final epoch = api.sessionGeneration;
    final stateEpoch = _sessionEpoch;
    try {
      // Non-blocking: don't delay session refresh/user load on logout cleanup.
      unawaited(
        api.flushPendingLogout().catchError((Object e) {
          debugPrint('Pending logout flush failed: $e');
        }),
      );
      await api.ensureFreshToken();
      if (epoch != api.sessionGeneration || stateEpoch != _sessionEpoch) return;
      await loadMe();
      if (epoch != api.sessionGeneration || stateEpoch != _sessionEpoch) return;
      offline = false;
    } on ApiException catch (e) {
      if (epoch != api.sessionGeneration || stateEpoch != _sessionEpoch) return;
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        offline = true;
      }
    } catch (_) {
      if (epoch != api.sessionGeneration || stateEpoch != _sessionEpoch) return;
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
    final epoch = _sessionEpoch;
    final apiEpoch = api.sessionGeneration;
    final generation = ++_profileGeneration;
    try {
      final res = await api.get('/v1/me');
      if (epoch != _sessionEpoch ||
          apiEpoch != api.sessionGeneration ||
          generation != _profileGeneration) {
        return;
      }
      final profile = Map<String, dynamic>.from(res as Map);
      final id = profile['id']?.toString();
      if (id == null || id.isEmpty) {
        throw ApiException(
          502,
          'INVALID_PROFILE',
          'The server returned an invalid partner profile',
        );
      }
      if (api.partnerId != null && api.partnerId != id) {
        throw ApiException(
          401,
          'SESSION_IDENTITY_MISMATCH',
          'Sign in again to continue.',
        );
      }
      final confirmedRadius = _confirmedDeliveryRadiusKm;
      if (confirmedRadius != null) {
        final serverRadius =
            profile['deliveryRadiusKm'] ?? profile['delivery_radius_km'];
        if (serverRadius != null && asInt(serverRadius) == confirmedRadius) {
          _confirmedDeliveryRadiusKm = null;
        } else {
          profile['deliveryRadiusKm'] = confirmedRadius;
        }
      }
      // Drop all user-scoped state before applying another identity. This keeps
      // settings and notification counts from a previous account out of view.
      if (partnerId != id) {
        settings = {};
        unread = 0;
      }
      partner = profile;
      // Persisting the validated identity binds the secure token to this
      // partner. Tests that exercise loadMe with an access token only do not
      // rewrite the vault, but the in-memory identity checks still apply.
      if ((api.accessToken ?? '').isNotEmpty &&
          (api.refreshToken ?? '').isNotEmpty) {
        await api.saveValidatedPartnerProfile(profile);
      }
      await api.saveLocalPartner(profile);
      if (epoch != _sessionEpoch ||
          apiEpoch != api.sessionGeneration ||
          generation != _profileGeneration) {
        return;
      }
      cachedPartner = CachedPartnerProfile(
        partnerId: id,
        fullName: asString(profile['fullName'], 'Partner'),
        partnerCode: profile['partnerCode']?.toString(),
      );
      final serverLanguage = asString(profile['language']);
      if (const {'en', 'ta', 'hi', 'ml', 'te', 'kn'}.contains(serverLanguage) &&
          settings['appLanguage'] != serverLanguage) {
        settings = {
          ...settings,
          'appLanguage': serverLanguage,
          'language': serverLanguage,
        };
        _settingsRevision++;
        unawaited(_cacheSettings());
      }
      _notify();
      // Persist secondary data in parallel to reduce latency.
      await Future.wait([_loadSettings(), refreshUnread()]);
      _notify();
    } on ApiException catch (e) {
      if (epoch != _sessionEpoch ||
          apiEpoch != api.sessionGeneration ||
          generation != _profileGeneration ||
          e.code == 'SESSION_CHANGED') {
        return;
      }
      rethrow;
    }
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
      final localOverride =
          local['languageOverride'] == true || local['lang_override'] == true;
      final localLanguage = asString(local['language']).trim();
      settings = {...local, ...remote};
      // Device language choice wins over server value. Treat any locally saved
      // language as the device choice (covers older app versions too).
      if (localOverride || localLanguage.isNotEmpty) {
        if (localLanguage.isNotEmpty) {
          settings['language'] = localLanguage;
        }
        settings['languageOverride'] = true;
        settings['lang_override'] = true;
      }
      // An absent server value is unknown. A previous account's cached
      // voice preference must never stand in for the current account's value.
      if (!remote.containsKey('voiceNavigation')) {
        settings.remove('voiceNavigation');
        settings.remove('voice_navigation');
      }
      await _cacheSettings();
      _notify();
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
      _notify();
    } catch (e) {
      debugPrint('Notification loading failed: $e');
    }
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
    final res = await api.post(
      '/v1/auth/login/firebase',
      body: {'idToken': idToken, 'phone': phone},
      auth: false,
    );
    await api.setTokens(Map<String, dynamic>.from(res as Map));
    _clearSessionState();
    offline = false;
    await Future.wait([api.saveLoginPhone(phone), loadMe()]);
    _notify();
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

  Future<void> toggleOnline(bool value) async {
    final res = await api.put('/v1/me/online', body: {'online': value});
    partner?['isOnline'] = res is Map ? res['online'] : value;
    if (!api.isLocalSession) {
      try {
        await DeliveryOrderListener.instance.setOnline(
          asBool(partner?['isOnline']),
          partnerId: asString(partner?['id']),
        );
      } catch (e) {
        debugPrint('Delivery order listener update failed: $e');
      }
    }
    _notify();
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
    _authGeneration++;
    final clearing = api.clear(retainForRevocation: token != null);
    final stopping = DeliveryOrderListener.instance
        .setOnline(false, partnerId: '')
        .catchError((Object e) {
          debugPrint('Delivery order listener stop failed: $e');
        });
    _clearSessionState();
    earningsByRange.clear();
    _earningsBase.clear();
    localDocuments.clear();
    orderCache.clear();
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
