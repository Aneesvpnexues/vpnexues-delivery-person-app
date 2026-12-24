import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/main.dart';
import 'package:vpnexues_partner/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'local demo boots without credentials and blocks sensitive writes',
    () async {
      SharedPreferences.setMockInitialValues({
        'vpnexues.localSettings': '{"language":"ta"}',
      });
      final prefs = await SharedPreferences.getInstance();
      final api = ApiClient.localDemo(prefs);
      final state = AppState(api);
      await state.boot();
      expect(state.loggedIn, isTrue);
      expect(api.accessToken, isNull);
      expect(api.refreshToken, isNull);
      expect(state.name, 'Alex Morgan');
      expect(state.locale.languageCode, 'en');
      expect(await api.get('/v1/payout-methods'), isNotEmpty);

      for (final path in [
        '/v1/auth/login',
        '/v1/auth/login/firebase',
        '/v1/sos',
        '/v1/payouts/instant',
        '/v1/payout-methods',
        '/v1/emergency-contacts',
      ]) {
        await expectLater(
          api.post(path),
          throwsA(
            isA<ApiException>().having(
              (e) => e.code,
              'code',
              'LOCAL_DEMO_BLOCKED',
            ),
          ),
        );
      }
      await expectLater(
        api.delete('/v1/payout-methods/local-bank'),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        api.upload('https://storage.example/file', Uint8List(1), 'image/jpeg'),
        throwsA(isA<ApiException>()),
      );

      await state.saveSettings({'voiceNavigation': true});
      expect((await api.get('/v1/me/settings'))['voiceNavigation'], isTrue);
      expect(prefs.getString('vpnexues.localSettings'), '{"language":"ta"}');
      await state.toggleOnline(false);
      expect(state.online, isFalse);
      await state.logout();
      expect(state.loggedIn, isFalse);
      state.startLocalDemo();
      expect(state.loggedIn, isTrue);
      state.dispose();
    },
  );

  testWidgets('local session opens the authenticated home', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiClient.localDemo(await SharedPreferences.getInstance());
    final state = AppState(api);
    await state.boot();
    await tester.pumpWidget(PartnerApp(state: state));
    await tester.pump();
    expect(find.textContaining('Alex'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
}
