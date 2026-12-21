import 'package:flutter_test/flutter_test.dart';

import 'package:vpnexues_partner/core/firebase_startup.dart';
import 'package:vpnexues_partner/core/firebase_web_options.dart';

void main() {
  test('Web Firebase options are preconfigured for the VPNexues Web app', () {
    expect(FirebaseWebOptions.isConfigured, isTrue);
    final options = FirebaseWebOptions.current;
    expect(options, isNotNull);
    expect(options!.appId, '1:850952355071:web:eeb2e4d588a2093290e0ca');
    expect(options.authDomain, 'vpnexues-otp-and-img-s.firebaseapp.com');
    expect(options.projectId, 'vpnexues-otp-and-img-s');
  });

  test('successful Firebase initialization reports ready', () async {
    var calls = 0;
    final result = await initializeFirebaseSafely(
      initialize: () async {
        calls++;
      },
    );

    expect(calls, 1);
    expect(result.ready, isTrue);
    expect(result.message, isNull);
  });

  test('missing Firebase configuration does not crash startup', () async {
    final result = await initializeFirebaseSafely(
      initialize: () async {
        throw StateError('google-services.json is missing');
      },
    );

    expect(result.ready, isFalse);
    expect(result.message, contains('Phone verification is unavailable'));
    expect(result.message, contains('try again later'));
    expect(result.message, isNot(contains('google-services.json')));
  });
}
