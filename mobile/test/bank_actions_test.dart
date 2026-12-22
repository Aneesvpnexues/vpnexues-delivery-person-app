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
  for (final entry in {
    'bank only': [_methods[0]],
    'UPI only': [
      {'id': 'u1', 'type': 'upi', 'upi_vpa': 'test@bank',
       'is_primary': false, 'verification': 'failed'},
    ],
    'mixed': [
      _methods[0],
      {'id': 'u1', 'type': 'upi', 'upi_vpa': 'test@bank',
       'is_primary': false, 'verification': 'pending'},
    ],
  }.entries) {
    testWidgets('payout listing renders ${entry.key}', (tester) async {
      final state = await buildState(MockClient((request) async {
        if (request.url.path == '/api/v1/documents') {
          return jsonResponse(200, {'documents': [], 'missing': []});
        }
        return http.Response(jsonEncode(entry.value), 200, headers: _jsonHeaders);
      }));
      await tester.pumpWidget(MaterialApp(home: BankScreen(state: state)));
      await tester.pumpAndSettle();
      expect(find.text('No payout account yet'), findsNothing);
      if (entry.key != 'bank only') {
        expect(find.text('test@bank'), findsWidgets);
        expect(find.text(entry.key == 'UPI only' ? 'Failed' : 'Pending'), findsOneWidget);
      }
      if (entry.key == 'UPI only') expect(find.text('Primary'), findsNothing);
    });
  }

  testWidgets('saved UPI is reloaded with its server verification status', (tester) async {
    final methods = <Map<String, dynamic>>[];
    var posts = 0;
    final state = await buildState(MockClient((request) async {
      if (request.url.path == '/api/v1/documents') {
        return jsonResponse(200, {'documents': [], 'missing': []});
      }
      if (request.url.path == '/api/v1/payout-methods') {
        if (request.method == 'POST') {
          posts++;
          final body = jsonDecode(request.body) as Map;
          final method = <String, dynamic>{
            'id': 'upi1', 'type': 'upi', 'upiVpa': body['upiVpa'],
            'isPrimary': true, 'verification': 'pending',
          };
          methods.add(method);
          return jsonResponse(201, method);
        }
        return http.Response(jsonEncode(methods), 200, headers: _jsonHeaders);
      }
      return jsonResponse(500, {'error': {'code': 'ERROR'}});
    }));
    await tester.pumpWidget(MaterialApp(home: BankScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ADD UPI ID'));
    await tester.tap(find.text('ADD UPI ID'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'test@bank');
    await tester.ensureVisible(find.text('SAVE UPI ID'));
    await tester.tap(find.text('SAVE UPI ID'));
    await tester.pumpAndSettle();
    expect(posts, 1);
    expect(find.text('test@bank'), findsWidgets);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('No payout account yet'), findsNothing);
  });

  testWidgets('switching payout forms does not close or refresh the listing', (tester) async {
    final requests = <http.Request>[];
    final state = await buildState(MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/v1/payout-methods') {
        return http.Response('[]', 200, headers: _jsonHeaders);
      }
      if (request.url.path == '/api/v1/documents') {
        return jsonResponse(200, {'documents': [], 'missing': []});
      }
      return jsonResponse(500, {'error': {'code': 'ERROR'}});
    }));
    await tester.pumpWidget(MaterialApp(home: BankScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ADD UPI ID'));
    await tester.tap(find.text('ADD UPI ID'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bank account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UPI ID'));
    await tester.pumpAndSettle();
    expect(find.text('Add payout method'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(requests.where((r) => r.url.path == '/api/v1/payout-methods'), hasLength(1));
    expect(requests.where((r) => r.method != 'GET'), isEmpty);
  });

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
