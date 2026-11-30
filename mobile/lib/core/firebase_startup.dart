import 'package:firebase_core/firebase_core.dart';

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
    await (initialize ?? () async {
      await Firebase.initializeApp();
    })();
    return const FirebaseStartupResult(ready: true);
  } catch (_) {
    return const FirebaseStartupResult(
      ready: false,
      message:
          'Firebase configuration is unavailable. Firebase OTP sign-in is disabled; password sign-in still works.',
    );
  }
}
