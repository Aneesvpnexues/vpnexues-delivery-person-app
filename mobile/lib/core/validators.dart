/// Shared form validators. Each returns an error message, or null when the
/// value is fine, so screens can show it inline / in a toast and block the
/// next step.
class Validators {
  Validators._();

  static String digitsOnly(String s) => s.replaceAll(RegExp(r'\D'), '');

  /// Indian mobile: 10 digits starting with 6-9 (a leading 0 / 91 is ignored).
  static String? mobile(String raw) {
    var d = digitsOnly(raw);
    if (d.isEmpty) return 'Enter your mobile number';
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    if (d.length != 10) return 'Mobile number must be 10 digits';
    if (!RegExp(r'^[6-9]').hasMatch(d)) {
      return 'Mobile number must start with 6, 7, 8 or 9';
    }
    if (RegExp(r'^(\d)\1{9}$').hasMatch(d)) return 'Enter a real mobile number';
    return null;
  }

  /// Maximum national-number digits allowed by the E.164 limit (15 digits
  /// including the calling code), e.g. 13 for "+91".
  static int maxNationalDigits(String callingCode) {
    final codeDigits = callingCode.replaceAll(RegExp(r'\D'), '').length;
    return (15 - codeDigits).clamp(1, 15).toInt();
  }

  /// The 10-digit form of a mobile number (call after [mobile] passed).
  static String normalizeMobile(String raw) {
    var d = digitsOnly(raw);
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return d;
  }

  static String? name(String raw, {String what = 'your full name'}) {
    final v = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (v.isEmpty) return 'Enter $what';
    if (v.length < 3) return 'Name is too short';
    if (v.length > 60) return 'Name is too long';
    if (!RegExp(r"^[A-Za-z][A-Za-z .'-]*$").hasMatch(v)) {
      return 'Use letters only (no numbers or symbols)';
    }
    return null;
  }

  /// Validates an emergency contact name, rejecting digits-only or non-letter inputs.
  static String? contactName(String raw) {
    final v = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (v.isEmpty) return 'Enter a contact name';
    if (v.length < 2) return 'Contact name is too short';
    if (v.length > 60) return 'Contact name is too long';
    if (!RegExp(r'^[\p{L}][\p{L} .\x27-]*$', unicode: true).hasMatch(v)) {
      return 'Contact name must use letters only (digits are not allowed)';
    }
    return null;
  }

  static String? email(String raw, {bool required = false}) {
    final v = raw.trim();
    if (v.isEmpty) return required ? 'Enter your email address' : null;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(v)
        ? null
        : 'Enter a valid email address';
  }

  static String? referral(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return null;
    return RegExp(r'^[A-Za-z0-9\-–]{4,20}$').hasMatch(v)
        ? null
        : 'Referral code looks wrong';
  }

  static String? accountNumber(String v) {
    if (v.length < 9 || v.length > 18) return 'Account number must be 9–18 digits';
    if (RegExp(r'^(\d)\1+$').hasMatch(v)) return 'Enter a real account number';
    return null;
  }

  static String? ifsc(String v) => RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(v)
      ? null
      : 'Enter a valid 11-character IFSC';

  static String? upi(String v) =>
      RegExp(r'^[\w.-]{2,}@[a-z]{2,}$', caseSensitive: false).hasMatch(v.trim())
          ? null
          : 'Enter a valid UPI ID, like name@okhdfcbank';

  /// Indian registration plate, e.g. TN02AB4821 or TN 02 AB 4821 (BH series too).
  static String? vehicleReg(String raw) {
    final v = raw.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (v.isEmpty) return 'Enter your vehicle registration number';
    if (!RegExp(r'^([A-Z]{2}\d{1,2}[A-Z]{0,3}\d{4}|\d{2}BH\d{4}[A-Z]{1,2})$')
        .hasMatch(v)) {
      return 'Registration looks wrong. Example: TN 02 AB 4821';
    }
    return null;
  }

  static String? year(String raw) {
    if (raw.trim().isEmpty) return null;
    final y = int.tryParse(raw.trim());
    final max = DateTime.now().year + 1;
    if (y == null || y < 1990 || y > max) {
      return 'Enter a year between 1990 and $max';
    }
    return null;
  }

  /// Partners must be at least 18.
  static String? dob(DateTime? d) {
    if (d == null) return null;
    final now = DateTime.now();
    var age = now.year - d.year;
    if (now.isBefore(DateTime(now.year, d.month, d.day))) age -= 1;
    if (age < 18) return 'You must be at least 18 years old';
    if (age > 80) return 'Enter a valid date of birth';
    return null;
  }

  static String? address(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return null;
    return v.length >= 10
        ? null
        : 'Address is too short. Add house, street, area and PIN';
  }
}
