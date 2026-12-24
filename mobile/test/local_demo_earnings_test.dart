import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/money_tab.dart';
import 'package:vpnexues_partner/state/app_state.dart';

int _istHour(DateTime at) =>
    at.toUtc().add(const Duration(hours: 5, minutes: 30)).hour;

Future<AppState> _localDemoState() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient.localDemo(prefs))..boot();
}

Future<void> _pumpMoneyTab(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MoneyTab(state: state, onOpenTab: (_) {}),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _completeLocalOrder(ApiClient api, String orderId) async {
  await api.post('/v1/orders/$orderId/accept');
  final order = await api.get('/v1/orders/$orderId') as Map;
  final crates = (order['crates'] as List).cast<Map>();
  for (final crate in crates) {
    final scan = await api.post(
      '/v1/orders/$orderId/crates/scan',
      body: {'qrCode': crate['qrCode']},
    ) as Map;
    expect(scan['crate']['position'], crate['position']);
  }
  await api.post('/v1/orders/$orderId/pickup');
  await api.post('/v1/orders/$orderId/arrive');
  final delivered = await api.post(
    '/v1/orders/$orderId/deliver',
    body: {'code': '7391'},
  );
  expect((delivered as Map)['status'], 'delivered');
  expect(delivered['earnedPaise'], 8500);
}

void main() {
  test(
    'local demo earnings are computed from the ledger, not hardcoded',
    () async {
      final state = await _localDemoState();
      final summary = await state.refreshEarnings(range: 'today', force: true);
      expect(summary, isNotNull);
      expect(summary!['netPaise'], 7200);
      expect(summary['basePaise'], 4500);
      expect(summary['distancePaise'], 2000);
      expect(summary['extrasPaise'], 700);
      expect(summary['deliveries'], 1);
      expect(summary['availableBalancePaise'], 7200);
      final byHour = (summary['byHour'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final expectedHour = _istHour(
        DateTime.now().subtract(const Duration(hours: 2)),
      );
      expect(
        byHour.firstWhere((e) => e['hour'] == expectedHour)['paise'],
        7200,
      );
      state.dispose();
    },
  );

  test(
    'completing a local demo order credits the ledger and updates byHour and breakdown',
    () async {
      final state = await _localDemoState();
      final before = await state.refreshEarnings(range: 'today', force: true);
      final beforeHourCount =
          (before!['byHour'] as List).cast<Map>().length;

      await _completeLocalOrder(state.api, 'local-order-1');
      await state.refreshAllEarnings(force: true);
      final summary = state.earningsFor('today')!;
      expect(summary['netPaise'], 15700);
      expect(summary['basePaise'], 10500);
      expect(summary['distancePaise'], 4500);
      expect(summary['extrasPaise'], 700);
      expect(summary['deliveries'], 2);
      expect(summary['availableBalancePaise'], 15700);

      final byHour = (summary['byHour'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final nowHour = _istHour(DateTime.now());
      expect(byHour.firstWhere((e) => e['hour'] == nowHour)['paise'], 8500);
      expect(
        byHour.fold<int>(0, (sum, e) => sum + (e['paise'] as int)),
        15700,
      );
      expect(byHour.length, greaterThanOrEqualTo(beforeHourCount));

      final txns = await state.api.get('/v1/transactions') as Map;
      final items = (txns['items'] as List).cast<Map>();
      expect(
        items
            .where((t) => t['orderId'] == 'local-order-1')
            .map((t) => t['type'])
            .toSet(),
        {'delivery_base', 'delivery_distance'},
      );
      state.dispose();
    },
  );

  testWidgets(
    'Earnings screen Today by hour and Every rupee explained update after a local demo delivery',
    (tester) async {
      final state = await _localDemoState();
      await _pumpMoneyTab(tester, state);

      expect(find.text('Today by hour'), findsOneWidget);
      expect(find.text('Every rupee, explained'), findsOneWidget);
      expect(find.text('₹72'), findsNWidgets(2));
      expect(find.text('₹45'), findsOneWidget);
      expect(find.text('₹20'), findsOneWidget);
      expect(find.text('₹7'), findsOneWidget);

      final barHeightsBefore = tester
          .widgetList<Positioned>(
            find.ancestor(
              of: find.byType(Container),
              matching: find.byType(Positioned),
            ),
          )
          .map((p) => p.height)
          .toList();

      await _completeLocalOrder(state.api, 'local-order-1');
      await state.refreshAllEarnings(force: true);
      await tester.pumpAndSettle();

      expect(find.text('₹157'), findsNWidgets(2));
      expect(find.text('₹105'), findsOneWidget);
      expect(find.text('₹45'), findsOneWidget);
      expect(find.text('₹7'), findsOneWidget);

      final barHeightsAfter = tester
          .widgetList<Positioned>(
            find.ancestor(
              of: find.byType(Container),
              matching: find.byType(Positioned),
            ),
          )
          .map((p) => p.height)
          .toList();
      expect(barHeightsAfter, isNot(equals(barHeightsBefore)));

      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
}
