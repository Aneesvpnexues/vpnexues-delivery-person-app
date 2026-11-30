import 'package:flutter_test/flutter_test.dart';

import 'package:vpnexues_partner/core/format.dart';

void main() {
  test('partner onboarding status has a readable label', () {
    expect(statusLabel('onboarding'), 'Onboarding');
    expect(statusLabel('active'), 'Active');
    expect(statusLabel('suspended'), 'Suspended');
  });

  test('KYC labels match backend kyc_status values', () {
    expect(kycStatusLabel('not_started'), 'KYC not started');
    expect(kycStatusLabel('in_review'), 'KYC in review');
    expect(kycStatusLabel('verified'), 'KYC verified');
    expect(kycStatusLabel('rejected'), 'KYC rejected');
    expect(kycStatusLabel('unexpected'), 'KYC unexpected');
  });
}
