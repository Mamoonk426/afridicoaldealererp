import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';

/// Form draft state for making a payment to a supplier, transporter, or trading partner (CT-045).
///
/// Invariants (FN-01 / FN-04 / FN-07):
/// - A payment uses exactly ONE paying owned bank or cash account.
/// - Available funds in the paying account must equal or exceed the requested amount.
/// - Mandatory party and strictly positive amount.
/// - Deal reference is OPTIONAL:
///   - When omitted, party balance is debited without altering any deal status (FN-04).
///   - When present, contributes to that specific deal's supplier payment status (FN-05).
@immutable
class MakePaymentDraft {
  const MakePaymentDraft({
    required this.accountId,
    required this.partyId,
    this.dealId,
    required this.amount,
    required this.paymentDate,
    this.notes,
  });

  /// The paying owned bank or cash account (source of funds).
  final AccountId accountId;

  /// The supplier, transporter, or partner receiving funds.
  final PartyId partyId;

  /// Optional deal reference. When omitted, party balance is updated without altering any deal status (FN-04).
  final DealId? dealId;

  /// Payment amount made (must be positive).
  final PkrAmount amount;

  /// Accounting/funds movement business date.
  final BusinessDate paymentDate;

  /// Optional cheque number, transfer reference, or notes.
  final String? notes;

  /// Validates make payment input parameters before database posting.
  void validate() {
    if (amount.paisa <= 0) {
      throw const ValidationFailure(
        message: 'Payment amount must be greater than zero.',
      );
    }
    if (accountId.value.trim().isEmpty) {
      throw const ValidationFailure(
        message: 'Paying bank or cash account must be selected.',
      );
    }
    if (partyId.value.trim().isEmpty) {
      throw const ValidationFailure(message: 'Payee party must be selected.');
    }
  }

  MakePaymentDraft copyWith({
    AccountId? accountId,
    PartyId? partyId,
    DealId? dealId,
    bool clearDealId = false,
    PkrAmount? amount,
    BusinessDate? paymentDate,
    String? notes,
  }) {
    return MakePaymentDraft(
      accountId: accountId ?? this.accountId,
      partyId: partyId ?? this.partyId,
      dealId: clearDealId ? null : (dealId ?? this.dealId),
      amount: amount ?? this.amount,
      paymentDate: paymentDate ?? this.paymentDate,
      notes: notes ?? this.notes,
    );
  }
}
