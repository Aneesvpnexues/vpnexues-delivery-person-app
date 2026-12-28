import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/widgets/international_phone_field.dart';

void main() {
  test('formats selected country numbers as E.164', () {
    const cases = <(String, String, String)>[
      ('0771234567', 'LK', '+94771234567'),
      ('9876543210', 'IN', '+919876543210'),
      ('501234567', 'AE', '+971501234567'),
      ('7400123456', 'GB', '+447400123456'),
      ('2025550123', 'US', '+12025550123'),
    ];

    for (final (national, country, expected) in cases) {
      final result = InternationalPhoneField.parse(national, country);
      expect(result.isValid, isTrue, reason: '$country $national');
      expect(result.e164, expected);
    }
  });

  test('rejects invalid numbers and unsupported country identifiers', () {
    expect(InternationalPhoneField.parse('123', 'IN').isValid, isFalse);
    expect(InternationalPhoneField.parse('1234567890', 'IN').isValid, isFalse);
    expect(InternationalPhoneField.parse('2025550123', 'ZZ').isValid, isFalse);
  });

  test('allows only explicitly configured fictional numbers in debug mode', () {
    final sriLankan = InternationalPhoneField.parseWithConfiguration(
      '987654321',
      'LK',
      debugBuild: true,
      explicitlyEnabled: true,
      configuredNumbers: '+94987654321',
    );
    expect(sriLankan.isValid, isTrue);
    expect(sriLankan.e164, '+94987654321');

    final legacyIndia = InternationalPhoneField.parseWithConfiguration(
      '3005557887',
      'IN',
      debugBuild: true,
      explicitlyEnabled: true,
      configuredNumbers: '+913005557887',
    );
    expect(legacyIndia.isValid, isTrue);
    expect(legacyIndia.e164, '+913005557887');
  });

  test(
    'rejects test-number exceptions in release or without exact allowlist',
    () {
      for (final options in <({bool debugBuild, bool enabled, String numbers})>[
        (debugBuild: false, enabled: true, numbers: '+94987654321'),
        (debugBuild: true, enabled: false, numbers: '+94987654321'),
        (debugBuild: true, enabled: true, numbers: '+94987654322'),
        (debugBuild: true, enabled: true, numbers: '94987654321'),
      ]) {
        final result = InternationalPhoneField.parseWithConfiguration(
          '987654321',
          'LK',
          debugBuild: options.debugBuild,
          explicitlyEnabled: options.enabled,
          configuredNumbers: options.numbers,
        );
        expect(result.isValid, isFalse);
        expect(result.e164, isNull);
      }
    },
  );

  test('regular Sri Lankan and Indian mobile validation remains enabled', () {
    expect(InternationalPhoneField.parse('0771234567', 'LK').isValid, isTrue);
    expect(InternationalPhoneField.parse('9876543210', 'IN').isValid, isTrue);
    expect(InternationalPhoneField.parse('987654321', 'LK').isValid, isFalse);
  });

  test('explains Indian mobile number prefix requirements', () {
    expect(
      mobileNumberValidationMessage('IN'),
      'Enter a valid Indian mobile number starting with 6, 7, 8 or 9',
    );
    expect(
      mobileNumberValidationMessage('LK'),
      'Enter a valid mobile number for the selected country',
    );
  });

  testWidgets('emits normalized value as the user types', (tester) async {
    final controller = TextEditingController();
    InternationalPhoneValue? value;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InternationalPhoneField(
            controller: controller,
            onChanged: (next) => value = next,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '9876543210');
    expect(value?.isValid, isTrue);
    expect(value?.e164, '+919876543210');
    controller.dispose();
  });
}
