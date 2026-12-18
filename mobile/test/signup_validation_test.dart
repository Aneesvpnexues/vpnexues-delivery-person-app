import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/firebase_startup.dart';
import 'package:vpnexues_partner/core/firebase_phone_auth.dart';
import 'package:vpnexues_partner/screens/signup_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

class SignupPhoneOtpFake implements PhoneOtpService {
  String? lastPhone;
  int sendCount = 0;

  @override
  bool get isSignedIn => false;

  @override
  Future<void> sendCode({
    required String phoneNumber,
    int? resendToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(String message) onError,
    required void Function(FirebasePhoneOtpResult result) onAutoSignedIn,
    void Function(String verificationId)? onTimeout,
  }) async {
    lastPhone = phoneNumber;
    sendCount++;
    onCodeSent('test-verification-id', null);
  }

  @override
  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async => const FirebasePhoneOtpResult(
    currentUserAvailable: true,
    idToken: 'mock-token',
  );

  @override
  Future<void> signOut() async {}
}

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(
    ApiClient(prefs, vault: MemoryVault(), httpClient: client),
  );
  state.cities = [
    {'id': 7, 'name': 'Chennai', 'state': 'Tamil Nadu', 'countryCode': 'IN'},
  ];
  return state;
}

void main() {
  testWidgets('signup defers initial city loading until after first frame', (
    tester,
  ) async {
    var cityRequests = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/cities')) {
          cityRequests++;
          return http.Response(
            '[{"id":9,"name":"Colombo","state":"Western","countryCode":"LK"}]',
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }
        return http.Response('', 404);
      }),
    );
    state.cities.clear();

    await tester.pumpWidget(MaterialApp(home: SignupScreen(state: state)));
    expect(tester.takeException(), isNull);

    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(cityRequests, 1);
    expect(state.cities.single['name'], 'Colombo');
    expect(state.citiesLoading, isFalse);
  });

  testWidgets('signup validates name and phone before starting Firebase OTP', (
    tester,
  ) async {
    final service = SignupPhoneOtpFake();
    final state = await buildState(
      MockClient(
        (_) async => throw StateError('Invalid signup must not call the API'),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SignupScreen(state: state, firebaseOtpService: service),
      ),
    );

    await tester.enterText(find.byType(TextField).at(0), 'A');
    await tester.enterText(find.byType(TextField).at(1), '1234567890');
    await tester.tap(find.text('SEND OTP'));
    await tester.pump();
    expect(find.textContaining('Enter your full name'), findsWidgets);
    expect(service.sendCount, 0);

    await tester.enterText(find.byType(TextField).at(0), 'Test Partner');
    await tester.tap(find.text('SEND OTP'));
    await tester.pump();
    expect(
      service.sendCount,
      0,
      reason: 'A country-aware valid number is required',
    );
  });

  testWidgets('valid signup starts Firebase OTP with the normalized phone', (
    tester,
  ) async {
    final service = SignupPhoneOtpFake();
    var apiCalls = 0;
    final state = await buildState(
      MockClient((request) async {
        apiCalls++;
        return jsonResponse(404, {
          'error': {'code': 'NOT_FOUND', 'message': 'Unexpected request'},
        });
      }),
    );
    state.applyFirebaseStartup(const FirebaseStartupResult(ready: true));

    await tester.pumpWidget(
      MaterialApp(
        home: SignupScreen(state: state, firebaseOtpService: service),
      ),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Test Partner');
    await tester.enterText(find.byType(TextField).at(1), '9876543210');
    await tester.enterText(find.byType(TextField).at(2), 'Chennai');
    await tester.pump();
    await tester.tap(find.byType(InkWell).last);
    await tester.pump();
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pump();

    await tester.tap(find.text('SEND OTP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(service.sendCount, 1);
    expect(service.lastPhone, '+919876543210');
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(
      apiCalls,
      0,
      reason: 'Backend signup waits for Firebase verification',
    );
  });
}
