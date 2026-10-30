import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';

/// Form draft state for receiving a payment from a trading partner (CT-044).
@immutable
class ReceivePaymentDraft {
  const ReceivePaymentDraft({
    required this.accountId,
    required this.partyId,
    this.dealId,
    required this.amount,
    required this.paymentDate,
    this.notes,
  });

  /// The receiving owned bank or cash account.
  final AccountId accountId;

  /// The customer or trading partner paying funds.
  final PartyId partyId;

  /// Optional deal reference. When omitted, party balance is credited without altering any deal status (FN-04).
  final DealId? dealId;

  /// Payment amount received (must be positive).
  final PkrAmount amount;

  /// Business date of the funds receipt.
  final BusinessDate paymentDate;

  /// Optional cheque number, transfer reference, or notes.
  final String? notes;

  /// Validates receive payment input parameters before database posting.
  void validate() {
    if (amount.paisa <= 0) {
      throw const ValidationFailure(
        message: 'Payment receipt amount must be greater than zero.',
      );
    }
    if (accountId.value.trim().isEmpty) {
      throw const ValidationFailure(
        message: 'Receiving bank or cash account must be selected.',
      );
    }
    if (partyId.value.trim().isEmpty) {
      throw const ValidationFailure(message: 'Paying party must be selected.');
    }
  }

  ReceivePaymentDraft copyWith({
    AccountId? accountId,
    PartyId? partyId,
    DealId? dealId,
    bool clearDealId = false,
    PkrAmount? amount,
    BusinessDate? paymentDate,
    String? notes,
  }) {
    return ReceivePaymentDraft(
      accountId: accountId ?? this.accountId,
      partyId: partyId ?? this.partyId,
      dealId: clearDealId ? null : (dealId ?? this.dealId),
      amount: amount ?? this.amount,
      paymentDate: paymentDate ?? this.paymentDate,
      notes: notes ?? this.notes,
    );
  }
}
