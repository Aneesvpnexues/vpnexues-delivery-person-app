import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Firebase Web settings for the registered "VPNexues Web" app in the
/// `vpnexues-otp-and-img-s` Firebase project.
///
/// The defaults below match the Web app config downloaded from Firebase
/// Console, so `flutter run -d chrome` / `flutter build web` work out of the
/// box. Any value can still be overridden at build time with `--dart-define`.
class FirebaseWebOptions {
  static const _apiKeyOverride = String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const _appIdOverride = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const _authDomainOverride = String.fromEnvironment(
    'FIREBASE_WEB_AUTH_DOMAIN',
  );

  // Registered Web app: "VPNexues Web"
  // (1:850952355071:web:eeb2e4d588a2093290e0ca)
  static const _defaultApiKey = 'AIzaSyB5wnmAMPQwKPX4dljIsooGOC1BOVSasX8';
  static const _defaultAppId =
      '1:850952355071:web:eeb2e4d588a2093290e0ca';
  static const _defaultAuthDomain = 'vpnexues-otp-and-img-s.firebaseapp.com';

  static const _apiKey = _apiKeyOverride != ''
      ? _apiKeyOverride
      : _defaultApiKey;
  static const _appId = _appIdOverride != '' ? _appIdOverride : _defaultAppId;
  static const _authDomain = _authDomainOverride != ''
      ? _authDomainOverride
      : _defaultAuthDomain;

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

/// Ensures the default Firebase app is initialized before any Firebase Auth
/// call. On Web the explicit [FirebaseOptions] are mandatory; calling
/// `Firebase.initializeApp()` without options throws the
/// "FirebaseOptions cannot be null when creating the default app" assertion.
Future<void> ensureFirebaseAppInitialized() async {
  if (!kIsWeb) {
    await Firebase.initializeApp();
    return;
  }
  final options = FirebaseWebOptions.current;
  if (options == null) {
    throw StateError(
      'Firebase Web settings are missing. Add the registered Web app API key, '
      'app ID and auth domain, then restart Flutter Web.',
    );
  }
  await Firebase.initializeApp(options: options);
}
