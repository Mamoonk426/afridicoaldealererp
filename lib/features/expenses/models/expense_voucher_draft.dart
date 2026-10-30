import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import 'expense_line_draft.dart';

/// Draft representation of a paid expense voucher (CT-051 / CT-052).
///
/// Invariants (FN-10 / FN-12):
/// - Every expense is Paid upon entry (no Unpaid status or payable).
/// - Requires exactly one paying owned account.
/// - Lines must not be empty, each line > 0.
/// - Total voucher amount is the exact sum of line items.
@immutable
class ExpenseVoucherDraft {
  const ExpenseVoucherDraft({
    required this.accountId,
    required this.expenseDate,
    required this.lines,
    this.description,
  });

  final AccountId accountId;
  final BusinessDate expenseDate;
  final List<ExpenseLineDraft> lines;
  final String? description;

  /// Calculates the total voucher amount across all itemized lines.
  PkrAmount get totalAmount {
    var totalPaisa = 0;
    for (final line in lines) {
      totalPaisa += line.amount.paisa;
    }
    return PkrAmount.fromPaisa(totalPaisa);
  }

  /// Validates the voucher draft and all itemized lines.
  void validate() {
    if (lines.isEmpty) {
      throw const ValidationFailure(
        message: 'An expense voucher must contain at least one itemized line.',
      );
    }
    for (final line in lines) {
      line.validate();
    }
    if (!totalAmount.isPositive) {
      throw const ValidationFailure(
        message: 'Total expense voucher amount must be strictly greater than zero.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseVoucherDraft &&
          accountId == other.accountId &&
          expenseDate == other.expenseDate &&
          listEquals(lines, other.lines) &&
          description == other.description;

  @override
  int get hashCode => Object.hash(
        accountId,
        expenseDate,
        Object.hashAll(lines),
        description,
      );
}
