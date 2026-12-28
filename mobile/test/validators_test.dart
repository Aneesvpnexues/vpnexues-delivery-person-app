import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/core/validators.dart';

void main() {
  group('Validators.maxNationalDigits', () {
    test('reserves the calling-code digits from the 15-digit E.164 limit', () {
      expect(Validators.maxNationalDigits('+91'), 13);
      expect(Validators.maxNationalDigits('+1'), 14);
      expect(Validators.maxNationalDigits('+971'), 12);
    });

    test('ignores non-digit characters in the calling code', () {
      expect(Validators.maxNationalDigits('91'), 13);
      expect(Validators.maxNationalDigits('+9 1'), 13);
    });

    test('never returns a non-positive limit for malformed input', () {
      expect(Validators.maxNationalDigits(''), 15);
      expect(Validators.maxNationalDigits('+123456789012345'), 1);
    });
  });
}
