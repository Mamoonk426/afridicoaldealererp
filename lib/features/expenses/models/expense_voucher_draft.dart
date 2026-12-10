import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import 'expense_line_draft.dart';

/// Draft representation of an expense voucher (CT-051 / CT-052).
///
/// Invariants (FN-10 / FN-12):
/// - FN-10: Paid OR on-account ("pay later") for direct deal expenses; general
///   operating expenses remain paid-only.
/// - Requires exactly one of paying owned account ([accountId], paid mode) or
///   payee party ([payeeId], on-account mode).
/// - Lines must not be empty, each line > 0.
/// - Total voucher amount is the exact sum of line items.
@immutable
class ExpenseVoucherDraft {
  const ExpenseVoucherDraft({
    this.accountId,
    this.payeeId,
    required this.expenseDate,
    required this.lines,
    this.description,
  });

  final AccountId? accountId;
  final PartyId? payeeId;
  final BusinessDate expenseDate;
  final List<ExpenseLineDraft> lines;
  final String? description;

  bool get isOnAccount => payeeId != null;
  String get settlementMode => isOnAccount ? 'on_account' : 'paid';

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
    final hasAccount = accountId != null;
    final hasPayee = payeeId != null;
    if (hasAccount == hasPayee) {
      throw const ValidationFailure(
        message:
            'Specify either a paying account (paid) or a payee party (on-account), not both or neither.',
      );
    }
    if (accountId != null) {
      UuidIdentifier.validate(accountId!.value, 'AccountId');
    }
    if (payeeId != null) {
      UuidIdentifier.validate(payeeId!.value, 'PayeeId');
    }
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
        message:
            'Total expense voucher amount must be strictly greater than zero.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseVoucherDraft &&
          accountId == other.accountId &&
          payeeId == other.payeeId &&
          expenseDate == other.expenseDate &&
          listEquals(lines, other.lines) &&
          description == other.description;

  @override
  int get hashCode => Object.hash(
    accountId,
    payeeId,
    expenseDate,
    Object.hashAll(lines),
    description,
  );
}
