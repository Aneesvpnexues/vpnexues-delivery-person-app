import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/format.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/login_screen.dart';
import 'package:vpnexues_partner/screens/personal_info_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/theme.dart';

void main() {
  test('money formats paise as rupees', () {
    expect(money(25000), '\u20B9250');
    expect(money(8300), '\u20B983');
    expect(money(1234), '\u20B912.34');
  });

  test('status labels are human friendly', () {
    expect(statusLabel('at_pickup'), 'At pickup');
    expect(statusLabel('in_review'), 'In review');
    expect(statusLabel('something_new'), 'something new');
  });

  test('initials take first and last name', () {
    expect(initials('Demo Partner'), 'DP');
    expect(initials('Anees'), 'A');
  });

  testWidgets('login screen renders', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(
      ApiClient(
        prefs,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      ),
    );

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: LoginScreen(state: state),
    ));

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('LOG IN'), findsOneWidget);

    await tester.tap(find.text('One-time code'));
    await tester.pumpAndSettle();

    expect(find.text('SEND CODE'), findsOneWidget);
    expect(find.text('Mobile number'), findsWidgets);
  });

  testWidgets('personal info falls back to the saved sign-in mobile number', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      prefs,
      httpClient: MockClient((_) async => http.Response('[]', 200)),
    );
    await api.saveLoginPhone('+919876543210');
    final state = AppState(api)..partner = <String, dynamic>{};

    await tester.pumpWidget(
      MaterialApp(home: PersonalInfoScreen(state: state)),
    );
    await tester.pump();

    expect(find.text('+91 98765 43210'), findsOneWidget);
  });
}
