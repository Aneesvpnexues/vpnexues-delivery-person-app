import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';

import 'auth/fakes.dart';

Future<ApiClient> buildOrdersClient(http.Client httpClient) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: httpClient);
  api.accessToken = 'access-contract';
  return api;
}

http.Response jsonListResponse(int status, List<Map<String, dynamic>> body) =>
    http.Response(jsonEncode(body), status,
        headers: {'Content-Type': 'application/json'});

void main() {
  test('order list uses the Spring Boot path, tab/range/limit query and bearer token', () async {
    Uri? seen;
    String? authHeader;
    final api = await buildOrdersClient(MockClient((request) async {
      seen = request.url;
      authHeader = request.headers['Authorization'];
      return jsonListResponse(200, [
        {'id': 'o1', 'status': 'assigned', 'earningPaise': 6300}
      ]);
    }));

    final rows = await api.get('/v1/orders',
        query: {'tab': 'active', 'range': 'today', 'limit': '4'});

    expect(seen!.path, endsWith('/v1/orders'));
    // Android default is now the hosted HTTPS API (443); local dev overrides
    // via API_BASE_URL use 8080.
    expect(seen!.port, anyOf(8080, 443));
    expect(seen!.queryParameters, {
      'tab': 'active',
      'range': 'today',
      'limit': '4',
    });
    expect(authHeader, 'Bearer access-contract');
    expect((rows as List).single['status'], 'assigned');
  });

  test('order detail exposes the lifecycle status strings and timeline', () async {
    Uri? seen;
    final api = await buildOrdersClient(MockClient((request) async {
      seen = request.url;
      return jsonResponse(200, {
        'id': 'o1',
        'status': 'accepted',
        'customerPhoneMasked': '+91 *** 43210',
        'crates': [
          {'label': 'Crate 1', 'scanned': false}
        ],
        'timeline': [
          {'status': 'created', 'at': '2026-11-26T05:00:00Z'},
          {'status': 'assigned', 'at': '2026-11-26T05:01:00Z'},
          {'status': 'accepted', 'at': '2026-11-26T05:02:00Z'},
        ],
      });
    }));

    final detail = await api.get('/v1/orders/o1');

    expect(seen!.path, endsWith('/v1/orders/o1'));
    final timeline = (detail as Map)['timeline'] as List;
    expect(timeline.map((e) => e['status']).toList(), [
      'created',
      'assigned',
      'accepted',
    ]);
  });

  test('lifecycle transitions use the expected POST paths and bodies', () async {
    final calls = <String>[];
    final api = await buildOrdersClient(MockClient((request) async {
      calls.add('${request.method} ${request.url.path.replaceFirst(RegExp(r'^/api(?=/v1/)'), '')} ${request.body}');
      if (request.url.path.endsWith('/accept')) {
        return jsonResponse(200, {'status': 'accepted'});
      }
      if (request.url.path.endsWith('/crates/scan')) {
        return jsonResponse(200, {
          'crate': {'position': 1},
          'scanned': 1,
          'total': 2,
          'complete': false,
        });
      }
      if (request.url.path.endsWith('/deliver')) {
        return jsonResponse(200, {'status': 'delivered', 'earnedPaise': 8300});
      }
      return jsonResponse(404, {'error': {'code': 'ROUTE_NOT_FOUND', 'message': 'Unexpected path'}});
    }));

    await api.post('/v1/orders/o1/accept', body: {});
    await api.post('/v1/orders/o1/crates/scan', body: {'qrCode': 'TRIAL-O1-1'});
    final delivered =
        await api.post('/v1/orders/o1/deliver', body: {'code': '7391'});

    expect(calls, [
      'POST /v1/orders/o1/accept {}',
      'POST /v1/orders/o1/crates/scan {"qrCode":"TRIAL-O1-1"}',
      'POST /v1/orders/o1/deliver {"code":"7391"}',
    ]);
    expect(delivered['status'], 'delivered');
    expect(delivered['earnedPaise'], 8300);
  });

  test('demo order keeps the Java response contract', () async {
    Uri? seen;
    final api = await buildOrdersClient(MockClient((request) async {
      seen = request.url;
      return http.Response(
        jsonEncode({
          'orderId': 'o-demo',
          'orderCode': 'VPN-02048',
          'demoCode': '7391',
          'crates': [
            {'qrCode': 'TRIAL-DEMO-1'}
          ],
        }),
        201,
        headers: {'Content-Type': 'application/json'},
      );
    }));

    final demo = await api.post('/v1/demo-order', body: {});

    expect(seen!.path, endsWith('/v1/demo-order'));
    expect(demo['demoCode'], '7391');
    expect((demo['crates'] as List).single['qrCode'], 'TRIAL-DEMO-1');
  });

  test('Spring Boot error envelope is surfaced as a typed ApiException', () async {
    final api = await buildOrdersClient(MockClient((request) async {
      return jsonResponse(409, {
        'error': {
          'code': 'BAD_ORDER_STATE',
          'message': 'Order is delivered; cannot move to accepted',
        }
      });
    }));

    try {
      await api.post('/v1/orders/o1/accept', body: {});
      fail('Expected ApiException');
    } on ApiException catch (e) {
      expect(e.status, 409);
      expect(e.code, 'BAD_ORDER_STATE');
      expect(e.message, contains('cannot move to accepted'));
    }
  });
}
