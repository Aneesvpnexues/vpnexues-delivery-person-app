import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

const _firebaseToken = 'synthetic-firebase-id-token';

Future<AppState> buildState(MemoryVault vault, http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs, vault: vault, httpClient: client));
}

http.Response partnerResponse(String path) {
  path = path.replaceFirst(RegExp(r'^/api(?=/v1/)'), '');
  switch (path) {
    case '/v1/me':
      return jsonResponse(200, {
        'id': 'firebase-partner-uuid',
        'fullName': 'Firebase Partner',
        'status': 'active',
        'isOnline': false,
        'kycStatus': 'verified',
      });
    case '/v1/me/settings':
      return jsonResponse(200, {'language': 'en'});
    case '/v1/notifications':
      return jsonResponse(200, {'unreadCount': 0});
    default:
      return jsonResponse(404, {
        'error': {'code': 'NOT_FOUND', 'message': 'Unexpected'},
      });
  }
}

void main() {
  test(
    'exchanges only the Firebase ID token and installs a backend session',
    () async {
      final vault = MemoryVault();
      final requests = <http.Request>[];
      final state = await buildState(
        vault,
        MockClient((request) async {
          requests.add(request);
          final path = request.url.path;
          if (path.endsWith('/v1/auth/login/firebase')) {
            return jsonResponse(
              200,
              tokenResponse('access-new', 'refresh-new'),
            );
          }
          return partnerResponse(path);
        }),
      );

      await state.loginWithFirebaseIdToken(_firebaseToken);

      final exchange = requests.firstWhere(
        (r) => r.url.path.endsWith('/v1/auth/login/firebase'),
      );
      expect(exchange.method, 'POST');
      expect(exchange.headers['Authorization'], isNull);
      expect(jsonDecode(exchange.body), {'idToken': _firebaseToken});

      expect(state.api.accessToken, 'access-new');
      expect(state.api.refreshToken, 'refresh-new');
      expect(vault.pair?.accessToken, 'access-new');
      expect(vault.pair?.refreshToken, 'refresh-new');
      expect(state.partner?['fullName'], 'Firebase Partner');
      expect(state.partnerId, 'firebase-partner-uuid');
      expect(state.loggedIn, isTrue);

      final me = requests.firstWhere((r) => r.url.path.endsWith('/v1/me'));
      expect(me.headers['Authorization'], 'Bearer access-new');
    },
  );

  test('backend rejection leaves no partner session or stored token', () async {
    final vault = MemoryVault();
    final state = await buildState(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) {
          return jsonResponse(403, {
            'error': {
              'code': 'PARTNER_NOT_LINKED',
              'message': 'No approved delivery partner is linked to this verified phone number',
            },
          });
        }
        return partnerResponse(request.url.path);
      }),
    );

    await expectLater(
      state.loginWithFirebaseIdToken(_firebaseToken),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 403)
            .having((e) => e.code, 'code', 'PARTNER_NOT_LINKED'),
      ),
    );

    expect(state.api.accessToken, isNull);
    expect(state.api.refreshToken, isNull);
    expect(vault.pair, isNull);
    expect(state.partner, isNull);
    expect(state.loggedIn, isFalse);
  });

  test(
    'Firebase Admin unavailable fails closed and clears an old account',
    () async {
      final vault = MemoryVault();
      final state = await buildState(
        vault,
        MockClient(
          (request) async => jsonResponse(503, {
            'error': {
              'code': 'FIREBASE_AUTH_UNAVAILABLE',
              'message': 'Firebase sign-in is not available',
            },
          }),
        ),
      );
      await state.api.setTokens(tokenResponse('old-access', 'old-refresh'));
      state.partner = {'id': 'old-partner', 'fullName': 'Old Partner'};

      await expectLater(
        state.loginWithFirebaseIdToken(_firebaseToken),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'FIREBASE_AUTH_UNAVAILABLE',
          ),
        ),
      );

      expect(state.partner, isNull);
      expect(state.api.hasSession, isFalse);
      expect(vault.pair, isNull);
    },
  );

  test('empty Firebase token is rejected without a network call', () async {
    var called = false;
    final state = await buildState(
      MemoryVault(),
      MockClient((request) async {
        called = true;
        return jsonResponse(200, tokenResponse('access-new', 'refresh-new'));
      }),
    );

    await expectLater(
      state.loginWithFirebaseIdToken('   '),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          'FIREBASE_TOKEN_INVALID',
        ),
      ),
    );
    expect(called, isFalse);
  });
}
