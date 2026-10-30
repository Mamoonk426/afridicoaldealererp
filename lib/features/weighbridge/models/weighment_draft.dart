import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/weight_mt.dart';

/// Form/command input draft for capturing a weighbridge ticket (CT-061).
///
/// Invariants:
/// - A valid target DealId is required.
/// - The weighment date must be specified.
/// - Either both gross and tare weights are provided (with Gross >= Tare),
///   or a direct verified net weight is provided.
/// - Computed or direct net weight must be strictly positive (> 0 MT).
class WeighmentDraft {
  const WeighmentDraft({
    required this.dealId,
    required this.weighmentDate,
    this.grossWeight,
    this.tareWeight,
    this.directNetWeight,
    this.scaleName,
    this.slipNumber,
  });

  final DealId dealId;
  final BusinessDate weighmentDate;
  final WeightMt? grossWeight;
  final WeightMt? tareWeight;
  final WeightMt? directNetWeight;
  final String? scaleName;
  final String? slipNumber;

  /// Computes the net weight based on gross/tare inputs or direct net.
  WeightMt computeNetWeight() {
    if (grossWeight != null && tareWeight != null) {
      if (grossWeight!.inKg < tareWeight!.inKg) {
        throw const ValidationFailure(
          fieldName: 'grossWeight',
          message:
              'Gross laden weight cannot be less than empty truck tare weight.',
        );
      }
      return WeightMt.fromKg(grossWeight!.inKg - tareWeight!.inKg);
    }

    if (directNetWeight != null) {
      return directNetWeight!;
    }

    throw const ValidationFailure(
      fieldName: 'netWeight',
      message: 'Either gross and tare weights or a verified direct net weight must be entered.',
    );
  }

  /// Validates all weighment invariants. Throws [ValidationFailure] if invalid.
  void validate() {
    final net = computeNetWeight();
    if (net.inKg <= 0) {
      throw const ValidationFailure(
        fieldName: 'netWeight',
        message: 'Net coal weight must be strictly greater than 0 kg.',
      );
    }

    if (grossWeight != null && grossWeight!.inKg <= 0) {
      throw const ValidationFailure(
        fieldName: 'grossWeight',
        message: 'Gross truck weight must be greater than zero.',
      );
    }

    if (tareWeight != null && tareWeight!.inKg <= 0) {
      throw const ValidationFailure(
        fieldName: 'tareWeight',
        message: 'Empty truck tare weight must be greater than zero.',
      );
    }
  }
}
