import 'dart:convert';

import 'package:http/http.dart' as http;

/// In-memory data for the debug home. This client never opens a socket.
class LocalDemoClient extends http.BaseClient {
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
  final List<Map<String, dynamic>> transactions = [
    {
      'id': 'local-entry',
      'type': 'delivery_base',
      'description': 'Sample delivery',
      'amountPaise': 8500,
      'createdAt': DateTime.now().toIso8601String(),
    },
  ];
  final List<Map<String, dynamic>> orders = [
    {
      'id': 'local-order-1',
      'orderCode': 'DEMO101',
      'status': 'assigned',
      'customerName': 'Sample Customer',
      'hubName': 'Central Hub',
      'dropAddress': 'Central Market, Bengaluru',
      'distanceKm': 3.2,
      'etaMinutes': 15,
      'crateCount': 2,
      'earningPaise': 8500,
      'createdAt': DateTime.now().toIso8601String(),
    },
    {
      'id': 'local-order-2',
      'orderCode': 'DEMO100',
      'status': 'delivered',
      'customerName': 'Sample Customer',
      'hubName': 'Central Hub',
      'dropAddress': 'Riverside, Bengaluru',
      'distanceKm': 2.4,
      'earningPaise': 7200,
      'createdAt': DateTime.now()
          .subtract(const Duration(hours: 2))
          .toIso8601String(),
    },
  ];

  http.StreamedResponse _reply(Object? body, [int status = 200]) =>
      http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(body))),
        status,
        headers: {'content-type': 'application/json'},
      );

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final start = path.indexOf('/v1/');
    final route = start < 0 ? '' : path.substring(start);
    if (request.method == 'GET') {
      switch (route) {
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
          return _reply(
            orders
                .where(
                  (o) => tab == 'completed'
                      ? o['status'] == 'delivered'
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
          return _reply({'items': transactions});
        case '/v1/earnings/summary':
          final multiplier = switch (request.url.queryParameters['range']) {
            'week' => 5,
            'month' => 20,
            'year' => 120,
            'yesterday' => 2,
            _ => 1,
          };
          return _reply({
            'netPaise': 12500 * multiplier,
            'basePaise': 8000 * multiplier,
            'distancePaise': 3000 * multiplier,
            'extrasPaise': 1500 * multiplier,
            'deliveries': 4 * multiplier,
            'availableBalancePaise': 12500,
            'byHour': [
              {'hour': 10, 'paise': 5000 * multiplier},
              {'hour': 15, 'paise': 7500 * multiplier},
            ],
          });
      }
      if (route.startsWith('/v1/orders/')) {
        final id = route.substring('/v1/orders/'.length);
        for (final order in orders) {
          if (order['id'] == id) return _reply(order);
        }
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
