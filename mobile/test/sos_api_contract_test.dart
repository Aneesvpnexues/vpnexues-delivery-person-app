import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';

import 'auth/fakes.dart';

/// Local HTTP-contract tests for the SOS/incident POST. Every request is served
/// by MockClient: no real SOS, phone call, SMS or backend request is made.
Future<ApiClient> buildClient(http.Client httpClient) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return ApiClient(
    prefs,
    vault: MemoryVault(),
    httpClient: httpClient,
  );
}

void main() {
  test('authenticated incident submission uses the partner access token', () async {
    final requests = <http.Request>[];
    final client = await buildClient(
      MockClient((request) async {
        requests.add(request);
        return jsonResponse(201, {
          'id': 'incident-1',
          'kind': 'road_accident',
          'status': 'open',
        });
      }),
    );
    await client.setTokens(backendTokenResponse('access-incident', 'refresh-incident'));

    final result = await client.post(
      '/v1/sos',
      body: {
        'kind': 'road_accident',
        'type': 'road_accident',
        'details': 'Road accident',
        'note': 'Road accident',
      },
    );

    expect(result['id'], 'incident-1');
    expect(requests, hasLength(1));
    expect(requests.single.method, 'POST');
    expect(requests.single.url.host, 'vpnexues-backend-lhju.onrender.com');
    expect(requests.single.url.path, '/api/v1/sos');
    expect(
      requests.single.headers['Authorization'],
      'Bearer access-incident',
    );
    expect(requests.single.headers['content-type'], 'application/json');
    expect(jsonDecode(requests.single.body), {
      'kind': 'road_accident',
      'type': 'road_accident',
      'details': 'Road accident',
      'note': 'Road accident',
    });
  });

  test('unauthenticated SOS is rejected without inventing a session', () async {
    final sHeaders = <String?>[];
    var refreshCalls = 0;
    final client = await buildClient(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          refreshCalls++;
          return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'unused'}});
        }
        sHeaders.add(request.headers['Authorization']);
        return jsonResponse(401, {
          'error': {
            'code': 'UNAUTHENTICATED',
            'message': 'Sign in again to continue',
          },
        });
      }),
    );

    ApiException? failure;
    try {
      await client.post('/v1/sos', body: {'kind': 'sos'});
    } on ApiException catch (e) {
      failure = e;
    }

    expect(failure, isNotNull);
    expect(failure!.status, 401);
    expect(failure.code, 'UNAUTHENTICATED');
    expect(failure.message, 'Sign in again to continue');
    expect(sHeaders, [isNull]);
    expect(refreshCalls, 0);
  });

  test('expired access token is refreshed before the SOS is retried', () async {
    final sHeaders = <String?>[];
    var sosCalls = 0;
    var refreshCalls = 0;
    final client = await buildClient(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          refreshCalls++;
          return jsonResponse(
            200,
            backendTokenResponse('access-refreshed', 'refresh-rotated'),
          );
        }
        if (request.url.path.endsWith('/v1/sos')) {
          sosCalls++;
          sHeaders.add(request.headers['Authorization']);
          if (sosCalls == 1) {
            return jsonResponse(401, {
              'error': {
                'code': 'UNAUTHENTICATED',
                'message': 'Sign in again to continue',
              },
            });
          }
          return jsonResponse(201, {'id': 'incident-2'});
        }
        return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'unused'}});
      }),
    );
    await client.setTokens(backendTokenResponse('access-old', 'refresh-old'));

    final result = await client.post('/v1/sos', body: {'kind': 'sos'});

    expect(result['id'], 'incident-2');
    expect(sosCalls, 2);
    expect(refreshCalls, 1);
    expect(sHeaders, ['Bearer access-old', 'Bearer access-refreshed']);
  });

  test('a forbidden SOS response is surfaced after one refresh-and-retry', () async {
    final sHeaders = <String?>[];
    var refreshCalls = 0;
    var sosCalls = 0;
    final client = await buildClient(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          refreshCalls++;
          return jsonResponse(
            200,
            backendTokenResponse('access-refreshed', 'refresh-rotated'),
          );
        }
        sosCalls++;
        sHeaders.add(request.headers['Authorization']);
        return jsonResponse(403, {
          'error': {
            'code': 'FORBIDDEN',
            'message': 'You cannot do this',
          },
        });
      }),
    );
    await client.setTokens(backendTokenResponse('access-forbidden', 'refresh-forbidden'));

    ApiException? failure;
    try {
      await client.post('/v1/sos', body: {'kind': 'sos'});
    } on ApiException catch (e) {
      failure = e;
    }

    expect(failure, isNotNull);
    expect(failure!.status, 403);
    expect(failure.code, 'FORBIDDEN');
    expect(failure.message, 'You cannot do this');
    expect(refreshCalls, 1);
    expect(sosCalls, 2);
    expect(sHeaders, ['Bearer access-forbidden', 'Bearer access-refreshed']);
  });

  test('an empty 403 (unauthenticated-by-gateway) is refreshed and retried', () async {
    final sHeaders = <String?>[];
    var refreshCalls = 0;
    var sosCalls = 0;
    final client = await buildClient(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          refreshCalls++;
          return jsonResponse(
            200,
            backendTokenResponse('access-refreshed', 'refresh-rotated'),
          );
        }
        if (request.url.path.endsWith('/v1/sos')) {
          sosCalls++;
          sHeaders.add(request.headers['Authorization']);
          if (sosCalls == 1) {
            return http.Response('', 403);
          }
          return jsonResponse(201, {'id': 'incident-3'});
        }
        return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'unused'}});
      }),
    );
    await client.setTokens(backendTokenResponse('access-old', 'refresh-old'));

    final result = await client.post('/v1/sos', body: {'kind': 'sos'});

    expect(result['id'], 'incident-3');
    expect(refreshCalls, 1);
    expect(sosCalls, 2);
    expect(sHeaders, ['Bearer access-old', 'Bearer access-refreshed']);
  });

  test('session expiry on SOS refresh failure clears the session and throws', () async {
    var refreshCalls = 0;
    var sosCalls = 0;
    var sessionExpired = 0;
    final client = await buildClient(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          refreshCalls++;
          return jsonResponse(401, {
            'error': {'code': 'UNAUTHENTICATED', 'message': 'Refresh token is invalid'},
          });
        }
        if (request.url.path.endsWith('/v1/sos')) {
          sosCalls++;
          return jsonResponse(401, {
            'error': {'code': 'UNAUTHENTICATED', 'message': 'Sign in again to continue'},
          });
        }
        return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'unused'}});
      }),
    );
    client.onSessionExpired = () => sessionExpired++;
    await client.setTokens(backendTokenResponse('access-expired', 'refresh-expired'));

    ApiException? failure;
    try {
      await client.post('/v1/sos', body: {'kind': 'sos'});
    } on ApiException catch (e) {
      failure = e;
    }

    expect(failure, isNotNull);
    expect(failure!.status, 401);
    expect(failure.code, 'UNAUTHENTICATED');
    expect(refreshCalls, 1);
    expect(sosCalls, 1);
    expect(sessionExpired, 1);
    expect(client.accessToken, isNull);
    expect(client.refreshToken, isNull);
  });
}
