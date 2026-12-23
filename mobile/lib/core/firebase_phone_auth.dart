import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'firebase_web_options.dart';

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

/// Legacy OTP send result and service retained for the original onboarding
/// screens (signup/login -> OTP -> password -> document upload).
class FirebasePhoneSendResult {
  const FirebasePhoneSendResult({
    required this.verificationId,
    this.resendToken,
  });

  final String verificationId;
  final int? resendToken;
}

class FirebasePhoneOtpSendException implements Exception {
  const FirebasePhoneOtpSendException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LegacyPhoneOtpService {
  LegacyPhoneOtpService({FirebaseAuth? auth}) : _authOverride = auth;

  final FirebaseAuth? _authOverride;
  bool _autoSignInStarted = false;
  int _requestGeneration = 0;

  // Shared across LegacyPhoneOtpService instances: on Web the login/signup
  // screen sends the code, then a fresh OtpScreen verifies it with its own
  // service instance. A per-instance confirmation would be null there and
  // every valid code would be rejected as "invalid or expired".
  static ConfirmationResult? _webConfirmation;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  bool get isSignedIn =>
      _authOverride?.currentUser != null ||
      (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null);

  Future<void> _ensureFirebaseReady() async {
    if (Firebase.apps.isEmpty) {
      await ensureFirebaseAppInitialized();
    }
  }

  Future<FirebasePhoneSendResult> sendCode({
    required String phoneNumber,
    int? resendToken,
    void Function(FirebasePhoneOtpResult result)? onAutoVerified,
  }) async {
    await _ensureFirebaseReady();
    final requestGeneration = ++_requestGeneration;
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

    if (kIsWeb) {
      try {
        final confirmation = await _auth.signInWithPhoneNumber(
          normalizeFirebasePhoneNumber(phoneNumber),
        );
        if (requestGeneration == _requestGeneration) {
          _webConfirmation = confirmation;
          completer.complete(
            FirebasePhoneSendResult(
              verificationId: confirmation.verificationId,
              resendToken: resendToken,
            ),
          );
        }
      } catch (error) {
        if (!completer.isCompleted) {
          completer.completeError(
            FirebasePhoneOtpSendException(firebasePhoneOtpMessage(error)),
          );
        }
      }
      return completer.future;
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
            if (requestGeneration != _requestGeneration) return;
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
          completer.complete(
            FirebasePhoneSendResult(
              verificationId: verificationId,
              resendToken: token,
            ),
          );
        }
      },
      codeAutoRetrievalTimeout: (verificationId) {
        sentVerificationId ??= verificationId;
        completeIfPending();
      },
    );

    return completer.future;
  }

  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async {
    await _ensureFirebaseReady();
    final vid = verificationId.trim();
    final code = smsCode.trim();
    if (vid.isEmpty) {
      throw StateError(
        'Verification session expired. Please request a new code.',
      );
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw ArgumentError('Enter the 6-digit verification code.');
    }
    if (kIsWeb) {
      final confirmation = _webConfirmation;
      if (confirmation == null || confirmation.verificationId != vid) {
        throw FirebaseAuthException(
          code: 'missing-verification-id',
          message: 'Request a new verification code.',
        );
      }
      final userCredential = await confirmation.confirm(code);
      final user = _auth.currentUser ?? userCredential.user;
      final idToken = await user?.getIdToken(false);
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
      verificationId: vid,
      smsCode: code,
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
        message: 'Firebase sign-in did not return a user.',
      );
    }
    final idToken = await user.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw FirebaseAuthException(
        code: 'id-token-unavailable',
        message: 'Firebase did not return an ID token.',
      );
    }
    return FirebasePhoneOtpResult(
      currentUserAvailable: true,
      idToken: idToken,
    );
  }

  Future<void> signOut() async {
    _requestGeneration++;
    _webConfirmation = null;
    await _auth.signOut();
  }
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
  FirebasePhoneOtpService({FirebaseAuth? auth}) : _authOverride = auth;

  final FirebaseAuth? _authOverride;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  bool _autoSignInStarted = false;
  int _requestGeneration = 0;
  ConfirmationResult? _webConfirmation;

  Future<void> _ensureFirebaseReady() async {
    if (_authOverride != null) return;
    if (Firebase.apps.isEmpty) {
      await ensureFirebaseAppInitialized();
    }
  }

  @override
  bool get isSignedIn =>
      _authOverride?.currentUser != null ||
      (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null);

  @override
  Future<void> sendCode({
    required String phoneNumber,
    int? resendToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(String message) onError,
    required void Function(FirebasePhoneOtpResult result) onAutoSignedIn,
    void Function(String verificationId)? onTimeout,
  }) async {
    final requestGeneration = ++_requestGeneration;
    _autoSignInStarted = false;
    try {
      await _ensureFirebaseReady();
    } catch (error) {
      logFirebasePhoneAuthFailure(error, stage: 'firebase-init');
      if (requestGeneration == _requestGeneration) {
        onError(firebasePhoneOtpMessage(error));
      }
      return;
    }
    if (kIsWeb) {
      try {
        final confirmation = await _auth.signInWithPhoneNumber(
          normalizeFirebasePhoneNumber(phoneNumber),
        );
        if (requestGeneration != _requestGeneration) return;
        _webConfirmation = confirmation;
        onCodeSent(confirmation.verificationId, null);
      } catch (error) {
        logFirebasePhoneAuthFailure(error, stage: 'send-code');
        onError(firebasePhoneOtpMessage(error));
      }
      return;
    }
    await _auth.verifyPhoneNumber(
      phoneNumber: normalizeFirebasePhoneNumber(phoneNumber),
      timeout: const Duration(seconds: 60),
      forceResendingToken: resendToken,
      verificationCompleted: (credential) {
        if (requestGeneration != _requestGeneration || _autoSignInStarted) {
          return;
        }
        _autoSignInStarted = true;
        unawaited(() async {
          try {
            final result = await _completeSignIn(credential);
            if (requestGeneration != _requestGeneration) return;
            onAutoSignedIn(result);
          } catch (e) {
            if (requestGeneration != _requestGeneration) return;
            logFirebasePhoneAuthFailure(e, stage: 'automatic-verification');
            onError(firebasePhoneOtpMessage(e));
          }
        }());
      },
      verificationFailed: (error) {
        if (requestGeneration != _requestGeneration) return;
        logFirebasePhoneAuthFailure(error, stage: 'send-code');
        onError(firebasePhoneOtpMessage(error));
      },
      codeSent: (verificationId, token) {
        if (requestGeneration == _requestGeneration) {
          onCodeSent(verificationId, token);
        }
      },
      codeAutoRetrievalTimeout: (verificationId) {
        if (requestGeneration == _requestGeneration) {
          onTimeout?.call(verificationId);
        }
      },
    );
  }

  @override
  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async {
    try {
      await _ensureFirebaseReady();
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
      return await _completeSignIn(credential);
    } catch (error) {
      logFirebasePhoneAuthFailure(error, stage: 'verify-code');
      rethrow;
    }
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
    _requestGeneration++;
    _webConfirmation = null;
    await _auth.signOut();
  }

  void clearPendingWebConfirmation() {
    _webConfirmation = null;
  }
}

/// Normalizes a user-entered phone number to Firebase E.164 format.
///
/// The caller supplies the country calling code explicitly; this function
/// never guesses a country code from a bare national number.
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
    throw const FormatException(
      'Phone number must include the selected country calling code.',
    );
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

/// Maps Firebase Auth error codes to safe, user-facing messages.
/// Raw Firebase messages and credentials are never logged or displayed.
String firebasePhoneOtpMessage(
  Object error, {
  bool? isWeb,
  String? packageName,
  String? firebaseProjectId,
}) {
  final web = isWeb ?? kIsWeb;
  if (error is FirebasePhoneOtpSendException) return error.message;
  if (error is FormatException ||
      error is ArgumentError ||
      error is StateError) {
    final msg = error
        .toString()
        .replaceFirst('FormatException: ', '')
        .replaceFirst('Bad state: ', '')
        .replaceFirst('Invalid argument(s): ', '')
        .trim();
    // Messages produced by this app's own OTP validation are already
    // user-facing sentences. Anything else (short internal codes/state
    // messages) is treated as an unexpected verification failure.
    if (msg.split(RegExp(r'\s+')).length >= 3 &&
        RegExp(r'[A-Za-z]').hasMatch(msg)) {
      return msg;
    }
    return 'Phone verification failed. Please try again.';
  }
  if (error is! FirebaseAuthException) {
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    if (raw.split(RegExp(r'\s+')).length >= 3) return raw;
    return 'Phone verification failed. Please try again.';
  }
  final diagnostic = (error.message ?? '').toLowerCase();
    if (!web &&
        (diagnostic.contains('18002') ||
            diagnostic.contains('playintegrity') ||
            diagnostic.contains('play integrity'))) {
      return 'Google Play could not verify this app installation. For a sideloaded build, test from a Play internal-testing track; also check Google Play services and Firebase reCAPTCHA fallback setup.';
    }
    if (!web && diagnostic.contains('17499')) {
      return 'Firebase returned an internal phone-verification error. Try again later; if it repeats, check Play services, the app distribution path, and Firebase Authentication diagnostics.';
    }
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
        return web
            ? 'Firebase could not complete browser verification. Check the authorized domain and try again.'
            : 'Firebase could not complete Android app verification. Check the app registration and signing configuration.';
      case 'invalid-app-credential':
        return web
            ? 'Firebase could not verify this website. Check the Web app configuration and reCAPTCHA setup.'
            : 'Firebase rejected Android app verification. Check the registered Android app configuration and signing fingerprints.';
      case 'app-not-authorized':
        return web
            ? 'This website is not authorized for Firebase Phone Authentication. Check its registered Web app and authorized domains.'
            : 'Firebase rejected this Android app for phone verification. Check that the Firebase API key restrictions include this package and that the registered app has the current signing fingerprints.';
      case 'missing-activity-for-recaptcha':
      case 'missing-activity':
        return 'Firebase needs the Android app activity to complete its reCAPTCHA fallback. Keep the app open and retry; if it repeats, check the Android Firebase Auth integration.';
      case 'recaptcha-verification-failed':
      case 'captcha-check-failed':
        return web
            ? 'Firebase could not complete browser verification. Check the authorized domain and retry.'
            : 'Firebase reCAPTCHA fallback did not complete. Return to the app after the challenge; verify the Android SHA-1 and Firebase API key restrictions.';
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
      case 'unknown':
        if (!web && diagnostic.contains('17028')) {
          return 'Firebase rejected this Android app for phone verification. Check the registered package, signing fingerprints, and Firebase API key restrictions.';
        }
        if (!web &&
            (diagnostic.contains('17499') ||
                diagnostic.contains('error code: 39') ||
                diagnostic.contains('error code:39'))) {
          return 'Firebase returned an internal phone-verification error. Try again later; if it repeats, check Play services, the app distribution path, and Firebase Authentication diagnostics.';
        }
        return 'Firebase could not classify the phone-verification failure. Check Play Integrity or reCAPTCHA app verification and retry later.';
      case 'credential-already-in-use':
      case 'account-exists-with-different-credential':
        return 'This number is already linked to another sign-in method.';
      case 'user-disabled':
        return 'This Firebase account is disabled. Contact support.';
      case 'id-token-unavailable':
        return 'Could not obtain a Firebase verification token. Please try again.';
      case 'internal-error':
        return 'Phone verification is temporarily unavailable. Please try again in a moment.';
      default:
        final message = (error.message ?? '').toLowerCase();
        if (message.contains('sha') ||
            message.contains('cert') ||
            message.contains('app verification')) {
          final pkg = packageName ?? 'com.vpnexues.vpnexues_partner';
          final proj = firebaseProjectId ?? 'vpnexues-otp-and-img-s';
          return 'Firebase app verification failed for this build (SHA/app certificate mismatch). Add the app SHA-1 and SHA-256 for $pkg in Firebase project $proj, then reinstall the app.';
        }
        return 'Phone verification failed. Please try again.';
    }
  }

/// Logs only non-sensitive Firebase diagnostic metadata in debug builds.
/// Never include request data, credentials, tokens, or Firebase's raw message.
void logFirebasePhoneAuthFailure(Object error, {required String stage}) {
  if (!kDebugMode) return;
  final code = error is FirebaseAuthException
      ? error.code
      : error.runtimeType.toString();
  final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
  debugPrint(
    'Firebase phone auth failure: stage=$stage platform=$platform code=$code',
  );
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
    return '$generic On a phone, $host points to the phone itself; use your computer Wi-Fi IP instead.';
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
