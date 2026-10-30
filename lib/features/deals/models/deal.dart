import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import 'deal_status.dart';

/// Root Deal entity (CT-029 / DL-02 / DL-08).
///
/// Invariants:
/// - Immutable RFC 4122 [id].
/// - Permanent display number [dealNumber] of form `D-<prefix>-<sequence>`.
/// - Controlled lifecycle transitions governed by [DealStatus].
class Deal {
  const Deal({
    required this.id,
    required this.dealerId,
    required this.dealNumber,
    required this.devicePrefix,
    required this.localSequence,
    required this.status,
    this.isReversed = false,
    this.reversalReason,
    this.reversalDealId,
    required this.createdAt,
    required this.updatedAt,
    this.closedAt,
    this.purchaseDate,
    this.supplierName,
    this.purchasedWeight,
    this.purchaseTotal,
    this.customerName,
    this.soldWeight,
    this.saleTotal,
    this.purchaseRatePaisaPerMt,
    this.truckPlate,
    this.driverName,
    this.mineName,
  });

  final DealId id;
  final String dealerId;
  final String dealNumber;
  final String devicePrefix;
  final int localSequence;
  final DealStatus status;
  final bool isReversed;
  final String? reversalReason;
  final DealId? reversalDealId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? closedAt;

  // Enriched display attributes for Deal list, pending sales, and details (CT-034, CT-035)
  final BusinessDate? purchaseDate;
  final String? supplierName;
  final WeightMt? purchasedWeight;
  final PkrAmount? purchaseTotal;
  final String? customerName;
  final WeightMt? soldWeight;
  final PkrAmount? saleTotal;
  final int? purchaseRatePaisaPerMt;
  final String? truckPlate;
  final String? driverName;
  final String? mineName;

  bool get isDraft => status == DealStatus.draft;
  bool get isPendingSale => status == DealStatus.pendingSale;
  bool get isCompleted => status == DealStatus.completed;

  Deal copyWith({
    DealStatus? status,
    bool? isReversed,
    String? reversalReason,
    DealId? reversalDealId,
    DateTime? updatedAt,
    DateTime? closedAt,
    BusinessDate? purchaseDate,
    String? supplierName,
    WeightMt? purchasedWeight,
    PkrAmount? purchaseTotal,
    String? customerName,
    WeightMt? soldWeight,
    PkrAmount? saleTotal,
    int? purchaseRatePaisaPerMt,
    String? truckPlate,
    String? driverName,
    String? mineName,
  }) {
    return Deal(
      id: id,
      dealerId: dealerId,
      dealNumber: dealNumber,
      devicePrefix: devicePrefix,
      localSequence: localSequence,
      status: status ?? this.status,
      isReversed: isReversed ?? this.isReversed,
      reversalReason: reversalReason ?? this.reversalReason,
      reversalDealId: reversalDealId ?? this.reversalDealId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      closedAt: closedAt ?? this.closedAt,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      supplierName: supplierName ?? this.supplierName,
      purchasedWeight: purchasedWeight ?? this.purchasedWeight,
      purchaseTotal: purchaseTotal ?? this.purchaseTotal,
      customerName: customerName ?? this.customerName,
      soldWeight: soldWeight ?? this.soldWeight,
      saleTotal: saleTotal ?? this.saleTotal,
      purchaseRatePaisaPerMt:
          purchaseRatePaisaPerMt ?? this.purchaseRatePaisaPerMt,
      truckPlate: truckPlate ?? this.truckPlate,
      driverName: driverName ?? this.driverName,
      mineName: mineName ?? this.mineName,
    );
  }
}
