/// Formats Indian local numbers and preserves explicit international prefixes.
String displayPersonalPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return 'Not added';
  if (digits.length == 14 && digits.startsWith('9191')) {
    return displayPersonalPhone(digits.substring(2));
  }
  if (digits.length == 10) {
    return '+91 ${digits.substring(0, 5)} ${digits.substring(5)}';
  }
  if (digits.length == 11 && digits.startsWith('0')) {
    return displayPersonalPhone(digits.substring(1));
  }
  if (digits.length == 12 && digits.startsWith('91')) {
    return displayPersonalPhone(digits.substring(2));
  }
  return raw.trim().startsWith('+') ? '+$digits' : digits;
}

/// Null means the profile provides no verification evidence.
bool? personalPhoneVerification(Map<String, dynamic> profile) {
  for (final key in ['phoneVerified', 'isPhoneVerified', 'mobileVerified']) {
    if (profile[key] is bool) return profile[key] as bool;
  }
  if (profile.containsKey('phoneVerifiedAt')) {
    final value = profile['phoneVerifiedAt'];
    return value != null && value.toString().trim().isNotEmpty;
  }
  return null;
}
