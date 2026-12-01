import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/root_gate.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

void main() {
  testWidgets('offline banner retries startup data and clears offline state', (
    tester,
  ) async {
    var cityCalls = 0;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(
      ApiClient(
        prefs,
        vault: MemoryVault(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/v1/cities') {
            cityCalls++;
            return http.Response(
              '[{"id":1,"name":"Test City","state":"Tamil Nadu"}]',
              200,
              headers: {'Content-Type': 'application/json'},
            );
          }
          return jsonResponse(500, {
            'error': {'code': 'SERVER', 'message': 'Unexpected'},
          });
        }),
      ),
    );
    state.booting = false;
    state.offline = true;

    // The welcome hero intentionally repeats; disable motion here so this
    // network-state test can settle deterministically.
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: RootGate(state: state),
          ),
        ),
      ),
    );

    expect(
      find.text('You are offline. Your saved session is safe.'),
      findsOneWidget,
    );
    expect(find.text('RETRY'), findsOneWidget);

    await tester.tap(find.text('RETRY'));
    await tester.pumpAndSettle();

    expect(cityCalls, 1);
    expect(state.offline, isFalse);
    expect(
      find.text('You are offline. Your saved session is safe.'),
      findsNothing,
    );
  });
}
