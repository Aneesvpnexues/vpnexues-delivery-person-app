import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/login_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(
    ApiClient(
      prefs,
      vault: MemoryVault(),
      httpClient: MockClient((_) async => http.Response('', 500)),
    ),
  );
}

void main() {
  testWidgets('login mobile prefix and number use matching typography', (
    tester,
  ) async {
    final state = await buildState();
    await tester.pumpWidget(MaterialApp(home: LoginScreen(state: state)));

    final prefix = tester.widget<Text>(find.text('+91').first);
    final field = tester.widget<TextField>(find.byType(TextField).first);

    expect(prefix.style?.fontSize, 16);
    expect(prefix.style?.fontWeight, FontWeight.w600);
    expect(prefix.style?.height, 1.2);
    expect(field.style?.fontSize, 16);
    expect(field.style?.fontWeight, FontWeight.w600);
  });

  for (final size in const [Size(360, 800), Size(390, 844), Size(412, 915)]) {
    testWidgets(
      'login mobile field fits at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final state = await buildState();
        await tester.pumpWidget(MaterialApp(home: LoginScreen(state: state)));
        await tester.pumpAndSettle();

        expect(find.text('+91'), findsOneWidget);
        expect(find.byType(TextField), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
