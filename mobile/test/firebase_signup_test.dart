import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

void main() {
  test(
    'Firebase signup sends profile and token but never a client phone',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final vault = MemoryVault();
      final requests = <http.Request>[];
      final state = AppState(
        ApiClient(
          prefs,
          vault: vault,
          httpClient: MockClient((request) async {
            requests.add(request);
            final path = request.url.path.replaceFirst(RegExp(r'^/api(?=/v1/)'), '');
            switch (path) {
              case '/v1/auth/signup/firebase':
                return jsonResponse(
                  201,
                  tokenResponse('signup-access', 'signup-refresh'),
                );
              case '/v1/me':
                return jsonResponse(200, {
                  'id': 'created-partner-uuid',
                  'fullName': 'New Partner',
                  'status': 'onboarding',
                  'kycStatus': 'not_started',
                });
              case '/v1/me/settings':
                return jsonResponse(200, {});
              case '/v1/notifications':
                return jsonResponse(200, {'unreadCount': 0});
              default:
                return jsonResponse(404, {
                  'error': {
                    'code': 'NOT_FOUND',
                    'message': 'Unexpected request',
                  },
                });
            }
          }),
        ),
      );

      await state.signupWithFirebaseIdToken(
        'mocked-firebase-id-token',
        fullName: 'New Partner',
        cityId: 3,
        vehicleType: 'motorbike',
        referralCode: 'REF-123',
      );

      final signup = requests.firstWhere(
        (r) => r.url.path.endsWith('/v1/auth/signup/firebase'),
      );
      expect(signup.method, 'POST');
      expect(signup.headers['Authorization'], isNull);
      final body = jsonDecode(signup.body) as Map<String, dynamic>;
      expect(body, {
        'idToken': 'mocked-firebase-id-token',
        'fullName': 'New Partner',
        'cityId': 3,
        'vehicleType': 'motorbike',
        'referralCode': 'REF-123',
        'acceptedTerms': true,
      });
      expect(body.containsKey('phone'), isFalse);
      expect(body.containsKey('partnerId'), isFalse);
      expect(state.api.accessToken, 'signup-access');
      expect(state.api.refreshToken, 'signup-refresh');
      expect(vault.pair?.accessToken, 'signup-access');
      expect(state.partnerId, 'created-partner-uuid');
      expect(state.accountStatus, 'onboarding');
      expect(state.kycStatus, 'not_started');
    },
  );

  test(
    'Firebase signup backend failure leaves no session or partner state',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final vault = MemoryVault();
      final state = AppState(
        ApiClient(
          prefs,
          vault: vault,
          httpClient: MockClient((request) async {
            if (request.url.path.endsWith('/v1/auth/signup/firebase')) {
              return jsonResponse(503, {
                'error': {
                  'code': 'FIREBASE_AUTH_UNAVAILABLE',
                  'message': 'Firebase sign-in is not available',
                },
              });
            }
            return jsonResponse(404, {
              'error': {'code': 'NOT_FOUND', 'message': 'Unexpected'},
            });
          }),
        ),
      );

      await expectLater(
        state.signupWithFirebaseIdToken(
          'mocked-firebase-id-token',
          fullName: 'New Partner',
          cityId: 3,
          vehicleType: 'motorbike',
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'FIREBASE_AUTH_UNAVAILABLE',
          ),
        ),
      );

      expect(state.api.hasSession, isFalse);
      expect(vault.pair, isNull);
      expect(state.partner, isNull);
    },
  );
}
