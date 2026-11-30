import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/signup_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(
    ApiClient(prefs, vault: MemoryVault(), httpClient: client),
  );
  state.cities = [
    {'id': 7, 'name': 'Chennai', 'state': 'Tamil Nadu'},
  ];
  return state;
}

void main() {
  testWidgets('signup validates name and phone against backend rules', (
    tester,
  ) async {
    var signupCalls = 0;
    final state = await buildState(MockClient((request) async {
      if (request.url.path == '/v1/auth/signup/start') {
        signupCalls++;
        return jsonResponse(200, {'sent': true, 'expiresIn': 300});
      }
      return jsonResponse(404, {
        'error': {'code': 'NOT_FOUND', 'message': 'Unexpected'},
      });
    }));

    await tester.pumpWidget(MaterialApp(home: SignupScreen(state: state)));

    await tester.enterText(find.byType(TextField).at(0), 'A');
    await tester.enterText(find.byType(TextField).at(1), '1234567890');
    await tester.tap(find.text('SEND OTP'));
    await tester.pump();
    expect(
      find.text('Enter your full name (2–80 characters) as on Aadhaar'),
      findsWidgets,
    );

    await tester.enterText(find.byType(TextField).at(0), 'Test Partner');
    await tester.tap(find.text('SEND OTP'));
    await tester.pump();
    expect(
      find.text('Enter a 10-digit mobile number starting with 6–9'),
      findsWidgets,
    );
    expect(signupCalls, 0);
  });

  testWidgets('valid signup sends the normalized backend payload once', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final state = await buildState(MockClient((request) async {
      if (request.url.path == '/v1/auth/signup/start') {
        requests.add(request);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return jsonResponse(200, {'sent': true, 'expiresIn': 300});
      }
      return jsonResponse(404, {
        'error': {'code': 'NOT_FOUND', 'message': 'Unexpected'},
      });
    }));

    await tester.pumpWidget(MaterialApp(home: SignupScreen(state: state)));
    await tester.enterText(find.byType(TextField).at(0), 'Test Partner');
    await tester.enterText(find.byType(TextField).at(1), '9876543210');

    await tester.tap(find.byType(TextField).at(2));
    await tester.pump();
    await tester.tap(find.byType(InkWell).first);
    await tester.pump();

    await tester.tap(find.text('SEND OTP'));
    await tester.pump();
    await tester.tap(find.text('SENDING…'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(requests, hasLength(1));
    expect(jsonDecode(requests.single.body), {
      'fullName': 'Test Partner',
      'phone': '9876543210',
      'cityId': 7,
      'vehicleType': 'motorbike',
      'referralCode': null,
      'acceptedTerms': true,
    });
  });
}
