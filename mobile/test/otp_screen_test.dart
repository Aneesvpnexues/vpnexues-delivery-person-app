import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/otp_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final entry in const {
    '+94771234567': '+94 77••• ••67',
    '+919876543210': '+91 98••• ••10',
    '+447700900123': '+44 77••• ••23',
  }.entries) {
    testWidgets(
      'OTP destination is masked with the ${entry.value.substring(0, 3)} calling code',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final state = AppState(
          ApiClient(
            prefs,
            vault: MemoryVault(),
            httpClient: MockClient(
              (_) async => throw StateError('unexpected request'),
            ),
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: OtpScreen(state: state, phone: entry.key, purpose: 'login'),
          ),
        );

        expect(find.textContaining('Sent to ${entry.value}'), findsOneWidget);
      },
    );
  }
}
