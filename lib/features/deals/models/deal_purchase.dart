import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';

/// Recorded purchase associated with a deal (CT-029 / DL-02 / DL-05).
///
/// Invariants:
/// - Exactly one purchase record exists per deal.
/// - Monetary total = weight × rate.
class DealPurchase {
  const DealPurchase({
    required this.id,
    required this.dealId,
    this.operationId,
    required this.supplierPartyId,
    this.truckId,
    this.driverId,
    required this.purchaseDate,
    required this.purchasedWeight,
    required this.ratePaisaPerMt,
    required this.totalAmount,
    this.mineName,
    required this.status,
    required this.createdAt,
  });

  final PurchaseId id;
  final DealId dealId;
  final String? operationId;
  final PartyId supplierPartyId;
  final TruckId? truckId;
  final DriverId? driverId;
  final BusinessDate purchaseDate;
  final WeightMt purchasedWeight;
  final int ratePaisaPerMt;
  final PkrAmount totalAmount;
  final String? mineName;
  final String status; // 'draft', 'posted', 'reversed'
  final DateTime createdAt;

  bool get isPosted => status == 'posted';
  bool get isDraft => status == 'draft';
  bool get isReversed => status == 'reversed';
}
