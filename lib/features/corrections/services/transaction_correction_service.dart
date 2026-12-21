import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/accounting/financial_reversal_service.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/sync/services/correction_history_outbox.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../deals/services/deal_service.dart';
import '../../deliveries/models/delivery_draft.dart';
import '../../deliveries/services/delivery_service.dart';
import '../../expenses/models/expense_category.dart';
import '../../expenses/models/expense_line_draft.dart';
import '../../expenses/models/freight_payment_draft.dart';
import '../../expenses/services/expense_service.dart';
import '../../payments/services/payment_service.dart';
import '../models/transaction_correction.dart';

class _ResolvedEntry {
  const _ResolvedEntry({
    required this.entry,
    required this.impact,
    required this.target,
  });

  final JournalEntry entry;
  final FinancialReversalImpact impact;
  final CorrectionTarget target;
}

class _ReplacementOutcome {
  const _ReplacementOutcome({
    required this.transactionId,
    required this.operationId,
    this.journalEntryId,
    this.dealId,
    this.replacementDealId,
    this.summary,
  });

  final String transactionId;
  final String operationId;
  final String? journalEntryId;
  final String? dealId;
  final String? replacementDealId;
  final Map<String, dynamic>? summary;
}

/// Atomic service for reversible correction workflows and correction history.
///
/// The original posted transaction is never mutated. A reversal journal is
/// posted through [FinancialReversalService], an optional replacement is posted
/// through its approved domain service, and a correction-history row is written
/// inside the same database transaction.
class TransactionCorrectionService {
  TransactionCorrectionService(
    this._db,
    this._reversalService,
    this._dealService,
    this._paymentService,
    this._expenseService,
    this._deliveryService,
    this._uuidService, {
    this.dealerId,
  }) {
    _correctionOutbox = CorrectionHistoryOutbox(
      db: _db,
      uuidService: _uuidService,
    );
  }

  final AppDatabase _db;
  final FinancialReversalService _reversalService;
  final DealService _dealService;
  final PaymentService _paymentService;
  final ExpenseService _expenseService;
  final DeliveryService _deliveryService;
  final UuidService _uuidService;
  final String? dealerId;
  late final CorrectionHistoryOutbox _correctionOutbox;

  Future<CorrectionPreview> previewCorrection({
    required String originalOperationId,
  }) async {
    final resolved = await _resolveEntry(originalOperationId);
    return CorrectionPreview(
      target: resolved.target,
      warning: null,
      affectsDeal: resolved.impact.affectsDeal,
    );
  }

  /// Loads the original posted transaction values for prefilling a replacement
  /// form.
  Future<CorrectionSource?> loadCorrectionSourceForOperation(
    String originalOperationId,
  ) async {
    final normalized = originalOperationId.trim().toLowerCase();
    if (normalized.isEmpty) return null;

    // Loading a correction form is a read-only lookup. An unknown operation
    // should produce no source (so the UI can show its unsupported/missing
    // transaction state) rather than throwing the posting validation error
    // used by preview/correction commands.
    final originalEntry =
        await (_db.select(_db.journalEntries)
              ..where(
                (row) =>
                    row.operationId.equals(normalized) &
                    row.reversalOfEntryId.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    if (originalEntry == null) return null;

    final resolved = await _resolveEntry(normalized);
    return switch (resolved.target.transactionType) {
      'purchase' => _loadPurchaseSource(resolved.target),
      'sale' => _loadSaleSource(resolved.target),
      'internal_transfer' => _loadPaymentSource(resolved.target),
      'customer_receipt' => _loadPaymentSource(resolved.target),
      'supplier_payment' => _loadPaymentSource(resolved.target),
      'direct_expense' => _loadExpenseSource(resolved.target),
      'general_expense' => _loadExpenseSource(resolved.target),
      _ => null,
    };
  }

  Future<PurchaseCorrectionSource?> loadPurchaseCorrectionSourceForDeal(
    DealId dealId,
  ) async {
    final row = await (_db.select(
      _db.purchases,
    )..where((r) => r.dealId.equals(dealId.value))).getSingleOrNull();
    if (row == null) return null;
    final deal = await (_db.select(
      _db.deals,
    )..where((r) => r.id.equals(dealId.value))).getSingleOrNull();
    return _purchaseSource(row, dealNumber: deal?.dealNumber);
  }

  Future<SaleCorrectionSource?> loadSaleCorrectionSourceForDeal(
    DealId dealId,
  ) async {
    final row = await (_db.select(
      _db.sales,
    )..where((r) => r.dealId.equals(dealId.value))).getSingleOrNull();
    if (row == null) return null;
    final deal = await (_db.select(
      _db.deals,
    )..where((r) => r.id.equals(dealId.value))).getSingleOrNull();
    return _saleSource(row, dealNumber: deal?.dealNumber);
  }

  Future<CorrectionSource?> _loadPaymentSource(CorrectionTarget target) async {
    final voucher =
        await (_db.select(_db.paymentVouchers)
              ..where((row) => row.id.equals(target.entityId.toLowerCase())))
            .getSingleOrNull();
    if (voucher == null) return null;
    final operationId = (target.operationId ?? voucher.operationId)
        .toLowerCase();
    if (target.transactionType == 'internal_transfer') {
      final destinationAccountId = voucher.destinationAccountId;
      if (destinationAccountId == null || destinationAccountId.isEmpty) {
        return null;
      }
      return InternalTransferCorrectionSource(
        operationId: operationId,
        voucherId: voucher.id,
        sourceAccountId: AccountId(voucher.accountId),
        destinationAccountId: AccountId(destinationAccountId),
        amount: PkrAmount.fromPaisa(voucher.amountPaisa),
        transferDate: BusinessDate.parse(voucher.paymentDate),
        notes: voucher.notes,
      );
    }
    if (voucher.partyId == null) return null;
    final dealId = voucher.dealId == null ? null : DealId(voucher.dealId!);
    final dealNumber = target.dealNumber ?? await _dealNumberFor(dealId);
    final amount = PkrAmount.fromPaisa(voucher.amountPaisa);
    final paymentDate = BusinessDate.parse(voucher.paymentDate);
    if (target.transactionType == 'customer_receipt') {
      return CustomerReceiptCorrectionSource(
        operationId: operationId,
        voucherId: voucher.id,
        accountId: AccountId(voucher.accountId),
        partyId: PartyId(voucher.partyId!),
        dealId: dealId,
        dealNumber: dealNumber,
        amount: amount,
        paymentDate: paymentDate,
        notes: voucher.notes,
      );
    }
    if (target.transactionType == 'supplier_payment') {
      return SupplierPaymentCorrectionSource(
        operationId: operationId,
        voucherId: voucher.id,
        accountId: AccountId(voucher.accountId),
        partyId: PartyId(voucher.partyId!),
        dealId: dealId,
        dealNumber: dealNumber,
        amount: amount,
        paymentDate: paymentDate,
        notes: voucher.notes,
      );
    }
    return null;
  }

  Future<CorrectionSource?> _loadExpenseSource(CorrectionTarget target) async {
    final voucher =
        await (_db.select(_db.expenseVouchers)
              ..where((row) => row.id.equals(target.entityId.toLowerCase())))
            .getSingleOrNull();
    if (voucher == null) return null;
    final rows = await (_db.select(
      _db.expenseLines,
    )..where((row) => row.expenseVoucherId.equals(voucher.id))).get();
    if (rows.isEmpty) return null;
    final operationId = (target.operationId ?? voucher.operationId)
        .toLowerCase();
    final expenseDate = BusinessDate.parse(voucher.expenseDate);
    final accountId = voucher.accountId == null
        ? null
        : AccountId(voucher.accountId!);
    final payeeId = voucher.payeePartyId == null
        ? null
        : PartyId(voucher.payeePartyId!);
    final directRows = rows.where((row) => row.dealId != null).toList();
    if (directRows.isEmpty) {
      if (accountId == null) return null;
      return GeneralExpenseCorrectionSource(
        operationId: operationId,
        voucherId: voucher.id,
        accountId: accountId,
        expenseDate: expenseDate,
        description: voucher.description,
        lines: rows.map(_lineDraftFromRow).toList(),
      );
    }

    final dealId = DealId(directRows.first.dealId!);
    final dealNumber = target.dealNumber ?? await _dealNumberFor(dealId);
    final freightPayload = await _freightPayloadFor(voucher.operationId);
    if (freightPayload != null) {
      final amount = PkrAmount.fromPaisa(voucher.totalAmountPaisa);
      final biltyNumber = _payloadString(freightPayload, 'bilty_number');
      final truckPlate = _payloadString(freightPayload, 'truck_plate');
      final driverName = _payloadString(freightPayload, 'driver_name');
      final driverPhone = _payloadString(freightPayload, 'driver_phone');
      final transporterName = _payloadString(
        freightPayload,
        'transporter_name',
      );
      final ratePaisa = _payloadInt(freightPayload, 'rate_paisa_per_mt');
      final weightKg = _payloadInt(freightPayload, 'weight_kg');
      final ratePerMt = ratePaisa == null || ratePaisa <= 0
          ? null
          : PkrAmount.fromPaisa(ratePaisa);
      final weightMt = weightKg == null || weightKg <= 0
          ? null
          : WeightMt.fromKg(weightKg);
      final notes = _extractFreightNotes(
        rows.first.notes,
        dealId: dealId,
        amount: amount,
        paymentDate: expenseDate,
        biltyNumber: biltyNumber,
        truckPlate: truckPlate,
        driverName: driverName,
        driverPhone: driverPhone,
        transporterName: transporterName,
        ratePerMt: ratePerMt,
        weightMt: weightMt,
      );
      return FreightExpenseCorrectionSource(
        operationId: operationId,
        voucherId: voucher.id,
        dealId: dealId,
        dealNumber: dealNumber,
        accountId: accountId,
        payeeId: payeeId,
        amount: amount,
        paymentDate: expenseDate,
        notes: notes,
        biltyNumber: biltyNumber,
        truckPlate: truckPlate,
        driverName: driverName,
        driverPhone: driverPhone,
        transporterName: transporterName,
        ratePerMt: ratePerMt,
        weightMt: weightMt,
      );
    }

    return DirectExpenseCorrectionSource(
      operationId: operationId,
      voucherId: voucher.id,
      dealId: dealId,
      dealNumber: dealNumber,
      accountId: accountId,
      payeeId: payeeId,
      expenseDate: expenseDate,
      description: voucher.description,
      lines: rows.map(_lineDraftFromRow).toList(),
    );
  }

  ExpenseLineDraft _lineDraftFromRow(ExpenseLine row) {
    return ExpenseLineDraft(
      category: ExpenseCategory.parse(row.category),
      amount: PkrAmount.fromPaisa(row.amountPaisa),
      dealId: row.dealId == null ? null : DealId(row.dealId!),
      notes: row.notes,
    );
  }

  Future<String?> _dealNumberFor(DealId? dealId) async {
    if (dealId == null) return null;
    final deal =
        await (_db.select(_db.deals)
              ..where((row) => row.id.equals(dealId.value.toLowerCase())))
            .getSingleOrNull();
    return deal?.dealNumber;
  }

  Future<Map<String, dynamic>?> _freightPayloadFor(String operationId) async {
    final row =
        await (_db.select(_db.syncOutbox)..where(
              (r) =>
                  r.operationId.equals(operationId.toLowerCase()) &
                  r.eventType.equals('TRANSPORT_FREIGHT_PAID'),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    try {
      final decoded = jsonDecode(row.payloadJson);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } on FormatException {
      return null;
    }
    return null;
  }

  String? _payloadString(Map<String, dynamic> payload, String key) {
    final value = payload[key];
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  int? _payloadInt(Map<String, dynamic> payload, String key) {
    final value = payload[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  String? _extractFreightNotes(
    String? storedNotes, {
    required DealId dealId,
    required PkrAmount amount,
    required BusinessDate paymentDate,
    String? biltyNumber,
    String? truckPlate,
    String? driverName,
    String? driverPhone,
    String? transporterName,
    PkrAmount? ratePerMt,
    WeightMt? weightMt,
  }) {
    final trimmed = storedNotes?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final metadata = FreightPaymentDraft(
      dealId: dealId,
      amount: amount,
      paymentDate: paymentDate,
      biltyNumber: biltyNumber,
      truckPlate: truckPlate,
      driverName: driverName,
      driverPhone: driverPhone,
      transporterName: transporterName,
      ratePerMt: ratePerMt,
      weightMt: weightMt,
    ).formatNotes();
    if (metadata.isEmpty) return trimmed;
    if (trimmed == metadata) return null;
    final prefix = '$metadata | ';
    if (trimmed.startsWith(prefix)) {
      final remainder = trimmed.substring(prefix.length).trim();
      return remainder.isEmpty ? null : remainder;
    }
    return trimmed;
  }

  Future<PurchaseCorrectionSource?> _loadPurchaseSource(
    CorrectionTarget target,
  ) async {
    final row = await (_db.select(
      _db.purchases,
    )..where((r) => r.id.equals(target.entityId))).getSingleOrNull();
    if (row == null) return null;
    return _purchaseSource(row, target: target);
  }

  Future<SaleCorrectionSource?> _loadSaleSource(CorrectionTarget target) async {
    final row = await (_db.select(
      _db.sales,
    )..where((r) => r.id.equals(target.entityId))).getSingleOrNull();
    if (row == null) return null;
    return _saleSource(row, target: target);
  }

  PurchaseCorrectionSource _purchaseSource(
    Purchase row, {
    CorrectionTarget? target,
    String? dealNumber,
  }) {
    return PurchaseCorrectionSource(
      operationId: (target?.operationId ?? row.operationId ?? '').toLowerCase(),
      purchaseId: row.id,
      dealId: row.dealId,
      dealNumber: target?.dealNumber ?? dealNumber,
      supplierPartyId: PartyId(row.supplierPartyId),
      purchaseDate: BusinessDate.parse(row.purchaseDate),
      purchasedWeight: WeightMt.fromKg(row.purchasedWeightKg),
      ratePaisaPerMt: row.ratePaisaPerMt,
      mineName: row.mineName,
      truckId: row.truckId == null ? null : TruckId(row.truckId!),
      driverId: row.driverId == null ? null : DriverId(row.driverId!),
    );
  }

  SaleCorrectionSource _saleSource(
    Sale row, {
    CorrectionTarget? target,
    String? dealNumber,
  }) {
    return SaleCorrectionSource(
      operationId: (target?.operationId ?? row.operationId ?? '').toLowerCase(),
      saleId: row.id,
      dealId: row.dealId,
      dealNumber: target?.dealNumber ?? dealNumber,
      customerPartyId: PartyId(row.customerPartyId),
      saleDate: BusinessDate.parse(row.saleDate),
      soldWeight: WeightMt.fromKg(row.soldWeightKg),
      ratePaisaPerMt: row.ratePaisaPerMt,
      mineNo: row.mineNo,
    );
  }

  Future<TransactionCorrectionResult> correctTransaction({
    required String originalOperationId,
    required String reason,
    CorrectionReplacement? replacement,
    BusinessDate? postingDate,
    String? correctionId,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.length < 5) {
      throw const ValidationFailure(
        message: 'Please provide an explanatory correction reason (at least 5 characters).',
      );
    }

    final effectiveCorrectionId =
        correctionId ?? 'corr_${_uuidService.generate()}';

    return _db.transaction(() async {
      if (correctionId != null) {
        final stored = await (_db.select(
          _db.transactionCorrections,
        )..where((row) => row.id.equals(correctionId))).getSingleOrNull();
        if (stored != null) {
          await _correctionOutbox.enqueue(
            stored,
            dealerId: stored.dealerId ?? dealerId,
          );
          return TransactionCorrectionResult(
            correction: TransactionCorrectionRecord.fromRow(stored),
          );
        }
      }

      final resolved = await _resolveEntry(originalOperationId);
      final target = resolved.target;

      if (replacement != null) {
        _validateReplacementType(target.transactionType, replacement);
      }

      if (target.transactionType == 'journal_entry') {
        final journalDraft = replacement is JournalOnlyReplacement
            ? replacement.draft
            : null;
        final reversal = await _reversalService.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: JournalEntryId(resolved.entry.id),
            reason: cleanReason,
            postingDate: postingDate,
            replacement: journalDraft,
          ),
        );
        final row = await _insertCorrection(
          correctionId: effectiveCorrectionId,
          target: target,
          reason: cleanReason,
          postingDate: reversal.postingDate,
          reversalJournalEntryId: reversal.reversalEntryId.value,
          reversalOperationId: reversal.operationId.value,
          replacementTransactionId: journalDraft == null
              ? null
              : reversal.reversalEntryId.value,
          replacementOperationId: journalDraft == null
              ? null
              : reversal.operationId.value,
          replacementJournalEntryId: journalDraft == null
              ? null
              : reversal.reversalEntryId.value,
          replacementDealId: null,
          replacementSummaryJson: journalDraft == null
              ? null
              : jsonEncode({
                  'kind': 'journal_entry',
                  'lines_count': journalDraft.lines.length,
                }),
        );
        return TransactionCorrectionResult(
          correction: row,
          warning: reversal.warning,
        );
      }

      final reversal = await _reversalService.reverseAndReissue(
        FinancialReversalRequest(
          originalEntryId: JournalEntryId(resolved.entry.id),
          reason: cleanReason,
          postingDate: postingDate,
        ),
      );

      _ReplacementOutcome? outcome;
      if (replacement != null) {
        outcome = await _postDomainReplacement(
          target: target,
          replacement: replacement,
          reversalPostingDate: reversal.postingDate,
        );
      }

      final row = await _insertCorrection(
        correctionId: effectiveCorrectionId,
        target: target,
        reason: cleanReason,
        postingDate: reversal.postingDate,
        reversalJournalEntryId: reversal.reversalEntryId.value,
        reversalOperationId: reversal.operationId.value,
        replacementTransactionId: outcome?.transactionId,
        replacementOperationId: outcome?.operationId,
        replacementJournalEntryId: outcome?.journalEntryId,
        replacementDealId: outcome?.replacementDealId,
        replacementSummaryJson: outcome?.summary == null
            ? null
            : jsonEncode(outcome!.summary),
      );

      return TransactionCorrectionResult(
        correction: row,
        warning: reversal.warning,
      );
    });
  }

  TransactionCorrectionRecord _record(TransactionCorrection row) =>
      TransactionCorrectionRecord.fromRow(row);

  Future<TransactionCorrectionRecord> _insertCorrection({
    required String correctionId,
    required CorrectionTarget target,
    required String reason,
    required BusinessDate postingDate,
    required String? reversalJournalEntryId,
    required String? reversalOperationId,
    required String? replacementTransactionId,
    required String? replacementOperationId,
    required String? replacementJournalEntryId,
    required String? replacementDealId,
    required String? replacementSummaryJson,
  }) async {
    final operationId = target.operationId;
    final previousQuery = _db.select(_db.transactionCorrections)
      ..orderBy([(row) => OrderingTerm.desc(row.createdAt)])
      ..limit(1);
    if (operationId != null) {
      previousQuery.where(
        (row) =>
            row.replacementOperationId.equals(operationId) |
            row.originalOperationId.equals(operationId),
      );
    } else {
      previousQuery.where((row) => row.id.equals('__none__'));
    }
    final previous = await previousQuery.getSingleOrNull();

    final effectiveDealerId = dealerId ?? await dealerIdForTarget(target);
    await _db
        .into(_db.transactionCorrections)
        .insert(
          TransactionCorrectionsCompanion.insert(
            id: correctionId,
            dealerId: Value(effectiveDealerId),
            transactionType: target.transactionType,
            originalTransactionId: target.entityId,
            reason: reason,
            postingDate: postingDate.formatIso(),
            status: const Value('completed'),
            createdAt: DateTime.now().toUtc(),
            originalOperationId: Value(target.operationId),
            originalJournalEntryId: Value(target.originalJournalEntryId),
            reversalJournalEntryId: Value(reversalJournalEntryId),
            reversalOperationId: Value(reversalOperationId),
            replacementTransactionId: Value(replacementTransactionId),
            replacementOperationId: Value(replacementOperationId),
            replacementJournalEntryId: Value(replacementJournalEntryId),
            relatedDealId: Value(target.dealId),
            replacementDealId: Value(replacementDealId),
            previousCorrectionId: Value(previous?.id),
            replacementSummaryJson: Value(replacementSummaryJson),
          ),
        );

    final row = await (_db.select(
      _db.transactionCorrections,
    )..where((r) => r.id.equals(correctionId))).getSingle();
    await _correctionOutbox.enqueue(row, dealerId: effectiveDealerId);
    return _record(row);
  }

  Future<String?> dealerIdForTarget(CorrectionTarget target) async {
    final configured = dealerId?.trim();
    if (configured != null && configured.isNotEmpty) return configured;
    final dealId = target.dealId;
    if (dealId != null) {
      final deal = await (_db.select(
        _db.deals,
      )..where((row) => row.id.equals(dealId))).getSingleOrNull();
      if (deal != null) return deal.dealerId;
    }
    switch (target.transactionType) {
      case 'customer_receipt':
      case 'supplier_payment':
      case 'internal_transfer':
      case 'payment_voucher':
        final voucher = await (_db.select(
          _db.paymentVouchers,
        )..where((row) => row.id.equals(target.entityId))).getSingleOrNull();
        if (voucher != null) return voucher.dealerId;
        break;
      case 'owner_drawing':
        final drawing = await (_db.select(
          _db.ownerDrawings,
        )..where((row) => row.id.equals(target.entityId))).getSingleOrNull();
        if (drawing != null) return drawing.dealerId;
        final voucher = await (_db.select(
          _db.paymentVouchers,
        )..where((row) => row.id.equals(target.entityId))).getSingleOrNull();
        if (voucher != null) return voucher.dealerId;
        break;
      case 'direct_expense':
      case 'general_expense':
        final voucher = await (_db.select(
          _db.expenseVouchers,
        )..where((row) => row.id.equals(target.entityId))).getSingleOrNull();
        if (voucher != null) return voucher.dealerId;
        break;
    }
    final profile = await (_db.select(
      _db.dealerProfiles,
    )..limit(1)).getSingleOrNull();
    return profile?.id;
  }

  Future<_ResolvedEntry> _resolveEntry(String originalOperationId) async {
    final normalized = originalOperationId.trim().toLowerCase();
    if (normalized.isEmpty) {
      throw const ValidationFailure(
        message: 'The original transaction reference is required.',
      );
    }

    final entry =
        await (_db.select(_db.journalEntries)
              ..where(
                (row) =>
                    row.operationId.equals(normalized) &
                    row.reversalOfEntryId.isNull(),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)])
              ..limit(1))
            .getSingleOrNull();
    if (entry == null) {
      throw const ValidationFailure(
        message: 'The original posted transaction could not be found.',
      );
    }

    final impact = await _reversalService.getContextualReversalImpact(entry);
    if (impact == null) {
      throw const ValidationFailure(
        message: 'This transaction has mixed linked costs and must be reviewed through its deal.',
      );
    }

    return _ResolvedEntry(
      entry: entry,
      impact: impact,
      target: await _targetFor(entry, impact),
    );
  }

  Future<CorrectionTarget> _targetFor(
    JournalEntry entry,
    FinancialReversalImpact impact,
  ) async {
    switch (impact.type) {
      case ReversalDomainType.purchase:
        return CorrectionTarget(
          transactionType: 'purchase',
          entityId: impact.entityId,
          operationId: entry.operationId,
          originalJournalEntryId: entry.id,
          dealId: impact.dealId,
          dealNumber: impact.dealNumber,
        );
      case ReversalDomainType.sale:
        return CorrectionTarget(
          transactionType: 'sale',
          entityId: impact.entityId,
          operationId: entry.operationId,
          originalJournalEntryId: entry.id,
          dealId: impact.dealId,
          dealNumber: impact.dealNumber,
        );
      case ReversalDomainType.paymentVoucher:
        final voucher = await (_db.select(
          _db.paymentVouchers,
        )..where((row) => row.id.equals(impact.entityId))).getSingleOrNull();
        final type = switch (voucher?.voucherType) {
          'party_receipt_received' => 'customer_receipt',
          'party_payment_made' => 'supplier_payment',
          'internal_transfer' => 'internal_transfer',
          'owner_drawing' => 'owner_drawing',
          _ => 'payment_voucher',
        };
        return CorrectionTarget(
          transactionType: type,
          entityId: impact.entityId,
          operationId: entry.operationId,
          originalJournalEntryId: entry.id,
          dealId: impact.dealId,
        );
      case ReversalDomainType.expenseVoucher:
        final lines = await (_db.select(
          _db.expenseLines,
        )..where((row) => row.expenseVoucherId.equals(impact.entityId))).get();
        final isDirect = lines.any((line) => line.dealId != null);
        String? linkedDealId = impact.dealId;
        for (final line in lines) {
          if (line.dealId != null) {
            linkedDealId ??= line.dealId;
            break;
          }
        }
        final linkedDealNumber =
            impact.dealNumber ??
            await _dealNumberFor(
              linkedDealId == null ? null : DealId(linkedDealId),
            );
        return CorrectionTarget(
          transactionType: isDirect ? 'direct_expense' : 'general_expense',
          entityId: impact.entityId,
          operationId: entry.operationId,
          originalJournalEntryId: entry.id,
          dealId: linkedDealId,
          dealNumber: linkedDealNumber,
        );
      case ReversalDomainType.ownerDrawing:
        return CorrectionTarget(
          transactionType: 'owner_drawing',
          entityId: impact.entityId,
          operationId: entry.operationId,
          originalJournalEntryId: entry.id,
        );
      case ReversalDomainType.shortage:
        return CorrectionTarget(
          transactionType: 'shortage',
          entityId: impact.entityId,
          operationId: entry.operationId,
          originalJournalEntryId: entry.id,
          dealId: impact.dealId,
          dealNumber: impact.dealNumber,
        );
      case ReversalDomainType.journalOnly:
        return CorrectionTarget(
          transactionType: 'journal_entry',
          entityId: impact.entityId,
          operationId: entry.operationId,
          originalJournalEntryId: entry.id,
        );
    }
  }

  void _validateReplacementType(
    String transactionType,
    CorrectionReplacement replacement,
  ) {
    final matches = switch (transactionType) {
      'purchase' => replacement is PurchaseReplacement,
      'sale' => replacement is SaleReplacement,
      'customer_receipt' => replacement is ReceivePaymentReplacement,
      'supplier_payment' => replacement is MakePaymentReplacement,
      'internal_transfer' => replacement is InternalTransferReplacement,
      'owner_drawing' => replacement is OwnerDrawingReplacement,
      'direct_expense' =>
        replacement is DirectExpenseReplacement ||
            replacement is FreightExpenseReplacement,
      'general_expense' => replacement is GeneralExpenseReplacement,
      'shortage' => replacement is ShortageReplacement,
      'journal_entry' => replacement is JournalOnlyReplacement,
      _ => false,
    };
    if (!matches) {
      throw const ValidationFailure(
        message: 'The replacement details do not match this transaction type.',
      );
    }
  }

  Future<_ReplacementOutcome> _postDomainReplacement({
    required CorrectionTarget target,
    required CorrectionReplacement replacement,
    required BusinessDate reversalPostingDate,
  }) async {
    switch (target.transactionType) {
      case 'purchase':
        final rep = replacement as PurchaseReplacement;
        final deal = await _dealService.createDraftDealWithAllocatedNumber();
        await _dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: rep.supplierPartyId,
          purchaseDate: rep.purchaseDate,
          purchasedWeight: rep.purchasedWeight,
          ratePaisaPerMt: rep.ratePaisaPerMt,
          mineName: rep.mineName,
          truckId: rep.truckId,
          driverId: rep.driverId,
        );
        final operationId = _uuidService.generateOperationId();
        await _dealService.confirmPurchasePosting(
          dealId: deal.id,
          operationId: operationId,
        );
        final purchase = await (_db.select(
          _db.purchases,
        )..where((row) => row.dealId.equals(deal.id.value))).getSingle();
        return _ReplacementOutcome(
          transactionId: purchase.id,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          dealId: deal.id.value,
          replacementDealId: deal.id.value,
          summary: {
            'kind': 'purchase',
            'deal_number': deal.dealNumber,
            'supplier_party_id': rep.supplierPartyId.value,
            'purchase_date': rep.purchaseDate.formatIso(),
            'purchased_weight_kg': rep.purchasedWeight.inKg,
            'rate_paisa_per_mt': rep.ratePaisaPerMt,
          },
        );

      case 'sale':
        final rep = replacement as SaleReplacement;
        final dealId = DealId(target.dealId!);
        final delivery = await _deliveryService.getDeliveryForDeal(dealId);
        var correctedDelivery = false;
        if (delivery != null && delivery.deliveredWeight != rep.soldWeight) {
          await _deliveryService.recordCorrectedDelivery(
            draft: DeliveryDraft(
              dealId: dealId,
              deliveredWeight: rep.soldWeight,
              deliveryDate: rep.saleDate,
              receiverName: delivery.receiverName,
              destinationLocation: delivery.destinationLocation,
              receivingSlipNumber: delivery.receivingSlipNumber,
              notes: 'Corrected delivery for sale correction.',
            ),
          );
          correctedDelivery = true;
        }
        final operationId = _uuidService.generateOperationId();
        final aggregate = await _dealService.finalizeSalePosting(
          dealId: dealId,
          customerPartyId: rep.customerPartyId,
          saleDate: rep.saleDate,
          soldWeight: rep.soldWeight,
          ratePaisaPerMt: rep.ratePaisaPerMt,
          mineNo: rep.mineNo,
          operationId: operationId,
        );
        final sale = aggregate.sale!;
        return _ReplacementOutcome(
          transactionId: sale.id.value,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          dealId: dealId.value,
          summary: {
            'kind': 'sale',
            'customer_party_id': rep.customerPartyId.value,
            'sale_date': rep.saleDate.formatIso(),
            'sold_weight_kg': rep.soldWeight.inKg,
            'rate_paisa_per_mt': rep.ratePaisaPerMt,
            'corrected_delivery': correctedDelivery,
          },
        );

      case 'customer_receipt':
        final rep = replacement as ReceivePaymentReplacement;
        final operationId = _uuidService.generateOperationId();
        final voucher = await _paymentService.postReceivePaymentVoucher(
          draft: rep.draft,
          operationId: operationId,
        );
        return _ReplacementOutcome(
          transactionId: voucher.id.value,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          dealId: rep.draft.dealId?.value,
          summary: {
            'kind': 'customer_receipt',
            'account_id': rep.draft.accountId.value,
            'party_id': rep.draft.partyId.value,
            'amount_paisa': rep.draft.amount.paisa,
            'payment_date': rep.draft.paymentDate.formatIso(),
            'deal_id': rep.draft.dealId?.value,
          },
        );

      case 'supplier_payment':
        final rep = replacement as MakePaymentReplacement;
        final operationId = _uuidService.generateOperationId();
        final voucher = await _paymentService.postMakePaymentVoucher(
          draft: rep.draft,
          operationId: operationId,
        );
        return _ReplacementOutcome(
          transactionId: voucher.id.value,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          dealId: rep.draft.dealId?.value,
          summary: {
            'kind': 'supplier_payment',
            'account_id': rep.draft.accountId.value,
            'party_id': rep.draft.partyId.value,
            'amount_paisa': rep.draft.amount.paisa,
            'payment_date': rep.draft.paymentDate.formatIso(),
            'deal_id': rep.draft.dealId?.value,
          },
        );

      case 'internal_transfer':
        final rep = replacement as InternalTransferReplacement;
        final operationId = _uuidService.generateOperationId();
        final voucher = await _paymentService.postInternalTransferVoucher(
          draft: rep.draft,
          operationId: operationId,
        );
        return _ReplacementOutcome(
          transactionId: voucher.id.value,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          summary: {
            'kind': 'internal_transfer',
            'source_account_id': rep.draft.sourceAccountId.value,
            'destination_account_id': rep.draft.destinationAccountId.value,
            'amount_paisa': rep.draft.amount.paisa,
            'transfer_date': rep.draft.transferDate.formatIso(),
          },
        );

      case 'owner_drawing':
        final rep = replacement as OwnerDrawingReplacement;
        final operationId = _uuidService.generateOperationId();
        final voucher = await _paymentService.postOwnerDrawingVoucher(
          draft: rep.draft,
          operationId: operationId,
        );
        return _ReplacementOutcome(
          transactionId: voucher.id.value,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          summary: {
            'kind': 'owner_drawing',
            'account_id': rep.draft.accountId.value,
            'amount_paisa': rep.draft.amount.paisa,
            'drawing_date': rep.draft.drawingDate.formatIso(),
          },
        );

      case 'direct_expense':
        if (replacement is FreightExpenseReplacement) {
          final draft = replacement.draft;
          final operationId = _uuidService.generateOperationId();
          final voucher = await _expenseService.postTransportFreightPayment(
            draft: draft,
            operationId: operationId,
          );
          return _ReplacementOutcome(
            transactionId: voucher.id,
            operationId: operationId.value,
            journalEntryId: await _journalEntryIdForOperation(
              operationId.value,
            ),
            dealId: draft.dealId.value,
            summary: {
              'kind': 'freight_expense',
              'deal_id': draft.dealId.value,
              'amount_paisa': draft.amount.paisa,
              'payment_date': draft.paymentDate.formatIso(),
            },
          );
        }
        final rep = replacement as DirectExpenseReplacement;
        final operationId = _uuidService.generateOperationId();
        final voucher = await _expenseService.postDirectExpenseVoucher(
          draft: rep.draft,
          dealId: rep.dealId,
          operationId: operationId,
        );
        return _ReplacementOutcome(
          transactionId: voucher.id,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          dealId: rep.dealId.value,
          summary: {
            'kind': 'direct_expense',
            'deal_id': rep.dealId.value,
            'amount_paisa': rep.draft.totalAmount.paisa,
            'expense_date': rep.draft.expenseDate.formatIso(),
            'settlement_mode': rep.draft.settlementMode,
          },
        );

      case 'general_expense':
        final rep = replacement as GeneralExpenseReplacement;
        final operationId = _uuidService.generateOperationId();
        final voucher = await _expenseService.postGeneralExpenseVoucher(
          draft: rep.draft,
          operationId: operationId,
        );
        return _ReplacementOutcome(
          transactionId: voucher.id,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          summary: {
            'kind': 'general_expense',
            'amount_paisa': rep.draft.totalAmount.paisa,
            'expense_date': rep.draft.expenseDate.formatIso(),
          },
        );

      case 'shortage':
        final rep = replacement as ShortageReplacement;
        final deliveryId = rep.deliveryId ?? DeliveryId(target.entityId);
        final delivery = await (_db.select(
          _db.deliveries,
        )..where((row) => row.id.equals(deliveryId.value))).getSingleOrNull();
        if (delivery == null) {
          throw const ValidationFailure(
            message: 'The shortage delivery could not be found.',
          );
        }
        if (target.dealId != null && delivery.dealId != target.dealId) {
          throw const ValidationFailure(
            message: 'The corrected shortage must belong to the same deal.',
          );
        }
        final operationId = _uuidService.generateOperationId();
        await _deliveryService.approveShortage(
          deliveryId: deliveryId,
          reviewDate: rep.reviewDate,
          notes: rep.notes,
          operationId: operationId,
        );
        return _ReplacementOutcome(
          transactionId: deliveryId.value,
          operationId: operationId.value,
          journalEntryId: await _journalEntryIdForOperation(operationId.value),
          dealId: delivery.dealId,
          summary: {
            'kind': 'shortage',
            'delivery_id': deliveryId.value,
            'deal_id': delivery.dealId,
            'review_date': rep.reviewDate.formatIso(),
            'notes': rep.notes,
          },
        );

      default:
        throw const ValidationFailure(
          message:
              'A replacement workflow is not available for this transaction.',
        );
    }
  }

  Future<String?> _journalEntryIdForOperation(String operationId) async {
    final row =
        await (_db.select(_db.journalEntries)
              ..where(
                (entry) =>
                    entry.operationId.equals(operationId.toLowerCase()) &
                    entry.reversalOfEntryId.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    return row?.id;
  }

  Stream<List<TransactionCorrectionRecord>> watchCorrectionHistory() {
    final query = _db.select(_db.transactionCorrections)
      ..orderBy([(row) => OrderingTerm.desc(row.createdAt)]);
    return query.watch().map(
      (rows) => rows.map(TransactionCorrectionRecord.fromRow).toList(),
    );
  }

  Stream<List<TransactionCorrectionRecord>> watchDealCorrectionHistory(
    DealId dealId,
  ) {
    final id = dealId.value.toLowerCase();
    final query = _db.select(_db.transactionCorrections)
      ..where(
        (row) =>
            row.relatedDealId.equals(id) | row.replacementDealId.equals(id),
      )
      ..orderBy([(row) => OrderingTerm.desc(row.createdAt)]);
    return query.watch().map(
      (rows) => rows.map(TransactionCorrectionRecord.fromRow).toList(),
    );
  }

  Future<List<TransactionCorrectionRecord>> getCorrectionHistoryForDeal(
    DealId dealId,
  ) async {
    final id = dealId.value.toLowerCase();
    final rows =
        await (_db.select(_db.transactionCorrections)
              ..where(
                (row) =>
                    row.relatedDealId.equals(id) |
                    row.replacementDealId.equals(id),
              )
              ..orderBy([(row) => OrderingTerm.desc(row.createdAt)]))
            .get();
    return rows.map(TransactionCorrectionRecord.fromRow).toList();
  }

  Future<TransactionCorrectionRecord?> getCorrectionByReversalOperationId(
    String operationId,
  ) async {
    final row =
        await (_db.select(_db.transactionCorrections)..where(
              (r) => r.reversalOperationId.equals(operationId.toLowerCase()),
            ))
            .getSingleOrNull();
    return row == null ? null : TransactionCorrectionRecord.fromRow(row);
  }

  Future<TransactionCorrectionSyncInfo> getSyncInfo(String operationId) async {
    final normalized = operationId.toLowerCase();
    final row = await (_db.select(
      _db.syncOutbox,
    )..where((r) => r.operationId.equals(normalized))).getSingleOrNull();
    if (row == null) {
      return TransactionCorrectionSyncInfo(
        operationId: operationId,
        state: CorrectionSyncState.notFound,
      );
    }
    final state = switch (row.status) {
      'synced' => CorrectionSyncState.synced,
      'failed' => CorrectionSyncState.failed,
      _ => CorrectionSyncState.pending,
    };
    return TransactionCorrectionSyncInfo(
      operationId: operationId,
      state: state,
      errorMessage: row.lastError,
    );
  }
}
