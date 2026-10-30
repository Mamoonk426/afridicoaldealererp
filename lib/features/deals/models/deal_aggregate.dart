import '../../../core/errors/app_failure.dart';
import 'deal.dart';
import 'deal_purchase.dart';
import 'deal_sale.dart';
import 'deal_status.dart';

/// Full Deal Aggregate root encapsulating deal, purchase, and sale (CT-029).
///
/// Invariants (DL-02 / DL-07):
/// - Exactly one recorded purchase per deal.
/// - At most one active finalized sale per deal.
/// - One customer per deal; multi-customer split is strictly prohibited.
/// - In Draft state, zero ledger lines are posted.
class DealAggregate {
  const DealAggregate({
    required this.deal,
    this.purchase,
    this.sale,
  });

  final Deal deal;
  final DealPurchase? purchase;
  final DealSale? sale;

  /// Validates all domain invariants on the aggregate.
  void validateInvariants() {
    // 1. Invariant: Draft deals cannot have finalized sales
    if (deal.status == DealStatus.draft && sale != null && sale!.isFinalized) {
      throw const ValidationFailure(
        message: 'A draft deal cannot have a finalized sale. Purchase must be committed first.',
      );
    }

    // 2. Invariant: Completed deals must have a purchase and a finalized sale
    if (deal.status == DealStatus.completed) {
      if (purchase == null) {
        throw const ValidationFailure(
          message: 'A completed deal must have an active purchase record.',
        );
      }
      if (sale == null || !sale!.isFinalized) {
        throw const ValidationFailure(
          message: 'A completed deal must have a finalized sale.',
        );
      }
    }

    // 3. Invariant: PendingSale deals must have a purchase
    if (deal.status == DealStatus.pendingSale && purchase == null) {
      throw const ValidationFailure(
        message: 'A deal in pending_sale state must have an associated purchase.',
      );
    }
  }
}
