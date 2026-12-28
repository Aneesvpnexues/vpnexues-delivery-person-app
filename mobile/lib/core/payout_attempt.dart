/// Keeps one idempotency key per logical payout operation.
///
/// A retry after a timeout or a 5xx reuses the key, so the backend can return
/// the original payout instead of creating a second one. Changing the amount
/// starts a new logical operation.
class PayoutAttemptTracker {
  PayoutAttemptTracker({String Function(int amountPaise)? createKey})
      : _createKey = createKey ?? _defaultKey;

  final String Function(int amountPaise) _createKey;
  String? _key;
  int? _amountPaise;
  static int _sequence = 0;

  static String _defaultKey(int amountPaise) {
    _sequence++;
    return '${DateTime.now().microsecondsSinceEpoch}-$amountPaise-$_sequence';
  }

  bool get hasPending => _key != null;
  String? get pendingKey => _key;
  int? get pendingAmountPaise => _amountPaise;

  String keyFor(int amountPaise) {
    if (_key == null || _amountPaise != amountPaise) {
      _key = _createKey(amountPaise);
      _amountPaise = amountPaise;
    }
    return _key!;
  }

  void reset() {
    _key = null;
    _amountPaise = null;
  }
}

/// Whether [payout] belongs to [key].
///
/// The API serializes database rows as snake_case (`idempotency_key`), but the
/// camelCase form is tolerated so a serialization change cannot silently break
/// the uncertain-payout status check.
bool payoutHasIdempotencyKey(Map<String, dynamic> payout, String key) {
  if (key.isEmpty) return false;
  final value = payout['idempotency_key'] ?? payout['idempotencyKey'];
  return value?.toString() == key;
}
