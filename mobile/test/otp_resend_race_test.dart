import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/firebase_phone_auth.dart';
import 'package:vpnexues_partner/screens/otp_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

class AutoVerifyOnResendService extends PhoneOtpService {
  AutoVerifyOnResendService() : super(auth: null);

  int sendCount = 0;

  @override
  Future<FirebasePhoneSendResult> sendCode({
    required String phoneNumber,
    int? resendToken,
    void Function(FirebasePhoneOtpResult result)? onAutoVerified,
  }) async {
    sendCount++;
    // Mirrors Firebase instant verification: the callback fires while the
    // send request is still on the stack.
    onAutoVerified?.call(const FirebasePhoneOtpResult(
      idToken: 'firebase-id-token',
      phoneNumber: '+919876543210',
      verificationId: 'auto-verification-id',
    ));
    return const FirebasePhoneSendResult(
      verificationId: 'auto-verification-id',
      resendToken: 7,
    );
  }

  @override
  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async {
    throw UnimplementedError('manual verification is not used in this test');
  }
}

void main() {
  testWidgets('resend auto-verification is not dropped while the resend is busy',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var loginPosts = 0;
    final api = ApiClient(
      prefs,
      vault: MemoryVault(),
      httpClient: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/auth/login/firebase') {
          loginPosts++;
          return jsonResponse(200, tokenResponse('access-new', 'refresh-new'));
        }
        if (path == '/api/v1/me') {
          return jsonResponse(200, {'id': 'p1', 'fullName': 'Test Partner'});
        }
        if (path == '/api/v1/me/settings') return jsonResponse(200, {});
        if (path == '/api/v1/notifications') {
          return jsonResponse(200, {'unreadCount': 0});
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
        });
      }),
    );
    api.accessToken = 'test-access';
    final state = AppState(api);
    final service = AutoVerifyOnResendService();

    await tester.pumpWidget(MaterialApp(
      home: OtpScreen(
        state: state,
        phone: '+919876543210',
        purpose: 'login',
        verificationId: 'initial-id',
        otpService: service,
      ),
    ));
    await tester.pumpAndSettle();

    // Let the 30s resend cooldown expire.
    await tester.pump(const Duration(seconds: 31));
    await tester.pump();
    expect(find.text('Resend'), findsOneWidget);

    await tester.tap(find.text('Resend'));
    await tester.pumpAndSettle();

    expect(service.sendCount, 1);
    expect(
      loginPosts,
      1,
      reason: 'automatic verification must complete the sign-in, not be dropped',
    );
  });
}
