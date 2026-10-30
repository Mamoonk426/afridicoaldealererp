import 'dart:math' as math;

/// Bounded exponential backoff policy for transactional outbox sync retries (CT-078 / Architecture §7).
///
/// Backoff Formula:
///   delay = min(initialDelay * (multiplier ^ (retryCount - 1)), maxDelay)
///
/// Invariants:
/// - Retry count 0 has 0 delay.
/// - Retries scale exponentially to prevent thundering herd / battery drain.
/// - Delay is strictly bounded at [maxDelay] so retry intervals never expand indefinitely.
class OutboxRetryPolicy {
  const OutboxRetryPolicy({
    this.initialDelay = const Duration(seconds: 1),
    this.multiplier = 2.0,
    this.maxDelay = const Duration(minutes: 5),
    this.maxRetries = 10,
  });

  final Duration initialDelay;
  final double multiplier;
  final Duration maxDelay;
  final int maxRetries;

  /// Calculates the backoff duration for the next retry given current [retryCount].
  Duration calculateDelay(int retryCount) {
    if (retryCount <= 0) return Duration.zero;

    // Use retryCount - 1 so the 1st retry waits initialDelay
    final exponent = retryCount - 1;
    final factor = math.pow(multiplier, exponent);
    final delayMs = (initialDelay.inMilliseconds * factor).round();

    if (delayMs >= maxDelay.inMilliseconds || factor.isInfinite) {
      return maxDelay;
    }
    return Duration(milliseconds: delayMs);
  }

  /// Calculates the timestamp when the next retry is eligible to execute.
  DateTime calculateNextRetryAt(int retryCount, {DateTime? from}) {
    final baseTime = from ?? DateTime.now();
    return baseTime.add(calculateDelay(retryCount));
  }

  /// Whether the operation has reached its maximum configured retry threshold.
  bool canRetry(int retryCount) {
    return retryCount < maxRetries;
  }
}
