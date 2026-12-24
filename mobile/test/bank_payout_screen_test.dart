import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/bank_payout_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client)
    ..accessToken = 'test-access';
  return AppState(api);
}

const _verifiedMethod = [
  {
    'id': 'm1',
    'type': 'bank_account',
    'isPrimary': true,
    'verification': 'verified',
  },
];

void main() {
  testWidgets('payout presets fill the amount and never submit a payout', (
    tester,
  ) async {
    var payoutPosts = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path == '/api/v1/payout-methods') {
          return http.Response(jsonEncode(_verifiedMethod), 200);
        }
        if (request.url.path == '/api/v1/payouts/instant') payoutPosts++;
        return jsonResponse(200, {});
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: BankPayoutScreen(state: state, availableBalancePaise: 100000),
      ),
    );
    await tester.pumpAndSettle();

    final amountField = find.byType(TextField).first;
    String amount() => tester.widget<TextField>(amountField).controller!.text;

    await tester.tap(find.text('₹500'));
    await tester.pump();
    expect(amount(), '500');
    await tester.tap(find.text('₹1,000'));
    await tester.pump();
    expect(amount(), '1000');
    await tester.tap(find.text('₹2,000'));
    await tester.pump();
    expect(amount(), '2000');
    await tester.tap(find.text('All'));
    await tester.pump();
    expect(amount(), '990');
    expect(payoutPosts, 0);
  });

  testWidgets(
    'instant payout amount plus fee cannot exceed the available balance',
    (tester) async {
      var payoutPosts = 0;
      final state = await buildState(
        MockClient((request) async {
          if (request.url.path == '/api/v1/payout-methods') {
            return http.Response(jsonEncode(_verifiedMethod), 200);
          }
          if (request.url.path == '/api/v1/payouts/instant') payoutPosts++;
          return jsonResponse(200, {});
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BankPayoutScreen(state: state, availableBalancePaise: 100000),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bank payout'), findsOneWidget);
      expect(find.byType(ElevatedButton), findsWidgets);
      await tester.enterText(find.byType(TextField).first, '1000');
      await tester.pump();
      final transfer = find.byType(ElevatedButton).last;
      await tester.ensureVisible(transfer);
      await tester.tap(transfer);
      await tester.pumpAndSettle();

      expect(find.textContaining('Amount plus the ₹10 fee'), findsOneWidget);
      expect(payoutPosts, 0);
    },
  );
}
