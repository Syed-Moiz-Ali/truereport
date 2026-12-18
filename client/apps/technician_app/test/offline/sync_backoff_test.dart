/// T-04: the persisted sync retry schedule.
///
/// Exponential growth per attempt, a hard cap, bounded jitter and the
/// server's `Retry-After` (429) taking precedence.
library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/offline/sync_backoff.dart';

const SyncBackoffPolicy _deterministic = SyncBackoffPolicy(jitter: _zeroJitter);

double _zeroJitter() => 0;

void main() {
  test('delay doubles per attempt from the base', () {
    const policy = SyncBackoffPolicy(
      base: Duration(seconds: 5),
      jitter: _zeroJitter,
    );
    expect(policy.delayFor(attempts: 1), const Duration(seconds: 5));
    expect(policy.delayFor(attempts: 2), const Duration(seconds: 10));
    expect(policy.delayFor(attempts: 3), const Duration(seconds: 20));
    expect(policy.delayFor(attempts: 4), const Duration(seconds: 40));
  });

  test('delay is capped', () {
    const policy = SyncBackoffPolicy(
      base: Duration(seconds: 5),
      cap: Duration(minutes: 5),
      jitter: _zeroJitter,
    );
    expect(
      policy.delayFor(attempts: 6),
      const Duration(minutes: 2, seconds: 40),
    );
    expect(policy.delayFor(attempts: 7), const Duration(minutes: 5));
    expect(policy.delayFor(attempts: 30), const Duration(minutes: 5));
  });

  test('jitter is bounded between the capped delay and cap + ratio', () {
    const low = SyncBackoffPolicy(
      base: Duration(seconds: 10),
      cap: Duration(minutes: 5),
      jitterRatio: 0.25,
      jitter: _zeroJitter,
    );
    final high = SyncBackoffPolicy(
      base: const Duration(seconds: 10),
      cap: const Duration(minutes: 5),
      jitterRatio: 0.25,
      jitter: () => 1,
    );
    expect(low.delayFor(attempts: 2), const Duration(seconds: 20));
    expect(high.delayFor(attempts: 2), const Duration(milliseconds: 25000));
    // At the cap the jitter stays bounded too.
    expect(
      high.delayFor(attempts: 30),
      const Duration(minutes: 5) + const Duration(seconds: 75),
    );
  });

  test('default random jitter stays within the documented bounds', () {
    const policy = SyncBackoffPolicy(base: Duration(seconds: 10));
    for (var i = 0; i < 50; i += 1) {
      final delay = policy.delayFor(attempts: 3);
      expect(delay, greaterThanOrEqualTo(const Duration(seconds: 40)));
      expect(delay, lessThanOrEqualTo(const Duration(seconds: 50)));
    }
  });

  test('429 Retry-After wins over the exponential delay', () {
    const policy = _deterministic;
    expect(
      policy.delayFor(attempts: 2, retryAfter: const Duration(seconds: 90)),
      const Duration(seconds: 90),
    );
    // Even beyond the cap: the server said when to come back.
    expect(
      policy.delayFor(attempts: 2, retryAfter: const Duration(minutes: 9)),
      const Duration(minutes: 9),
    );
    // A non-positive Retry-After is ignored.
    expect(
      policy.delayFor(attempts: 1, retryAfter: Duration.zero),
      const Duration(seconds: 5),
    );
  });

  test('Retry-After header values parse in both wire forms', () {
    expect(parseRetryAfter('120'), const Duration(seconds: 120));
    expect(parseRetryAfter(' 45 '), const Duration(seconds: 45));
    expect(parseRetryAfter('0'), isNull);
    expect(parseRetryAfter('-5'), isNull);
    expect(parseRetryAfter(null), isNull);
    expect(parseRetryAfter('nonsense'), isNull);
    final now = DateTime.utc(2026, 12, 18, 9);
    expect(
      parseRetryAfter('Fri, 18 Dec 2026 09:00:30 GMT', now: () => now),
      const Duration(seconds: 30),
    );
    expect(
      parseRetryAfter('Fri, 18 Dec 2026 08:00:00 GMT', now: () => now),
      isNull,
    );
  });
}
