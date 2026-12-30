import 'package:flutter/foundation.dart';

/// Test-only OTP login for explicitly allowlisted test phone numbers.
///
/// Enabled in debug builds by default, or in any build with
/// `--dart-define=DEV_OTP_LOGIN=true`. The central backend only accepts these
/// credentials when `OTP_DEV_ECHO=true` (or legacy `TRIAL_MODE=true`) is set,
/// so production servers stay locked down even if this is enabled in a build.
class DevOtpAuth {
  const DevOtpAuth._();

  static const bool enabled = bool.fromEnvironment(
    'DEV_OTP_LOGIN',
    defaultValue: kDebugMode,
  );

  static const String phoneNumbers = String.fromEnvironment(
    'DEV_OTP_PHONES',
    defaultValue: '+913005551234,+919876543210',
  );

  static const String code = String.fromEnvironment(
    'DEV_OTP_CODE',
    defaultValue: '123456',
  );

  static Set<String> get _phones => phoneNumbers
      .split(',')
      .map((value) => value.trim())
      .where((value) => RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value))
      .toSet();

  static bool isTestPhone(String phone) =>
      enabled && _phones.contains(phone.trim());

  static bool isTestCode(String input) =>
      enabled && input.trim() == code.trim();
}
