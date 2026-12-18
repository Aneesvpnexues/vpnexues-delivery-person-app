import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/settings_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client)
    ..accessToken = 'test-access';
  return AppState(api)..settings = {'language': 'en', 'voiceNavigation': false};
}

void main() {
  testWidgets(
    'opening Language does not persist changes and all language labels are consistent',
    (tester) async {
      final requests = <http.Request>[];
      final state = await buildState(
        MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({'voiceNavigation': false}),
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }),
      );

      await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
      await tester.pumpAndSettle();

      expect(requests, hasLength(1));
      expect(requests.single.method, 'GET');
      expect(requests.single.url.path, '/api/v1/me/settings');
      expect(find.text('English'), findsNWidgets(2));
      expect(find.text('தமிழ்'), findsOneWidget);
      expect(find.text('Tamil'), findsOneWidget);
      expect(find.text('हिन्दी'), findsOneWidget);
      expect(find.text('Hindi'), findsOneWidget);
      expect(find.text('മലയാളം'), findsOneWidget);
      expect(find.text('Malayalam'), findsOneWidget);
      expect(state.locale.languageCode, 'en');
      expect(state.settings['language'], 'en');
    },
  );
}
