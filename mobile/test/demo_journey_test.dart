import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/delivered_screen.dart';
import 'package:vpnexues_partner/screens/handover_screen.dart';
import 'package:vpnexues_partner/screens/order_detail_screen.dart';
import 'package:vpnexues_partner/screens/pickup_qr_screen.dart';
import 'package:vpnexues_partner/screens/trip_screen.dart';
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

Future<void> pumpScreen(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'unexpected overflow or error');
}

void main() {
  testWidgets('demo order completes the full pickup and delivery journey', (
    tester,
  ) async {
    final state = await buildState();
    final demo = state.createLocalDemoOrder();
    final id = demo['id'] as String;

    await pumpScreen(
      tester,
      OrderDetailScreen(state: state, orderId: id, demoOrder: demo),
    );

    await tester.tap(find.text('ACCEPT ORDER'));
    await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'unexpected overflow or error');
    expect(find.text('SCAN PICKUP QR'), findsOneWidget);
    expect(
      state.demoOrders.firstWhere((o) => o['id'] == id)['status'],
      'accepted',
    );

    await tester.tap(find.text('SCAN PICKUP QR'));
    await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'unexpected overflow or error');
    expect(find.byType(PickupQrScreen), findsOneWidget);
    expect(find.text('SCAN 2 MORE CRATES'), findsOneWidget);

    await tester.tap(find.text('SCAN 2 MORE CRATES'));
    await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'unexpected overflow or error');
    expect(
      (state.demoOrders.firstWhere((o) => o['id'] == id)['crates'] as List)
          .where((c) => c['scanned'] == true)
          .length,
      1,
    );

    await tester.tap(find.text('SCAN 1 MORE CRATE'));
    await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'unexpected overflow or error');
    expect(find.text('CONFIRM PICKUP & START TRIP'), findsOneWidget);

    await tester.tap(find.text('CONFIRM PICKUP & START TRIP'));
    await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'unexpected overflow or error');
    expect(find.byType(TripScreen), findsOneWidget);
    expect(
      state.demoOrders.firstWhere((o) => o['id'] == id)['status'],
      'picked_up',
    );

    await tester.tap(find.byIcon(LucideIcons.arrowRight));
    await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'unexpected overflow or error');
    expect(find.byType(HandOverScreen), findsOneWidget);
    expect(
      state.demoOrders.firstWhere((o) => o['id'] == id)['status'],
      'arrived',
    );

    const code = '7391';
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    for (var i = 0; i < 4; i++) {
      await tester.enterText(fields.at(i), code[i]);
      await tester.pump();
    }
    await tester.ensureVisible(find.text('CONFIRM DELIVERY'));
    await tester.tap(find.text('CONFIRM DELIVERY'));
    await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'unexpected overflow or error');

    expect(find.byType(DeliveredScreen), findsOneWidget);
    final completed = state.demoOrders.firstWhere((o) => o['id'] == id);
    expect(completed['status'], 'delivered');
    expect(completed['earningPaise'], 8500);
    expect(state.demoDeliveredOrdersFor('today').length, 1);
  });

  testWidgets('reopening a demo pickup keeps already scanned crates', (
    tester,
  ) async {
    final state = await buildState();
    final demo = state.createLocalDemoOrder();
    final updated = Map<String, dynamic>.from(demo)
      ..['status'] = 'accepted'
      ..['crates'] = [
        {...(demo['crates'] as List).first, 'scanned': true},
        {...(demo['crates'] as List).last, 'scanned': false},
      ];
    state.upsertDemoOrder(updated);

    await pumpScreen(
      tester,
      PickupQrScreen(state: state, orderId: updated['id'] as String, demoOrder: updated),
    );

    expect(find.text('SCAN 1 MORE CRATE'), findsOneWidget);
    expect(find.textContaining('verified'), findsWidgets);
  });
}
