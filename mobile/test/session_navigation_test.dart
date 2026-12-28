import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/root_gate.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(
    prefs,
    vault: MemoryVault(),
    httpClient: MockClient((request) async {
      if (request.url.path == '/api/v1/orders') {
        return http.Response('[]', 200, headers: {'Content-Type': 'application/json'});
      }
      return http.Response('{}', 200, headers: {'Content-Type': 'application/json'});
    }),
  );
  api.accessToken = 'access';
  api.refreshToken = 'refresh';
  final state = AppState(api);
  state.booting = false;
  state.partner = {'id': 'a', 'fullName': 'Partner A'};
  return state;
}

void main() {
  testWidgets('ending the session closes screens pushed over the root',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = await buildState();
    final navigator = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          navigatorKey: navigator,
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: AppLocalizations.supportedLocales,
          home: RootGate(state: state),
        ),
      ),
    );
    await tester.pumpAndSettle();

    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('OLD ACCOUNT DOCS')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('OLD ACCOUNT DOCS'), findsOneWidget);

    // Simulate session expiry while the pushed screen is open.
    state.api.onSessionExpired!();
    await tester.pumpAndSettle();

    expect(find.text('OLD ACCOUNT DOCS'), findsNothing);
    expect(state.partner, isNull);
  });
}
