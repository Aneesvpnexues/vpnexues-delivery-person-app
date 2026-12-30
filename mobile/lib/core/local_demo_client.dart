import 'dart:convert';

import 'package:http/http.dart' as http;

/// In-memory data for the debug home. This client never opens a socket.
///
/// Earnings are derived from an append-only wallet ledger (`transactions`), just
/// like the real backend. Completing a local demo order credits delivery_base,
/// delivery_distance and tip entries so the Today-by-hour graph and the
/// "Every rupee, explained" breakdown update immediately.
class LocalDemoClient extends http.BaseClient {
  LocalDemoClient() {
    for (final order in orders) {
      if (order['status'] == 'delivered') {
        final at = _parseDate(order['deliveredAt']) ?? DateTime.now().toUtc();
        _creditOrder(order, at);
      }
    }
  }

  static const String demoDeliveryCode = '7391';

  int _ledgerSeq = 0;
  int _notifSeq = 0;

  void _notify(
    String category,
    String title,
    String body, {
    String? actionUrl,
    DateTime? at,
  }) {
    notifications.insert(0, {
      'id': 'local-notif-${++_notifSeq}',
      'category': category,
      'title': title,
      'body': body,
      'actionUrl': ?actionUrl,
      'createdAt': (at ?? DateTime.now()).toUtc().toIso8601String(),
    });
  }

  final List<Map<String, dynamic>> contacts = [
    {
      'id': 'local-contact',
      'name': 'Sample Contact',
      'relationship': 'Sibling',
      'phone': '+910000000000',
    },
  ];
  final Map<String, dynamic> partner = {
    'id': 'local-partner',
    'fullName': 'Alex Morgan',
    'phone': '+910000000000',
    'email': 'alex@example.test',
    'kycStatus': 'verified',
    'isOnline': true,
    'vehicleType': 'motorbike',
    'deliveryRadiusKm': 5,
    'rating': 4.8,
    'deliveries': 124,
    'createdAt': '2025-03-12T10:00:00Z',
    'language': 'en',
    'city': {'id': 1, 'name': 'Bengaluru'},
    'hub': {'id': 'local-hub', 'name': 'Central Hub'},
  };
  final Map<String, dynamic> settings = {
    'language': 'en',
    'navigationApp': 'google_maps',
    'pushNotifications': true,
    'voiceNavigation': false,
  };
  final Map<String, dynamic> zone = {
    'hubId': 'local-hub',
    'hubName': 'Central Hub',
    'city': 'Bengaluru',
    'deliveryRadiusKm': 5,
    'recommendedRadiusKm': 5,
    'allowedRadiiKm': [3, 5, 8],
    'areasByRadius': {
      '3': ['Central Market'],
      '5': ['Central Market', 'Riverside'],
      '8': ['Central Market', 'Riverside', 'North Park'],
    },
  };
  final Map<String, dynamic> vehicle = {
    'type': 'motorbike',
    'registrationNumber': 'TEST 0001',
    'makeModel': 'Sample Motorbike',
    'year': 2024,
    'colour': 'Green',
    'fuel': 'petrol',
  };
  final List<Map<String, dynamic>> documents = [
    {
      'type': 'driving_licence',
      'status': 'verified',
      'numberMasked': '**** 1234',
    },
    {'type': 'pan', 'status': 'verified', 'numberMasked': '**** 5678'},
    {'type': 'vehicle_rc', 'status': 'in_review', 'numberMasked': '**** 0001'},
  ];
  final List<Map<String, dynamic>> methods = [
    {
      'id': 'local-upi',
      'type': 'upi',
      'upiVpa': 'alex@demo',
      'isPrimary': true,
      'verification': 'verified',
    },
    {
      'id': 'local-bank',
      'type': 'bank',
      'bankName': 'Sample Bank',
      'accountLast4': '1234',
      'isBackup': true,
    },
  ];
  final List<Map<String, dynamic>> notifications = [
    {
      'id': 'local-notice',
      'category': 'account',
      'title': 'Welcome to the app',
      'body': 'Your local test profile is ready.',
      'createdAt': DateTime.now().toIso8601String(),
    },
  ];
  final List<Map<String, dynamic>> transactions = [];
  final List<Map<String, dynamic>> orders = [
    {
      'id': 'local-order-1',
      'orderCode': 'DEMO101',
      'status': 'assigned',
      'customerName': 'Sample Customer',
      'customerPhoneMasked': '+91 ••••• 43210',
      'hubName': 'Central Hub',
      'dropAddress': 'Central Market, Bengaluru',
      'dropInstructions': 'Ring the bell twice. This is a trial order.',
      'distanceKm': 3.2,
      'etaMinutes': 15,
      'crateCount': 2,
      'payBasePaise': 6000,
      'payDistancePaise': 2500,
      'tipPaise': 0,
      'earningPaise': 8500,
      'pickup': {'name': 'Central Hub', 'lat': 12.9716, 'lng': 77.5946},
      'crates': [
        {
          'position': 1,
          'label': 'Groceries',
          'weightGrams': 1200,
          'qrCode': 'DEMO-CRATE-1',
          'scanned': false,
        },
        {
          'position': 2,
          'label': 'Dairy',
          'weightGrams': 800,
          'qrCode': 'DEMO-CRATE-2',
          'scanned': false,
        },
      ],
      'timeline': [
        {'status': 'created', 'at': DateTime.now().toUtc().toIso8601String()},
        {'status': 'assigned', 'at': DateTime.now().toUtc().toIso8601String()},
      ],
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    },
    {
      'id': 'local-order-2',
      'orderCode': 'DEMO100',
      'status': 'delivered',
      'customerName': 'Sample Customer',
      'customerPhoneMasked': '+91 ••••• 43210',
      'hubName': 'Central Hub',
      'dropAddress': 'Riverside, Bengaluru',
      'distanceKm': 2.4,
      'etaMinutes': 12,
      'crateCount': 2,
      'payBasePaise': 4500,
      'payDistancePaise': 2000,
      'tipPaise': 700,
      'earningPaise': 7200,
      'deliveredAt': DateTime.now()
          .subtract(const Duration(hours: 2))
          .toUtc()
          .toIso8601String(),
      'timeline': [
        {
          'status': 'picked_up',
          'at': DateTime.now()
              .subtract(const Duration(hours: 2, minutes: 20))
              .toUtc()
              .toIso8601String(),
        },
        {
          'status': 'delivered',
          'at': DateTime.now()
              .subtract(const Duration(hours: 2))
              .toUtc()
              .toIso8601String(),
        },
      ],
      'createdAt': DateTime.now()
          .subtract(const Duration(hours: 3))
          .toUtc()
          .toIso8601String(),
    },
  ];

  http.StreamedResponse _reply(Object? body, [int status = 200]) =>
      http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(body))),
        status,
        headers: {'content-type': 'application/json'},
      );

  static DateTime? _parseDate(dynamic raw) {
    if (raw is DateTime) return raw.toUtc();
    if (raw == null) return null;
    return DateTime.tryParse('$raw')?.toUtc();
  }

  static int _asInt(dynamic v) =>
      v is num ? v.round() : int.tryParse('$v') ?? 0;

  static DateTime _ist(DateTime at) =>
      at.toUtc().add(const Duration(hours: 5, minutes: 30));

  static DateTime _istDate(DateTime at) {
    final ist = _ist(at);
    return DateTime(ist.year, ist.month, ist.day);
  }

  bool _completedInRange(Map<String, dynamic> o, String range) {
    if (range == 'all') return true;
    final at = _parseDate(
      o['deliveredAt'] ?? o['cancelledAt'] ?? o['createdAt'],
    );
    return at != null && _inRange(at, range);
  }

  static bool _inRange(DateTime atUtc, String range) {
    final today = _istDate(DateTime.now());
    final date = _istDate(atUtc);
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
      default:
        return true;
    }
  }

  /// Mirror the backend's wallet ledger credits for a delivered order.
  int _creditOrder(Map<String, dynamic> order, DateTime atUtc) {
    final orderId = '${order['id']}';
    final alreadyCredited = transactions.any(
      (t) => t['orderId'] == orderId && t['type'] == 'delivery_base',
    );
    final base = _asInt(order['payBasePaise']);
    final distance = _asInt(order['payDistancePaise']);
    final tip = _asInt(order['tipPaise']);
    if (alreadyCredited) return base + distance + tip;
    final code = '${order['orderCode'] ?? ''}';
    final entries = <List<dynamic>>[
      ['delivery_base', base, 'Delivery · $code'],
      ['delivery_distance', distance, 'Distance pay · ${order['distanceKm']} km'],
      ['tip', tip, 'Customer tip · $code'],
    ];
    for (final entry in entries) {
      final amount = entry[1] as int;
      if (amount <= 0) continue;
      transactions.add({
        'id': ++_ledgerSeq,
        'type': entry[0],
        'amountPaise': amount,
        'orderId': orderId,
        'orderCode': code,
        'description': entry[2],
        'createdAt': atUtc.toIso8601String(),
      });
    }
    return base + distance + tip;
  }

  Map<String, dynamic> _earningsSummary(String range) {
    final now = DateTime.now().toUtc();
    final entries = transactions.where((t) {
      final at = _parseDate(t['createdAt']);
      return at != null && _inRange(at, range);
    });
    int sumFor(Set<String> types) => entries
        .where((t) => types.contains(t['type']))
        .fold<int>(0, (sum, t) => sum + _asInt(t['amountPaise']));
    const earningsTypes = {
      'delivery_base',
      'delivery_distance',
      'tip',
      'bonus',
      'incentive',
      'deduction',
    };
    const hourlyTypes = {'delivery_base', 'delivery_distance', 'tip'};
    final basePaise = sumFor({'delivery_base'});
    final distancePaise = sumFor({'delivery_distance'});
    final extrasPaise = sumFor({'tip', 'bonus', 'incentive'});
    final netPaise = sumFor(earningsTypes);
    final deliveries = entries
        .where((t) => t['type'] == 'delivery_base')
        .map((t) => t['orderId'])
        .toSet()
        .length;
    final byHour = <int, int>{};
    for (final entry in entries) {
      if (!hourlyTypes.contains(entry['type'])) continue;
      final at = _parseDate(entry['createdAt']);
      if (at == null) continue;
      final hour = _ist(at).hour;
      byHour[hour] =
          (byHour[hour] ?? 0) + _asInt(entry['amountPaise']);
    }
    final hours = byHour.keys.toList()..sort();
    final availableBalance = transactions.fold<int>(
      0,
      (sum, t) => sum + _asInt(t['amountPaise']),
    );
    final istNow = _ist(now);
    final nextMondayIst = DateTime(
      istNow.year,
      istNow.month,
      istNow.day + (8 - istNow.weekday),
      18,
    );
    final nextPayoutUtc = nextMondayIst
        .subtract(const Duration(hours: 5, minutes: 30))
        .toUtc();
    return {
      'range': range,
      'netPaise': netPaise,
      'basePaise': basePaise,
      'distancePaise': distancePaise,
      'extrasPaise': extrasPaise,
      'deliveries': deliveries,
      'byHour': [
        for (final hour in hours) {'hour': hour, 'paise': byHour[hour]},
      ],
      'availableBalancePaise': availableBalance,
      'nextWeeklyPayoutAt': nextPayoutUtc.toIso8601String(),
    };
  }

  Map<String, dynamic> _newDemoOrder() {
    final now = DateTime.now().toUtc();
    final stamp = now.microsecondsSinceEpoch;
    final id = 'local-order-$stamp';
    final code =
        'TRIAL-${stamp.toString().substring(stamp.toString().length - 5)}';
    final order = <String, dynamic>{
      'id': id,
      'orderCode': code,
      'status': 'assigned',
      'customerName': 'Trial Customer',
      'customerPhoneMasked': '+91 ••••• 43210',
      'hubName': 'Central Hub',
      'dropAddress': '12, Demo Street, Near Clock Tower (trial order)',
      'dropInstructions': 'Ring the bell twice. This is a trial order.',
      'distanceKm': 3.2,
      'etaMinutes': 14,
      'crateCount': 2,
      'payBasePaise': 4500,
      'payDistancePaise': 1800,
      'tipPaise': 2000,
      'earningPaise': 8300,
      'pickup': {'name': 'Central Hub', 'lat': 12.9716, 'lng': 77.5946},
      'crates': [
        {
          'position': 1,
          'label': 'Crate 1 · Groceries',
          'weightGrams': 1200,
          'qrCode': 'TRIAL-${id.substring(0, 8).toUpperCase()}-1',
          'scanned': false,
        },
        {
          'position': 2,
          'label': 'Crate 2 · Dairy',
          'weightGrams': 800,
          'qrCode': 'TRIAL-${id.substring(0, 8).toUpperCase()}-2',
          'scanned': false,
        },
      ],
      'timeline': [
        {'status': 'created', 'at': now.toIso8601String()},
        {'status': 'assigned', 'at': now.toIso8601String()},
      ],
      'createdAt': now.toIso8601String(),
    };
    orders.insert(0, order);
    _notify(
      'order',
      'New order assigned',
      'Order #$code is waiting for you.',
      actionUrl: '/orders/$id',
      at: now,
    );
    return order;
  }

  Map<String, dynamic>? _findOrder(String id) {
    for (final order in orders) {
      if ('${order['id']}' == id) return order;
    }
    return null;
  }

  static List<Map<String, dynamic>> _timeline(Map<String, dynamic> order) =>
      (order['timeline'] as List? ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

  Map<String, dynamic>? _handleOrderPost(
    String route,
    Map<String, dynamic> body,
  ) {
    final tail = route.substring('/v1/orders/'.length);
    final parts = tail.split('/');
    if (parts.length < 2) return null;
    final order = _findOrder(parts[0]);
    if (order == null) return null;
    final action = parts[1];
    final now = DateTime.now().toUtc().toIso8601String();
    final timeline = _timeline(order);
    void record(String status) => timeline.add({'status': status, 'at': now});

    switch (action) {
      case 'accept':
        if (order['status'] != 'assigned' && order['status'] != 'accepted') {
          return {'error': {'code': 'BAD_ORDER_STATE', 'message': 'Order cannot be accepted'}};
        }
        order['status'] = 'accepted';
        order['acceptedAt'] = now;
        record('accepted');
        order['timeline'] = timeline;
        _notify(
          'order',
          'Order accepted',
          'You accepted order #${order['orderCode']}',
          actionUrl: '/orders/${order['id']}',
        );
        return order;
      case 'reject':
        if (order['status'] != 'assigned' && order['status'] != 'accepted') {
          return {'error': {'code': 'BAD_ORDER_STATE', 'message': 'Order cannot be rejected'}};
        }
        order['status'] = 'cancelled';
        order['cancelledAt'] = now;
        order['rejectReason'] = body['reason'];
        record('cancelled');
        order['timeline'] = timeline;
        _notify(
          'order',
          'Order rejected',
          'You rejected order #${order['orderCode']}',
        );
        return {'ok': true};
      case 'crates':
        if (parts.length >= 3 && parts[2] == 'scan') {
          final qr = '${body['qrCode'] ?? ''}'.trim().toUpperCase();
          final crates = (order['crates'] as List? ?? const [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          for (final crate in crates) {
            final expected = '${crate['qrCode'] ?? ''}'.toUpperCase();
            if (qr == expected ||
                ('${crate['trialQr'] ?? ''}'.toUpperCase() == qr && qr.isNotEmpty)) {
              crate['scanned'] = true;
              order['crates'] = crates;
              final scanned = crates.where((c) => c['scanned'] == true).length;
              return {
                'crate': {
                  'position': crate['position'],
                  'label': crate['label'],
                },
                'scanned': scanned,
                'total': crates.length,
                'complete': scanned == crates.length,
              };
            }
          }
          return {'error': {'code': 'QR_MISMATCH', 'message': 'This crate does not belong to this order'}};
        }
        return null;
      case 'pickup':
        if (order['status'] != 'accepted' && order['status'] != 'assigned') {
          return {'error': {'code': 'BAD_ORDER_STATE', 'message': 'Order cannot be picked up'}};
        }
        order['status'] = 'picked_up';
        order['pickedUpAt'] = now;
        record('picked_up');
        order['timeline'] = timeline;
        _notify(
          'order',
          'Order picked up',
          'You picked up order #${order['orderCode']}',
          actionUrl: '/orders/${order['id']}',
        );
        return order;
      case 'arrive':
        if (order['status'] != 'picked_up') {
          return {'error': {'code': 'BAD_ORDER_STATE', 'message': 'Mark the order as picked up first'}};
        }
        order['status'] = 'arrived';
        order['arrivedAt'] = now;
        record('arrived');
        order['timeline'] = timeline;
        _notify(
          'order',
          'Arrived at drop location',
          'You arrived at the customer for order #${order['orderCode']}',
          actionUrl: '/orders/${order['id']}',
        );
        return {'status': 'arrived'};
      case 'deliver':
        if (order['status'] != 'arrived') {
          return {'error': {'code': 'BAD_ORDER_STATE', 'message': 'Mark the order as arrived first'}};
        }
        if ('${body['code'] ?? ''}' != demoDeliveryCode) {
          return {'error': {'code': 'CODE_INVALID', 'message': 'Demo delivery code is $demoDeliveryCode'}};
        }
        order['status'] = 'delivered';
        order['deliveredAt'] = now;
        record('delivered');
        order['timeline'] = timeline;
        final earned = _creditOrder(order, DateTime.parse(now));
        _notify(
          'order',
          'Delivery completed · #${order['orderCode']}',
          '₹${(earned / 100).toStringAsFixed(2)} earned',
          actionUrl: '/orders/${order['id']}',
        );
        if (earned > 0) {
          _notify(
            'payout',
            'Earnings credited',
            '₹${(earned / 100).toStringAsFixed(2)} credited for order #${order['orderCode']}',
            actionUrl: '/payouts',
          );
        }
        return {'status': 'delivered', 'earnedPaise': earned};
      case 'feedback':
        order['dropOffEase'] = body['dropOffEase'];
        return {'ok': true};
      default:
        return null;
    }
  }

  static const Map<String, Map<String, String>> _demoIfsc = {
    'HDFC0001234': {'bankName': 'HDFC Bank', 'branch': 'PARK STREET'},
    'SBIN0001234': {'bankName': 'State Bank of India', 'branch': 'HAJIGANJ'},
  };

  Map<String, dynamic>? _lookupDemoIfsc(String raw) {
    final ifsc = raw.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(ifsc)) return null;
    final known = _demoIfsc[ifsc];
    if (known == null) return null;
    return Map<String, dynamic>.from(known);
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final start = path.indexOf('/v1/');
    final route = start < 0 ? '' : path.substring(start);
    if (request.method == 'GET') {
      switch (route) {
        case '/v1/ifsc-lookup':
          final rawIfsc = (request.url.queryParameters['ifsc'] ?? '').trim().toUpperCase();
          if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(rawIfsc)) {
            return _reply({
              'error': {
                'code': 'INVALID_IFSC',
                'message': 'Enter a valid 11-character IFSC',
              },
            }, 400);
          }
          final result = _lookupDemoIfsc(rawIfsc);
          if (result == null) {
            return _reply({
              'error': {
                'code': 'IFSC_NOT_FOUND',
                'message': 'No bank found for this IFSC code',
              },
            }, 404);
          }
          return _reply(result);
        case '/v1/me':
          return _reply(partner);
        case '/v1/me/settings':
          return _reply(settings);
        case '/v1/me/zone':
          return _reply(zone);
        case '/v1/vehicle':
          return _reply(vehicle);
        case '/v1/documents':
          return _reply({'documents': documents, 'missing': []});
        case '/v1/payout-methods':
          return _reply(methods);
        case '/v1/payouts':
          return _reply([]);
        case '/v1/orders':
          final tab = request.url.queryParameters['tab'];
          final range = request.url.queryParameters['range'] ?? 'today';
          return _reply(
            orders
                .where(
                  (o) => tab == 'completed'
                      ? o['status'] == 'delivered' &&
                          _completedInRange(o, range)
                      : o['status'] != 'delivered',
                )
                .toList(),
          );
        case '/v1/emergency-contacts':
          return _reply(contacts);
        case '/v1/cities':
          return _reply([partner['city']]);
        case '/v1/notifications':
          return _reply({
            'items': notifications,
            'unreadCount': notifications
                .where((n) => n['readAt'] == null)
                .length,
          });
        case '/v1/transactions':
          final filter = request.url.queryParameters['filter'];
          if (filter == null || filter == 'all') {
            return _reply({'items': transactions});
          }
          final filtered = <Map<String, dynamic>>[];
          for (final t in transactions) {
            final type = t['type'] as String?;
            if (filter == 'earnings' &&
                ['delivery_base', 'delivery_distance', 'tip']
                    .contains(type)) {
              filtered.add(t);
            } else if (filter == 'payouts' && type == 'payout') {
              filtered.add(t);
            } else if (filter == 'bonuses' && type == 'bonus') {
              filtered.add(t);
            } else if (filter == 'deductions' && type == 'deduction') {
              filtered.add(t);
            }
          }
          return _reply({'items': filtered});
        case '/v1/earnings/summary':
          return _reply(
            _earningsSummary(
              request.url.queryParameters['range'] ?? 'today',
            ),
          );
      }
      if (route.startsWith('/v1/orders/')) {
        final id = route.substring('/v1/orders/'.length);
        final order = _findOrder(id);
        if (order != null) return _reply(order);
      }
      if (RegExp(r'^/v1/cities/[^/]+/hubs$').hasMatch(route)) {
        return _reply([partner['hub']]);
      }
    }

    // Only these local preferences can change. All other writes, including
    // authentication, SOS, banking, uploads and payouts, are rejected.
    Map<String, dynamic> body = {};
    if (request is http.Request && request.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(request.body);
        if (decoded is Map<String, dynamic>) body = decoded;
      } catch (_) {}
    }
    if (request.method == 'POST' && route == '/v1/demo-order') {
      final order = _newDemoOrder();
      return _reply({
        'orderId': order['id'],
        'orderCode': order['orderCode'],
        'demoCode': demoDeliveryCode,
      });
    }
    if (request.method == 'POST' && route.startsWith('/v1/orders/')) {
      final result = _handleOrderPost(route, body);
      if (result != null) {
        final error = result['error'];
        return _reply(
          result,
          error is Map ? (error['code'] == 'CODE_INVALID' ? 400 : 409) : 200,
        );
      }
    }
    if (request.method == 'PATCH' && route == '/v1/me/settings') {
      settings.addAll(body);
      return _reply(settings);
    }
    if (request.method == 'PATCH' && route == '/v1/me') {
      partner.addAll(body);
      return _reply(partner);
    }
    if (request.method == 'PUT' && route == '/v1/me/online') {
      partner['isOnline'] = body['online'] == true;
      return _reply({'online': partner['isOnline']});
    }
    if (request.method == 'PUT' && route == '/v1/me/zone/radius') {
      zone['deliveryRadiusKm'] = body['radiusKm'];
      partner['deliveryRadiusKm'] = body['radiusKm'];
      return _reply({'radiusKm': body['radiusKm']});
    }
    if (request.method == 'POST' &&
        route.startsWith('/v1/notifications/') &&
        route.endsWith('/read')) {
      for (final n in notifications) {
        if (route == '/v1/notifications/read' ||
            route == '/v1/notifications/${n['id']}/read') {
          n['readAt'] = DateTime.now().toIso8601String();
        }
      }
      return _reply({'ok': true});
    }
    return _reply({
      'error': {
        'code': 'LOCAL_DEMO_BLOCKED',
        'message': 'This action is disabled in the local demo.',
      },
    }, 403);
  }
}
