import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/token_vault.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/bank_payout_screen.dart';
import 'package:vpnexues_partner/screens/docs_screen.dart';
import 'package:vpnexues_partner/screens/document_upload_screen.dart';
import 'package:vpnexues_partner/screens/money_tab.dart';
import 'package:vpnexues_partner/screens/notifications_screen.dart';
import 'package:vpnexues_partner/screens/sos_screen.dart';
import 'package:vpnexues_partner/screens/support_screen.dart';
import 'package:vpnexues_partner/screens/trip_screen.dart';
import 'package:vpnexues_partner/screens/vehicle_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/design.dart';
import 'package:vpnexues_partner/ui/theme.dart';

Future<void> _loadInter() async {
  for (final f in [
    'Inter-Regular',
    'Inter-Medium',
    'Inter-SemiBold',
    'Inter-Bold',
    'Inter-ExtraBold',
    'Inter-Black',
  ]) {
    final bytes = await File('assets/fonts/$f.ttf').readAsBytes();
    final loader = FontLoader('Inter')
      ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

class _FakeSecureStore implements SecureKeyValueStore {
  final Map<String, String> _data = {};

  @override
  Future<String?> read({required String key}) async => _data[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _data[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    _data.remove(key);
  }
}

Future<void> _pumpFrames(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

// Minimal valid 1x1 transparent PNG.
final Uint8List _samplePng = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  testWidgets('BUG-075: TripScreen Message button opens SupportChatScreen without 403 error', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/support/tickets')) {
        return http.Response('[]', 200);
      }
      return http.Response('{}', 404);
    });
    final state = AppState(
      ApiClient(
        prefs,
        vault: SecureTokenVault(_FakeSecureStore(), prefs),
        httpClient: client,
      ),
    );
    state.partner = {'id': 'p-1', 'fullName': 'Rajani'};

    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: TripScreen(
        state: state,
        orderId: 'ord-75',
        demoOrder: {
          'id': 'ord-75',
          'orderCode': 'VPN-02078',
          'status': 'picked_up',
          'customerName': 'Trial Customer',
          'dropAddress': '12, Demo Street',
          'distanceKm': 3.2,
          'etaMinutes': 14,
          'payBasePaise': 4500,
          'payDistancePaise': 1800,
          'tipPaise': 2000,
          'timeline': [],
        },
      ),
    ));
    await _pumpFrames(tester);

    await tester.tap(find.byIcon(LucideIcons.messageCircle));
    await _pumpFrames(tester);

    expect(find.byType(SupportChatScreen), findsOneWidget);
    expect(find.textContaining('403'), findsNothing);
  });

  testWidgets('BUG-076: BankPayoutScreen strips leading zero when entering an amount', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/payout-methods')) {
        return http.Response('[]', 200);
      }
      return http.Response('{}', 200);
    });
    final state = AppState(
      ApiClient(
        prefs,
        vault: SecureTokenVault(_FakeSecureStore(), prefs),
        httpClient: client,
      ),
    );
    state.partner = {'id': 'p-1', 'fullName': 'Rajani'};

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: BankPayoutScreen(state: state, availableBalancePaise: 50000),
    ));
    await _pumpFrames(tester);

    final amountField = find.byType(TextField);
    await tester.enterText(amountField, '0100');
    await tester.pump();

    expect(tester.widget<TextField>(amountField).controller?.text, '100');
    expect(find.text('TRANSFER ₹100 NOW'), findsOneWidget);
  });

  testWidgets('BUG-077: SosScreen live location confirmation names selected emergency contact', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/emergency-contacts')) {
        return http.Response(
          jsonEncode([
            {'id': 'c-1', 'name': 'Seller', 'relationship': 'friend', 'phone': '9014893247'},
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/sos')) {
        return http.Response(jsonEncode({'id': 'sos-1', 'ok': true}), 201);
      }
      return http.Response('{}', 200);
    });
    final state = AppState(
      ApiClient(
        prefs,
        vault: SecureTokenVault(_FakeSecureStore(), prefs),
        httpClient: client,
      ),
    );

    tester.view.physicalSize = const Size(kDesignW, kDesignH + 80);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: SosScreen(state: state),
    ));
    await _pumpFrames(tester);

    await tester.tap(find.textContaining('Share live'));
    await _pumpFrames(tester);

    await tester.tap(find.text('Seller · Friend'));
    await _pumpFrames(tester);

    expect(find.text('Live location shared with Seller (Friend).'), findsOneWidget);
  });

  testWidgets('BUG-078, BUG-079 & BUG-085: Yesterday excludes today orders, shows chart empty state, and preserves pay breakdown', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final nowIso = DateTime.now().toIso8601String();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/earnings/summary')) {
        final range = req.url.queryParameters['range'] ?? 'today';
        if (range == 'yesterday') {
          // Simulate an older server returning today's 2 deliveries / ₹166 for yesterday.
          return http.Response(
            jsonEncode({
              'range': 'yesterday',
              'netPaise': 16600,
              'basePaise': 0,
              'distancePaise': 0,
              'extrasPaise': 0,
              'deliveries': 2,
              'byHour': [],
              'availableBalancePaise': 16600,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        // Simulate server rolling full total into Delivery pay alone on today.
        return http.Response(
          jsonEncode({
            'range': 'today',
            'netPaise': 16600,
            'basePaise': 16600,
            'distancePaise': 0,
            'extrasPaise': 0,
            'deliveries': 2,
            'byHour': [],
            'availableBalancePaise': 16600,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/transactions')) {
        return http.Response(
          jsonEncode({
            'items': [
              {'id': 1, 'type': 'delivery_base', 'amountPaise': 4500, 'orderCode': 'VPN-02077', 'createdAt': nowIso},
              {'id': 2, 'type': 'delivery_distance', 'amountPaise': 1800, 'orderCode': 'VPN-02077', 'createdAt': nowIso},
              {'id': 3, 'type': 'tip', 'amountPaise': 2000, 'orderCode': 'VPN-02077', 'createdAt': nowIso},
              {'id': 4, 'type': 'delivery_base', 'amountPaise': 4500, 'orderCode': 'VPN-02078', 'createdAt': nowIso},
              {'id': 5, 'type': 'delivery_distance', 'amountPaise': 1800, 'orderCode': 'VPN-02078', 'createdAt': nowIso},
              {'id': 6, 'type': 'tip', 'amountPaise': 2000, 'orderCode': 'VPN-02078', 'createdAt': nowIso},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 200);
    });

    final state = AppState(
      ApiClient(
        prefs,
        vault: SecureTokenVault(_FakeSecureStore(), prefs),
        httpClient: client,
      ),
    );
    state.partner = {'id': 'p-1', 'fullName': 'Rajani'};

    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: MoneyTab(state: state, onOpenTab: (_) {}),
    ));
    await _pumpFrames(tester);

    // BUG-085: Today restores ₹90 delivery + ₹36 distance + ₹40 tips.
    expect(find.text('₹90'), findsOneWidget);
    expect(find.text('₹36'), findsOneWidget);
    expect(find.text('₹40'), findsOneWidget);

    // Switch to Yesterday -> BUG-078 shows ₹0 / 0 deliveries and BUG-079 shows chart empty message.
    await tester.tap(find.text('Yesterday'));
    await _pumpFrames(tester);

    expect(find.text('0 deliveries · after deductions'), findsOneWidget);
    expect(find.text('No hourly earnings recorded yet'), findsOneWidget);
  });

  testWidgets('BUG-080 & BUG-081: NotificationsScreen shows unclipped Account chip and no leaf overlap on Mark all read', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final client = MockClient((req) async {
      if (req.url.path.contains('/v1/notifications')) {
        return http.Response(
          jsonEncode({'items': [], 'unreadCount': 2}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 200);
    });
    final state = AppState(
      ApiClient(
        prefs,
        vault: SecureTokenVault(_FakeSecureStore(), prefs),
        httpClient: client,
      ),
    );

    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: NotificationsScreen(state: state),
    ));
    await _pumpFrames(tester);

    // BUG-081: Leaves graphic is omitted on NotificationsScreen so Mark all read stays clear.
    final leavesImages = find.byWidgetPredicate(
      (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/art/leaves.png',
    );
    expect(leavesImages, findsNothing);

    // BUG-080: Account chip fits strictly inside the 372px filter bar (<= left 20 + 372 = 392).
    final accountChip = find.text('Account');
    expect(accountChip, findsOneWidget);
    expect(tester.getRect(accountChip).right, lessThanOrEqualTo(kDesignW - 20));
  });

  testWidgets('BUG-082 & BUG-083: VehicleScreen allows Bicycle save without plate and renders modal errors inline in red', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    var return503 = true;
    Map<String, dynamic>? savedPayload;

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/vehicle') && req.method == 'GET') {
        return http.Response('null', 200);
      }
      if (req.url.path.endsWith('/v1/documents') && req.method == 'GET') {
        return http.Response(jsonEncode({'documents': []}), 200);
      }
      if (req.url.path.endsWith('/v1/vehicle') && req.method == 'PUT') {
        if (return503) {
          return http.Response(
            jsonEncode({'error': {'code': 'DATABASE_UNAVAILABLE', 'message': 'Service temporarily unavailable. Please try again.'}}),
            503,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        savedPayload = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'type': 'bicycle',
            'registrationNumber': 'BICYCLE-PARTNER1',
            'colour': 'black',
            'fuel': 'none',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 200);
    });

    final state = AppState(
      ApiClient(
        prefs,
        vault: SecureTokenVault(_FakeSecureStore(), prefs),
        httpClient: client,
      ),
    );
    state.partner = {'id': 'p-1', 'fullName': 'Rajani'};

    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: VehicleScreen(state: state),
    ));
    await _pumpFrames(tester);

    await tester.tap(find.text('Add vehicle details'));
    await _pumpFrames(tester);

    await tester.tap(find.text('Bicycle'));
    await tester.pump();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(3), 'black');
    await tester.tap(find.text('SAVE VEHICLE'));
    await _pumpFrames(tester);

    // BUG-083: Error is shown inline inside the modal with no floating SnackBar overlap.
    expect(find.byType(SnackBar), findsNothing);
    final modal = find.byType(Modal);
    expect(
      find.descendant(of: modal, matching: find.text('Service temporarily unavailable. Please try again.')),
      findsOneWidget,
    );

    // BUG-082: When backend is healthy, Bicycle saves cleanly without requiring a motor plate.
    return503 = false;
    await tester.tap(find.text('SAVE VEHICLE'));
    await _pumpFrames(tester);

    expect(savedPayload?['type'], 'bicycle');
    expect(savedPayload?.containsKey('registrationNumber'), isFalse);
  });

  testWidgets('BUG-084: DocsScreen includes Selfie and DocumentUploadScreen loads uploaded selfie preview', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/documents')) {
        return http.Response(
          jsonEncode({
            'documents': [
              {
                'id': 'doc-selfie',
                'type': 'selfie',
                'status': 'in_review',
                'submittedAt': '2026-12-30T10:00:00Z',
              },
            ],
            'missing': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/documents/selfie/file')) {
        return http.Response.bytes(
          _samplePng,
          200,
          headers: {'content-type': 'image/png'},
        );
      }
      return http.Response('{}', 200);
    });

    final state = AppState(
      ApiClient(
        prefs,
        vault: SecureTokenVault(_FakeSecureStore(), prefs),
        httpClient: client,
      ),
    );
    state.api.accessToken = 'tok-a';
    state.partner = {'id': 'p-1', 'fullName': 'Rajani'};

    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: DocsScreen(state: state),
    ));
    await _pumpFrames(tester);

    final selfieFinder = find.text('Selfie');
    await tester.ensureVisible(selfieFinder);
    await tester.tap(selfieFinder);
    await _pumpFrames(tester);

    expect(find.byType(DocumentUploadScreen), findsOneWidget);
    expect(find.byType(Image), findsAtLeastNWidgets(1));
    expect(find.textContaining('Could not load the document'), findsNothing);
  });
}
