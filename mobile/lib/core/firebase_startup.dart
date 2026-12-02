import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_core/firebase_core.dart';

import 'firebase_web_options.dart';
import 'firebase_phone_auth.dart';

/// Startup result for Firebase initialization.
///
/// Firebase is optional at app startup: a missing/invalid client configuration
/// must never prevent password login or access to a stored partner session.
class FirebaseStartupResult {
  const FirebaseStartupResult({required this.ready, this.message});

  final bool ready;
  final String? message;
}

/// Initializes Firebase without letting configuration failures crash the app.
///
/// The injected initializer keeps this helper testable without platform
/// channels. Errors are deliberately collapsed into a safe user-facing message.
Future<FirebaseStartupResult> initializeFirebaseSafely({
  Future<void> Function()? initialize,
}) async {
  try {
    if (initialize == null && kIsWeb && !FirebaseWebOptions.isConfigured) {
      return const FirebaseStartupResult(
        ready: false,
        message:
            'Firebase Web settings are missing. Add the registered Web app API key, app ID and auth domain, then restart Flutter Web.',
      );
    }
    if (initialize != null) {
      await initialize();
    } else if (kIsWeb) {
      final options = FirebaseWebOptions.current;
      await Firebase.initializeApp(options: options!);
    } else {
      await Firebase.initializeApp();
    }
    return const FirebaseStartupResult(ready: true);
  } catch (error) {
    if (kIsWeb) {
      final message = firebasePhoneOtpMessage(error);
      return FirebaseStartupResult(ready: false, message: message);
    }
    return const FirebaseStartupResult(
      ready: false,
      message:
          'Firebase configuration is unavailable. Firebase OTP sign-in is disabled; password sign-in still works.',
    );
  }
}
