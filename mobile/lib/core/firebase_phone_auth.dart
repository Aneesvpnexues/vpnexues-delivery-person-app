
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

class FirebasePhoneOtpResult {
  const FirebasePhoneOtpResult({
    required this.idToken,
    required this.phoneNumber,
  });

  final String idToken;
  final String phoneNumber;

  bool get isComplete => idToken.isNotEmpty && phoneNumber.isNotEmpty;
}

abstract class PhoneOtpService {
  Future<void> sendCode({
    required String phoneNumber,
    int? resendToken,
    required void Function(String verificationId, int? resendToken)
        onCodeSent,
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

class FirebasePhoneOtpService implements PhoneOtpService {
  FirebasePhoneOtpService({FirebaseAuth? auth})
      : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  bool _autoSignInStarted = false;

  @override
  bool get isSignedIn => _auth.currentUser != null;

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
    _autoSignInStarted = false;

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
          } catch (error) {
            onError(firebasePhoneOtpMessage(error));
          }
        }());
      },
      verificationFailed: (error) {
        onError(firebasePhoneOtpMessage(error));
      },
      codeSent: (verificationId, token) {
        onCodeSent(verificationId, token);
      },
      codeAutoRetrievalTimeout: (verificationId) {
        onTimeout?.call(verificationId);
      },
    );
  }

  @override
  Future<FirebasePhoneOtpResult> verifyCode(
    String verificationId,
    String smsCode,
  ) async {
    if (verificationId.trim().isEmpty) {
      throw ArgumentError('Firebase verification ID is missing.');
    }

    if (!RegExp(r'^\d{6}$').hasMatch(smsCode.trim())) {
      throw ArgumentError('Enter the 6-digit verification code.');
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
        message: 'Firebase sign-in did not return a user.',
      );
    }

    final idToken = await user.getIdToken(true);

    if (idToken == null || idToken.isEmpty) {
      throw FirebaseAuthException(
        code: 'id-token-unavailable',
        message: 'Firebase did not return an ID token.',
      );
    }

    final phoneNumber = user.phoneNumber;

    if (phoneNumber == null || phoneNumber.isEmpty) {
      throw FirebaseAuthException(
        code: 'phone-number-unavailable',
        message: 'Firebase did not return the verified phone number.',
      );
    }

    return FirebasePhoneOtpResult(
      idToken: idToken,
      phoneNumber: normalizeFirebasePhoneNumber(phoneNumber),
    );
  }

  @override
  Future<void> signOut() => _auth.signOut();
}

String normalizeFirebasePhoneNumber(String input) {
  final raw = input.trim();

  if (!raw.startsWith('+')) {
    throw const FormatException(
      'Phone number must include the selected country calling code.',
    );
  }

  final phone = '+${raw.substring(1).replaceAll(RegExp(r'\D'), '')}';

  if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone)) {
    throw const FormatException(
      'Enter a valid international mobile number.',
    );
  }

  return phone;
}

String firebasePhoneOtpMessage(Object error) {
  if (error is FormatException || error is ArgumentError) {
    return error.toString().replaceFirst('FormatException: ', '');
  }

  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-phone-number':
        return 'Enter a valid mobile number with country code.';
      case 'operation-not-allowed':
        return 'Phone sign-in is not enabled in Firebase Console.';
      case 'network-request-failed':
        return 'Check your internet connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait before trying again.';
      case 'quota-exceeded':
        return 'Firebase SMS quota is exhausted. Please try again later.';
      case 'invalid-verification-code':
      case 'code-expired':
      case 'session-expired':
        return 'That code is invalid or expired. Request a new one.';
      case 'credential-already-in-use':
      case 'account-exists-with-different-credential':
        return 'This number is already linked to another sign-in method.';
      case 'user-disabled':
        return 'This Firebase account is disabled. Contact support.';
      case 'app-not-authorized':
      case 'invalid-app-credential':
        return 'This app is not authorized for Firebase Phone Authentication.';
      case 'id-token-unavailable':
        return 'Could not obtain a Firebase ID token. Please try again.';
      default:
        return 'Firebase phone verification failed. Please try again.';
    }
  }

  return 'Firebase phone verification failed. Please try again.';
}
