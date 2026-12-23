import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/add_payout_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client)
    ..accessToken = 'test-access';
  return AppState(api);
}

void main() {
  testWidgets('UPI preferences remain a draft across navigation', (
    tester,
  ) async {
    final state = await buildState(
      MockClient((request) async {
        fail('Changing payout preferences must not call the API.');
      }),
    );
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AddPayoutScreen(state: state, mode: 'upi'),
                ),
              ),
              child: const Text('Open payout preferences'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open payout preferences'));
    await tester.pumpAndSettle();

    final backup = find.bySemanticsLabel('Keep my bank account as backup').last;
    expect(
      tester.getSemantics(backup).hasFlag(SemanticsFlag.isToggled),
      isTrue,
    );
    await tester.tap(backup);
    await tester.pumpAndSettle();
    expect(state.payoutDraftBackup, isFalse);

    Navigator.of(tester.element(find.byType(AddPayoutScreen))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open payout preferences'));
    await tester.pumpAndSettle();

    expect(
      tester
          .getSemantics(
            find.bySemanticsLabel('Keep my bank account as backup').last,
          )
          .hasFlag(SemanticsFlag.isToggled),
      isFalse,
    );
    expect(state.payoutDraftBackup, isFalse);
    semantics.dispose();
  });

  testWidgets('bank account submission is single-flight and hides SQL errors', (
    tester,
  ) async {
    final responseGate = Completer<void>();
    var posts = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path == '/api/v1/payout-methods' &&
            request.method == 'POST') {
          posts++;
          await responseGate.future;
          return jsonResponse(500, {
            'error': {
              'code': 'DATABASE_ERROR',
              'message': 'SQLException: internal constraint details',
            },
          });
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected'},
        });
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AddPayoutScreen(state: state, mode: 'bank'),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Asha Partner');
    await tester.enterText(fields.at(1), '123456789');
    await tester.enterText(fields.at(2), '123456789');
    await tester.enterText(fields.at(3), 'HDFC0001234');
    final save = find.text('SAVE BANK ACCOUNT');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();

    expect(posts, 1);
    expect(find.text('SAVING…'), findsOneWidget);
    responseGate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('Could not save the account. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('SQLException'), findsNothing);
    expect(posts, 1);
  });
}
