import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';

/// Finalized sale linked to a deal (CT-029 / DL-02 / DL-06 / DL-07).
///
/// Invariants:
/// - At most one active finalized sale per deal.
/// - One customer per deal; multi-customer split is strictly prohibited.
class DealSale {
  const DealSale({
    required this.id,
    required this.dealId,
    this.operationId,
    required this.customerPartyId,
    required this.saleDate,
    required this.soldWeight,
    required this.ratePaisaPerMt,
    required this.totalAmount,
    this.mineNo,
    required this.status,
    required this.paymentStatus,
    required this.createdAt,
  });

  final SaleId id;
  final DealId dealId;
  final String? operationId;
  final PartyId customerPartyId;
  final BusinessDate saleDate;
  final WeightMt soldWeight;
  final int ratePaisaPerMt;
  final PkrAmount totalAmount;
  final String? mineNo;
  final String status; // 'draft', 'finalized', 'reversed'
  final String paymentStatus; // 'unpaid', 'partial', 'paid'
  final DateTime createdAt;

  bool get isFinalized => status == 'finalized';
  bool get isDraft => status == 'draft';
  bool get isReversed => status == 'reversed';
}
