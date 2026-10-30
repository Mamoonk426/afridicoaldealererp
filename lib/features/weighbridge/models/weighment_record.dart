import 'package:flutter/foundation.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/weight_mt.dart';

/// Domain representation of a physical weighbridge scale ticket / event (CT-061).
///
/// Invariants (PRD-OPS-02, OP-02):
/// - Net weight is immutable, nonnegative, and verified.
/// - Gross and tare are optional but when provided, Gross >= Tare and Net = Gross - Tare.
/// - Origin and destination measurements remain distinct records.
/// - Shortage is calculated relative to the purchase loading weight, but does not
///   alter financial ledgers without explicit commercial review (OP-04).
@immutable
class WeighmentRecord {
  const WeighmentRecord({
    required this.id,
    required this.dealId,
    required this.netWeight,
    required this.shortage,
    required this.weighmentDate,
    required this.createdAt,
    this.dealNumber,
    this.grossWeight,
    this.tareWeight,
    this.scaleName,
    this.slipNumber,
  });

  /// Factory creating domain record from Drift generated entity.
  factory WeighmentRecord.fromEntity(Weighment entity, {String? dealNumber}) {
    return WeighmentRecord(
      id: WeighmentId(entity.id),
      dealId: DealId(entity.dealId),
      dealNumber: dealNumber,
      grossWeight: entity.grossWeightKg != null
          ? WeightMt.fromKg(entity.grossWeightKg!)
          : null,
      tareWeight: entity.tareWeightKg != null
          ? WeightMt.fromKg(entity.tareWeightKg!)
          : null,
      netWeight: WeightMt.fromKg(entity.netWeightKg),
      shortage: WeightMt.fromKg(entity.shortageKg),
      weighmentDate: BusinessDate.parse(entity.weighmentDate),
      scaleName: entity.scaleName,
      slipNumber: entity.slipNumber,
      createdAt: entity.createdAt,
    );
  }

  final WeighmentId id;
  final DealId dealId;
  final String? dealNumber;
  final WeightMt? grossWeight;
  final WeightMt? tareWeight;
  final WeightMt netWeight;
  final WeightMt shortage;
  final BusinessDate weighmentDate;
  final String? scaleName;
  final String? slipNumber;
  final DateTime createdAt;

  /// True if both gross truck weight and tare weight were entered.
  bool get hasGrossAndTare => grossWeight != null && tareWeight != null;

  /// True if transit shortage was detected compared to loading weight.
  bool get hasShortage => shortage.inKg > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WeighmentRecord &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'WeighmentRecord(id: $id, deal: $dealNumber, net: ${netWeight.format()}, shortage: ${shortage.format()})';
}
