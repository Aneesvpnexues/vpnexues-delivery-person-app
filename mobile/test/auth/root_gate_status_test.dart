import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/token_vault.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/home_shell.dart';
import 'package:vpnexues_partner/screens/root_gate.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'fakes.dart';

Future<AppState> buildState() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(
    ApiClient(
      prefs,
      vault: MemoryVault(),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/v1/cities')) {
          return http.Response(
            '[]',
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }
        return jsonResponse(200, {'documents': []});
      }),
    ),
  );
  state.booting = false;
  return state;
}

Future<void> pumpGate(WidgetTester tester, AppState state) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: RootGate(state: state),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('unauthenticated partner sees the old welcome screen', (
    tester,
  ) async {
    final state = await buildState();

    await pumpGate(tester, state);

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('VP NEXUES'), findsOneWidget);
    expect(find.text('Delivery partner app'), findsOneWidget);
    expect(find.text('GET STARTED'), findsOneWidget);
    expect(find.text('I ALREADY HAVE AN ACCOUNT'), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline cached identity stays on the welcome screen', (
    tester,
  ) async {
    final state = await buildState();
    state.offline = true;
    state.cachedPartner = const CachedPartnerProfile(
      partnerId: 'partner-cache',
      fullName: 'Cached Partner',
    );

    await pumpGate(tester, state);

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.textContaining('Cached Partner'), findsNothing);
    expect(find.byType(HomeShell), findsNothing);
  });

  testWidgets('logged-in partner reaches the dashboard', (tester) async {
    final state = await buildState();
    state.partner = {
      'id': 'partner-active',
      'fullName': 'Test Partner',
      'status': 'active',
      'kycStatus': 'verified',
    };

    await pumpGate(tester, state);

    expect(find.byType(HomeShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('old root gate opens the dashboard regardless of KYC status', (
    tester,
  ) async {
    final state = await buildState();
    state.partner = {
      'id': 'partner-onboarding',
      'fullName': 'Test Partner',
      'status': 'onboarding',
      'kycStatus': 'not_started',
    };

    await pumpGate(tester, state);

    expect(find.byType(HomeShell), findsOneWidget);
  });

  testWidgets('dashboard navigation fits a compact viewport without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await buildState();
    state.partner = {
      'id': 'partner-small-screen',
      'fullName': 'Test Partner',
      'status': 'active',
      'kycStatus': 'verified',
    };

    await pumpGate(tester, state);
    expect(find.byType(HomeShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
