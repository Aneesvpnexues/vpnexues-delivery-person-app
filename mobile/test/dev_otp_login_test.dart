import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/dev_otp_auth.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> _buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs, vault: MemoryVault(), httpClient: client));
}

http.Response _partnerResponse(String path) {
  path = path.replaceFirst(RegExp(r'^/api(?=/v1/)'), '');
  switch (path) {
    case '/v1/me':
      return jsonResponse(200, {
        'id': 'demo-partner-uuid',
        'fullName': 'Test Partner',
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
  test('allowlists only the configured test phone numbers', () {
    expect(DevOtpAuth.enabled, isTrue);
    expect(DevOtpAuth.isTestPhone('+913005551234'), isTrue);
    expect(DevOtpAuth.isTestPhone('+919876543210'), isTrue);
    expect(DevOtpAuth.isTestPhone('+919999999999'), isFalse);
  });

  test('dev OTP login posts the test credentials and installs a session', () async {
    final requests = <http.Request>[];
    final state = await _buildState(
      MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/v1/auth/login/otp/verify')) {
          return jsonResponse(
            200,
            tokenResponse('dev-access', 'dev-refresh'),
          );
        }
        return _partnerResponse(request.url.path);
      }),
    );

    await state.devOtpLogin(phone: '+913005551234', code: '123456');

    final verify = requests.firstWhere(
      (r) => r.url.path.endsWith('/v1/auth/login/otp/verify'),
    );
    expect(verify.method, 'POST');
    expect(verify.headers['Authorization'], isNull);
    expect(jsonDecode(verify.body), {
      'phone': '+913005551234',
      'code': '123456',
    });
    expect(state.api.accessToken, 'dev-access');
    expect(state.api.refreshToken, 'dev-refresh');
    expect(state.loggedIn, isTrue);
    expect(state.partner?['fullName'], 'Test Partner');
  });

  test('dev OTP login surfaces backend rejections without a session', () async {
    final state = await _buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/otp/verify')) {
          return jsonResponse(401, {
            'error': {'code': 'INVALID_OTP', 'message': 'Invalid code'},
            'code': 'INVALID_OTP',
            'message': 'Invalid code',
          });
        }
        return _partnerResponse(request.url.path);
      }),
    );

    await expectLater(
      state.devOtpLogin(phone: '+913005551234', code: '000000'),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'INVALID_OTP'),
      ),
    );
    expect(state.loggedIn, isFalse);
  });
}
