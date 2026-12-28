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
import 'package:vpnexues_partner/screens/handover_screen.dart';
import 'package:vpnexues_partner/screens/home_tab.dart';
import 'package:vpnexues_partner/screens/order_detail_screen.dart';
import 'package:vpnexues_partner/screens/pickup_qr_screen.dart';
import 'package:vpnexues_partner/screens/trip_screen.dart';
import 'package:vpnexues_partner/ui/design.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

class _FakeBackend {
  final Map<String, Map<String, dynamic>> orders = {};
  final Map<String, List<Map<String, dynamic>>> crates = {};
  final List<String> calls = [];

  Map<String, dynamic> _detail(Map<String, dynamic> o) => {
    ...o,
    'crates': crates[o['id']],
  };

  void _addOrder(String id, String status) {
    final now = DateTime.now().toUtc().toIso8601String();
    orders[id] = {
      'id': id,
      'orderCode': 'VPN-00001',
      'status': status,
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
        {'status': status, 'at': now},
      ],
      'createdAt': now,
    };
    crates[id] = [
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
    ];
  }

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    final method = request.method;
    calls.add('$method $path${request.url.hasQuery ? '?${request.url.query}' : ''}');

    if (method == 'GET' && (path.endsWith('/v1/orders') || path.contains('/v1/orders?'))) {
      final tab = request.url.queryParameters['tab'] ?? 'active';
      final list = orders.values
          .where((o) {
            final status = o['status'];
            if (tab == 'completed') {
              return status == 'delivered' || status == 'cancelled';
            }
            return status != 'delivered' && status != 'cancelled';
          })
          .map((o) => {...o, 'crateCount': crates[o['id']]!.length})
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
          case 'crates/scan':
            final list = crates[id]!;
            final code = body['qrCode'];
            final crate = list.firstWhere((c) => c['trialQr'] == code, orElse: () => {});
            if (crate.isEmpty) return _json({'message': 'bad qr'}, 400);
            crate['scanned'] = true;
            return _json({
              'crate': {'position': crate['position'], 'label': crate['label']},
              'scanned': list.where((c) => c['scanned'] == true).length,
              'total': list.length,
              'complete': list.every((c) => c['scanned'] == true),
            });
          case 'pickup':
            moveTo('picked_up');
            return _json(order);
          case 'arrive':
            moveTo('arrived');
            return _json({'status': 'arrived'});
          case 'deliver':
            if (body['code'] != '7391') return _json({'message': 'bad code'}, 400);
            moveTo('delivered');
            order['deliveredAt'] = now;
            return _json({'status': 'delivered', 'earnedPaise': 8300});
          case 'feedback':
            return _json({'ok': true});
        }
      }
    }

    if (path.endsWith('/v1/earnings/summary')) {
      return _json({
        'range': request.url.queryParameters['range'] ?? 'today',
        'netPaise': 0,
        'basePaise': 0,
        'distancePaise': 0,
        'extrasPaise': 0,
        'deliveries': 0,
        'availableBalancePaise': 0,
        'byHour': const [],
      });
    }
    if (path.endsWith('/v1/me/zone')) return _json({'hubId': 'h1', 'hubName': 'Central Hub', 'deliveryRadiusKm': 5});
    if (path.endsWith('/v1/notifications')) return _json({'items': [], 'unreadCount': 0});
    return _json({'message': 'not found'}, 404);
  }
}

Future<AppState> _makeState(_FakeBackend backend) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(
    ApiClient(prefs, vault: MemoryVault(), httpClient: MockClient(backend.handle)),
  )..partner = {'id': 'test-partner', 'fullName': 'Test Partner', 'isOnline': true, 'kycStatus': 'verified'};
}

Future<void> _pumpRoot(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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

  testWidgets('scratch: home banner flow with back after arrival', (tester) async {
    final backend = _FakeBackend();
    const id = '11111111-1111-1111-1111-000000000001';
    backend._addOrder(id, 'assigned');
    final state = await _makeState(backend);

    await _pumpRoot(tester, HomeTab(state: state, onOpenTab: (_) {}));
    expect(find.text('Central Hub'), findsOneWidget);
    expect(find.text('2 crates'), findsOneWidget);
    expect(find.text('New order · tap to accept'), findsOneWidget);
    // ignore: avoid_print
    print('HOME INITIAL CALLS: ${backend.calls}');

    await tester.tap(find.text('View order'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);

    await tester.tap(find.text('ACCEPT ORDER'));
    await tester.pumpAndSettle();
    expect(find.text('SCAN PICKUP QR'), findsOneWidget);

    await tester.tap(find.text('SCAN PICKUP QR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(PickupQrScreen), findsOneWidget);
    // ignore: avoid_print
    print('HOME BANNER STATE WHILE PICKUP: status=${backend.orders[id]!['status']}');
    // ignore: avoid_print
    print('CALLS AFTER ACCEPT: ${backend.calls}');

    await tester.tap(find.text('SCAN 2 MORE CRATES'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    expect(find.byType(TripScreen), findsOneWidget);

    // Where is the Trip back arrow and what is on top of it?
    final tripBack = find.byIcon(LucideIcons.arrowLeft);
    // ignore: avoid_print
    print('TRIP BACK COUNT: ${tripBack.evaluate().length} center=${tester.getCenter(tripBack.first)}');
    final hit = tester.hitTestOnBinding(tester.getCenter(tripBack.first));
    // ignore: avoid_print
    print('TRIP BACK HIT PATH: ${hit.path.take(8).map((e) => e.target.runtimeType).toList()}');
    await tester.tap(tripBack.first, warnIfMissed: false);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('AFTER TRIP BACK: trip=${find.byType(TripScreen).evaluate().length} detail=${find.byType(OrderDetailScreen).evaluate().length} handover=${find.byType(HandOverScreen).evaluate().length}');
    if (find.byType(TripScreen).evaluate().isEmpty) {
      // Re-enter trip to probe arrival if back worked.
      // ignore: avoid_print
      print('TRIP BACK NAVIGATED; calls=${backend.calls}');
    }

    // Arrive -> HandOver screen.
    await tester.tap(find.byIcon(LucideIcons.arrowRight));
    await tester.pumpAndSettle();
    expect(find.byType(HandOverScreen), findsOneWidget);
    final handBack = find.descendant(
      of: find.byType(BackBar),
      matching: find.byType(GestureDetector),
    );
    // ignore: avoid_print
    print('HANDOVER BACK COUNT: ${handBack.evaluate().length} center=${tester.getCenter(handBack.first)}');
    final hit2 = tester.hitTestOnBinding(tester.getCenter(handBack.first));
    // ignore: avoid_print
    print('HANDOVER BACK HIT PATH: ${hit2.path.take(10).map((e) => e.target.runtimeType).toList()}');
    await tester.tap(handBack.first, warnIfMissed: false);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('AFTER HANDOVER BACK: trip=${find.byType(TripScreen).evaluate().length} detail=${find.byType(OrderDetailScreen).evaluate().length} handover=${find.byType(HandOverScreen).evaluate().length} home=${find.byType(HomeTab).evaluate().length}');
    // ignore: avoid_print
    print('CALLS AFTER HANDOVER BACK: ${backend.calls}');
  });
}
