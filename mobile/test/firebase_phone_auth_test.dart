import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/core/firebase_phone_auth.dart';
import 'package:vpnexues_partner/screens/firebase_phone_auth_screen.dart';

class FakePhoneOtpService extends PhoneOtpService {
  FakePhoneOtpService() : super(auth: null);

  bool signedIn = false;
  bool autoSignIn = false;
  String? sendError;
  Object? verifyError;
  String? lastPhone;
  int sendCount = 0;

  @override
  bool get isSignedIn => signedIn;

  @override
  Future<FirebasePhoneSendResult> sendCode({
    required String phoneNumber,
    int? resendToken,
    void Function(FirebasePhoneOtpResult result)? onAutoVerified,
  }) async {
    sendCount += 1;
    lastPhone = phoneNumber;
    if (sendError != null) {
      throw StateError(sendError!);
    }
    if (autoSignIn) {
      signedIn = true;
      final result = const FirebasePhoneOtpResult(
        idToken: 'test-id-token',
        phoneNumber: '+911234567890',
        verificationId: 'synthetic-verification-id',
      );
      onAutoVerified?.call(result);
      return const FirebasePhoneSendResult(verificationId: 'synthetic-verification-id', resendToken: 42);
    }
    return const FirebasePhoneSendResult(verificationId: 'synthetic-verification-id', resendToken: 42);
  }

  @override
  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async {
    if (verifyError != null) throw verifyError!;
    signedIn = true;
    return const FirebasePhoneOtpResult(
      idToken: 'test-id-token',
      phoneNumber: '+911234567890',
      verificationId: 'synthetic-verification-id',
    );
  }

  @override
  Future<void> signOut() async => signedIn = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('normalizes explicit international numbers and preserves country code', () {
    expect(normalizeFirebasePhoneNumber('+91 98765 43210'), '+919876543210');
    expect(normalizeFirebasePhoneNumber('+44 7700 900123'), '+447700900123');
    expect(normalizeFirebasePhoneNumber('0094 77 123 4567'), '+94771234567');
  });

  test('rejects ambiguous or malformed phone input without guessing country', () {
    expect(() => normalizeFirebasePhoneNumber('1234567890'), throwsA(isA<FormatException>()));
    expect(() => normalizeFirebasePhoneNumber('0771234567'), throwsA(isA<FormatException>()));
    expect(() => normalizeFirebasePhoneNumber('+91 98ab543210'), throwsA(isA<FormatException>()));
    expect(() => normalizeFirebasePhoneNumber('abc'), throwsA(isA<FormatException>()));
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
        FirebaseAuthException(code: 'session-expired'),
      ),
      contains('expired'),
    );
    expect(
      firebasePhoneOtpMessage(
        FirebaseAuthException(code: 'operation-not-allowed'),
      ),
      contains('not enabled in Firebase Console'),
    );
    expect(firebasePhoneOtpMessage(StateError('nope')), contains('failed'));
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

  testWidgets('sends code, verifies synthetic OTP, then signs out', (
    tester,
  ) async {
    // Synthetic values only; no project test phone number or OTP is embedded.
    const syntheticPhone = '1234567890';
    const syntheticDigit = '1';
    final service = FakePhoneOtpService();

    await tester.pumpWidget(
      MaterialApp(home: FirebasePhoneAuthScreen(service: service)),
    );

    await tester.enterText(find.byType(TextField).first, syntheticPhone);
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.lastPhone, '+91$syntheticPhone');
    expect(find.text('Enter the 6-digit code'), findsOneWidget);

    for (var i = 0; i < 6; i++) {
      await tester.enterText(find.byType(TextField).at(i), syntheticDigit);
    }
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.signedIn, true);
    expect(find.text('Firebase sign-in complete'), findsOneWidget);
    expect(find.textContaining('ID token obtained'), findsOneWidget);

    await tester.tap(find.text('SIGN OUT OF FIREBASE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.signedIn, false);
    expect(find.text('Verify with Firebase'), findsOneWidget);
  });

  testWidgets('handles auto verification and send failures', (tester) async {
    final autoService = FakePhoneOtpService()..autoSignIn = true;
    await tester.pumpWidget(
      MaterialApp(home: FirebasePhoneAuthScreen(service: autoService)),
    );
    await tester.enterText(find.byType(TextField).first, '1234567890');
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Firebase sign-in complete'), findsOneWidget);

    await tester.tap(find.text('SIGN OUT OF FIREBASE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final failingService = FakePhoneOtpService()
      ..sendError = 'Phone sign-in is not enabled in Firebase Console.';
    await tester.pumpWidget(
      MaterialApp(home: FirebasePhoneAuthScreen(service: failingService)),
    );
    await tester.enterText(find.byType(TextField).first, '1234567890');
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.textContaining('not enabled in Firebase Console'),
      findsOneWidget,
    );
  });

  testWidgets('shows safe message for expired/invalid OTP verification', (tester) async {
    final service = FakePhoneOtpService()
      ..verifyError = FirebaseAuthException(code: 'session-expired');
    await tester.pumpWidget(
      MaterialApp(home: FirebasePhoneAuthScreen(service: service)),
    );

    await tester.enterText(find.byType(TextField).first, '1234567890');
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    for (var i = 0; i < 6; i++) {
      await tester.enterText(find.byType(TextField).at(i), '1');
    }
    await tester.tap(find.text('VERIFY & SIGN IN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('expired'), findsOneWidget);
    expect(find.textContaining('idToken'), findsNothing);
  });

  testWidgets('auto-verification wins over delayed codeSent race', (tester) async {
    final service = DelayedCodeSentAutoVerifyService();
    await tester.pumpWidget(
      MaterialApp(home: FirebasePhoneAuthScreen(service: service)),
    );

    await tester.enterText(find.byType(TextField).first, '1234567890');
    await tester.tap(find.text('SEND FIREBASE CODE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    // Auto-verification completes first.
    expect(find.text('Firebase sign-in complete'), findsOneWidget);

    // Delayed codeSent resolves later; it must not regress UI to code-entry step.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Firebase sign-in complete'), findsOneWidget);
    expect(find.text('Enter the 6-digit code'), findsNothing);
  });
}

class DelayedCodeSentAutoVerifyService extends PhoneOtpService {
  DelayedCodeSentAutoVerifyService() : super(auth: null);

  @override
  Future<FirebasePhoneSendResult> sendCode({
    required String phoneNumber,
    int? resendToken,
    void Function(FirebasePhoneOtpResult result)? onAutoVerified,
  }) async {
    Future<void>.delayed(const Duration(milliseconds: 10), () {
      onAutoVerified?.call(const FirebasePhoneOtpResult(
        idToken: 'test-id-token',
        phoneNumber: '+911234567890',
        verificationId: 'auto-verification-id',
      ));
    });
    await Future<void>.delayed(const Duration(milliseconds: 60));
    return const FirebasePhoneSendResult(verificationId: 'delayed-code-sent-id', resendToken: 1);
  }
}
