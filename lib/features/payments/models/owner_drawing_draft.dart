import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';

/// Draft representation of an owner personal withdrawal/drawing transaction (CT-053 / FN-11).
///
/// Invariants:
/// - Drawings reduce equity contra and owned funds; NEVER general operating expenses or direct costs.
/// - Requires exactly one paying owned account.
/// - Amount must be strictly positive.
/// - Insufficient funds in paying account strictly blocks posting.
/// - Zero party ledger effect. Zero profit/expense impact.
@immutable
class OwnerDrawingDraft {
  const OwnerDrawingDraft({
    required this.accountId,
    required this.amount,
    required this.drawingDate,
    this.notes,
  });

  final AccountId accountId;
  final PkrAmount amount;
  final BusinessDate drawingDate;
  final String? notes;

  /// Validates domain invariants.
  void validate() {
    if (!amount.isPositive) {
      throw const ValidationFailure(
        message: 'Withdrawal amount must be strictly greater than zero.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OwnerDrawingDraft &&
          accountId == other.accountId &&
          amount == other.amount &&
          drawingDate == other.drawingDate &&
          notes == other.notes;

  @override
  int get hashCode => Object.hash(
        accountId,
        amount,
        drawingDate,
        notes,
      );
}
