import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/signup_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(
    ApiClient(prefs, vault: MemoryVault(), httpClient: client),
  );
  state.cities = [
    {'id': 7, 'name': 'Chennai', 'state': 'Tamil Nadu', 'countryCode': 'IN'},
  ];
  return state;
}

Future<void> pumpDismissedToast(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('signup defers initial city loading until after first frame', (
    tester,
  ) async {
    var cityRequests = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/cities')) {
          cityRequests++;
          return http.Response(
            '[{"id":9,"name":"Colombo","state":"Western","countryCode":"LK"}]',
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }
        return http.Response('', 404);
      }),
    );
    state.cities.clear();

    await tester.pumpWidget(MaterialApp(home: SignupScreen(state: state)));
    expect(tester.takeException(), isNull);

    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(cityRequests, 1);
    expect(state.cities.single['name'], 'Colombo');
    expect(state.citiesLoading, isFalse);
  });

  testWidgets('signup validates name, mobile and city before sending OTP', (
    tester,
  ) async {
    final state = await buildState(
      MockClient(
        (_) async => throw StateError('Invalid signup must not call the API'),
      ),
    );

    await tester.pumpWidget(MaterialApp(home: SignupScreen(state: state)));

    await tester.enterText(find.byType(TextField).at(0), 'A');
    await tester.enterText(find.byType(TextField).at(1), '9876543210');
    await tester.tap(find.text('SEND OTP'));
    await pumpDismissedToast(tester);
    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.byType(SignupScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));

    await tester.enterText(find.byType(TextField).at(0), 'Test Partner');
    await tester.enterText(find.byType(TextField).at(1), '123');
    await tester.tap(find.text('SEND OTP'));
    await pumpDismissedToast(tester);
    expect(
      find.text('Enter a valid international mobile number'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 4));

    await tester.enterText(find.byType(TextField).at(1), '9876543210');
    await tester.tap(find.text('SEND OTP'));
    await pumpDismissedToast(tester);
    expect(find.text('Enter or choose your city'), findsOneWidget);
    expect(find.byType(SignupScreen), findsOneWidget);
  });

  testWidgets('mobile validation error matches helper text without country code', (
    tester,
  ) async {
    final state = await buildState(
      MockClient(
        (_) async => throw StateError('Invalid signup must not call the API'),
      ),
    );

    await tester.pumpWidget(MaterialApp(home: SignupScreen(state: state)));

    await tester.enterText(find.byType(TextField).at(0), 'Test Partner');
    await tester.enterText(find.byType(TextField).at(1), '07148');
    await tester.tap(find.text('SEND OTP'));
    await pumpDismissedToast(tester);

    expect(
      find.text('Include your number without the country code.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Enter a valid mobile number (6–13 digits, without the country code).',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Enter a valid mobile number with 8–15 digits including the country code.',
      ),
      findsNothing,
    );
  });
}
