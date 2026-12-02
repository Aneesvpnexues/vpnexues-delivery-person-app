import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Result of a real Firebase Phone Authentication sign-in.
///
/// The ID token lives only in this short-lived in-memory value and is passed
/// directly to the Spring Boot exchange endpoint. It is never persisted or
/// logged by the app.
class FirebasePhoneOtpResult {
  const FirebasePhoneOtpResult({
    required this.currentUserAvailable,
    required this.idToken,
  });

  final bool currentUserAvailable;
  final String idToken;

  bool get idTokenAvailable => idToken.isNotEmpty;
  bool get isComplete => currentUserAvailable && idTokenAvailable;
}

/// Testable boundary around Firebase Phone Authentication.
abstract class PhoneOtpService {
  Future<void> sendCode({
    required String phoneNumber,
    int? resendToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(String message) onError,
    required void Function(FirebasePhoneOtpResult result) onAutoSignedIn,
    void Function(String verificationId)? onTimeout,
  });

  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  );

  Future<void> signOut();

  bool get isSignedIn;
}

/// Real Firebase Auth implementation for Android phone OTP verification.
class FirebasePhoneOtpService implements PhoneOtpService {
  FirebasePhoneOtpService({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  bool _autoSignInStarted = false;
  ConfirmationResult? _webConfirmation;

  @override
  bool get isSignedIn => _auth.currentUser != null;

  @override
  Future<void> sendCode({
    required String phoneNumber,
    int? resendToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(String message) onError,
    required void Function(FirebasePhoneOtpResult result) onAutoSignedIn,
    void Function(String verificationId)? onTimeout,
  }) async {
    _autoSignInStarted = false;
    if (kIsWeb) {
      try {
        final confirmation = await _auth.signInWithPhoneNumber(
          normalizeFirebasePhoneNumber(phoneNumber),
        );
        _webConfirmation = confirmation;
        onCodeSent(confirmation.verificationId, null);
      } catch (error) {
        onError(firebasePhoneOtpMessage(error));
      }
      return;
    }
    await _auth.verifyPhoneNumber(
      phoneNumber: normalizeFirebasePhoneNumber(phoneNumber),
      timeout: const Duration(seconds: 60),
      forceResendingToken: resendToken,
      verificationCompleted: (credential) {
        if (_autoSignInStarted) return;
        _autoSignInStarted = true;
        unawaited(() async {
          try {
            final result = await _completeSignIn(credential);
            onAutoSignedIn(result);
          } catch (e) {
            onError(firebasePhoneOtpMessage(e));
          }
        }());
      },
      verificationFailed: (error) => onError(firebasePhoneOtpMessage(error)),
      codeSent: (verificationId, token) => onCodeSent(verificationId, token),
      codeAutoRetrievalTimeout: (verificationId) =>
          onTimeout?.call(verificationId),
    );
  }

  @override
  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async {
    if (kIsWeb) {
      final confirmation = _webConfirmation;
      if (confirmation == null ||
          confirmation.verificationId != verificationId) {
        throw FirebaseAuthException(
          code: 'missing-verification-id',
          message: 'Request a new verification code.',
        );
      }
      final userCredential = await confirmation.confirm(smsCode.trim());
      final user = _auth.currentUser ?? userCredential.user;
      if (user == null) {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'Firebase sign-in did not return a current user.',
        );
      }
      final idToken = await user.getIdToken(false);
      if (idToken == null || idToken.isEmpty) {
        throw FirebaseAuthException(
          code: 'id-token-unavailable',
          message: 'Firebase did not return a usable ID token.',
        );
      }
      _webConfirmation = null;
      return FirebasePhoneOtpResult(
        currentUserAvailable: true,
        idToken: idToken,
      );
    }
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId.trim(),
      smsCode: smsCode.trim(),
    );
    return _completeSignIn(credential);
  }

  Future<FirebasePhoneOtpResult> _completeSignIn(
    PhoneAuthCredential credential,
  ) async {
    final userCredential = await _auth.signInWithCredential(credential);
    final user = _auth.currentUser ?? userCredential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Firebase sign-in did not return a current user.',
      );
    }

    // Keep the verified Firebase token in memory only until the backend
    // exchange completes. It is never written to storage or logged.
    final idToken = await user.getIdToken(false);
    if (idToken == null || idToken.isEmpty) {
      throw FirebaseAuthException(
        code: 'id-token-unavailable',
        message: 'Firebase did not return a usable ID token.',
      );
    }
    return FirebasePhoneOtpResult(currentUserAvailable: true, idToken: idToken);
  }

  @override
  Future<void> signOut() async {
    _webConfirmation = null;
    await _auth.signOut();
  }

  void clearPendingWebConfirmation() {
    _webConfirmation = null;
  }
}

/// Converts 10-digit Indian mobile numbers to Firebase E.164 format while
/// leaving already-prefixed numbers unchanged.
String normalizeFirebasePhoneNumber(String input) {
  final raw = input.trim();
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (raw.startsWith('+')) return '+$digits';
  if (digits.startsWith('00')) return '+${digits.substring(2)}';
  if (digits.length == 10) return '+91$digits';
  if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
  return '+$digits';
}

/// Maps Firebase Auth error codes to safe, user-facing messages.
/// Raw Firebase messages and credentials are never logged or displayed.
String firebasePhoneOtpMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-phone-number':
        return 'Enter a valid mobile number with country code.';
      case 'operation-not-allowed':
        return 'Phone sign-in is not enabled in Firebase Console.';
      case 'unauthorized-domain':
        return 'Add this website host to Firebase Authentication authorized domains.';
      case 'web-storage-unsupported':
        return 'Enable browser storage and cookies to use Firebase sign-in.';
      case 'missing-app-credential':
        return 'Firebase could not complete browser verification. Check the authorized domain and try again.';
      case 'invalid-app-credential':
      case 'app-not-authorized':
        return 'This Web app is not authorized for Firebase Phone Authentication. Check its Firebase project settings.';
      case 'network-request-failed':
        return 'Check your connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait before trying again.';
      case 'quota-exceeded':
        return 'Firebase SMS quota is exhausted. Please try again later.';
      case 'invalid-verification-code':
      case 'invalid-verification-id':
      case 'missing-verification-id':
      case 'code-expired':
      case 'session-expired':
      case 'credential-too-old':
      case 'requires-recent-login':
        return 'That code is invalid or expired. Request a new one.';
      case 'user-not-found':
        return 'Firebase could not find that phone sign-in. Request a new code.';
      case 'web-context-cancelled':
        return 'Firebase verification was cancelled. Please try again.';
      case 'captcha-check-failed':
        return 'Firebase could not verify this device. Please try again.';
      case 'credential-already-in-use':
      case 'account-exists-with-different-credential':
        return 'This number is already linked to another sign-in method.';
      case 'user-disabled':
        return 'This Firebase account is disabled. Contact support.';
      case 'id-token-unavailable':
        return 'Firebase verification did not return a usable token. Try again.';
    }
  }
  return 'Firebase phone verification failed. Please try again.';
}

/// Builds the network message shown after a verified Firebase sign-in cannot
/// reach the backend. Debug builds explain the two addresses that commonly
/// look correct but are not reachable from a physical Android phone.
String firebaseNetworkMessage({
  required TargetPlatform platform,
  required String baseUrl,
  required bool debug,
}) {
  const generic =
      'Cannot reach the server. Check your connection and try again.';
  if (!debug || platform != TargetPlatform.android) return generic;

  final host = Uri.tryParse(baseUrl)?.host.toLowerCase() ?? '';
  if (host == '127.0.0.1' || host == 'localhost') {
    return '$generic On a phone, $host points to the phone itself; use your computer’s Wi-Fi IP instead.';
  }
  if (host == '10.0.2.2') {
    return '$generic 10.0.2.2 only works in the Android emulator; use your computer’s Wi-Fi IP on a physical phone.';
  }
  return generic;
}

/// Maps backend exchange failures to clear, action-oriented messages.
///
/// Only stable error codes and generic details are used; Firebase ID tokens,
/// JWTs and OTPs are never included in UI text or logs.
String firebaseSignInMessage(Object error) {
  if (error is ApiException) {
    if (error.status == 0 || error.code == 'NETWORK') {
      return firebaseNetworkMessage(
        platform: defaultTargetPlatform,
        baseUrl: ApiClient.baseUrl,
        debug: kDebugMode,
      );
    }
    switch (error.code) {
      case 'FIREBASE_TOKEN_INVALID':
      case 'UNAUTHENTICATED':
      case 'INVALID_SESSION':
        return error.status == 401
            ? 'Firebase verification expired. Request a new code and sign in again.'
            : error.message;
      case 'FIREBASE_AUTH_UNAVAILABLE':
      case 'SERVER':
        return 'Firebase sign-in is temporarily unavailable. Please try again shortly.';
      case 'FIREBASE_EXCHANGE_TOO_MANY':
      case 'OTP_TOO_SOON':
      case 'OTP_LOCKED':
      case 'TOO_MANY_REQUESTS':
        return 'Too many sign-in attempts. Please wait a moment and try again.';
      case 'PARTNER_NOT_LINKED':
        return error.message;
      case 'PHONE_TAKEN':
        return 'This number already has a partner account. Log in instead.';
      case 'CITY_UNAVAILABLE':
        return 'Partner signup is not available in this city yet.';
      case 'INVALID_NAME':
        return 'Enter your full name as shown on your identity document.';
      case 'INVALID_VEHICLE':
        return 'Choose a valid vehicle type and try again.';
      case 'TERMS_REQUIRED':
        return 'Accept the partner terms to create your account.';
      case 'PARTNER_IDENTITY_AMBIGUOUS':
        return 'This verified number matches more than one partner account. Contact support.';
      case 'PARTNER_BLOCKED':
      case 'ACCOUNT_BLOCKED':
        return 'Your account is not active. Contact support.';
      case 'PARTNER_NOT_APPROVED':
        return 'Your partner account is not approved for deliveries yet.';
    }
    if (error.status == 401) {
      return 'Firebase verification expired. Request a new code and sign in again.';
    }
    if (error.status == 403) {
      return 'This verified number is not approved for partner sign-in. Contact support.';
    }
    if (error.status == 429) {
      return 'Too many sign-in attempts. Please wait a moment and try again.';
    }
    if (error.status >= 500) {
      return 'The server is unavailable right now. Please try again shortly.';
    }
  }
  return firebasePhoneOtpMessage(error);
}
