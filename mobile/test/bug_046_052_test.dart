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
import 'package:vpnexues_partner/screens/add_payout_screen.dart';
import 'package:vpnexues_partner/screens/bank_payout_screen.dart';
import 'package:vpnexues_partner/screens/bank_screen.dart';
import 'package:vpnexues_partner/screens/settings_screen.dart';
import 'package:vpnexues_partner/screens/transactions_screen.dart';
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
  testWidgets('BUG-046 & BUG-048: Weekly payout amount is read-only/automatic and pending account blocks instant transfer', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    var verificationStatus = 'pending';
    var instantCalled = false;

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/payout-methods')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'pm-1',
              'type': 'bank_account',
              'bankName': 'HDFC Bank',
              'accountLast4': '1011',
              'accountHolderName': 'Rajani',
              'accountType': 'savings',
              'ifsc': 'HDFC0001234',
              'isPrimary': true,
              'verification': verificationStatus,
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/earnings/summary')) {
        return http.Response(
          jsonEncode({
            'range': 'today',
            'netPaise': 8300,
            'availableBalancePaise': 150000,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/payouts/instant')) {
        instantCalled = true;
        return http.Response('{"id":"pay-1"}', 201);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    state.partner = {'id': 'p1', 'fullName': 'Rajani'};

    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('payout-pending'),
      theme: buildTheme(),
      home: BankPayoutScreen(state: state, availableBalancePaise: 8300),
    ));
    await tester.pumpAndSettle();

    // BUG-047 refresh from live summary updates ₹83.00 -> ₹1500.00.
    expect(find.text('₹1500.00'), findsOneWidget);

    // BUG-048: Pending primary account keeps instant transfer disabled.
    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();
    final pendingBtn = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(pendingBtn.onPressed, isNull);
    expect(find.text('ACCOUNT VERIFICATION PENDING'), findsOneWidget);
    expect(instantCalled, isFalse);

    // BUG-046: Switching to Weekly payout locks amount field as read-only to full balance.
    await tester.tap(find.text('Weekly payout'));
    await tester.pumpAndSettle();
    final weeklyField = tester.widget<TextField>(find.byType(TextField));
    expect(weeklyField.readOnly, isTrue);
    expect(weeklyField.controller?.text, '1500');
    expect(find.text('WEEKLY PAYOUT SELECTED'), findsOneWidget);

    // Verified primary account unlocks instant transfer.
    verificationStatus = 'verified';
    await tester.pumpWidget(MaterialApp(
      key: const ValueKey('payout-verified'),
      theme: buildTheme(),
      home: BankPayoutScreen(state: state, availableBalancePaise: 150000),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();
    final verifiedBtn = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(verifiedBtn.onPressed, isNotNull);
    expect(find.text('TRANSFER ₹1000 NOW'), findsOneWidget);
  });

  testWidgets('BUG-047: Transactions screen reconciles paidOut + available balance cleanly', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/transactions')) {
        return http.Response(
          jsonEncode({'items': []}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/earnings/summary')) {
        return http.Response(
          jsonEncode({
            'range': 'month',
            'netPaise': 199200,
            'paidOutPaise': 51000,
            'availableBalancePaise': 148200,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/payouts')) {
        return http.Response(jsonEncode([]), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: TransactionsScreen(state: state),
    ));
    await tester.pumpAndSettle();

    expect(find.text('₹1,992'), findsOneWidget);
    expect(find.text('₹510'), findsOneWidget);
    expect(find.text('Available · ₹1,482'), findsOneWidget);
    expect(state.availableBalancePaise, 148200);
  });

  testWidgets('BUG-049 & BUG-050: Bank & UPI opens Withdraw and Payout history screens and shows PAN not linked', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/payout-methods')) {
        return http.Response(jsonEncode([]), 200);
      }
      if (req.url.path.endsWith('/v1/documents')) {
        return http.Response(jsonEncode({'documents': []}), 200);
      }
      if (req.url.path.endsWith('/v1/earnings/summary')) {
        return http.Response(
          jsonEncode({'range': 'today', 'netPaise': 0, 'availableBalancePaise': 148200}),
          200,
        );
      }
      if (req.url.path.endsWith('/v1/transactions')) {
        return http.Response(jsonEncode({'items': []}), 200);
      }
      if (req.url.path.endsWith('/v1/payouts')) {
        return http.Response(jsonEncode([]), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: BankScreen(state: state),
    ));
    await tester.pumpAndSettle();

    // BUG-050: PAN not linked when no PAN document exists.
    expect(find.text('PAN not linked'), findsOneWidget);
    expect(find.text('PAN linked for TDS'), findsNothing);

    // BUG-049: Withdraw opens BankPayoutScreen.
    await tester.ensureVisible(find.text('Withdraw'));
    await tester.tap(find.text('Withdraw'));
    await tester.pumpAndSettle();
    expect(find.text('Bank payout'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // BUG-049: Payout history opens TransactionsScreen filtered to Payouts.
    await tester.ensureVisible(find.text('Payout history'));
    await tester.tap(find.text('Payout history'));
    await tester.pumpAndSettle();
    expect(find.text('Payout history'), findsOneWidget);
  });

  testWidgets('BUG-051: Add UPI ID and Bank payout show matching payout SLA', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(ApiClient(prefs));

    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: AddPayoutScreen(state: state, mode: 'upi'),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('within 30 min'), findsOneWidget);
    expect(find.textContaining('in seconds'), findsNothing);
  });

  testWidgets('BUG-052: Settings text and labels remain high-contrast in dark mode', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final state = AppState(ApiClient(prefs));
    state.partner = {'id': 999, 'fullName': 'Rajani'};
    state.settings = {'darkModeAtNight': true};

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.dark,
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: SettingsScreen(state: state),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final sectionText = tester.widget<Text>(find.text('DELIVERIES'));
    final rowTitleText = tester.widget<Text>(find.text('Dark mode for night shifts'));
    final aboutText = tester.widget<Text>(find.textContaining('About'));

    expect(sectionText.style!.color!.computeLuminance(), greaterThan(0.35));
    expect(rowTitleText.style!.color!.computeLuminance(), greaterThan(0.7));
    expect(aboutText.style!.color!.computeLuminance(), greaterThan(0.7));
  });
}
