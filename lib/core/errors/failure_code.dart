/// Stable machine-readable error codes matching domain rules and server RPC responses.
enum FailureCode {
  invalidInput('INVALID_INPUT'),
  insufficientFunds('INSUFFICIENT_FUNDS'),
  duplicateOperation('DUPLICATE_OPERATION'),
  syncConflict('SYNC_CONFLICT'),
  lockedPeriod('LOCKED_PERIOD'),
  authExpired('AUTH_EXPIRED'),
  unauthorized('UNAUTHORIZED'),
  invalidReference('INVALID_REFERENCE'),
  unbalancedJournal('UNBALANCED_JOURNAL'),
  temporarilyUnavailable('TEMPORARILY_UNAVAILABLE'),
  unexpectedError('UNEXPECTED_ERROR');

  const FailureCode(this.wireCode);

  final String wireCode;

  static FailureCode fromWireCode(String? code) {
    if (code == null) return FailureCode.unexpectedError;
    final normalized = code.trim().toUpperCase();
    for (final val in FailureCode.values) {
      if (val.wireCode == normalized) return val;
    }
    return FailureCode.unexpectedError;
  }
}
