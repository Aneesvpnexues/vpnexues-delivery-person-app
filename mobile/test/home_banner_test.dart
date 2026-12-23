import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/home_tab.dart';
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

Future<void> pumpHome(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeTab(state: state, onOpenTab: (_) {}),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'dashboard banner shows the trial order hub and crate count and updates on accept',
    (tester) async {
      final state = await buildState();
      final demo = state.createLocalDemoOrder();

      await pumpHome(tester, state);

      // The trial order is visible on the dashboard even before opening
      // the Orders tab.
      expect(find.text('Demo Hub'), findsOneWidget);
      expect(find.text('2 crates'), findsOneWidget);

      // Accepting the order (as the order screen does) must update the
      // banner immediately, without a manual refresh.
      final accepted = Map<String, dynamic>.from(demo)
        ..['status'] = 'accepted';
      state.upsertDemoOrder(accepted);
      await tester.pumpAndSettle();

      expect(find.text('Demo Hub'), findsOneWidget);
      expect(find.text('2 crates'), findsOneWidget);

      // The same banner follows later edits to the order (for example a
      // different hub or crate count coming from the order screen).
      final updated = Map<String, dynamic>.from(accepted)
        ..['hubName'] = 'Anna Nagar Hub'
        ..['crateCount'] = 3;
      state.upsertDemoOrder(updated);
      await tester.pumpAndSettle();

      expect(find.text('Anna Nagar Hub'), findsOneWidget);
      expect(find.text('3 crates'), findsOneWidget);
    },
  );

  testWidgets('dashboard banner falls back to crate list when count is missing',
      (tester) async {
    final state = await buildState();
    final demo = state.createLocalDemoOrder();
    final withoutCount = Map<String, dynamic>.from(demo)
      ..remove('crateCount')
      ..remove('hubName')
      ..['status'] = 'accepted';
    state.upsertDemoOrder(withoutCount);

    await pumpHome(tester, state);

    expect(find.text(demo['pickup']['name'] as String), findsOneWidget);
    expect(find.text('2 crates'), findsOneWidget);
  });
}
