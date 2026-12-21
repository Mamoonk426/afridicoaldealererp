import 'package:flutter/foundation.dart';

import '../../../core/accounting/journal_draft.dart';
import '../../../core/database/app_database.dart' show TransactionCorrection;
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../expenses/models/expense_line_draft.dart';
import '../../expenses/models/expense_voucher_draft.dart';
import '../../expenses/models/freight_payment_draft.dart';
import '../../payments/models/internal_transfer_draft.dart';
import '../../payments/models/make_payment_draft.dart';
import '../../payments/models/owner_drawing_draft.dart';
import '../../payments/models/receive_payment_draft.dart';

/// Persisted, append-only correction history record.
@immutable
class TransactionCorrectionRecord {
  const TransactionCorrectionRecord({
    required this.id,
    required this.transactionType,
    required this.originalTransactionId,
    required this.reason,
    required this.postingDate,
    required this.status,
    required this.createdAt,
    this.dealerId,
    this.originalOperationId,
    this.originalJournalEntryId,
    this.reversalJournalEntryId,
    this.reversalOperationId,
    this.replacementTransactionId,
    this.replacementOperationId,
    this.replacementJournalEntryId,
    this.relatedDealId,
    this.replacementDealId,
    this.previousCorrectionId,
    this.replacementSummaryJson,
  });

  factory TransactionCorrectionRecord.fromRow(TransactionCorrection row) {
    return TransactionCorrectionRecord(
      id: row.id,
      dealerId: row.dealerId,
      transactionType: row.transactionType,
      originalTransactionId: row.originalTransactionId,
      originalOperationId: row.originalOperationId,
      originalJournalEntryId: row.originalJournalEntryId,
      reversalJournalEntryId: row.reversalJournalEntryId,
      reversalOperationId: row.reversalOperationId,
      replacementTransactionId: row.replacementTransactionId,
      replacementOperationId: row.replacementOperationId,
      replacementJournalEntryId: row.replacementJournalEntryId,
      relatedDealId: row.relatedDealId,
      replacementDealId: row.replacementDealId,
      reason: row.reason,
      postingDate: BusinessDate.parse(row.postingDate),
      status: row.status,
      previousCorrectionId: row.previousCorrectionId,
      replacementSummaryJson: row.replacementSummaryJson,
      createdAt: row.createdAt,
    );
  }

  final String id;
  final String? dealerId;
  final String transactionType;
  final String originalTransactionId;
  final String? originalOperationId;
  final String? originalJournalEntryId;
  final String? reversalJournalEntryId;
  final String? reversalOperationId;
  final String? replacementTransactionId;
  final String? replacementOperationId;
  final String? replacementJournalEntryId;
  final String? relatedDealId;
  final String? replacementDealId;
  final String reason;
  final BusinessDate postingDate;
  final String status;
  final String? previousCorrectionId;
  final String? replacementSummaryJson;
  final DateTime createdAt;

  bool get hasReplacement => replacementTransactionId != null;
}

/// Result of an atomic reverse-only or reverse-and-replace command.
@immutable
class TransactionCorrectionResult {
  const TransactionCorrectionResult({required this.correction, this.warning});

  final TransactionCorrectionRecord correction;
  final String? warning;
}

/// Sync state for one operation ID in the local outbox.
enum CorrectionSyncState { synced, pending, failed, notFound }

@immutable
class TransactionCorrectionSyncInfo {
  const TransactionCorrectionSyncInfo({
    required this.operationId,
    required this.state,
    this.errorMessage,
  });

  final String operationId;
  final CorrectionSyncState state;
  final String? errorMessage;
}

/// Contextual impact preview for a correction confirmation.
@immutable
class CorrectionPreview {
  const CorrectionPreview({
    required this.target,
    required this.warning,
    required this.affectsDeal,
  });

  final CorrectionTarget target;
  final String? warning;
  final bool affectsDeal;
}

/// Replacement payload accepted alongside a reversal.
sealed class CorrectionReplacement {
  const CorrectionReplacement();
}

final class ReceivePaymentReplacement extends CorrectionReplacement {
  const ReceivePaymentReplacement(this.draft);
  final ReceivePaymentDraft draft;
}

final class MakePaymentReplacement extends CorrectionReplacement {
  const MakePaymentReplacement(this.draft);
  final MakePaymentDraft draft;
}

final class InternalTransferReplacement extends CorrectionReplacement {
  const InternalTransferReplacement(this.draft);
  final InternalTransferDraft draft;
}

final class OwnerDrawingReplacement extends CorrectionReplacement {
  const OwnerDrawingReplacement(this.draft);
  final OwnerDrawingDraft draft;
}

final class DirectExpenseReplacement extends CorrectionReplacement {
  const DirectExpenseReplacement({required this.draft, required this.dealId});
  final ExpenseVoucherDraft draft;
  final DealId dealId;
}

final class FreightExpenseReplacement extends CorrectionReplacement {
  const FreightExpenseReplacement(this.draft);
  final FreightPaymentDraft draft;
}

final class GeneralExpenseReplacement extends CorrectionReplacement {
  const GeneralExpenseReplacement(this.draft);
  final ExpenseVoucherDraft draft;
}

final class PurchaseReplacement extends CorrectionReplacement {
  const PurchaseReplacement({
    required this.supplierPartyId,
    required this.purchaseDate,
    required this.purchasedWeight,
    required this.ratePaisaPerMt,
    this.mineName,
    this.truckId,
    this.driverId,
  });

  final PartyId supplierPartyId;
  final BusinessDate purchaseDate;
  final WeightMt purchasedWeight;
  final int ratePaisaPerMt;
  final String? mineName;
  final TruckId? truckId;
  final DriverId? driverId;
}

final class SaleReplacement extends CorrectionReplacement {
  const SaleReplacement({
    required this.customerPartyId,
    required this.saleDate,
    required this.soldWeight,
    required this.ratePaisaPerMt,
    this.mineNo,
  });

  final PartyId customerPartyId;
  final BusinessDate saleDate;
  final WeightMt soldWeight;
  final int ratePaisaPerMt;
  final String? mineNo;
}

final class ShortageReplacement extends CorrectionReplacement {
  const ShortageReplacement({
    required this.reviewDate,
    this.deliveryId,
    this.notes,
  });

  final DeliveryId? deliveryId;
  final BusinessDate reviewDate;
  final String? notes;
}

final class JournalOnlyReplacement extends CorrectionReplacement {
  const JournalOnlyReplacement(this.draft);
  final JournalEntryDraft draft;
}

/// A resolved target plus its display metadata before correction starts.
@immutable
class CorrectionTarget {
  const CorrectionTarget({
    required this.transactionType,
    required this.entityId,
    this.operationId,
    this.originalJournalEntryId,
    this.dealId,
    this.dealNumber,
  });

  final String transactionType;
  final String entityId;
  final String? operationId;
  final String? originalJournalEntryId;
  final String? dealId;
  final String? dealNumber;
}

/// Original posted transaction values loaded to prefill a replacement form.
sealed class CorrectionSource {
  const CorrectionSource({required this.operationId});

  final String operationId;
}

final class PurchaseCorrectionSource extends CorrectionSource {
  const PurchaseCorrectionSource({
    required super.operationId,
    required this.purchaseId,
    required this.dealId,
    required this.supplierPartyId,
    required this.purchaseDate,
    required this.purchasedWeight,
    required this.ratePaisaPerMt,
    this.dealNumber,
    this.mineName,
    this.truckId,
    this.driverId,
  });

  final String purchaseId;
  final String dealId;
  final String? dealNumber;
  final PartyId supplierPartyId;
  final BusinessDate purchaseDate;
  final WeightMt purchasedWeight;
  final int ratePaisaPerMt;
  final String? mineName;
  final TruckId? truckId;
  final DriverId? driverId;
}

final class SaleCorrectionSource extends CorrectionSource {
  const SaleCorrectionSource({
    required super.operationId,
    required this.saleId,
    required this.dealId,
    required this.customerPartyId,
    required this.saleDate,
    required this.soldWeight,
    required this.ratePaisaPerMt,
    this.dealNumber,
    this.mineNo,
  });

  final String saleId;
  final String dealId;
  final String? dealNumber;
  final PartyId customerPartyId;
  final BusinessDate saleDate;
  final WeightMt soldWeight;
  final int ratePaisaPerMt;
  final String? mineNo;
}

/// Original posted internal transfer values for reverse-and-replace.
final class InternalTransferCorrectionSource extends CorrectionSource {
  const InternalTransferCorrectionSource({
    required super.operationId,
    required this.voucherId,
    required this.sourceAccountId,
    required this.destinationAccountId,
    required this.amount,
    required this.transferDate,
    this.notes,
  });

  final String voucherId;
  final AccountId sourceAccountId;
  final AccountId destinationAccountId;
  final PkrAmount amount;
  final BusinessDate transferDate;
  final String? notes;
}

/// Original posted customer receipt values for reverse-and-replace.
final class CustomerReceiptCorrectionSource extends CorrectionSource {
  const CustomerReceiptCorrectionSource({
    required super.operationId,
    required this.voucherId,
    required this.accountId,
    required this.partyId,
    required this.amount,
    required this.paymentDate,
    this.dealId,
    this.dealNumber,
    this.notes,
  });

  final String voucherId;
  final AccountId accountId;
  final PartyId partyId;
  final DealId? dealId;
  final String? dealNumber;
  final PkrAmount amount;
  final BusinessDate paymentDate;
  final String? notes;
}

/// Original posted supplier payment values for reverse-and-replace.
final class SupplierPaymentCorrectionSource extends CorrectionSource {
  const SupplierPaymentCorrectionSource({
    required super.operationId,
    required this.voucherId,
    required this.accountId,
    required this.partyId,
    required this.amount,
    required this.paymentDate,
    this.dealId,
    this.dealNumber,
    this.notes,
  });

  final String voucherId;
  final AccountId accountId;
  final PartyId partyId;
  final DealId? dealId;
  final String? dealNumber;
  final PkrAmount amount;
  final BusinessDate paymentDate;
  final String? notes;
}

/// Original posted deal-linked direct expense values for reverse-and-replace.
final class DirectExpenseCorrectionSource extends CorrectionSource {
  const DirectExpenseCorrectionSource({
    required super.operationId,
    required this.voucherId,
    required this.dealId,
    required this.expenseDate,
    required this.lines,
    this.dealNumber,
    this.accountId,
    this.payeeId,
    this.description,
  });

  final String voucherId;
  final DealId dealId;
  final String? dealNumber;
  final AccountId? accountId;
  final PartyId? payeeId;
  final BusinessDate expenseDate;
  final String? description;
  final List<ExpenseLineDraft> lines;
}

/// Original posted transport freight payment values for reverse-and-replace.
final class FreightExpenseCorrectionSource extends CorrectionSource {
  const FreightExpenseCorrectionSource({
    required super.operationId,
    required this.voucherId,
    required this.dealId,
    required this.amount,
    required this.paymentDate,
    this.dealNumber,
    this.accountId,
    this.payeeId,
    this.notes,
    this.biltyNumber,
    this.truckPlate,
    this.driverName,
    this.driverPhone,
    this.transporterName,
    this.ratePerMt,
    this.weightMt,
  });

  final String voucherId;
  final DealId dealId;
  final String? dealNumber;
  final AccountId? accountId;
  final PartyId? payeeId;
  final PkrAmount amount;
  final BusinessDate paymentDate;
  final String? notes;
  final String? biltyNumber;
  final String? truckPlate;
  final String? driverName;
  final String? driverPhone;
  final String? transporterName;
  final PkrAmount? ratePerMt;
  final WeightMt? weightMt;
}

/// Original posted general operating expense values for reverse-and-replace.
final class GeneralExpenseCorrectionSource extends CorrectionSource {
  const GeneralExpenseCorrectionSource({
    required super.operationId,
    required this.voucherId,
    required this.accountId,
    required this.expenseDate,
    required this.lines,
    this.description,
  });

  final String voucherId;
  final AccountId accountId;
  final BusinessDate expenseDate;
  final String? description;
  final List<ExpenseLineDraft> lines;
}
