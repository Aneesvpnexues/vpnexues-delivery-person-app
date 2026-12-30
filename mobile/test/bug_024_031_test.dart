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
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/handover_screen.dart';
import 'package:vpnexues_partner/screens/home_tab.dart';
import 'package:vpnexues_partner/screens/otp_screen.dart';
import 'package:vpnexues_partner/screens/support_screen.dart';
import 'package:vpnexues_partner/screens/trip_screen.dart';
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

void main() {
  testWidgets('BUG-024: wrong delivery code does not complete trial or regular order', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    var deliverCalled = false;
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/orders/ord-1')) {
        return http.Response(
          jsonEncode({
            'id': 'ord-1',
            'orderCode': 'VPN-02048',
            'status': 'arrived',
            'customerName': 'Trial Customer',
            'customerPhoneMasked': '+91 ••••• 00000',
            'crates': [
              {'id': 'c1', 'position': 1, 'label': 'Crate 1', 'trialQr': 'TRIAL-1'},
              {'id': 'c2', 'position': 2, 'label': 'Crate 2', 'trialQr': 'TRIAL-2'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/orders/ord-1/deliver')) {
        deliverCalled = true;
        return http.Response(
          jsonEncode({'error': {'code': 'CODE_INVALID', 'message': 'Wrong code'}}),
          400,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/orders/ord-2')) {
        return http.Response(
          jsonEncode({
            'id': 'ord-2',
            'orderCode': 'VPN-02099',
            'status': 'arrived',
            'customerName': 'Asha',
            'customerPhoneMasked': '+91 ••••• 99999',
            'crates': [
              {'id': 'c1', 'position': 1, 'label': 'Crate 1'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/orders/ord-2/deliver')) {
        return http.Response(
          jsonEncode({
            'error': {
              'code': 'CODE_INVALID',
              'message': 'That code is not correct. Ask the customer to check their app',
            },
          }),
          400,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    state.partner = {'id': 'p1', 'fullName': 'Partner'};

    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('app-ord-1'),
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: HandOverScreen(key: const ValueKey('ord-1'), state: state, orderId: 'ord-1'),
    ));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(0), '1');
    await tester.enterText(fields.at(1), '2');
    await tester.enterText(fields.at(2), '4');
    await tester.enterText(fields.at(3), '5');
    await tester.pump();

    await tester.tap(find.text('CONFIRM DELIVERY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(deliverCalled, isFalse);
    expect(find.text('Hand over order'), findsOneWidget);
    expect(find.text('Delivery code is incorrect. Trial orders use 7391.'), findsOneWidget);

    // Also verify non-trial order rejects wrong code cleanly without navigating.
    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('app-ord-2'),
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: HandOverScreen(key: const ValueKey('ord-2'), state: state, orderId: 'ord-2'),
    ));
    await tester.pumpAndSettle();

    final fields2 = find.byType(TextField);
    await tester.enterText(fields2.at(0), '1');
    await tester.enterText(fields2.at(1), '2');
    await tester.enterText(fields2.at(2), '4');
    await tester.enterText(fields2.at(3), '5');
    await tester.pump();

    await tester.tap(find.text('CONFIRM DELIVERY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Hand over order'), findsOneWidget);
    expect(find.text('That code is not correct. Ask the customer to check their app'), findsOneWidget);
  });

  testWidgets('BUG-025/026/029: TripScreen call has no empty (), chat opens support chat, back pops', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/orders/ord-1')) {
        return http.Response(
          jsonEncode({
            'id': 'ord-1',
            'orderCode': 'VPN-02048',
            'status': 'picked_up',
            'customerName': 'Trial Customer',
            'customerPhoneMasked': '',
            'dropAddress': '12, Demo Street, Anna Nagar',
            'dropLat': 13.0827,
            'dropLng': 80.2707,
            'distanceKm': 3.2,
            'etaMinutes': 14,
            'payBasePaise': 4500,
            'payDistancePaise': 1800,
            'tipPaise': 2000,
            'timeline': [],
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/v1/orders/ord-1/call')) {
        return http.Response(
          jsonEncode({'maskedNumber': '+91 ••••• 00000', 'dialNumber': null}),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    state.partner = {'id': 'p1', 'fullName': 'Partner'};

    tester.view.physicalSize = const Size(kDesignW, kDesignH);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var popped = false;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TripScreen(state: state, orderId: 'ord-1'),
                  ),
                );
                popped = true;
              },
              child: const Text('OPEN TRIP'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('OPEN TRIP'));
    await tester.pumpAndSettle();

    // BUG-025: call button shows masked number without empty '()'
    await tester.tap(find.byIcon(LucideIcons.phone));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.textContaining('()'), findsNothing);

    // BUG-026: chat button opens SupportChatScreen directly
    await tester.tap(find.byIcon(LucideIcons.messageCircle));
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.arrowLeft).first);
    await tester.pumpAndSettle();
    expect(find.byType(TripScreen), findsOneWidget);

    // BUG-029: back arrow on TripScreen responds and pops
    await tester.tap(find.byIcon(LucideIcons.arrowLeft));
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(find.text('OPEN TRIP'), findsOneWidget);
  });

  testWidgets('BUG-028: HomeTab enriches missing crateCount from order detail', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/orders') && req.url.queryParameters['tab'] == 'active') {
        return http.Response(
          jsonEncode([
            {
              'id': 'ord-1',
              'orderCode': 'VPN-02048',
              'status': 'picked_up',
              'customerName': 'Trial Customer',
              'dropAddress': '12, Demo Street',
              'distanceKm': 3.2,
              'etaMinutes': 14,
              'earningPaise': 8300,
              'hubName': 'Anna Nagar Hub',
            },
          ]),
          200,
        );
      }
      if (req.url.path.endsWith('/v1/orders/ord-1')) {
        return http.Response(
          jsonEncode({
            'id': 'ord-1',
            'orderCode': 'VPN-02048',
            'crateCount': 2,
            'crates': [
              {'id': 'c1'},
              {'id': 'c2'},
            ],
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/v1/earnings/summary')) {
        return http.Response(jsonEncode({'range': 'today', 'netPaise': 0, 'deliveries': 0}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    state.partner = {'id': 'p1', 'fullName': 'Partner', 'isOnline': true};

    tester.view.physicalSize = const Size(kDesignW, kDesignH);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeTab(state: state, onOpenTab: (_) {}),
    ));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining('2 crates'), findsWidgets);
    expect(find.textContaining('0 crates'), findsNothing);
  });

  testWidgets('BUG-030 & BUG-031: OTP boxes have equal widths, no outline overlap, and country code stays visible', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(ApiClient(prefs));

    tester.view.physicalSize = const Size(kDesignW, kDesignH);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: OtpScreen(
        state: state,
        phone: '+919876545601',
        purpose: 'signup',
        verificationId: 'vid-1',
      ),
    ));
    await tester.pumpAndSettle();

    // BUG-031: country code stays visible in masked text
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('+91 ••••••5601'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('+••••••5601'),
      ),
      findsNothing,
    );

    // BUG-030: all 6 OTP boxes have equal rendered width
    final boxes = find.descendant(
      of: find.byType(OtpScreen),
      matching: find.byType(TextField),
    );
    expect(boxes, findsNWidgets(6));
    final widths = List.generate(6, (i) => tester.getSize(boxes.at(i)).width);
    for (final w in widths) {
      expect(w, closeTo(widths.first, 0.01));
    }
  });
}
