import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/format.dart';
import 'package:vpnexues_partner/core/personal_phone.dart';
import 'package:vpnexues_partner/core/validators.dart';
import 'package:vpnexues_partner/screens/add_payout_screen.dart';
import 'package:vpnexues_partner/screens/bank_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

void main() {
  test('phone formatting and verification use available evidence', () {
    for (final raw in ['9876543210', '+919876543210', '91919876543210', '09876543210']) {
      expect(displayPersonalPhone(raw), '+91 98765 43210');
    }
    expect(displayPersonalPhone(''), 'Not added');
    expect(personalPhoneVerification({}), isNull);
    expect(personalPhoneVerification({'phoneVerified': false}), false);
    expect(personalPhoneVerification({'phoneVerifiedAt': '2025-01-01'}), true);
    expect(personalPhoneVerification({'phoneVerifiedAt': null}), false);
  });

  test('payout formatting and account validation', () {
    expect(money(123456), '₹1,234.56');
    expect(Validators.accountNumber('12345'), isNotNull);
    expect(Validators.accountNumber('111111111'), isNotNull);
    expect(Validators.accountNumber('1234567890'), isNull);
  });

  testWidgets('bank save sends authenticated payload and reloads masked method', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final methods = <Map<String, dynamic>>[];
    var posts = 0;
    final api = ApiClient(prefs, vault: MemoryVault(), httpClient: MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer test-access');
      final path = request.url.path;
      if (path.endsWith('/v1/documents')) return http.Response('{"documents":[]}', 200);
      if (path.endsWith('/v1/payout-methods')) {
        if (request.method == 'POST') {
          posts++;
          expect(jsonDecode(request.body), {
            'type': 'bank_account',
            'accountHolderName': 'Test Partner',
            'accountNumber': '1234567890',
            'confirmAccountNumber': '1234567890',
            'ifsc': 'HDFC0001234',
            'bankName': 'Test Bank',
            'accountType': 'savings',
            'makePrimary': true,
          });
          methods.add({'id': 'test', 'type': 'bank_account', 'bankName': 'Test Bank',
            'accountLast4': '7890', 'isPrimary': true});
          return http.Response(jsonEncode(methods.first), 201);
        }
        return http.Response(jsonEncode(methods), 200);
      }
      fail('Unexpected request: $path');
    }));
    api.accessToken = 'test-access';
    final state = AppState(api)..partner = {'fullName': 'Test Partner'};
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AddPayoutScreen(state: state, mode: 'bank'),
      )), child: const Text('Open')),
    ))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Test Partner');
    await tester.enterText(fields.at(1), '1234567890');
    await tester.enterText(fields.at(2), '1234567890');
    await tester.enterText(fields.at(3), 'HDFC0001234');
    await tester.enterText(fields.at(4), 'Test Bank');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.text('SAVE BANK ACCOUNT'));
    await tester.pumpAndSettle();
    expect(posts, 1);
    await tester.pumpWidget(MaterialApp(home: BankScreen(state: state)));
    await tester.pumpAndSettle();
    expect(find.textContaining('7890'), findsWidgets);
    expect(find.textContaining('1234567890'), findsNothing);
  });
}
