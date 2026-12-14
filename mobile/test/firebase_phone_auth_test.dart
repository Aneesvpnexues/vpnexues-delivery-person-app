
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:vpnexues_partner/core/firebase_phone_auth.dart';
import 'package:vpnexues_partner/screens/firebase_phone_auth_screen.dart';

class FakePhoneOtpService implements PhoneOtpService {
  bool signedIn = false;
  bool autoSignIn = false;
  String? sendError;
  String? lastPhone;
  int sendCount = 0;

  @override
  bool get isSignedIn => signedIn;

  @override
  Future<void> sendCode({
    required String phoneNumber,
    int? resendToken,
    required void Function(String verificationId, int? resendToken)
        onCodeSent,
    required void Function(String message) onError,
    required void Function(FirebasePhoneOtpResult result) onAutoSignedIn,
    void Function(String verificationId)? onTimeout,
  }) async {
    sendCount++;
    lastPhone = normalizeFirebasePhoneNumber(phoneNumber);

    if (sendError != null) {
      onError(sendError!);
      return;
    }

    if (autoSignIn) {
      signedIn = true;

      onAutoSignedIn(
        const FirebasePhoneOtpResult(
          idToken: 'synthetic-test-id-token',
          phoneNumber: '+911234567890',
        ),
      );

      return;
    }

    onCodeSent('synthetic-verification-id', 42);
  }

  @override
  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async {
    if (verificationId.isEmpty || smsCode.length != 6) {
      throw ArgumentError('Invalid verification details.');
    }

    signedIn = true;

    return const FirebasePhoneOtpResult(
      idToken: 'synthetic-test-id-token',
      phoneNumber: '+911234567890',
    );
  }

  @override
  Future<void> signOut() async {
    signedIn = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('normalizes international phone numbers to E.164', () {
    expect(
      normalizeFirebasePhoneNumber('+94 77 123 4567'),
      '+94771234567',
    );

    expect(
      normalizeFirebasePhoneNumber('+44 7700 900123'),
      '+447700900123',
    );

    expect(
      normalizeFirebasePhoneNumber('+91 12345 67890'),
      '+911234567890',
    );
  });

  test('rejects numbers without a country calling code', () {
    expect(
      () => normalizeFirebasePhoneNumber('1234567890'),
      throwsFormatException,
    );
  });

  test('maps Firebase errors to safe messages', () {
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

    expect(
      firebasePhoneOtpMessage(StateError('nope')),
      contains('failed'),
    );
  });

  testWidgets('sends code, verifies OTP, then signs out', (
    tester,
  ) async {
    final service = FakePhoneOtpService();

    await tester.pumpWidget(
      MaterialApp(
        home: FirebasePhoneAuthScreen(service: service),
      ),
    );

    await tester.enterText(
      find.byType(TextField).first,
      '+911234567890',
    );

    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pumpAndSettle();

    expect(service.lastPhone, '+911234567890');
    expect(find.text('Enter the 6-digit code'), findsOneWidget);

    for (var i = 0; i < 6; i++) {
      await tester.enterText(
        find.byType(TextField).at(i + 1),
        '1',
      );
    }

    await tester.tap(find.text('VERIFY & SIGN IN'));
    await tester.pumpAndSettle();

    expect(service.signedIn, true);
    expect(find.text('Firebase sign-in complete'), findsOneWidget);
    expect(find.text('ID token obtained'), findsOneWidget);

    await tester.tap(find.text('SIGN OUT OF FIREBASE'));
    await tester.pumpAndSettle();

    expect(service.signedIn, false);
    expect(find.text('Verify with Firebase'), findsOneWidget);
  });

  testWidgets('handles automatic verification', (tester) async {
    final service = FakePhoneOtpService()..autoSignIn = true;

    await tester.pumpWidget(
      MaterialApp(
        home: FirebasePhoneAuthScreen(service: service),
      ),
    );

    await tester.enterText(
      find.byType(TextField).first,
      '+911234567890',
    );

    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pumpAndSettle();

    expect(service.signedIn, true);
    expect(find.text('Firebase sign-in complete'), findsOneWidget);
  });

  testWidgets('handles Firebase send failures', (tester) async {
    final service = FakePhoneOtpService()
      ..sendError =
          'Phone sign-in is not enabled in Firebase Console.';

    await tester.pumpWidget(
      MaterialApp(
        home: FirebasePhoneAuthScreen(service: service),
      ),
    );

    await tester.enterText(
      find.byType(TextField).first,
      '+911234567890',
    );

    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('not enabled in Firebase Console'),
      findsOneWidget,
    );
  });
}
