import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/delivered_screen.dart';
import 'package:vpnexues_partner/screens/handover_screen.dart';
import 'package:vpnexues_partner/screens/money_tab.dart';
import 'package:vpnexues_partner/screens/orders_tab.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

Future<AppState> _makeState(
  Future<http.Response> Function(http.Request) handler,
) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs, vault: MemoryVault(), httpClient: MockClient(handler)))
    ..partner = {'id': 'test-partner', 'isOnline': true, 'kycStatus': 'verified'};
}

Future<void> _pump(
  WidgetTester tester,
  Widget home,
) async {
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
}

DateTime _istDate(DateTime at) {
  final ist = at.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime(ist.year, ist.month, ist.day);
}

void main() {
  test('demo completed orders use IST day boundaries for today and yesterday', () async {
    final state = await _makeState((_) async => _json({}, 500));
    final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final todayNoonIst = DateTime.utc(nowIst.year, nowIst.month, nowIst.day, 12)
        .subtract(const Duration(hours: 5, minutes: 30));
    final yesterdayNoonIst = todayNoonIst.subtract(const Duration(days: 1));

    state.upsertDemoOrder({
      'id': 'demo-yesterday',
      'status': 'delivered',
      'payBasePaise': 6000,
      'deliveredAt': yesterdayNoonIst.toIso8601String(),
    });
    state.upsertDemoOrder({
      'id': 'demo-today',
      'status': 'delivered',
      'payBasePaise': 6000,
      'deliveredAt': todayNoonIst.toIso8601String(),
    });

    expect(
      state.demoDeliveredOrdersFor('today').map((o) => o['id']).toList(),
      ['demo-today'],
    );
    expect(
      state.demoDeliveredOrdersFor('yesterday').map((o) => o['id']).toList(),
      ['demo-yesterday'],
    );
    expect(state.demoDeliveredOrdersFor('all').length, 2);
    state.dispose();
  });

  testWidgets('Earnings Yesterday period loads its own summary and graph', (
    tester,
  ) async {
    final ranges = <String>[];
    final state = await _makeState((request) async {
      if (request.url.path.endsWith('/v1/earnings/summary')) {
        final range = request.url.queryParameters['range'] ?? 'today';
        ranges.add(range);
        return _json({
          'range': range,
          'netPaise': range == 'yesterday' ? 12000 : 5000,
          'basePaise': range == 'yesterday' ? 9000 : 4000,
          'distancePaise': range == 'yesterday' ? 2000 : 1000,
          'extrasPaise': range == 'yesterday' ? 1000 : 0,
          'deliveries': range == 'yesterday' ? 2 : 1,
          'availableBalancePaise': 50000,
          'byHour': range == 'yesterday'
              ? [
                  {'hour': 10, 'paise': 6000},
                  {'hour': 15, 'paise': 6000},
                ]
              : [
                  {'hour': 9, 'paise': 5000},
                ],
        });
      }
      return _json({'message': 'not found'}, 404);
    });

    await _pump(tester, MoneyTab(state: state, onOpenTab: (_) {}));
    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();

    expect(ranges, contains('yesterday'));
    expect(state.earningsFor('yesterday')?['netPaise'], 12000);
    expect(find.text('Yesterday by hour'), findsOneWidget);
    expect(find.text('₹120'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('Orders completed All time asks the backend for range=all', (
    tester,
  ) async {
    final queries = <Map<String, String>>[];
    final state = await _makeState((request) async {
      if (request.url.path.endsWith('/v1/orders')) {
        queries.add(Map<String, String>.from(request.url.queryParameters));
        final tab = request.url.queryParameters['tab'];
        final range = request.url.queryParameters['range'];
        if (tab == 'completed' && range == 'all') {
          return _json([
            {
              'id': 'y1',
              'orderCode': 'YESTERDAY-1',
              'status': 'delivered',
              'customerName': 'Old Customer',
              'deliveredAt': '2026-12-22T10:00:00Z',
              'earningPaise': 8500,
            },
          ]);
        }
        return _json([]);
      }
      return _json({'message': 'not found'}, 404);
    });

    await _pump(tester, OrdersTab(state: state, onOpenTab: (_) {}));
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();

    expect(queries.last, {'tab': 'completed', 'range': 'all'});
    expect(find.textContaining('#YESTERDAY-1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('confirming delivery refreshes earnings for today and loaded ranges', (
    tester,
  ) async {
    final summaryRanges = <String>[];
    final state = await _makeState((request) async {
      final path = request.url.path;
      if (request.method == 'POST' && path.endsWith('/v1/orders/o1/deliver')) {
        return _json({'status': 'delivered', 'earnedPaise': 9000});
      }
      if (path.endsWith('/v1/orders/o1')) {
        return _json({
          'id': 'o1',
          'orderCode': 'VPN-100',
          'status': 'arrived',
          'customerName': 'Asha Rao',
          'customerPhoneMasked': '+91 ••••• 43210',
          'distanceKm': 2.0,
          'payBasePaise': 6000,
          'payDistancePaise': 2500,
          'tipPaise': 500,
          'crates': [
            {'label': 'Crate 1', 'weightGrams': 1000},
          ],
          'timeline': [
            {'status': 'picked_up', 'at': '2026-12-23T05:00:00Z'},
            {'status': 'arrived', 'at': '2026-12-23T05:20:00Z'},
            {'status': 'delivered', 'at': '2026-12-23T05:21:00Z'},
          ],
        });
      }
      if (path.endsWith('/v1/earnings/summary')) {
        final range = request.url.queryParameters['range']!;
        summaryRanges.add(range);
        return _json({
          'range': range,
          'netPaise': 9000,
          'basePaise': 6000,
          'distancePaise': 2500,
          'extrasPaise': 500,
          'deliveries': 1,
          'availableBalancePaise': 9000,
          'byHour': [
            {'hour': 10, 'paise': 9000},
          ],
        });
      }
      return _json({'message': 'not found'}, 404);
    });
    state.setEarningsSummary('week', {'netPaise': 100, 'deliveries': 1});

    await _pump(tester, HandOverScreen(state: state, orderId: 'o1'));
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    for (var i = 0; i < 4; i++) {
      await tester.enterText(fields.at(i), '7391'[i]);
      await tester.pump();
    }
    await tester.ensureVisible(find.text('CONFIRM DELIVERY'));
    await tester.tap(find.text('CONFIRM DELIVERY'));
    await tester.pumpAndSettle();

    expect(find.byType(DeliveredScreen), findsOneWidget);
    expect(summaryRanges, containsAll(['today', 'week']));
    expect(state.earningsFor('today')?['netPaise'], 9000);
    expect(state.earningsFor('week')?['netPaise'], 9000);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  test('local demo completed orders respect range', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient.localDemo(prefs);

    final all = await api.get('/v1/orders', query: {'tab': 'completed', 'range': 'all'});
    expect((all as List).any((o) => (o as Map)['id'] == 'local-order-2'), isTrue);

    final today = await api.get('/v1/orders', query: {'tab': 'completed', 'range': 'today'});
    final createdTwoHoursAgo = DateTime.now().toUtc().subtract(const Duration(hours: 2));
    final expectedToday = _istDate(createdTwoHoursAgo) == _istDate(DateTime.now());
    expect(
      (today as List).any((o) => (o as Map)['id'] == 'local-order-2'),
      expectedToday,
    );
  });

  testWidgets(
    'completing a demo order updates totals, hourly graph and every-rupee breakdown',
    (tester) async {
      final todayBase = <String, dynamic>{
        'range': 'today',
        'netPaise': 12500,
        'basePaise': 8000,
        'distancePaise': 3000,
        'extrasPaise': 1500,
        'deliveries': 4,
        'availableBalancePaise': 12500,
        'byHour': [
          {'hour': 10, 'paise': 5000},
          {'hour': 15, 'paise': 7500},
        ],
      };
      final state = await _makeState((request) async {
        if (request.url.path.endsWith('/v1/earnings/summary')) {
          return _json(todayBase);
        }
        return _json({'message': 'not found'}, 404);
      });

      await _pump(tester, MoneyTab(state: state, onOpenTab: (_) {}));
      expect(find.text('₹125'), findsNWidgets(2));
      expect(find.text('₹80'), findsOneWidget);
      expect(find.text('₹30'), findsOneWidget);
      expect(find.text('₹15'), findsOneWidget);

      final nowIso = DateTime.now().toUtc().toIso8601String();
      final delivered = <String, dynamic>{
        'id': 'demo-earnings-1',
        'isDemo': true,
        'orderCode': 'TRIAL-1',
        'status': 'delivered',
        'deliveredAt': nowIso,
        'payBasePaise': 6000,
        'payDistancePaise': 2500,
        'tipPaise': 500,
        'earningPaise': 9000,
      };
      state.upsertDemoOrder(delivered);
      await tester.pumpAndSettle();

      final summary = state.earningsFor('today')!;
      expect(summary['netPaise'], 21500);
      expect(summary['basePaise'], 14000);
      expect(summary['distancePaise'], 5500);
      expect(summary['extrasPaise'], 2000);
      expect(summary['deliveries'], 5);
      expect(summary['availableBalancePaise'], 21500);

      final istHour = DateTime.now().toUtc().add(
            const Duration(hours: 5, minutes: 30),
          ).hour;
      final baseForHour = {10: 5000, 15: 7500}[istHour] ?? 0;
      final byHour = (summary['byHour'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      expect(
        byHour.firstWhere((e) => e['hour'] == istHour)['paise'],
        baseForHour + 9000,
      );
      expect(byHour.fold<int>(0, (a, e) => a + (e['paise'] as int)), 21500);

      expect(find.text('₹215'), findsNWidgets(2));
      expect(find.text('₹140'), findsOneWidget);
      expect(find.text('₹55'), findsOneWidget);
      expect(find.text('₹20'), findsOneWidget);

      // Re-upserting the same demo order must not double-count it.
      state.upsertDemoOrder(delivered);
      await tester.pumpAndSettle();
      expect(state.earningsFor('today')!['netPaise'], 21500);

      // Server-side demo orders are already in the server summary.
      state.upsertDemoOrder({
        'id': 'server-demo-order',
        'orderCode': 'VPN-999',
        'status': 'delivered',
        'deliveredAt': nowIso,
        'payBasePaise': 5000,
        'payDistancePaise': 2000,
        'tipPaise': 0,
        'earningPaise': 7000,
      });
      await tester.pumpAndSettle();
      expect(state.earningsFor('today')!['netPaise'], 21500);

      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );

  testWidgets(
    'completing a real order updates earnings even when the summary is stale, without double counting later',
    (tester) async {
      var serverCredited = false;
      final state = await _makeState((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/v1/orders/o2/deliver')) {
          return _json({'status': 'delivered', 'earnedPaise': 9000});
        }
        if (path.endsWith('/v1/orders/o2')) {
          return _json({
            'id': 'o2',
            'orderCode': 'VPN-200',
            'status': 'arrived',
            'customerName': 'Asha Rao',
            'customerPhoneMasked': '+91 ••••• 43210',
            'distanceKm': 2.0,
            'payBasePaise': 6000,
            'payDistancePaise': 2500,
            'tipPaise': 500,
            'crates': [
              {'label': 'Crate 1', 'weightGrams': 1000},
            ],
            'timeline': [
              {'status': 'arrived', 'at': '2026-12-23T05:20:00Z'},
            ],
          });
        }
        if (path.endsWith('/v1/earnings/summary')) {
          return _json({
            'range': 'today',
            'netPaise': serverCredited ? 14000 : 5000,
            'basePaise': serverCredited ? 10000 : 4000,
            'distancePaise': serverCredited ? 3500 : 1000,
            'extrasPaise': serverCredited ? 500 : 0,
            'deliveries': serverCredited ? 2 : 1,
            'availableBalancePaise': serverCredited ? 14000 : 5000,
            'byHour': serverCredited
                ? [
                    {'hour': 10, 'paise': 14000},
                  ]
                : [
                    {'hour': 10, 'paise': 5000},
                  ],
          });
        }
        return _json({'message': 'not found'}, 404);
      });

      await _pump(tester, MoneyTab(state: state, onOpenTab: (_) {}));
      expect(state.earningsFor('today')?['netPaise'], 5000);

      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HandOverScreen(state: state, orderId: 'o2'),
      ));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      for (var i = 0; i < 4; i++) {
        await tester.enterText(fields.at(i), '7391'[i]);
        await tester.pump();
      }
      await tester.ensureVisible(find.text('CONFIRM DELIVERY'));
      await tester.tap(find.text('CONFIRM DELIVERY'));
      await tester.pumpAndSettle();

      // The earnings page must show the new delivery immediately even though
      // the backend summary has not credited it yet.
      final summary = state.earningsFor('today')!;
      expect(summary['netPaise'], 14000);
      expect(summary['basePaise'], 10000);
      expect(summary['distancePaise'], 3500);
      expect(summary['extrasPaise'], 500);
      expect(summary['deliveries'], 2);
      expect(summary['availableBalancePaise'], 14000);

      // Once the backend credits the order, the next refresh must not double it.
      serverCredited = true;
      await state.refreshEarnings(range: 'today', force: true);
      expect(state.earningsFor('today')?['netPaise'], 14000);
      expect(state.earningsFor('today')?['deliveries'], 2);

      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );

  test('a fresh refresh supersedes an older in-flight earnings response', () async {
    final stale = Completer<http.Response>();
    var calls = 0;
    final state = await _makeState((request) async {
      if (request.url.path.endsWith('/v1/earnings/summary')) {
        calls++;
        if (calls == 1) return stale.future;
        return _json({'netPaise': 20000, 'deliveries': 2});
      }
      return _json({'message': 'not found'}, 404);
    });

    final first = state.refreshEarnings(range: 'today');
    final second = state.refreshEarnings(range: 'today', force: true);
    await second;
    expect(calls, 2);
    expect(state.earningsFor('today')?['netPaise'], 20000);

    stale.complete(_json({'netPaise': 100, 'deliveries': 1}));
    await first;
    expect(state.earningsFor('today')?['netPaise'], 20000);
    expect(state.earningsFor('today')?['deliveries'], 2);
    state.dispose();
  });
}
