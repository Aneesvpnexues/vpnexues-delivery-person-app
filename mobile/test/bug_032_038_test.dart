import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/delivered_screen.dart';
import 'package:vpnexues_partner/screens/sos_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/country_picker.dart';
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

Future<void> _pumpFrames(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('BUG-032: Country search hides pinned countries and shows only matches', (tester) async {
    await tester.runAsync(_loadInter);

    var selectedIso = 'IN';
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 100,
            child: CountryCodeButton(
              selectedIso: selectedIso,
              fallbackDialCode: '+91',
              favoriteIsoCodes: const ['IN', 'US', 'GB'],
              onChanged: (c) => selectedIso = c.code ?? selectedIso,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('+91'));
    await tester.pumpAndSettle();

    // Unfiltered dialog includes favorites at top.
    expect(find.textContaining('United States'), findsWidgets);
    expect(find.textContaining('भारत'), findsWidgets);

    // Search for Sri lanka: unrelated pinned favorites (United States, United Kingdom, India) must not appear.
    await tester.enterText(find.byType(TextField), 'Sri lanka');
    await tester.pumpAndSettle();

    expect(find.textContaining('Sri Lanka'), findsOneWidget);
    expect(find.textContaining('United States'), findsNothing);
    expect(find.textContaining('United Kingdom'), findsNothing);
    expect(find.textContaining('भारत'), findsNothing);
  });

  testWidgets('BUG-033, BUG-034, BUG-035: SOS share sheet, contact name validation, and un-preselected confirmed report', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    var contactPostCalled = false;
    var sosPostCalled = false;
    String? postedKind;

    final client = MockClient((req) async {
      if (req.method == 'GET' && req.url.path.endsWith('/v1/emergency-contacts')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'ec-1',
              'name': 'Mother',
              'relationship': 'parent',
              'phone': '+919876505601',
              'isPrimary': true,
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.method == 'POST' && req.url.path.endsWith('/v1/emergency-contacts')) {
        contactPostCalled = true;
        return http.Response('{}', 201);
      }
      if (req.method == 'POST' && req.url.path.endsWith('/v1/sos')) {
        sosPostCalled = true;
        final body = jsonDecode(req.body) as Map;
        postedKind = body['kind']?.toString();
        return http.Response('{"id":"sos-1"}', 201);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: SosScreen(state: state),
    ));
    await _pumpFrames(tester);

    // BUG-035: no incident preselected; SEND REPORT is not active yet.
    expect(find.text('SEND REPORT'), findsNothing);
    expect(find.text('SELECT INCIDENT TYPE'), findsOneWidget);

    await tester.ensureVisible(find.text('Harassment'));
    await tester.tap(find.text('Harassment'));
    await _pumpFrames(tester, 3);
    expect(find.text('SEND REPORT'), findsOneWidget);

    // Tapping SEND REPORT must ask confirmation before posting.
    await tester.ensureVisible(find.text('SEND REPORT'));
    await tester.tap(find.text('SEND REPORT'));
    await _pumpFrames(tester);

    expect(find.text('Confirm incident report'), findsOneWidget);
    expect(sosPostCalled, isFalse);

    await tester.tap(find.text('Send report'));
    await _pumpFrames(tester);

    expect(sosPostCalled, isTrue);
    expect(postedKind, 'harassment');

    // Wait out snackbar toast before continuing.
    await tester.pump(const Duration(seconds: 4));
    await _pumpFrames(tester, 4);

    // BUG-033: Share live location shows contact details, general share, and Cancel.
    await tester.ensureVisible(find.text('Share live\nlocation'));
    await tester.tap(find.text('Share live\nlocation'));
    await _pumpFrames(tester);

    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('Share current location with')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Mother · Parent')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('•••••• 5601')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('General live location share')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Cancel')), findsOneWidget);

    await tester.tap(find.descendant(of: sheet, matching: find.text('Cancel')));
    await _pumpFrames(tester);

    // BUG-034: Digits-only emergency contact name is rejected.
    await tester.ensureVisible(find.text('+ Add'));
    await tester.tap(find.text('+ Add'));
    await _pumpFrames(tester);

    final modalFields = find.byType(TextField);
    expect(modalFields, findsNWidgets(2));
    await tester.enterText(modalFields.at(0), '384774929');
    await tester.enterText(modalFields.at(1), '9876543210');
    await tester.ensureVisible(find.text('SAVE CONTACT'));
    await tester.tap(find.text('SAVE CONTACT'));
    await _pumpFrames(tester, 4);

    expect(contactPostCalled, isFalse);
    expect(find.textContaining('letters only'), findsOneWidget);
  });

  testWidgets('BUG-036 & BUG-037: Delivered screen separates tip row and removes stray dot when time missing', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/orders/ord-no-time')) {
        return http.Response(
          jsonEncode({
            'id': 'ord-no-time',
            'orderCode': 'VPN-02048',
            'customerName': 'Trial Customer',
            'distanceKm': 3.2,
            'payBasePaise': 4500,
            'payDistancePaise': 1800,
            'tipPaise': 2000,
            'timeline': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/orders/ord-with-time')) {
        return http.Response(
          jsonEncode({
            'id': 'ord-with-time',
            'orderCode': 'VPN-02049',
            'customerName': 'Priya',
            'distanceKm': 2.5,
            'payBasePaise': 4500,
            'payDistancePaise': 1500,
            'tipPaise': 0,
            'timeline': [
              {'status': 'delivered', 'at': '2026-12-29T06:56:00Z'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/earnings/summary')) {
        return http.Response(
          jsonEncode({
            'deliveries': 1,
            'netPaise': 8300,
            'availableBalancePaise': 8300,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('[]', 200);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('delivered-1'),
      theme: buildTheme(),
      home: DeliveredScreen(state: state, orderId: 'ord-no-time'),
    ));
    await tester.pumpAndSettle();

    // BUG-037: no trailing dot when timestamp is absent.
    expect(find.text('Delivered'), findsOneWidget);
    expect(find.textContaining('Delivered ·'), findsNothing);

    // BUG-036: Tip is shown on its own line with its own amount; Distance pay excludes tip.
    expect(find.text('Distance pay · 3.2 km'), findsOneWidget);
    expect(find.text('₹18'), findsOneWidget);
    expect(find.text('Tip'), findsOneWidget);
    expect(find.text('₹20'), findsOneWidget);
    expect(find.text('₹38'), findsNothing);

    // BUG-037: when delivery timestamp exists, badge includes time.
    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('delivered-2'),
      theme: buildTheme(),
      home: DeliveredScreen(state: state, orderId: 'ord-with-time'),
    ));
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('Delivered · ') && (w.data ?? '').length > 13),
      findsOneWidget,
    );
  });

  testWidgets('BUG-038: showToast floats above BottomNav and bottom action buttons', (tester) async {
    await tester.runAsync(_loadInter);
    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('toast-nav'),
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: DesignCanvas(
        bottomNav: BottomNav(active: 'home', onTap: (_) {}),
        child: Stack(
          children: [
            Builder(
              builder: (context) => Btn(
                y: 200,
                label: 'TRIGGER TOAST',
                onTap: () => showToast(context, 'Toast above controls'),
              ),
            ),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('TRIGGER TOAST'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final toastCard = find
        .ancestor(
          of: find.text('Toast above controls'),
          matching: find.byType(Material),
        )
        .first;
    final navSnackRect = tester.getRect(toastCard);
    final navRect = tester.getRect(find.byType(BottomNav));
    expect(navSnackRect.bottom, lessThanOrEqualTo(navRect.top));

    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('toast-btn'),
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: DesignCanvas(
        child: Stack(
          children: [
            Builder(
              builder: (context) => Btn(
                y: 781,
                label: 'CONFIRM ACTION',
                onTap: () => showToast(context, 'Toast above button'),
              ),
            ),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('CONFIRM ACTION'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final btnToastCard = find
        .ancestor(
          of: find.text('Toast above button'),
          matching: find.byType(Material),
        )
        .first;
    final btnSnackRect = tester.getRect(btnToastCard);
    final btnRect = tester.getRect(find.byType(Btn));
    expect(btnSnackRect.bottom, lessThanOrEqualTo(btnRect.top));
  });
}
