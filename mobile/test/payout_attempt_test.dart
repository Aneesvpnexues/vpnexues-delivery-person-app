import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/core/payout_attempt.dart';

void main() {
  test('retries of the same payout reuse one idempotency key', () {
    var generated = 0;
    final tracker = PayoutAttemptTracker(createKey: (amount) {
      generated++;
      return 'key-$amount-$generated';
    });

    final first = tracker.keyFor(10000);
    final retry = tracker.keyFor(10000);

    expect(retry, first);
    expect(generated, 1);
    expect(tracker.hasPending, isTrue);
  });

  test('a different amount starts a new logical payout', () {
    var generated = 0;
    final tracker = PayoutAttemptTracker(createKey: (amount) {
      generated++;
      return 'key-$amount-$generated';
    });

    final first = tracker.keyFor(10000);
    final second = tracker.keyFor(20000);

    expect(second, isNot(first));
    expect(generated, 2);
  });

  test('reset clears the pending attempt so the next tap starts fresh', () {
    var generated = 0;
    final tracker = PayoutAttemptTracker(createKey: (amount) {
      generated++;
      return 'key-$amount-$generated';
    });

    final first = tracker.keyFor(10000);
    tracker.reset();
    expect(tracker.hasPending, isFalse);
    final afterReset = tracker.keyFor(10000);

    expect(afterReset, isNot(first));
    expect(generated, 2);
  });
}
