import 'package:flutter/foundation.dart';

import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import 'payment_voucher_type.dart';

/// Immutable payment voucher record representing cash/bank receipts, payments, and transfers (CT-044, CT-045, CT-050).
///
/// Invariants (FN-04 / FN-05):
/// - A payment uses exactly ONE owned bank/cash account.
/// - Amount must be positive.
/// - Deal reference is OPTIONAL:
///   - When present, it contributes to that specific deal's payment/collection status.
///   - When absent, it updates only the owned account and the unified party balance, with NO change to any deal's status.
/// - Vouchers post balanced double-entry ledger journals.
@immutable
class PaymentVoucher {
  const PaymentVoucher({
    required this.id,
    required this.operationId,
    required this.dealerId,
    required this.voucherType,
    required this.accountId,
    this.destinationAccountId,
    this.partyId,
    this.dealId,
    required this.amount,
    required this.paymentDate,
    this.notes,
    this.isReversed = false,
    this.reversalOfId,
    required this.createdAt,
  });

  /// Unique UUID of the voucher.
  final VoucherId id;

  /// Globally unique operation ID ensuring sync idempotency.
  final OperationId operationId;

  /// Dealer ID owning this financial transaction.
  final String dealerId;

  /// Voucher classification.
  final PaymentVoucherType voucherType;

  /// Primary source account (for payments/transfers) or destination account (for receipts).
  final AccountId accountId;

  /// Destination account (strictly for internal transfers).
  final AccountId? destinationAccountId;

  /// Trading party associated with this voucher (mandatory for receipts/payments, null for transfers).
  final PartyId? partyId;

  /// Optional deal reference.
  final DealId? dealId;

  /// Non-negative monetary amount in Pakistani Rupees.
  final PkrAmount amount;

  /// Accounting/effective business date of the funds movement.
  final BusinessDate paymentDate;

  /// Transaction remarks, reference numbers, or cheque identifiers.
  final String? notes;

  /// Whether this voucher has been reversed by a compensating entry.
  final bool isReversed;

  /// ID of the original voucher if this is a reversing correction.
  final String? reversalOfId;

  /// Local creation timestamp.
  final DateTime createdAt;

  /// Whether this voucher is explicitly linked to a deal.
  bool get hasDealReference => dealId != null;

  /// Whether this voucher represents money received from a customer/party.
  bool get isReceipt => voucherType == PaymentVoucherType.partyReceiptReceived;

  /// Whether this voucher represents money paid to a supplier/party.
  bool get isPaymentMade => voucherType == PaymentVoucherType.partyPaymentMade;

  /// Whether this voucher represents an internal transfer between owned accounts.
  bool get isTransfer => voucherType == PaymentVoucherType.internalTransfer;
}
