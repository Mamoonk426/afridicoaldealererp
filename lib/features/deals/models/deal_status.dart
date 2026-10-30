import '../../../core/errors/app_failure.dart';

/// Lifecycle states of a Deal aggregate (CT-029 / DL-04).
///
/// Invariants:
/// - [draft]: Initial state; unposted, fully editable, discardable. Strictly zero financial ledger rows.
/// - [pendingSale]: Purchase committed; virtual coal inventory recognized; awaiting finalized sale.
/// - [completed]: Manually finalized sale committed to single customer; revenue and COGS recognized.
/// - [reversed]: Auditable linked reversal; terminal state; historical records immutable.
enum DealStatus {
  draft('draft'),
  pendingSale('pending_sale'),
  completed('completed'),
  reversed('reversed');

  const DealStatus(this.dbValue);

  final String dbValue;

  String get displayName {
    switch (this) {
      case DealStatus.draft:
        return 'Draft';
      case DealStatus.pendingSale:
        return 'Pending Sale';
      case DealStatus.completed:
        return 'Completed';
      case DealStatus.reversed:
        return 'Reversed';
    }
  }

  static DealStatus fromDbValue(String value) {
    switch (value.toLowerCase()) {
      case 'draft':
        return DealStatus.draft;
      case 'pending_sale':
      case 'pendingsale':
        return DealStatus.pendingSale;
      case 'completed':
        return DealStatus.completed;
      case 'reversed':
        return DealStatus.reversed;
      default:
        throw ValidationFailure(message: 'Unknown deal status: "$value".');
    }
  }

  /// Evaluates whether transitioning to [target] is permitted by state machine invariants.
  bool canTransitionTo(DealStatus target) {
    if (this == target) return true;

    switch (this) {
      case DealStatus.draft:
        // Draft can transition to PendingSale (purchase committed) or Reversed/Discarded
        return target == DealStatus.pendingSale ||
            target == DealStatus.reversed;
      case DealStatus.pendingSale:
        // PendingSale can transition to Completed (sale finalized) or Reversed
        return target == DealStatus.completed || target == DealStatus.reversed;
      case DealStatus.completed:
        // Completed deal can only transition to Reversed via linked reversal
        return target == DealStatus.reversed;
      case DealStatus.reversed:
        // Reversed is an immutable terminal audit state
        return false;
    }
  }

  /// Validates and applies the transition, throwing [ValidationFailure] if illegal.
  DealStatus transitionTo(DealStatus target) {
    if (!canTransitionTo(target)) {
      throw ValidationFailure(
        message:
            'Invalid deal transition from "$dbValue" to "${target.dbValue}". '
            'Draft deals cannot skip to Completed, and committed deals cannot revert to Draft.',
      );
    }
    return target;
  }
}
