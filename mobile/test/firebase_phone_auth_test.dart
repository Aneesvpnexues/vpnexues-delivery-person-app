import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/firebase_phone_auth.dart';
import 'package:vpnexues_partner/screens/firebase_phone_auth_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

const _syntheticToken = 'synthetic-firebase-id-token';

class FakePhoneOtpService implements PhoneOtpService {
  bool signedIn = false;
  bool autoSignIn = false;
  bool failSignOut = false;
  String? sendError;
  String? nextSendError;
  String? lastPhone;
  bool deferSends = false;
  Duration sendDelay = Duration.zero;
  Duration verifyDelay = Duration.zero;
  int sendCount = 0;
  int verifyCount = 0;
  int signOutCount = 0;
  final resendTokens = <int?>[];
  final pendingSends =
      <
        ({
          void Function(String, int?) onCodeSent,
          void Function(String) onError,
          void Function(FirebasePhoneOtpResult) onAutoSignedIn,
        })
      >[];

  @override
  bool get isSignedIn => signedIn;

  @override
  Future<void> sendCode({
    required String phoneNumber,
    int? resendToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(String message) onError,
    required void Function(FirebasePhoneOtpResult result) onAutoSignedIn,
    void Function(String verificationId)? onTimeout,
  }) async {
    sendCount += 1;
    lastPhone = phoneNumber;
    resendTokens.add(resendToken);
    if (deferSends) {
      pendingSends.add((
        onCodeSent: onCodeSent,
        onError: onError,
        onAutoSignedIn: onAutoSignedIn,
      ));
      return;
    }
    if (sendDelay > Duration.zero) await Future<void>.delayed(sendDelay);
    final error = nextSendError ?? sendError;
    nextSendError = null;
    if (error != null) {
      onError(error);
      return;
    }
    if (autoSignIn) {
      signedIn = true;
      onAutoSignedIn(_result());
      return;
    }
    onCodeSent('synthetic-verification-id', 42);
  }

  @override
  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async {
    verifyCount += 1;
    if (verifyDelay > Duration.zero) await Future<void>.delayed(verifyDelay);
    signedIn = true;
    return _result();
  }

  @override
  Future<void> signOut() async {
    signOutCount += 1;
    if (failSignOut) throw StateError('local sign-out failed');
    signedIn = false;
  }

  FirebasePhoneOtpResult _result() => const FirebasePhoneOtpResult(
    currentUserAvailable: true,
    idToken: _syntheticToken,
  );
}

Future<AppState> buildState(http.Client client, {MemoryVault? vault}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(
    ApiClient(prefs, vault: vault ?? MemoryVault(), httpClient: client),
  );
}

http.Response partnerResponse(String path) {
  path = path.replaceFirst(RegExp(r'^/api(?=/v1/)'), '');
  switch (path) {
    case '/v1/me':
      return jsonResponse(200, {
        'id': 'firebase-partner-id',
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

Widget harness(
  AppState state,
  PhoneOtpService service, {
  FirebaseSignupProfile? signupProfile,
  String? initialPhoneNumber,
}) {
  return MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            child: const Text('ROOT SCREEN'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => FirebasePhoneAuthScreen(
                  state: state,
                  service: service,
                  signupProfile: signupProfile,
                  initialPhoneNumber: initialPhoneNumber,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
  }
  // Complete the MaterialPageRoute transition and pending HTTP futures.
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

Future<void> enterCode(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.enterText(find.byType(TextField).at(i), '1');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('normalizes synthetic phone numbers to E.164', () {
    expect(
      () => normalizeFirebasePhoneNumber('1234567890'),
      throwsA(isA<FormatException>()),
    );
    expect(normalizeFirebasePhoneNumber('+44 7700 900123'), '+447700900123');
    expect(normalizeFirebasePhoneNumber('0091 12345 67890'), '+911234567890');
  });

  test('maps Firebase errors to safe messages', () {
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(code: 'invalid-phone-number'),
      ),
      'Please check your selected country code and enter a valid mobile number.',
    );
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(code: 'invalid-verification-code'),
      ),
      contains('invalid or expired'),
    );
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(code: 'operation-not-allowed'),
      ),
      contains('not enabled in Firebase Console'),
    );
    expect(firebasePhoneOtpMessage(StateError('nope')), contains('failed'));
    final androidAppNotAuthorized = firebasePhoneOtpMessage(
      FirebaseAuthException(code: 'app-not-authorized'),
      isWeb: false,
    );
    expect(androidAppNotAuthorized, contains('Android app'));
    expect(androidAppNotAuthorized, isNot(contains('Web app')));
    final webAppNotAuthorized = firebasePhoneOtpMessage(
      FirebaseAuthException(code: 'app-not-authorized'),
      isWeb: true,
    );
    expect(webAppNotAuthorized, contains('website'));
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(code: 'invalid-app-credential'),
        isWeb: false,
      ),
      contains('Android app verification'),
    );
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(code: 'invalid-app-credential'),
        isWeb: true,
      ),
      contains('reCAPTCHA'),
    );
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(
          code: 'unknown',
          message: 'Error code: 18002 invalid PlayIntegrity token',
        ),
        isWeb: false,
      ),
      contains('Play could not verify'),
    );
    final error39Message = firebasePhoneOtpMessage(
      FirebaseAuthException(
        code: 'unknown',
        message: 'Error code: 39 (17499)',
      ),
      isWeb: false,
    );
    expect(error39Message, contains('could not send a verification code'));
    expect(error39Message, isNot(contains('Firebase')));
    expect(error39Message, isNot(contains('Play services')));
    expect(error39Message, isNot(contains('diagnostics')));
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(
          code: 'unknown',
          message: 'Error 17028 app-not-authorized',
        ),
        isWeb: false,
      ),
      contains('registered package'),
    );
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(code: 'captcha-check-failed'),
        isWeb: false,
      ),
      contains('SHA-1'),
    );
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(code: 'missing-activity-for-recaptcha'),
        isWeb: false,
      ),
      contains('app activity'),
    );
  });

  test('maps backend 401/403/429/503/network errors safely', () {
    expect(
      firebaseSignInMessage(
        ApiException(401, 'FIREBASE_TOKEN_INVALID', 'raw detail'),
      ),
      contains('Request a new code'),
    );
    expect(
      firebaseSignInMessage(
        ApiException(403, 'PARTNER_IDENTITY_AMBIGUOUS', 'raw detail'),
      ),
      contains('more than one partner'),
    );
    expect(
      firebaseSignInMessage(
        ApiException(429, 'FIREBASE_EXCHANGE_TOO_MANY', 'raw detail'),
      ),
      contains('wait a moment'),
    );
    expect(
      firebaseSignInMessage(
        ApiException(503, 'FIREBASE_AUTH_UNAVAILABLE', 'raw detail'),
      ),
      contains('temporarily unavailable'),
    );
    expect(
      firebaseSignInMessage(ApiException(409, 'PHONE_TAKEN', 'raw detail')),
      contains('Log in instead'),
    );
    expect(
      firebaseSignInMessage(ApiException(0, 'NETWORK', 'raw detail')),
      contains('Check your connection'),
    );
    for (final message in [
      firebaseSignInMessage(
        ApiException(401, 'FIREBASE_TOKEN_INVALID', 'raw detail'),
      ),
      firebaseSignInMessage(
        ApiException(403, 'PARTNER_IDENTITY_AMBIGUOUS', 'raw detail'),
      ),
      firebaseSignInMessage(
        ApiException(429, 'FIREBASE_EXCHANGE_TOO_MANY', 'raw detail'),
      ),
    ]) {
      expect(message, isNot(contains('raw detail')));
    }
  });

  test('debug network errors explain unusable Android addresses', () {
    const generic =
        'Cannot reach the server. Check your connection and try again.';
    final loopback = firebaseNetworkMessage(
      platform: TargetPlatform.android,
      baseUrl: 'http://127.0.0.1:8080',
      debug: true,
    );
    expect(loopback, contains('Check your connection'));
    expect(loopback, contains('points to the phone itself'));

    final emulator = firebaseNetworkMessage(
      platform: TargetPlatform.android,
      baseUrl: 'http://10.0.2.2:8080',
      debug: true,
    );
    expect(emulator, contains('Android emulator'));
    expect(emulator, contains('physical phone'));

    expect(
      firebaseNetworkMessage(
        platform: TargetPlatform.android,
        baseUrl: 'http://192.168.21.3:8080',
        debug: true,
      ),
      generic,
    );
    expect(
      firebaseNetworkMessage(
        platform: TargetPlatform.android,
        baseUrl: 'http://127.0.0.1:8080',
        debug: false,
      ),
      generic,
    );
    expect(
      firebaseNetworkMessage(
        platform: TargetPlatform.windows,
        baseUrl: 'http://127.0.0.1:8080',
        debug: true,
      ),
      generic,
    );
  });

  test('maps internal-error to a friendly message without leaking raw details', () {
    final message = firebasePhoneOtpMessage(
      FirebaseAuthException(
        code: 'internal-error',
        message: 'An internal error has occurred. [ Error code:39 ]',
      ),
    );
    expect(message, 'Phone verification is temporarily unavailable. Please try again in a moment.');
    expect(message.contains('Error code:39'), isFalse);
    expect(message.toLowerCase().contains('internal error has occurred'), isFalse);
  });

  test('does not expose raw Firebase message for unknown auth errors', () {
    final message = firebasePhoneOtpMessage(
      FirebaseAuthException(
        code: 'some-new-error',
        message: 'Sensitive backend detail [ Error code:39 ]',
      ),
    );
    expect(message, 'Phone verification failed. Please try again.');
    expect(message.contains('Sensitive backend detail'), isFalse);
    expect(message.contains('Error code:39'), isFalse);
  });

  testWidgets('successful backend exchange opens the protected app', (
    tester,
  ) async {
    final service = FakePhoneOtpService();
    final exchangeRequests = <http.Request>[];
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) {
          exchangeRequests.add(request);
          return jsonResponse(200, tokenResponse('access-new', 'refresh-new'));
        }
        return partnerResponse(request.url.path);
      }),
    );

    await tester.pumpWidget(harness(state, service));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);

    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await settle(tester);
    expect(service.lastPhone, '+919876543210');

    await enterCode(tester);
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await settle(tester);

    expect(exchangeRequests, hasLength(1));
    expect(exchangeRequests.single.headers['Authorization'], isNull);
    expect(jsonDecode(exchangeRequests.single.body), {
      'idToken': _syntheticToken,
    });
    expect(state.loggedIn, isTrue);
    expect(state.api.accessToken, 'access-new');
    expect(service.signedIn, isFalse);
    expect(find.text('ROOT SCREEN'), findsOneWidget);
  });

  testWidgets('backend rejection keeps the user outside protected screens', (
    tester,
  ) async {
    final service = FakePhoneOtpService();
    final state = await buildState(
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

    await tester.pumpWidget(harness(state, service));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);

    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await settle(tester);
    await enterCode(tester);
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await settle(tester);

    expect(state.loggedIn, isFalse);
    expect(state.api.accessToken, isNull);
    expect(service.signedIn, isTrue);
    expect(find.text('ROOT SCREEN'), findsNothing);
    expect(
      find.text(
        'No approved delivery partner is linked to this verified phone number',
      ),
      findsOneWidget,
    );
  });

  testWidgets('auto verification exchanges and signs out of Firebase', (
    tester,
  ) async {
    final autoService = FakePhoneOtpService()..autoSignIn = true;
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) {
          return jsonResponse(
            200,
            tokenResponse('access-auto', 'refresh-auto'),
          );
        }
        return partnerResponse(request.url.path);
      }),
    );

    await tester.pumpWidget(harness(state, autoService));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);

    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await settle(tester);

    expect(state.loggedIn, isTrue);
    expect(autoService.signedIn, isFalse);
    expect(find.text('ROOT SCREEN'), findsOneWidget);
  });

  testWidgets('local sign-out failure still leaves the approved session', (
    tester,
  ) async {
    final service = FakePhoneOtpService()..failSignOut = true;
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) {
          return jsonResponse(
            200,
            tokenResponse('access-fail', 'refresh-fail'),
          );
        }
        return partnerResponse(request.url.path);
      }),
    );

    await tester.pumpWidget(harness(state, service));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await settle(tester);
    await enterCode(tester);
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await settle(tester);

    expect(state.loggedIn, isTrue);
    expect(service.signOutCount, 1);
    expect(find.text('ROOT SCREEN'), findsOneWidget);
  });

  testWidgets('handles send failures without attempting an exchange', (
    tester,
  ) async {
    var exchangeCalls = 0;
    final failingService = FakePhoneOtpService()
      ..sendError = 'Phone sign-in is not enabled in Firebase Console.';
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) exchangeCalls += 1;
        return partnerResponse(request.url.path);
      }),
    );

    await tester.pumpWidget(harness(state, failingService));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await settle(tester);

    expect(
      find.textContaining('not enabled in Firebase Console'),
      findsOneWidget,
    );
    expect(find.text('Firebase verified'), findsNothing);
    expect(find.text('Partner sign-in failed'), findsNothing);
    expect(find.text('Enter the 6-digit code'), findsNothing);
    expect(exchangeCalls, 0);
    expect(state.loggedIn, isFalse);
  });

  testWidgets('duplicate taps cannot start a second send or verify', (
    tester,
  ) async {
    final service = FakePhoneOtpService()
      ..sendDelay = const Duration(milliseconds: 80)
      ..verifyDelay = const Duration(milliseconds: 80);
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) {
          return jsonResponse(200, tokenResponse('access-new', 'refresh-new'));
        }
        return partnerResponse(request.url.path);
      }),
    );

    await tester.pumpWidget(harness(state, service));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();

    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pump();
    await tester.tap(find.text('SENDING…'));
    await settle(tester);
    expect(service.sendCount, 1);

    await enterCode(tester);
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await tester.pump();
    await tester.tap(find.textContaining('VERIFYING'));
    await settle(tester);

    expect(service.verifyCount, 1);
    expect(state.loggedIn, isTrue);
  });

  Future<void> expectExchangeFailure(
    WidgetTester tester,
    int status,
    String code,
    String expectedMessage,
  ) async {
    final service = FakePhoneOtpService();
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) {
          return jsonResponse(status, {
            'error': {'code': code, 'message': 'raw backend detail'},
          });
        }
        return partnerResponse(request.url.path);
      }),
    );

    await tester.pumpWidget(harness(state, service));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await settle(tester);
    await enterCode(tester);
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await settle(tester);

    expect(state.loggedIn, isFalse);
    expect(state.api.accessToken, isNull);
    expect(find.text('ROOT SCREEN'), findsNothing);
    expect(find.textContaining(expectedMessage), findsWidgets);
    expect(find.textContaining('raw backend detail'), findsNothing);
  }

  testWidgets('429 exchange failure stays outside the app', (tester) async {
    await expectExchangeFailure(
      tester,
      429,
      'FIREBASE_EXCHANGE_TOO_MANY',
      'wait a moment',
    );
  });

  testWidgets('503 exchange failure stays outside the app', (tester) async {
    await expectExchangeFailure(
      tester,
      503,
      'FIREBASE_AUTH_UNAVAILABLE',
      'temporarily unavailable',
    );
  });

  testWidgets('failed exchange requires a fresh Firebase verification', (
    tester,
  ) async {
    final service = FakePhoneOtpService();
    var exchangeCalls = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) {
          exchangeCalls++;
          return jsonResponse(500, {
            'error': {'code': 'SERVER', 'message': 'Internal error'},
          });
        }
        return partnerResponse(request.url.path);
      }),
    );

    await tester.pumpWidget(harness(state, service));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await settle(tester);
    await enterCode(tester);
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await settle(tester);

    expect(exchangeCalls, 1);
    expect(state.loggedIn, isFalse);
    expect(find.text('REQUEST A NEW CODE'), findsOneWidget);

    await tester.tap(find.text('REQUEST A NEW CODE'));
    await settle(tester);

    expect(service.sendCount, 2);
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(find.text('A new code was sent by Firebase SMS.'), findsOneWidget);
    expect(exchangeCalls, 1, reason: 'no stale Firebase token may be replayed');

    await enterCode(tester);
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await settle(tester);
    expect(exchangeCalls, 2);
  });

  testWidgets('failed resend remains unverified and can be retried', (
    tester,
  ) async {
    var exchangeCalls = 0;
    final service = FakePhoneOtpService();
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) exchangeCalls++;
        return partnerResponse(request.url.path);
      }),
    );
    await tester.pumpWidget(harness(state, service));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 31));

    service.nextSendError = 'Check your connection and try again.';
    await tester.tap(find.text('Resend'));
    await settle(tester);
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    expect(exchangeCalls, 0);

    await tester.tap(find.text('Resend'));
    await settle(tester);
    expect(service.sendCount, 3);
    expect(service.resendTokens[1], 42);
    expect(service.resendTokens[2], 42);
    expect(find.text('A new code was sent by Firebase SMS.'), findsOneWidget);
    expect(exchangeCalls, 0);
  });

  testWidgets('stale send error is ignored while a newer resend is pending', (
    tester,
  ) async {
    final service = FakePhoneOtpService()..deferSends = true;
    final state = await buildState(
      MockClient((request) async => partnerResponse(request.url.path)),
    );
    await tester.pumpWidget(harness(state, service));
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();

    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pump();
    expect(service.sendCount, 1);
    service.pendingSends[0].onCodeSent('first-verification-id', 42);
    await settle(tester);
    await tester.pump(const Duration(seconds: 31));
    await tester.tap(find.text('Resend'));
    await tester.pump();
    expect(service.sendCount, 2);

    service.pendingSends[0].onError('stale failure');
    await tester.pump();
    expect(find.text('stale failure'), findsNothing);
    expect(find.text('SENDING CODE…'), findsOneWidget);

    service.pendingSends[1].onCodeSent('second-verification-id', 43);
    await settle(tester);
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(find.text('A new code was sent by Firebase SMS.'), findsOneWidget);
  });

  testWidgets('signup Edit returns to the signup form route', (tester) async {
    final service = FakePhoneOtpService();
    final state = await buildState(
      MockClient((request) async => partnerResponse(request.url.path)),
    );
    await tester.pumpWidget(
      harness(
        state,
        service,
        signupProfile: const FirebaseSignupProfile(
          fullName: 'Test Partner',
          vehicleType: 'motorbike',
        ),
        initialPhoneNumber: '+919876543210',
      ),
    );
    await tester.tap(find.text('ROOT SCREEN'));
    await settle(tester);
    expect(service.sendCount, 1);
    await tester.tap(find.text('Edit'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('ROOT SCREEN'), findsOneWidget);
    expect(find.text('Enter the 6-digit code'), findsNothing);
  });
}
