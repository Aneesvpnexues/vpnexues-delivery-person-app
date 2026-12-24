/// Contact validation follows the backend's international phone convention.
class EmergencyContactValidation {
  static const relationships = [
    'parent',
    'spouse',
    'sibling',
    'friend',
    'relative',
    'other',
  ];

  static String? name(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return 'Enter a contact name.';
    if (value.length > 60) return 'Name must be 60 characters or fewer.';
    if (!RegExp(r"^[\p{L}\p{M} .’'\-]+$", unicode: true).hasMatch(value) ||
        !RegExp(r'\p{L}', unicode: true).hasMatch(value)) {
      return 'Enter a name using letters, spaces, apostrophes or hyphens.';
    }
    return null;
  }

  /// Returns null for invalid input. Explicit country codes are preserved.
  static String? normalizePhone(String raw) {
    var value = raw.trim().replaceAll(RegExp(r'[\s\-()]'), '');
    if (value.startsWith('00')) value = '+${value.substring(2)}';
    if (RegExp(r'^[6-9]\d{9}$').hasMatch(value)) value = '+91$value';
    if (RegExp(r'^0[6-9]\d{9}$').hasMatch(value)) {
      value = '+91${value.substring(1)}';
    }
    if (RegExp(r'^91[6-9]\d{9}$').hasMatch(value)) value = '+$value';
    // Sri Lankan local mobile (e.g. 0712345678) -> +94712345678
    if (RegExp(r'^07\d{8}$').hasMatch(value)) {
      value = '+94${value.substring(1)}';
    }
    if (RegExp(r'^947\d{8}$').hasMatch(value)) value = '+$value';
    if (RegExp(r'^\+940\d{9}$').hasMatch(value)) {
      value = '+94${value.substring(4)}';
    }
    return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value) ? value : null;
  }
}
