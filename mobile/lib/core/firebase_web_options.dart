import 'package:firebase_core/firebase_core.dart';

/// Firebase Web settings for the registered "VPNexues Web" app.
///
/// Firebase Web client config is public (it ships in every web bundle), so the
/// registered Web app values are used as defaults. They can still be overridden
/// at build/run time with `--dart-define`, for example to point at another
/// Firebase project. The Web app ID must come from a registered Web app in
/// Firebase Console; Android's app ID cannot be reused here.
class FirebaseWebOptions {
  static const _defaultApiKey = 'AIzaSyB5wnmAMPQwKPX4dljIsooGOC1BOVSasX8';
  static const _defaultAppId = '1:850952355071:web:eeb2e4d588a2093290e0ca';
  static const _defaultAuthDomain = 'vpnexues-otp-and-img-s.firebaseapp.com';

  static const _apiKey = String.fromEnvironment(
    'FIREBASE_WEB_API_KEY',
    defaultValue: _defaultApiKey,
  );
  static const _appId = String.fromEnvironment(
    'FIREBASE_WEB_APP_ID',
    defaultValue: _defaultAppId,
  );
  static const _authDomain = String.fromEnvironment(
    'FIREBASE_WEB_AUTH_DOMAIN',
    defaultValue: _defaultAuthDomain,
  );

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
