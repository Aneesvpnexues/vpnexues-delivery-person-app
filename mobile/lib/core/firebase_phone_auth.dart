import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebasePhoneOtpResult {
  const FirebasePhoneOtpResult({
    required this.idToken,
    required this.phoneNumber,
    this.verificationId,
  });

  final String idToken;
  final String phoneNumber;
  final String? verificationId;

  bool get isComplete => idToken.isNotEmpty && phoneNumber.isNotEmpty;
}

class FirebasePhoneSendResult {
  const FirebasePhoneSendResult({
    required this.verificationId,
    this.resendToken,
  });

  final String verificationId;
  final int? resendToken;
}

class PhoneOtpService {
  PhoneOtpService({FirebaseAuth? auth}) : _authOverride = auth;

  final FirebaseAuth? _authOverride;
  bool _autoSignInStarted = false;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  bool get isSignedIn => _authOverride?.currentUser != null || (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null);

  Future<void> _ensureFirebaseReady() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  }

  Future<FirebasePhoneSendResult> sendCode({
    required String phoneNumber,
    int? resendToken,
    void Function(FirebasePhoneOtpResult result)? onAutoVerified,
  }) async {
    await _ensureFirebaseReady();
    _autoSignInStarted = false;
    final completer = Completer<FirebasePhoneSendResult>();
    String? sentVerificationId;

    void completeIfPending() {
      if (completer.isCompleted) return;
      completer.complete(FirebasePhoneSendResult(
        verificationId: sentVerificationId ?? '',
        resendToken: resendToken,
      ));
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
            final result = await _completeSignIn(credential, verificationId: sentVerificationId);
            onAutoVerified?.call(result);
          } catch (_) {
            // Manual code entry remains available.
          } finally {
            // Automatic verification can arrive before (or instead of)
            // codeSent. Complete the send future so the caller never waits
            // for the 60s timeout after the OTP was already verified.
            completeIfPending();
          }
        }());
      },
      verificationFailed: (error) {
        if (!completer.isCompleted) completer.completeError(error);
      },
      codeSent: (verificationId, token) {
        sentVerificationId = verificationId;
        if (!completer.isCompleted) {
          completer.complete(FirebasePhoneSendResult(verificationId: verificationId, resendToken: token));
        }
      },
      codeAutoRetrievalTimeout: (verificationId) {
        sentVerificationId ??= verificationId;
        completeIfPending();
      },
    );

    return completer.future;
  }

  Future<FirebasePhoneOtpResult> verifyCode(String verificationId, String smsCode) async {
    await _ensureFirebaseReady();
    final vid = verificationId.trim();
    final code = smsCode.trim();
    if (vid.isEmpty) {
      throw StateError('Verification session expired. Please request a new code.');
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw ArgumentError('Enter the 6-digit verification code.');
    }
    final credential = PhoneAuthProvider.credential(verificationId: vid, smsCode: code);
    return _completeSignIn(credential, verificationId: vid);
  }

  Future<FirebasePhoneOtpResult> _completeSignIn(PhoneAuthCredential credential, {String? verificationId}) async {
    final userCredential = await _auth.signInWithCredential(credential);
    final user = _auth.currentUser ?? userCredential.user;
    if (user == null) {
      throw FirebaseAuthException(code: 'user-not-found', message: 'Firebase sign-in did not return a user.');
    }
    // Use the freshly issued token; forcing a refresh adds avoidable latency.
    final idToken = await user.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw FirebaseAuthException(code: 'id-token-unavailable', message: 'Firebase did not return an ID token.');
    }
    final phoneNumber = user.phoneNumber;
    if (phoneNumber == null || phoneNumber.isEmpty) {
      throw FirebaseAuthException(code: 'phone-number-unavailable', message: 'Firebase did not return the verified phone number.');
    }
    return FirebasePhoneOtpResult(
      idToken: idToken,
      phoneNumber: normalizeFirebasePhoneNumber(phoneNumber),
      verificationId: verificationId,
    );
  }

  Future<void> signOut() => _auth.signOut();
}

String normalizeFirebasePhoneNumber(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    throw const FormatException('Enter a mobile number.');
  }

  // Reject malformed input instead of silently stripping letters/symbols.
  final compact = trimmed.replaceAll(RegExp(r'[\s()\-]'), '');
  final hasPlus = compact.startsWith('+');
  final hasIntlPrefix = compact.startsWith('00');
  final body = hasPlus
      ? compact.substring(1)
      : hasIntlPrefix
          ? compact.substring(2)
          : compact;
  if (body.isEmpty || !RegExp(r'^\d+$').hasMatch(body)) {
    throw const FormatException('Enter a valid international mobile number.');
  }

  // Preserve explicit country code/selection; never guess a country (e.g. +91).
  if (!hasPlus && !hasIntlPrefix) {
    throw const FormatException('Phone number must include the selected country calling code.');
  }

  final phone = '+$body';
  if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone)) {
    throw const FormatException('Enter a valid international mobile number.');
  }
  return phone;
}

/// Logs a sanitized, development-only diagnostic for Firebase phone auth failures.
/// Never logs phone numbers, SMS codes, verification IDs, or tokens.
void debugLogFirebasePhoneAuthError(Object error, {required String stage}) {
  if (!kDebugMode) return;
  if (error is FirebaseAuthException) {
    debugPrint(
      '[FirebasePhoneAuth] stage=$stage code=${error.code} '
      'hasMessage=${(error.message ?? '').isNotEmpty}',
    );
    return;
  }
  debugPrint('[FirebasePhoneAuth] stage=$stage type=${error.runtimeType}');
}

String firebasePhoneOtpMessage(Object error, {String? packageName, String? firebaseProjectId}) {
  if (error is FormatException || error is ArgumentError || error is StateError) {
    final msg = error
        .toString()
        .replaceFirst('FormatException: ', '')
        .replaceFirst('Bad state: ', '')
        .replaceFirst('Invalid argument(s): ', '')
        .trim();
    // Messages produced by this app's own OTP validation are already
    // user-facing sentences. Anything else (short internal codes/state
    // messages) is treated as an unexpected verification failure.
    if (msg.split(RegExp(r'\s+')).length >= 3 && RegExp(r'[A-Za-z]').hasMatch(msg)) {
      return msg;
    }
    return 'Phone verification failed. Please try again.';
  }
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-phone-number':
        return 'Enter a valid mobile number with country code.';
      case 'missing-phone-number':
        return 'Enter your mobile number first.';
      case 'operation-not-allowed':
        return 'Phone sign-in is not enabled in Firebase Console for this project.';
      case 'network-request-failed':
        return 'Check your internet connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait before trying again.';
      case 'quota-exceeded':
        return 'Firebase SMS quota is exhausted. Please try again later.';
      case 'invalid-verification-code':
      case 'invalid-verification-id':
      case 'session-expired':
      case 'code-expired':
        return 'That code is invalid or expired. Request a new one.';
      case 'credential-already-in-use':
      case 'account-exists-with-different-credential':
        return 'This number is already linked to another sign-in method.';
      case 'user-disabled':
        return 'This account is disabled. Contact support.';
      case 'app-not-authorized':
      case 'invalid-app-credential':
      case 'app-not-verified':
      case 'play-integrity-token-fetch-failed':
        final pkg = packageName ?? 'com.vpnexues.vpnexues_partner';
        final proj = firebaseProjectId ?? 'vpnexues-otp-and-img-s';
        return 'Firebase app verification failed for this build (SHA/app certificate mismatch). Add the app SHA-1 and SHA-256 for $pkg in Firebase project $proj (Project settings > Your apps > Android), then download the updated google-services.json and reinstall the app.';
      case 'captcha-check-failed':
        return 'App verification failed. Please try again.';
      case 'id-token-unavailable':
        return 'Could not obtain a Firebase verification token. Please try again.';
      case 'internal-error':
        return 'Phone verification is temporarily unavailable. Please try again in a moment.';
      default:
        final message = (error.message ?? '').toLowerCase();
        if (message.contains('sha') || message.contains('cert') || message.contains('app verification')) {
          final pkg = packageName ?? 'com.vpnexues.vpnexues_partner';
          final proj = firebaseProjectId ?? 'vpnexues-otp-and-img-s';
          return 'Firebase app verification failed for this build (SHA/app certificate mismatch). Add the app SHA-1 and SHA-256 for $pkg in Firebase project $proj, then reinstall the app.';
        }
        return 'Phone verification failed. Please try again.';
    }
  }
  return 'Phone verification failed. Please try again.';
}
