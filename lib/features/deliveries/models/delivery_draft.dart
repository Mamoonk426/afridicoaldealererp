import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/weight_mt.dart';
import 'delivery_status.dart';

/// Form state for confirming physical destination delivery for a coal deal (CT-062).
@immutable
class DeliveryDraft {
  const DeliveryDraft({
    required this.dealId,
    required this.deliveredWeight,
    required this.deliveryDate,
    this.status = DeliveryStatus.confirmed,
    this.receiverName,
    this.destinationLocation,
    this.receivingSlipNumber,
    this.notes,
  });

  final DealId dealId;
  final WeightMt deliveredWeight;
  final BusinessDate deliveryDate;
  final DeliveryStatus status;
  final String? receiverName;
  final String? destinationLocation;
  final String? receivingSlipNumber;
  final String? notes;

  /// Validates delivery confirmation draft parameters before committing.
  void validate() {
    if (dealId.value.trim().isEmpty) {
      throw const ValidationFailure(
        fieldName: 'dealId',
        message: 'A target deal must be selected for delivery confirmation.',
      );
    }

    if (deliveredWeight.inKg <= 0) {
      throw const ValidationFailure(
        fieldName: 'deliveredWeight',
        message: 'Confirmed delivered weight must be greater than zero.',
      );
    }
  }

  DeliveryDraft copyWith({
    DealId? dealId,
    WeightMt? deliveredWeight,
    BusinessDate? deliveryDate,
    DeliveryStatus? status,
    String? receiverName,
    String? destinationLocation,
    String? receivingSlipNumber,
    String? notes,
  }) {
    return DeliveryDraft(
      dealId: dealId ?? this.dealId,
      deliveredWeight: deliveredWeight ?? this.deliveredWeight,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      status: status ?? this.status,
      receiverName: receiverName ?? this.receiverName,
      destinationLocation: destinationLocation ?? this.destinationLocation,
      receivingSlipNumber: receivingSlipNumber ?? this.receivingSlipNumber,
      notes: notes ?? this.notes,
    );
  }
}
