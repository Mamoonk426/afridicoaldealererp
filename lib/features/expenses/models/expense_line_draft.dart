import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/pkr_amount.dart';
import 'expense_category.dart';

/// Draft of a single itemized expense line (CT-051 / CT-052).
@immutable
class ExpenseLineDraft {
  const ExpenseLineDraft({
    required this.category,
    required this.amount,
    this.dealId,
    this.notes,
  });

  final ExpenseCategory category;
  final PkrAmount amount;
  final DealId? dealId;
  final String? notes;

  /// Validates domain invariants for this expense line.
  void validate() {
    if (!amount.isPositive) {
      throw const ValidationFailure(
        message: 'Expense line amount must be strictly greater than zero.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseLineDraft &&
          category == other.category &&
          amount == other.amount &&
          dealId == other.dealId &&
          notes == other.notes;

  @override
  int get hashCode => Object.hash(category, amount, dealId, notes);
}
