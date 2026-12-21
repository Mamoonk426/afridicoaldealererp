import 'package:flutter/foundation.dart';

import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import 'expense_category.dart';

/// A single itemized expense line attached to an expense voucher (CT-051 / CT-052).
@immutable
class ExpenseLine {
  const ExpenseLine({
    required this.id,
    required this.expenseVoucherId,
    required this.category,
    this.dealId,
    required this.amount,
    this.notes,
    this.operationId,
  });

  final String id;
  final String expenseVoucherId;
  final ExpenseCategory category;
  final DealId? dealId;
  final PkrAmount amount;
  final String? notes;

  /// Operation ID of the owning voucher, used for transaction correction actions.
  final String? operationId;

  bool get isDirectLandedCost => dealId != null && category.isDirectLandedCost;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseLine &&
          id == other.id &&
          expenseVoucherId == other.expenseVoucherId &&
          category == other.category &&
          dealId == other.dealId &&
          amount == other.amount;

  @override
  int get hashCode =>
      Object.hash(id, expenseVoucherId, category, dealId, amount);
}

/// Domain model of a posted expense voucher header (paid or on-account) and itemized lines.
@immutable
class ExpenseVoucher {
  const ExpenseVoucher({
    required this.id,
    required this.operationId,
    required this.dealerId,
    this.accountId,
    this.settlementMode = 'paid',
    this.payeeId,
    required this.totalAmount,
    required this.expenseDate,
    this.description,
    this.isReversed = false,
    required this.createdAt,
    this.lines = const [],
  });

  final String id;
  final OperationId operationId;
  final String dealerId;
  final AccountId? accountId;
  final String settlementMode;
  final PartyId? payeeId;
  final PkrAmount totalAmount;
  final BusinessDate expenseDate;
  final String? description;
  final bool isReversed;
  final DateTime createdAt;
  final List<ExpenseLine> lines;

  bool get isOnAccount => settlementMode == 'on_account';
  bool get isPaid => settlementMode == 'paid';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseVoucher &&
          id == other.id &&
          operationId == other.operationId &&
          accountId == other.accountId &&
          settlementMode == other.settlementMode &&
          payeeId == other.payeeId &&
          totalAmount == other.totalAmount &&
          expenseDate == other.expenseDate &&
          isReversed == other.isReversed &&
          listEquals(lines, other.lines);

  @override
  int get hashCode => Object.hash(
    id,
    operationId,
    accountId,
    settlementMode,
    payeeId,
    totalAmount,
    expenseDate,
    isReversed,
    Object.hashAll(lines),
  );
}

/// Direct expense line paired with voucher settlement metadata for UI display.
@immutable
class DealDirectExpenseLineView {
  const DealDirectExpenseLineView({
    required this.line,
    required this.isOnAccount,
    this.payeeName,
  });

  final ExpenseLine line;
  final bool isOnAccount;
  final String? payeeName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DealDirectExpenseLineView &&
          line == other.line &&
          isOnAccount == other.isOnAccount &&
          payeeName == other.payeeName;

  @override
  int get hashCode => Object.hash(line, isOnAccount, payeeName);
}
