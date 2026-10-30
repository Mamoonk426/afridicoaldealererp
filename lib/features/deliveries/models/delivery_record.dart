import 'package:flutter/foundation.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/weight_mt.dart';
import 'delivery_status.dart';

/// Domain representation of a physical destination delivery confirmation (CT-062).
///
/// Invariants (PRD-OPS-02 / OP-02 / CT-062 Acceptance):
/// - Explicit dealer-confirmed destination quantity and date.
/// - Delivery state is never manufactured or assumed from completed sale alone.
/// - Immutable operational history is retained; append-only events.
/// - Does not alter financial ledgers or sale pricing without explicit commercial review.
@immutable
class DeliveryRecord {
  const DeliveryRecord({
    required this.id,
    required this.dealId,
    required this.deliveredWeight,
    required this.shortage,
    required this.deliveryDate,
    required this.status,
    required this.confirmedAt,
    required this.createdAt,
    this.dealNumber,
    this.receiverName,
    this.destinationLocation,
    this.receivingSlipNumber,
    this.notes,
  });

  /// Factory creating domain record from Drift generated entity.
  factory DeliveryRecord.fromEntity(Delivery entity, {String? dealNumber}) {
    return DeliveryRecord(
      id: DeliveryId(entity.id),
      dealId: DealId(entity.dealId),
      dealNumber: dealNumber,
      deliveredWeight: WeightMt.fromKg(entity.deliveredWeightKg),
      shortage: WeightMt.fromKg(entity.shortageKg),
      deliveryDate: BusinessDate.parse(entity.deliveryDate),
      status: DeliveryStatus.fromDbValue(entity.status),
      receiverName: entity.receiverName,
      destinationLocation: entity.destinationLocation,
      receivingSlipNumber: entity.receivingSlipNumber,
      notes: entity.notes,
      confirmedAt: entity.confirmedAt,
      createdAt: entity.createdAt,
    );
  }

  final DeliveryId id;
  final DealId dealId;
  final String? dealNumber;
  final WeightMt deliveredWeight;
  final WeightMt shortage;
  final BusinessDate deliveryDate;
  final DeliveryStatus status;
  final String? receiverName;
  final String? destinationLocation;
  final String? receivingSlipNumber;
  final String? notes;
  final DateTime confirmedAt;
  final DateTime createdAt;

  /// True if destination delivered weight was less than expected origin loading weight.
  bool get hasShortage => shortage.inKg > 0;

  /// True if the shortage event has been approved and its accounting voucher posted (CT-063/CT-064).
  bool get isShortageApproved => status == DeliveryStatus.shortageApproved;

  /// True if a shortage occurred and still requires commercial review and approval by dealer.
  bool get requiresShortageReview =>
      hasShortage && status != DeliveryStatus.shortageApproved;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeliveryRecord &&
          id == other.id &&
          dealId == other.dealId &&
          deliveredWeight == other.deliveredWeight &&
          deliveryDate == other.deliveryDate;

  @override
  int get hashCode => Object.hash(id, dealId, deliveredWeight, deliveryDate);

  @override
  String toString() =>
      'DeliveryRecord($id, deal: ${dealNumber ?? dealId.value}, weight: ${deliveredWeight.formatMt()} MT, status: ${status.displayName}, date: ${deliveryDate.formatIso()})';
}
