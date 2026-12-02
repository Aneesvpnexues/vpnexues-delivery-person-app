import 'package:firebase_core/firebase_core.dart';

/// Compile-time Firebase Web settings supplied with `--dart-define`.
///
/// The Web app ID must come from a registered Web app in Firebase Console;
/// Android's app ID cannot be reused here.
class FirebaseWebOptions {
  static const _apiKey = String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const _authDomain = String.fromEnvironment('FIREBASE_WEB_AUTH_DOMAIN');

  static const projectId = 'vpnexues-otp-and-img-s';
  static const messagingSenderId = '850952355071';
  static const storageBucket = 'vpnexues-otp-and-img-s.firebasestorage.app';

  static bool get isConfigured =>
      _apiKey.isNotEmpty && _appId.isNotEmpty && _authDomain.isNotEmpty;

  static FirebaseOptions? get current {
    if (!isConfigured) return null;
    return const FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      authDomain: _authDomain,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
      storageBucket: storageBucket,
    );
  }
}
