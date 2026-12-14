import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/about_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/theme.dart';

void main() {
  testWidgets('submitting a rating posts to the app rating endpoint',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    Uri? captured;
    final client = MockClient((request) async {
      captured = request.url;
      return http.Response(
        '{"ok":true}',
        201,
        headers: {'content-type': 'application/json'},
      );
    });

    final api = ApiClient(prefs, httpClient: client)..accessToken = 'test-token';
    final state = AppState(api);

    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: AboutScreen(state: state),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('RATE THE PARTNER APP'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SUBMIT RATING'));
    await tester.pumpAndSettle();

    // The Fastify/Java API exposes the rating route as a singular resource.
    // A plural path returns 404, which is what made the button look dead.
    expect(captured, isNotNull);
    expect(captured!.path, '/v1/app-rating');
    expect(find.text('Thanks for the 5-star rating!'), findsOneWidget);
  });
}
