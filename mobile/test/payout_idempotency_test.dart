import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/payout_attempt.dart';
import 'package:vpnexues_partner/screens/bank_payout_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client);
  api.accessToken = 'test-access';
  return AppState(api);
}

void main() {
  test('a payout is matched by its snake_case or camelCase idempotency key', () {
    const key = 'payout-123';
    expect(payoutHasIdempotencyKey({'idempotency_key': key}, key), isTrue);
    expect(payoutHasIdempotencyKey({'idempotencyKey': key}, key), isTrue);
    expect(payoutHasIdempotencyKey({'idempotency_key': 'other'}, key), isFalse);
    expect(payoutHasIdempotencyKey({}, key), isFalse);
    expect(payoutHasIdempotencyKey({'idempotency_key': key}, ''), isFalse);
  });

  testWidgets('retrying an uncertain payout reuses the same idempotency key',
      (tester) async {
    final keys = <String?>[];
    var posts = 0;
    final state = await buildState(MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/v1/payout-methods') {
        return http.Response(
          '[{"id":"pm1","type":"bank_account","isPrimary":true,"bankName":"HDFC","accountLast4":"1234"}]',
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/payouts/instant') {
        keys.add(request.headers['Idempotency-Key']);
        posts++;
        if (posts == 1) {
          return jsonResponse(500, {
            'error': {'code': 'INTERNAL', 'message': 'boom'},
          });
        }
        return jsonResponse(200, {'id': 'p1', 'status': 'requested'});
      }
      return jsonResponse(404, {
        'error': {'code': 'NOT_FOUND', 'message': 'no route'},
      });
    }));

    await tester.pumpWidget(MaterialApp(
      home: BankPayoutScreen(state: state, availableBalancePaise: 100000),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '500');
    await tester.pump();
    await tester.tap(find.text('TRANSFER ₹500 NOW'));
    await tester.pumpAndSettle();

    expect(posts, 1);
    expect(find.text('CHECK PAYOUT STATUS'), findsOneWidget);

    await tester.tap(find.text('RETRY'));
    await tester.pumpAndSettle();

    expect(posts, 2);
    expect(keys[1], keys[0]);
  });

  testWidgets('editing the amount starts a new payout operation', (tester) async {
    final keys = <String?>[];
    final state = await buildState(MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/v1/payout-methods') {
        return http.Response(
          '[{"id":"pm1","type":"bank_account","isPrimary":true}]',
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/payouts/instant') {
        keys.add(request.headers['Idempotency-Key']);
        return jsonResponse(500, {
          'error': {'code': 'INTERNAL', 'message': 'boom'},
        });
      }
      return jsonResponse(404, {
        'error': {'code': 'NOT_FOUND', 'message': 'no route'},
      });
    }));

    await tester.pumpWidget(MaterialApp(
      home: BankPayoutScreen(state: state, availableBalancePaise: 100000),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '500');
    await tester.pump();
    await tester.tap(find.text('TRANSFER ₹500 NOW'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '600');
    await tester.pump();
    await tester.tap(find.text('TRANSFER ₹600 NOW'));
    await tester.pumpAndSettle();

    expect(keys, hasLength(2));
    expect(keys[1], isNot(keys[0]));
  });

  testWidgets('rapid taps submit only one payout request', (tester) async {
    final gate = Completer<void>();
    var posts = 0;
    final state = await buildState(MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/v1/payout-methods') {
        return http.Response(
          '[{"id":"pm1","type":"bank_account","isPrimary":true}]',
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/payouts/instant') {
        posts++;
        await gate.future;
        return jsonResponse(200, {'id': 'p1', 'status': 'requested'});
      }
      return jsonResponse(404, {
        'error': {'code': 'NOT_FOUND', 'message': 'no route'},
      });
    }));

    await tester.pumpWidget(MaterialApp(
      home: BankPayoutScreen(state: state, availableBalancePaise: 100000),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '500');
    await tester.pump();
    await tester.tap(find.text('TRANSFER ₹500 NOW'));
    await tester.pump();
    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();

    gate.complete();
    await tester.pumpAndSettle();

    expect(posts, 1);
  });
}
