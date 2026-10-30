import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';

/// Draft representation of an internal account transfer between two owned accounts (CT-050).
///
/// Invariants:
/// - Source and destination accounts must be distinct.
/// - Amount must be strictly greater than zero.
/// - Insufficient funds in source account blocks transfer.
/// - Total owned funds unchanged; no party, revenue, or expense ledger effects.
@immutable
class InternalTransferDraft {
  const InternalTransferDraft({
    required this.sourceAccountId,
    required this.destinationAccountId,
    required this.amount,
    required this.transferDate,
    this.notes,
  });

  final AccountId sourceAccountId;
  final AccountId destinationAccountId;
  final PkrAmount amount;
  final BusinessDate transferDate;
  final String? notes;

  /// Validates the domain constraints of the transfer draft.
  void validate() {
    if (sourceAccountId == destinationAccountId) {
      throw const ValidationFailure(
        message: 'Source and destination accounts must be distinct.',
      );
    }
    if (!amount.isPositive) {
      throw const ValidationFailure(
        message: 'Transfer amount must be strictly greater than zero.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InternalTransferDraft &&
          sourceAccountId == other.sourceAccountId &&
          destinationAccountId == other.destinationAccountId &&
          amount == other.amount &&
          transferDate == other.transferDate &&
          notes == other.notes;

  @override
  int get hashCode => Object.hash(
        sourceAccountId,
        destinationAccountId,
        amount,
        transferDate,
        notes,
      );
}
