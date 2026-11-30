import 'package:flutter_test/flutter_test.dart';

import 'package:vpnexues_partner/core/firebase_startup.dart';

void main() {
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
    expect(result.message, contains('Firebase configuration is unavailable'));
    expect(result.message, contains('password sign-in still works'));
    expect(result.message, isNot(contains('google-services.json')));
  });
}
