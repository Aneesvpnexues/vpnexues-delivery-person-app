import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/reset_password_screen.dart';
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
  testWidgets('rejects an ambiguous local number before any request',
      (tester) async {
    var calls = 0;
    final state = await buildState(MockClient((request) async {
      calls++;
      return jsonResponse(200, {'sent': true});
    }));

    await tester.pumpWidget(MaterialApp(home: ResetPasswordScreen(state: state)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.tap(find.text('SEND CODE'));
    await tester.pump();

    expect(calls, 0);
    expect(
      find.text('Enter your mobile number with country code, e.g. +91 98765 43210'),
      findsOneWidget,
    );
  });

  testWidgets('sends and verifies with the same normalized E.164 number',
      (tester) async {
    final starts = <Map<String, dynamic>>[];
    final verifies = <Map<String, dynamic>>[];
    final state = await buildState(MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/auth/password/reset/start') {
        starts.add(jsonDecode(request.body) as Map<String, dynamic>);
        return jsonResponse(200, {'sent': true});
      }
      if (path == '/api/v1/auth/password/reset/verify') {
        verifies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return jsonResponse(200, {'ok': true});
      }
      return jsonResponse(500, {
        'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
      });
    }));

    await tester.pumpWidget(MaterialApp(home: ResetPasswordScreen(state: state)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '+91 98765 43210');
    await tester.tap(find.text('SEND CODE'));
    await tester.pumpAndSettle();

    expect(starts.single['phone'], '+919876543210');

    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.enterText(find.byType(TextField).at(2), 'Passw0rd!');
    await tester.tap(find.text('UPDATE PASSWORD'));
    await tester.pumpAndSettle();

    expect(verifies.single['phone'], '+919876543210');
    expect(verifies.single['code'], '123456');
    expect(verifies.single['password'], 'Passw0rd!');
  });
}
