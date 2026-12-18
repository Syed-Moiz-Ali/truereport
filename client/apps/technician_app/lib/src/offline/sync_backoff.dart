import 'dart:math';

/// Retry schedule for queued sync operations (T-04).
///
/// Exponential from [base], doubled per failed attempt, capped at [cap],
/// plus a bounded jitter so a fleet of devices does not retry in lockstep.
/// A server-sent `Retry-After` (429 throttling) always wins over the
/// computed delay. The schedule is stateless: the caller persists the
/// resulting `next_attempt_at` per operation, so a restart replays it.
class SyncBackoffPolicy {
  const SyncBackoffPolicy({
    this.base = const Duration(seconds: 5),
    this.cap = const Duration(minutes: 5),
    this.jitterRatio = 0.25,
    this.jitter,
  });

  /// First retry delay (after one failed attempt).
  final Duration base;

  /// Upper bound on the exponential delay (jitter adds at most
  /// [jitterRatio] on top of it).
  final Duration cap;

  /// Maximum extra fraction of the capped delay, in [0, 1].
  final double jitterRatio;

  /// Deterministic jitter source in [0, 1] for tests; random when null.
  final double Function()? jitter;

  static final Random _random = Random();

  /// Delay before the next attempt after [attempts] consecutive failures.
  ///
  /// [retryAfter] is honoured exactly when positive (server throttling),
  /// otherwise the delay is `min(cap, base * 2^(attempts-1))` scaled by a
  /// jitter factor in `[1, 1 + jitterRatio]`.
  Duration delayFor({required int attempts, Duration? retryAfter}) {
    if (retryAfter != null && retryAfter > Duration.zero) {
      return retryAfter;
    }
    final step = max(attempts, 1);
    final exponential = base.inMilliseconds * pow(2, min(step - 1, 20));
    final capped = min(exponential.toDouble(), cap.inMilliseconds.toDouble());
    final fraction = ((jitter ?? _random.nextDouble)()).clamp(0.0, 1.0);
    return Duration(
      milliseconds: (capped * (1 + jitterRatio * fraction)).round(),
    );
  }
}
