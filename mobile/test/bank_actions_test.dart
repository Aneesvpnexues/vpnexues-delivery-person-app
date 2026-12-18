import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/bank_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

const _methods = [
  {
    'id': 'm1',
    'type': 'bank_account',
    'bankName': 'Alpha Bank',
    'accountLast4': '1111',
    'accountHolderName': 'Alpha Holder',
    'accountType': 'savings',
    'isPrimary': true,
    'verification': 'verified',
  },
  {
    'id': 'm2',
    'type': 'bank_account',
    'bankName': 'Beta Bank',
    'accountLast4': '2222',
    'accountHolderName': 'Beta Holder',
    'accountType': 'savings',
    'isPrimary': false,
    'verification': 'verified',
  },
];

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client);
  api.accessToken = 'test-access';
  return AppState(api);
}

void main() {
  testWidgets('double tapping MAKE PRIMARY issues one request', (tester) async {
    final gate = Completer<void>();
    var puts = 0;
    final state = await buildState(MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/payout-methods' && request.method == 'GET') {
        return http.Response(_json(_methods), 200, headers: _jsonHeaders);
      }
      if (path == '/api/v1/documents') return jsonResponse(200, {'documents': []});
      if (path == '/api/v1/payout-methods/m2/primary') {
        puts++;
        await gate.future;
        return jsonResponse(200, _methods[1]);
      }
      return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'Unexpected $path'}});
    }));

    await tester.pumpWidget(MaterialApp(home: BankScreen(state: state)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Beta Bank •• 2222'));
    await tester.pumpAndSettle();
    expect(find.text('MAKE PRIMARY'), findsOneWidget);

    await tester.tap(find.text('MAKE PRIMARY'));
    await tester.tap(find.text('MAKE PRIMARY'));
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();

    expect(puts, 1);
  });

  testWidgets('double tapping REMOVE issues one request', (tester) async {
    final gate = Completer<void>();
    var deletes = 0;
    final state = await buildState(MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/payout-methods' && request.method == 'GET') {
        return http.Response(_json(_methods), 200, headers: _jsonHeaders);
      }
      if (path == '/api/v1/documents') return jsonResponse(200, {'documents': []});
      if (path == '/api/v1/payout-methods/m2' && request.method == 'DELETE') {
        deletes++;
        await gate.future;
        return jsonResponse(200, {'ok': true});
      }
      return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'Unexpected $path'}});
    }));

    await tester.pumpWidget(MaterialApp(home: BankScreen(state: state)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Beta Bank •• 2222'));
    await tester.pumpAndSettle();
    expect(find.text('REMOVE'), findsOneWidget);

    await tester.tap(find.text('REMOVE'));
    await tester.tap(find.text('REMOVE'));
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();

    expect(deletes, 1);
  });
}

String _json(Object value) => jsonEncode(value);
const _jsonHeaders = {'Content-Type': 'application/json'};
