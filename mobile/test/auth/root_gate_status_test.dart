import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/token_vault.dart';
import 'package:vpnexues_partner/screens/docs_screen.dart';
import 'package:vpnexues_partner/screens/home_shell.dart';
import 'package:vpnexues_partner/screens/personal_info_screen.dart';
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
      httpClient: MockClient((_) async => jsonResponse(200, {'documents': []})),
    ),
  );
  state.booting = false;
  return state;
}

Future<void> pumpGate(WidgetTester tester, AppState state) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: RootGate(state: state),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('unauthenticated partner sees the redesigned welcome screen', (
    tester,
  ) async {
    final state = await buildState();

    await pumpGate(tester, state);

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('DELIVERY PARTNER'), findsOneWidget);
    expect(find.byKey(const Key('welcome-get-started')), findsOneWidget);
    expect(find.byKey(const Key('welcome-sign-in')), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'offline cached identity is informational and cannot open dashboard',
    (tester) async {
      final state = await buildState();
      state.offline = true;
      state.cachedPartner = const CachedPartnerProfile(
        partnerId: 'partner-cache',
        fullName: 'Cached Partner',
      );

      await pumpGate(tester, state);

      expect(find.byKey(const Key('offline-profile-cache')), findsOneWidget);
      expect(find.textContaining('Cached Partner'), findsOneWidget);
      expect(find.byType(HomeShell), findsNothing);
    },
  );

  testWidgets('onboarding shows profile and document continuation', (
    tester,
  ) async {
    final state = await buildState();
    state.partner = {
      'id': 'partner-onboarding',
      'status': 'onboarding',
      'kycStatus': 'not_started',
    };

    await pumpGate(tester, state);
    expect(find.text('Complete your verification'), findsOneWidget);
    expect(find.text('Complete personal information'), findsOneWidget);
    expect(find.text('Continue verification'), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);

    await tester.tap(find.text('Complete personal information'));
    await tester.pumpAndSettle();
    expect(find.byType(PersonalInfoScreen), findsOneWidget);
  });

  testWidgets('KYC in review shows pending approval and no dashboard', (
    tester,
  ) async {
    final state = await buildState();
    state.partner = {
      'id': 'partner-review',
      'status': 'onboarding',
      'kycStatus': 'in_review',
    };

    await pumpGate(tester, state);
    expect(find.text('Application under review'), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
  });

  testWidgets('suspended partner sees restricted status', (tester) async {
    final state = await buildState();
    state.partner = {
      'id': 'partner-suspended',
      'status': 'suspended',
      'kycStatus': 'verified',
    };

    await pumpGate(tester, state);
    expect(find.text('Account unavailable'), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
  });

  testWidgets('active and KYC verified partner reaches dashboard', (
    tester,
  ) async {
    final state = await buildState();
    state.partner = {
      'id': 'partner-active',
      'status': 'active',
      'kycStatus': 'verified',
    };

    await pumpGate(tester, state);
    expect(find.byType(HomeShell), findsOneWidget);
    expect(tester.takeException(), isNull);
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
      'status': 'active',
      'kycStatus': 'verified',
    };

    await pumpGate(tester, state);
    expect(find.byType(HomeShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('active partner with incomplete KYC stays out of dashboard', (
    tester,
  ) async {
    final state = await buildState();
    state.partner = {
      'id': 'partner-active-unverified',
      'status': 'active',
      'kycStatus': 'not_started',
    };

    await pumpGate(tester, state);
    expect(find.text('Complete your verification'), findsOneWidget);
    expect(find.byType(DocsScreen), findsNothing);
    expect(find.byType(HomeShell), findsNothing);
  });
}
