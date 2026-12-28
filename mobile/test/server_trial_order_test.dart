import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:vpnexues_partner/screens/orders_tab.dart';
import 'package:vpnexues_partner/screens/trip_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// Minimal in-memory stand-in for the Spring backend's trial order endpoints.
class _FakeBackend {
  final Map<String, Map<String, dynamic>> orders = {};
  int deliverCalls = 0;
  int _seq = 0;

  Map<String, dynamic> _detail(Map<String, dynamic> o) => {
    ...o,
    'crates': [
      {
        'id': 'c1',
        'position': 1,
        'label': 'Crate 1 · Groceries',
        'weightGrams': 1200,
        'scanned': false,
        'trialQr': 'TRIAL-ABC-1',
      },
      {
        'id': 'c2',
        'position': 2,
        'label': 'Crate 2 · Dairy',
        'weightGrams': 800,
        'scanned': false,
        'trialQr': 'TRIAL-ABC-2',
      },
    ],
  };

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    final method = request.method;

    if (method == 'POST' && path.endsWith('/v1/demo-order')) {
      _seq++;
      final id = '11111111-1111-1111-1111-00000000000$_seq';
      final now = DateTime.now().toUtc().toIso8601String();
      final order = <String, dynamic>{
        'id': id,
        'orderCode': 'VPN-0000$_seq',
        'status': 'assigned',
        'customerName': 'Trial Customer',
        'customerPhoneMasked': '+91 ••••• 00000',
        'dropAddress': '12, Demo Street',
        'dropInstructions': 'Ring the bell twice. This is a trial order.',
        'distanceKm': 3.2,
        'etaMinutes': 14,
        'payBasePaise': 4500,
        'payDistancePaise': 1800,
        'tipPaise': 2000,
        'hubName': 'Central Hub',
        'pickup': {'name': 'Central Hub', 'lat': 12.9, 'lng': 77.5},
        'timeline': [
          {'status': 'assigned', 'at': now},
        ],
        'createdAt': now,
      };
      orders[id] = order;
      return _json({
        'orderId': id,
        'orderCode': order['orderCode'],
        'demoCode': '7391',
        'crates': _detail(order)['crates'],
      }, 201);
    }

    if (method == 'GET' && path.endsWith('/v1/orders')) {
      final tab = request.url.queryParameters['tab'] ?? 'active';
      final list = orders.values
          .where((o) {
            final status = o['status'];
            if (tab == 'completed') {
              return status == 'delivered' || status == 'cancelled';
            }
            return status != 'delivered' && status != 'cancelled';
          })
          .map((o) => {...o, 'crateCount': 2})
          .toList();
      return _json(list);
    }

    final orderMatch = RegExp(r'/v1/orders/([^/]+)(?:/(.*))?$').firstMatch(path);
    if (orderMatch != null) {
      final id = orderMatch.group(1)!;
      final action = orderMatch.group(2);
      final order = orders[id];
      if (order == null) return _json({'message': 'not found'}, 404);
      if (method == 'GET' && action == null) {
        return _json(_detail(order));
      }
      if (method == 'POST') {
        final body = request.body.isEmpty
            ? const <String, dynamic>{}
            : jsonDecode(request.body) as Map<String, dynamic>;
        final now = DateTime.now().toUtc().toIso8601String();
        final timeline = (order['timeline'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        void moveTo(String next) {
          order['status'] = next;
          timeline.add({'status': next, 'at': now});
          order['timeline'] = timeline;
        }

        switch (action) {
          case 'accept':
            moveTo('accepted');
            return _json(order);
          case 'pickup':
            moveTo('picked_up');
            return _json(order);
          case 'arrive':
            moveTo('arrived');
            return _json({'status': 'arrived'});
          case 'deliver':
            deliverCalls++;
            if (order['status'] != 'arrived') {
              return _json({
                'message': 'Mark the order as arrived first',
              }, 409);
            }
            if (body['code'] != '7391') {
              return _json({'message': 'Invalid delivery code'}, 400);
            }
            moveTo('delivered');
            order['deliveredAt'] = now;
            return _json({'status': 'delivered', 'earnedPaise': 8300});
          case 'feedback':
            return _json({'ok': true});
        }
      }
    }

    if (path.endsWith('/v1/earnings/summary')) {
      final range = request.url.queryParameters['range'] ?? 'today';
      final delivered = orders.values
          .where((o) => o['status'] == 'delivered')
          .toList();
      int sum(String key) => delivered.fold<int>(
        0,
        (total, o) => total + (o[key] as int),
      );
      final net = sum('payBasePaise') + sum('payDistancePaise') + sum('tipPaise');
      return _json({
        'range': range,
        'netPaise': net,
        'basePaise': sum('payBasePaise'),
        'distancePaise': sum('payDistancePaise'),
        'extrasPaise': sum('tipPaise'),
        'deliveries': delivered.length,
        'availableBalancePaise': net,
        'byHour': const [],
      });
    }

    if (path.endsWith('/v1/notifications')) {
      return _json({'items': [], 'unreadCount': 0});
    }

    return _json({'message': 'not found'}, 404);
  }
}

Future<AppState> _makeState(_FakeBackend backend) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(
    ApiClient(prefs, vault: MemoryVault(), httpClient: MockClient(backend.handle)),
  )..partner = {'id': 'test-partner', 'isOnline': true, 'kycStatus': 'verified'};
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  // Reset the tree so a re-pump starts from a fresh screen state.
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    // The new-order chime/vibration plugins have no host implementation in
    // widget tests; answer their channels so awaiting them resolves.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const [
      'vibration',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
        if (call.method == 'hasVibrator') return false;
        return null;
      });
    }
  });

  testWidgets(
    'a server trial order stays a server order and is delivered with one code confirmation',
    (tester) async {
      final backend = _FakeBackend();
      final state = await _makeState(backend);

      await _pump(tester, OrdersTab(state: state, onOpenTab: (_) {}));
      await tester.tap(find.text('CREATE A DEMO ORDER (TRIAL)'));
      await tester.pumpAndSettle();

      // The new trial order comes from the server list only: no local copy is
      // kept that would later shadow the server's status.
      expect(find.text('#VPN-00001'), findsOneWidget);
      expect(state.demoOrders, isEmpty);
      final id = backend.orders.keys.single;

      await tester.tap(find.text('VIEW & ACCEPT'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      expect(state.demoOrders, isEmpty);

      await tester.tap(find.text('ACCEPT ORDER'));
      await tester.pumpAndSettle();
      expect(find.text('SCAN PICKUP QR'), findsOneWidget);
      expect(backend.orders[id]!['status'], 'accepted');
      expect(state.demoOrders, isEmpty);

      // Pickup is handled by the server; continue from the trip screen.
      await state.api.post('/v1/orders/$id/pickup', body: const <String, dynamic>{});
      await _pump(tester, OrderDetailScreen(state: state, orderId: id));
      expect(state.demoOrders, isEmpty);
      await tester.tap(find.text('CONTINUE TRIP'));
      await tester.pumpAndSettle();

      expect(find.byType(TripScreen), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.arrowRight));
      await tester.pumpAndSettle();

      expect(find.byType(HandOverScreen), findsOneWidget);
      expect(find.text('Trial demo orders use code 7391'), findsOneWidget);
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(4));
      for (var i = 0; i < 4; i++) {
        await tester.enterText(fields.at(i), '7391'[i]);
        await tester.pump();
      }
      // Entering the fourth digit dismisses the keyboard so it cannot cover
      // the confirm button.
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(find.text('CONFIRM DELIVERY'));
      await tester.pumpAndSettle();

      expect(find.byType(DeliveredScreen), findsOneWidget);
      expect(backend.deliverCalls, 1);
      expect(backend.orders[id]!['status'], 'delivered');
      expect(state.demoOrders, isEmpty);

      // Back on the Orders tab the order is gone from Active and appears once
      // in Completed, with no second hand-over prompt.
      await _pump(tester, OrdersTab(state: state, onOpenTab: (_) {}));
      expect(find.textContaining('#VPN-00001'), findsNothing);
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();
      expect(find.textContaining('#VPN-00001'), findsOneWidget);
      expect(backend.deliverCalls, 1);

      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
}
