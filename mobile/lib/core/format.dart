
import 'dart:convert';

import 'package:intl/intl.dart';

int asInt(dynamic v, [int fallback = 0]) {
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? fallback;
}

double asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse('$v') ?? fallback;
}

String asString(dynamic v, [String fallback = '']) {
  if (v == null) return fallback;
  if (v is String) return v;
  if (v is Map) {
    // Some backends/drivers serialize DB values (e.g. citext) as {type, value}.
    final value = v['value'] ?? v['vpa'] ?? v['upiVpa'] ?? v['name'];
    if (value != null && value is! Map && value is! List) return '$value';
  }
  return '$v';
}

/// PostgreSQL citext may arrive as a string or a serialized driver value.
String scalarText(dynamic value) {
  if (value is String) return value;
  if (value is Map && value.containsKey('value')) {
    return scalarText(value['value']);
  }
  return '';
}

/// Unwraps nested profile objects that may arrive as maps, JSON strings or
/// JDBC-style `{type, value}` wrappers (for example `city` and `hub`).
Map<String, dynamic> nestedMap(dynamic value) {
  var current = value;
  for (var depth = 0; depth < 3; depth++) {
    if (current is Map) {
      if (current.containsKey('value') &&
          current['value'] != null &&
          (current['type'] != null || current.containsKey('null'))) {
        current = current['value'];
        continue;
      }
      return Map<String, dynamic>.from(current);
    }
    if (current is String) {
      final trimmed = current.trim();
      if (!trimmed.startsWith('{')) return const {};
      try {
        current = jsonDecode(trimmed);
        continue;
      } catch (_) {
        return const {};
      }
    }
    return const {};
  }
  return const {};
}

bool asBool(dynamic v) => v == true;

List<Map<String, dynamic>> mapList(dynamic v) {
  if (v is! List) return const [];
  return v
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

List<String> stringList(dynamic v) {
  if (v is! List) return const [];
  return v.map((e) => '$e').toList();
}

String money(num paise) {
  final hasPaise = paise % 100 != 0;
  final f = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: hasPaise ? 2 : 0,
  );
  return f.format(paise / 100);
}

String rupeesInput(num paise) => (paise / 100).toStringAsFixed(0);

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return 'P';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

String firstName(String name) {
  final p = name.trim().split(RegExp(r'\s+'));
  return p.isEmpty ? name : p.first;
}

DateTime? parseDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse('$v')?.toLocal();
}

String dateTime(dynamic v) {
  final d = parseDate(v);
  if (d == null) return '—';
  return DateFormat('d MMM, h:mm a').format(d);
}

String dateOnly(dynamic v) {
  final d = parseDate(v);
  if (d == null) return '—';
  return DateFormat('d MMM yyyy').format(d);
}

String relative(dynamic v) {
  final d = parseDate(v);
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return DateFormat('d MMM').format(d);
}

String statusLabel(String status) {
  const labels = {
    'assigned': 'New order',
    'accepted': 'Accepted',
    'at_pickup': 'At pickup',
    'picked_up': 'Picked up',
    'arrived': 'Arrived',
    'delivered': 'Delivered',
    'cancelled': 'Cancelled',
    'not_started': 'Not started',
    'in_review': 'In review',
    'verified': 'Verified',
    'rejected': 'Rejected',
    'pending': 'Pending',
    'open': 'Open',
    'resolved': 'Resolved',
    'closed': 'Closed',
    'onboarding': 'Onboarding',
    'active': 'Active',
    'suspended': 'Suspended',
    'deactivated': 'Deactivated',
    'paid': 'Paid',
    'processing': 'Processing',
    'failed': 'Failed',
    'instant': 'Instant',
    'weekly': 'Weekly',
  };
  return labels[status] ?? status.replaceAll('_', ' ');
}

/// KYC labels use the backend `kyc_status` enum verbatim in readable form.
String kycStatusLabel(String status) {
  const labels = {
    'not_started': 'KYC not started',
    'in_review': 'KYC in review',
    'verified': 'KYC verified',
    'rejected': 'KYC rejected',
  };
  return labels[status] ?? 'KYC ${statusLabel(status).toLowerCase()}';
}

String docLabel(String type) {
  const labels = {
    'aadhaar': 'Aadhaar card',
    'pan': 'PAN card',
    'driving_licence': 'Driving licence',
    'vehicle_rc': 'Vehicle RC',
    'vehicle_insurance': 'Vehicle insurance',
    'pucc': 'Pollution certificate',
    'police_verification': 'Police verification',
    'selfie': 'Selfie',
  };
  return labels[type] ?? type.replaceAll('_', ' ');
}

bool isBicycleVehicleType(String? type) => type == 'bicycle';

String vehicleLabel(String type) {
  const labels = {
    'motorbike': 'Motorbike',
    'scooter': 'Scooter',
    'electric_scooter': 'Electric scooter',
    'bicycle': 'Bicycle',
  };
  return labels[type] ?? type.replaceAll('_', ' ');
}

// Supported app language labels.
String langLabel(String code) {
  const labels = {
    'en': 'English',
    'ta': 'Tamil',
    'si': 'Sinhala',
    'hi': 'Hindi',
    'ml': 'Malayalam',
    'te': 'Telugu',
    'kn': 'Kannada',
    'ms': 'Malay',
    'ms_SG': 'Malay (Singapore)',
  };

  return labels[code] ?? 'English';
}

String ledgerLabel(String type) {
  const labels = {
    'delivery_base': 'Delivery pay',
    'delivery_distance': 'Distance pay',
    'tip': 'Customer tip',
    'bonus': 'Bonus',
    'incentive': 'Incentive',
    'deduction': 'Deduction',
    'adjustment': 'Adjustment',
    'payout': 'Payout',
    'payout_fee': 'Payout fee',
  };
  return labels[type] ?? type.replaceAll('_', ' ');
}
