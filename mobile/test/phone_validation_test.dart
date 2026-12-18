import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/core/firebase_phone_auth.dart';
import 'package:vpnexues_partner/core/validators.dart';

void main() {
  test('maxNationalDigits counts only the calling-code digits', () {
    expect(Validators.maxNationalDigits('+91'), 13);
    expect(Validators.maxNationalDigits('+94'), 13);
    expect(Validators.maxNationalDigits('+1'), 14);
    expect(Validators.maxNationalDigits(''), 15);
  });

  test('phone normalization never guesses a country', () {
    expect(
      () => normalizeFirebasePhoneNumber('9876543210'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => normalizeFirebasePhoneNumber('0771234567'),
      throwsA(isA<FormatException>()),
    );
    expect(normalizeFirebasePhoneNumber('+91 98765 43210'), '+919876543210');
    expect(normalizeFirebasePhoneNumber('0094 77 123 4567'), '+94771234567');
  });

  test('existing phone-auth validation mappings stay user-facing', () {
    expect(
      firebasePhoneOtpMessage(const FormatException('Enter a valid international mobile number.')),
      'Enter a valid international mobile number.',
    );
    expect(
      firebasePhoneOtpMessage(StateError('Verification session expired. Please request a new code.')),
      'Verification session expired. Please request a new code.',
    );
  });
}
