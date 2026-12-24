import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/about_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client)
    ..accessToken = 'test-access';
  return AppState(api);
}

void main() {
  testWidgets(
    'rating sends the authenticated request once and confirms only on success',
    (tester) async {
      final gate = Completer<void>();
      final requests = <http.Request>[];
      final state = await buildState(
        MockClient((request) async {
          requests.add(request);
          await gate.future;
          return jsonResponse(201, {
            'rating': {'id': 'r1', 'stars': 5},
          });
        }),
      );

      await tester.pumpWidget(MaterialApp(home: AboutScreen(state: state)));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('RATE THE PARTNER APP'));
      await tester.tap(find.text('RATE THE PARTNER APP'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.star_outline_rounded).last);
      await tester.pump();
      await tester.tap(find.text('SUBMIT RATING'));
      await tester.pump();
      await tester.tap(find.text('SUBMITTING…'));
      await tester.pump();

      expect(requests, hasLength(1));
      expect(requests.single.method, 'POST');
      expect(requests.single.url.path, '/api/v1/app-ratings');
      expect(requests.single.headers['Authorization'], 'Bearer test-access');
      expect(jsonDecode(requests.single.body), {
        'stars': 5,
        'appVersion': '0.1.0',
      });
      expect(
        find.textContaining('Thanks for the 5-star rating!'),
        findsNothing,
      );

      gate.complete();
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Thanks for the 5-star rating!'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a failed rating request never shows success confirmation', (
    tester,
  ) async {
    final state = await buildState(
      MockClient((request) async {
        return http.Response('', 403);
      }),
    );

    await tester.pumpWidget(MaterialApp(home: AboutScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('RATE THE PARTNER APP'));
    await tester.tap(find.text('RATE THE PARTNER APP'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.star_outline_rounded).last);
    await tester.pump();
    await tester.tap(find.text('SUBMIT RATING'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Thanks for the'), findsNothing);
    expect(find.text('SUBMIT RATING'), findsOneWidget);
  });
}
