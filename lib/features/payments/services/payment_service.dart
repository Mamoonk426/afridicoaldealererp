import 'package:drift/drift.dart';

import '../../../core/accounting/journal_draft.dart';
import '../../../core/accounting/projections_service.dart';
import '../../../core/database/app_database.dart' hide PaymentVoucher;
import '../../../core/database/app_database.dart' as db show PaymentVoucher;
import '../../../core/database/unit_of_work.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../models/internal_transfer_draft.dart';
import '../models/make_payment_draft.dart';
import '../models/owner_drawing_draft.dart';
import '../models/payment_voucher.dart';
import '../models/payment_voucher_type.dart';
import '../models/receive_payment_draft.dart';

/// Domain service for financial vouchers: party receipts, payments made, and transfers (CT-044, CT-045, CT-050).
///
/// Invariants (FN-01 / FN-04 / FN-05 / FN-07 / DL-02):
/// - A payment uses exactly ONE owned bank/cash account.
/// - Insufficient funds in the paying account strictly blocks all posting (FN-07).
/// - Unreferenced payment updates party balance and account only, NEVER an individual deal status (FN-04).
/// - Deal-referenced payment updates party, account, and contributes to that deal's status.
/// - Balanced double-entry journals are committed atomically with outbox sync events.
/// - Amounts must be strictly positive.
/// - Posted financial rows are immutable; corrections require reversals.
class PaymentService {
  PaymentService({
    required AppDatabase db,
    UnitOfWork? unitOfWork,
    UuidService? uuidService,
    ProjectionsService? projectionsService,
  }) : _db = db,
       _uuidService = uuidService ?? const UuidService(),
       _unitOfWork = unitOfWork ?? UnitOfWork(db: db, uuidService: uuidService),
       _projectionsService = projectionsService ?? ProjectionsService(db);

  final AppDatabase _db;
  final UnitOfWork _unitOfWork;
  final UuidService _uuidService;
  final ProjectionsService _projectionsService;

  /// Posts a receive payment voucher (CT-044).
  ///
  /// Effects:
  /// - Bank or Cash account increases by [draft.amount] (Asset Debit).
  /// - Party net balance decreases by [draft.amount] (Receivable Credit).
  /// - If [draft.dealId] is null, ALL deal statuses remain completely unaffected (FN-04).
  /// - If [draft.dealId] is present, links to that deal for deal payment projections (FN-05).
  Future<PaymentVoucher> postReceivePaymentVoucher({
    required ReceivePaymentDraft draft,
    OperationId? operationId,
  }) async {
    // 1. Domain validation
    draft.validate();

    // 2. Validate owned account exists and is active
    final account =
        await (_db.select(_db.bankAccounts)..where(
              (tbl) => tbl.id.equals(draft.accountId.value.toLowerCase()),
            ))
            .getSingleOrNull();

    if (account == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'BankAccount',
        message: 'Selected bank or cash account does not exist.',
      );
    }
    if (account.archivedAt != null) {
      throw const ValidationFailure(
        message: 'Cannot receive payment into an archived account.',
      );
    }

    // 3. Validate party exists and is active
    final party =
        await (_db.select(
              _db.parties,
            )..where((tbl) => tbl.id.equals(draft.partyId.value.toLowerCase())))
            .getSingleOrNull();

    if (party == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'Party',
        message: 'Selected trading party does not exist.',
      );
    }
    if (party.archivedAt != null) {
      throw const ValidationFailure(
        message: 'Cannot receive payment from an archived party.',
      );
    }

    // 4. Validate deal if explicitly provided (optional reference)
    if (draft.dealId != null) {
      final deal =
          await (_db.select(_db.deals)..where(
                (tbl) => tbl.id.equals(draft.dealId!.value.toLowerCase()),
              ))
              .getSingleOrNull();

      if (deal == null) {
        throw const InvalidReferenceFailure(
          referenceType: 'Deal',
          message: 'Referenced deal does not exist.',
        );
      }
    }

    // 5. Generate unique identities
    final voucherId = _uuidService.generateVoucherId();
    final effectiveOpId = operationId ?? _uuidService.generateOperationId();

    // 6. Build balanced double-entry journal draft
    // Dr. Cash/Bank (Asset +)
    // Cr. Customer / Party Balance (Asset - / Receivable -)
    final dealRefText = draft.dealId != null
        ? ' (Deal: ${draft.dealId!.value})'
        : '';
    final journal = JournalEntryDraft(
      memo: 'Payment received from ${party.name}$dealRefText',
      lines: [
        JournalLineDraft.debit(
          accountId: draft.accountId,
          accountType: AccountType.asset,
          amount: draft.amount,
          memo: 'Payment received into ${account.accountLabel}',
        ),
        JournalLineDraft.credit(
          partyId: draft.partyId,
          accountType: AccountType.asset,
          amount: draft.amount,
          memo: 'Payment received from ${party.name}',
        ),
      ],
    );

    final now = DateTime.now();

    // 7. Execute atomically inside UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: effectiveOpId,
      aggregateType: 'payment_voucher',
      aggregateId: voucherId.value,
      eventType: 'PAYMENT_RECEIVED',
      accountingDate: draft.paymentDate,
      journalEntry: journal,
      payload: {
        'voucher_id': voucherId.value,
        'voucher_type': PaymentVoucherType.partyReceiptReceived.dbValue,
        'account_id': draft.accountId.value,
        'party_id': draft.partyId.value,
        'deal_id': draft.dealId?.value,
        'amount_paisa': draft.amount.paisa,
        'payment_date': draft.paymentDate.toIsoDate(),
        'notes': draft.notes,
        'dealer_id': account.dealerId,
      },
      action: (ctx) async {
        await ctx.db
            .into(ctx.db.paymentVouchers)
            .insert(
              PaymentVouchersCompanion.insert(
                id: voucherId.value.toLowerCase(),
                operationId: effectiveOpId.value.toLowerCase(),
                dealerId: account.dealerId,
                voucherType: PaymentVoucherType.partyReceiptReceived.dbValue,
                accountId: draft.accountId.value.toLowerCase(),
                destinationAccountId: const Value(null),
                partyId: Value(draft.partyId.value.toLowerCase()),
                dealId: Value(draft.dealId?.value.toLowerCase()),
                amountPaisa: draft.amount.paisa,
                paymentDate: draft.paymentDate.toIsoDate(),
                notes: Value(draft.notes),
                isReversed: const Value(false),
                createdAt: now,
              ),
            );
      },
    );

    return PaymentVoucher(
      id: voucherId,
      operationId: effectiveOpId,
      dealerId: account.dealerId,
      voucherType: PaymentVoucherType.partyReceiptReceived,
      accountId: draft.accountId,
      partyId: draft.partyId,
      dealId: draft.dealId,
      amount: draft.amount,
      paymentDate: draft.paymentDate,
      notes: draft.notes,
      isReversed: false,
      createdAt: now,
    );
  }

  /// Posts a make payment voucher (CT-045).
  ///
  /// Invariants:
  /// - Insufficient funds in the paying account strictly blocks all posting (FN-07).
  /// - Bank or Cash account decreases by [draft.amount] (Asset Credit).
  /// - Party net balance increases by [draft.amount] (Party Debit: reduces payable).
  /// - If [draft.dealId] is null, ALL deal statuses remain completely unaffected (FN-04).
  /// - If [draft.dealId] is present, links to that deal for supplier payment projections
  ///   (ProjectionsService.getDealSettlement, PurchaseReportService, and PendingSaleReportService
  ///   aggregate all unreversed `party_payment_made` vouchers with `dealId` into supplier
  ///   purchase settlement totals). Therefore, settlements of on-account direct expense payees
  ///   MUST omit [draft.dealId] (pass `dealId: null`).
  Future<PaymentVoucher> postMakePaymentVoucher({
    required MakePaymentDraft draft,
    OperationId? operationId,
  }) async {
    // 1. Domain validation
    draft.validate();

    // 2. Validate owned account exists and is active
    final account =
        await (_db.select(_db.bankAccounts)..where(
              (tbl) => tbl.id.equals(draft.accountId.value.toLowerCase()),
            ))
            .getSingleOrNull();

    if (account == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'BankAccount',
        message: 'Selected paying bank or cash account does not exist.',
      );
    }
    if (account.archivedAt != null) {
      throw const ValidationFailure(
        message: 'Cannot make payment from an archived account.',
      );
    }

    // 3. ENFORCE INSUFFICIENT FUNDS CHECK (CT-045 / FN-07)
    final accountBalance = await _projectionsService.getAccountBalance(
      draft.accountId,
    );
    if (accountBalance.currentBalance.paisa < draft.amount.paisa) {
      throw InsufficientFundsFailure(
        availableFunds: accountBalance.currentBalance,
        requestedAmount: draft.amount,
        message:
            'Insufficient funds in ${account.accountLabel}: Available ${accountBalance.currentBalance.formatPkr()}, requested ${draft.amount.formatPkr()}.',
      );
    }

    // 4. Validate party exists and is active
    final party =
        await (_db.select(
              _db.parties,
            )..where((tbl) => tbl.id.equals(draft.partyId.value.toLowerCase())))
            .getSingleOrNull();

    if (party == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'Party',
        message: 'Selected payee trading party does not exist.',
      );
    }
    if (party.archivedAt != null) {
      throw const ValidationFailure(
        message: 'Cannot make payment to an archived party.',
      );
    }

    // 5. Validate deal if explicitly provided (optional reference)
    if (draft.dealId != null) {
      final deal =
          await (_db.select(_db.deals)..where(
                (tbl) => tbl.id.equals(draft.dealId!.value.toLowerCase()),
              ))
              .getSingleOrNull();

      if (deal == null) {
        throw const InvalidReferenceFailure(
          referenceType: 'Deal',
          message: 'Referenced deal does not exist.',
        );
      }
    }

    // 6. Generate unique identities
    final voucherId = _uuidService.generateVoucherId();
    final effectiveOpId = operationId ?? _uuidService.generateOperationId();

    // 7. Build balanced double-entry journal draft
    // Dr. Supplier / Party Balance (Party Debit -> Net Balance +)
    // Cr. Cash/Bank (Asset Credit -> Account Balance -)
    final dealRefText = draft.dealId != null
        ? ' (Deal: ${draft.dealId!.value})'
        : '';
    final journal = JournalEntryDraft(
      memo: 'Payment made to ${party.name}$dealRefText',
      lines: [
        JournalLineDraft.debit(
          partyId: draft.partyId,
          accountType: AccountType.liability,
          amount: draft.amount,
          memo: 'Payment disbursed to ${party.name}',
        ),
        JournalLineDraft.credit(
          accountId: draft.accountId,
          accountType: AccountType.asset,
          amount: draft.amount,
          memo: 'Payment paid from ${account.accountLabel}',
        ),
      ],
    );

    final now = DateTime.now();

    // 8. Execute atomically inside UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: effectiveOpId,
      aggregateType: 'payment_voucher',
      aggregateId: voucherId.value,
      eventType: 'PAYMENT_MADE',
      accountingDate: draft.paymentDate,
      journalEntry: journal,
      payload: {
        'voucher_id': voucherId.value,
        'voucher_type': PaymentVoucherType.partyPaymentMade.dbValue,
        'account_id': draft.accountId.value,
        'party_id': draft.partyId.value,
        'deal_id': draft.dealId?.value,
        'amount_paisa': draft.amount.paisa,
        'payment_date': draft.paymentDate.toIsoDate(),
        'notes': draft.notes,
        'dealer_id': account.dealerId,
      },
      action: (ctx) async {
        await ctx.db
            .into(ctx.db.paymentVouchers)
            .insert(
              PaymentVouchersCompanion.insert(
                id: voucherId.value.toLowerCase(),
                operationId: effectiveOpId.value.toLowerCase(),
                dealerId: account.dealerId,
                voucherType: PaymentVoucherType.partyPaymentMade.dbValue,
                accountId: draft.accountId.value.toLowerCase(),
                destinationAccountId: const Value(null),
                partyId: Value(draft.partyId.value.toLowerCase()),
                dealId: Value(draft.dealId?.value.toLowerCase()),
                amountPaisa: draft.amount.paisa,
                paymentDate: draft.paymentDate.toIsoDate(),
                notes: Value(draft.notes),
                isReversed: const Value(false),
                createdAt: now,
              ),
            );
      },
    );

    return PaymentVoucher(
      id: voucherId,
      operationId: effectiveOpId,
      dealerId: account.dealerId,
      voucherType: PaymentVoucherType.partyPaymentMade,
      accountId: draft.accountId,
      partyId: draft.partyId,
      dealId: draft.dealId,
      amount: draft.amount,
      paymentDate: draft.paymentDate,
      notes: draft.notes,
      isReversed: false,
      createdAt: now,
    );
  }

  /// Posts an internal account transfer voucher (CT-050).
  ///
  /// Invariants:
  /// - Source and destination accounts must be distinct.
  /// - Insufficient funds in the source account strictly blocks posting.
  /// - Double-entry balanced journal:
  ///   - Debit: Destination Account (Asset +)
  ///   - Credit: Source Account (Asset -)
  /// - Zero party, revenue, or expense impact. Total owned funds invariant preserved.
  Future<PaymentVoucher> postInternalTransferVoucher({
    required InternalTransferDraft draft,
    OperationId? operationId,
  }) async {
    // 1. Domain validation
    draft.validate();

    // 2. Validate source account
    final sourceAccount =
        await (_db.select(_db.bankAccounts)..where(
              (tbl) => tbl.id.equals(draft.sourceAccountId.value.toLowerCase()),
            ))
            .getSingleOrNull();

    if (sourceAccount == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'BankAccount',
        message: 'Source bank or cash account does not exist.',
      );
    }
    if (sourceAccount.archivedAt != null) {
      throw const ValidationFailure(
        message: 'Cannot transfer from an archived source account.',
      );
    }

    // 3. Validate destination account
    final destinationAccount =
        await (_db.select(_db.bankAccounts)..where(
              (tbl) =>
                  tbl.id.equals(draft.destinationAccountId.value.toLowerCase()),
            ))
            .getSingleOrNull();

    if (destinationAccount == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'BankAccount',
        message: 'Destination bank or cash account does not exist.',
      );
    }
    if (destinationAccount.archivedAt != null) {
      throw const ValidationFailure(
        message: 'Cannot transfer to an archived destination account.',
      );
    }

    // 4. Strict Insufficient Funds Check on Source Account
    final sourceBal = await _projectionsService.getAccountBalance(
      draft.sourceAccountId,
    );
    if (sourceBal.currentBalance.paisa < draft.amount.paisa) {
      throw InsufficientFundsFailure(
        availableFunds: sourceBal.currentBalance,
        requestedAmount: draft.amount,
        message:
            'Insufficient funds in ${sourceAccount.accountLabel}: Available ${sourceBal.currentBalance.formatPkr()}, transfer requested ${draft.amount.formatPkr()}.',
      );
    }

    // 5. Generate identities
    final voucherId = _uuidService.generateVoucherId();
    final effectiveOpId = operationId ?? _uuidService.generateOperationId();

    // 6. Build balanced double-entry journal draft
    // Dr. Destination Account (Asset +)
    // Cr. Source Account (Asset -)
    final journal = JournalEntryDraft(
      memo:
          'Internal transfer from ${sourceAccount.accountLabel} to ${destinationAccount.accountLabel}',
      lines: [
        JournalLineDraft.debit(
          accountId: draft.destinationAccountId,
          accountType: AccountType.asset,
          amount: draft.amount,
          memo: 'Transfer received from ${sourceAccount.accountLabel}',
        ),
        JournalLineDraft.credit(
          accountId: draft.sourceAccountId,
          accountType: AccountType.asset,
          amount: draft.amount,
          memo: 'Transfer sent to ${destinationAccount.accountLabel}',
        ),
      ],
    );

    final now = DateTime.now();

    // 7. Execute atomically inside UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: effectiveOpId,
      aggregateType: 'payment_voucher',
      aggregateId: voucherId.value,
      eventType: 'INTERNAL_TRANSFER_POSTED',
      accountingDate: draft.transferDate,
      journalEntry: journal,
      payload: {
        'voucher_id': voucherId.value,
        'voucher_type': PaymentVoucherType.internalTransfer.dbValue,
        'account_id': draft.sourceAccountId.value,
        'destination_account_id': draft.destinationAccountId.value,
        'party_id': null,
        'deal_id': null,
        'amount_paisa': draft.amount.paisa,
        'payment_date': draft.transferDate.toIsoDate(),
        'notes': draft.notes,
        'dealer_id': sourceAccount.dealerId,
      },
      action: (ctx) async {
        await ctx.db
            .into(ctx.db.paymentVouchers)
            .insert(
              PaymentVouchersCompanion.insert(
                id: voucherId.value.toLowerCase(),
                operationId: effectiveOpId.value.toLowerCase(),
                dealerId: sourceAccount.dealerId,
                voucherType: PaymentVoucherType.internalTransfer.dbValue,
                accountId: draft.sourceAccountId.value.toLowerCase(),
                destinationAccountId: Value(
                  draft.destinationAccountId.value.toLowerCase(),
                ),
                partyId: const Value(null),
                dealId: const Value(null),
                amountPaisa: draft.amount.paisa,
                paymentDate: draft.transferDate.toIsoDate(),
                notes: Value(draft.notes),
                isReversed: const Value(false),
                createdAt: now,
              ),
            );
      },
    );

    return PaymentVoucher(
      id: voucherId,
      operationId: effectiveOpId,
      dealerId: sourceAccount.dealerId,
      voucherType: PaymentVoucherType.internalTransfer,
      accountId: draft.sourceAccountId,
      destinationAccountId: draft.destinationAccountId,
      partyId: null,
      dealId: null,
      amount: draft.amount,
      paymentDate: draft.transferDate,
      notes: draft.notes,
      isReversed: false,
      createdAt: now,
    );
  }

  /// Posts an owner personal drawing voucher (CT-053 / FN-11).
  ///
  /// Invariants:
  /// - Owned account decreases once (Asset Credit).
  /// - Owner Equity Contra increases (Equity Debit: owner personal drawings).
  /// - Profit and party ledgers remain completely untouched (NEVER an overhead expense).
  /// - Insufficient funds check enforced on paying account.
  Future<PaymentVoucher> postOwnerDrawingVoucher({
    required OwnerDrawingDraft draft,
    OperationId? operationId,
  }) async {
    // 1. Domain validation
    draft.validate();

    // 2. Validate paying account
    final account =
        await (_db.select(_db.bankAccounts)..where(
              (tbl) => tbl.id.equals(draft.accountId.value.toLowerCase()),
            ))
            .getSingleOrNull();

    if (account == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'BankAccount',
        message: 'Selected paying bank or cash account does not exist.',
      );
    }
    if (account.archivedAt != null) {
      throw const ValidationFailure(
        message: 'Cannot withdraw drawings from an archived account.',
      );
    }

    // 3. Strict Insufficient Funds Check
    final balance = await _projectionsService.getAccountBalance(
      draft.accountId,
    );
    if (balance.currentBalance.paisa < draft.amount.paisa) {
      throw InsufficientFundsFailure(
        availableFunds: balance.currentBalance,
        requestedAmount: draft.amount,
        message:
            'Insufficient funds in ${account.accountLabel}: Available ${balance.currentBalance.formatPkr()}, withdrawal requested ${draft.amount.formatPkr()}.',
      );
    }

    // 4. Generate identities
    final voucherId = _uuidService.generateVoucherId();
    final effectiveOpId = operationId ?? _uuidService.generateOperationId();

    // 5. Build balanced double-entry journal draft
    // Dr. Owner Drawings (Equity Debit -> Equity Contra +)
    // Cr. Cash/Bank (Asset Credit -> Cash/Bank -)
    // ZERO Expense and ZERO Party lines.
    final journal = JournalEntryDraft(
      memo: 'Owner personal drawings withdrawal from ${account.accountLabel}',
      lines: [
        JournalLineDraft.debit(
          accountType: AccountType.equity,
          amount: draft.amount,
          memo: 'Owner personal withdrawal (Equity Contra)',
        ),
        JournalLineDraft.credit(
          accountId: draft.accountId,
          accountType: AccountType.asset,
          amount: draft.amount,
          memo: 'Drawings paid from ${account.accountLabel}',
        ),
      ],
    );

    final now = DateTime.now();

    // 6. Execute atomically inside UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: effectiveOpId,
      aggregateType: 'payment_voucher',
      aggregateId: voucherId.value,
      eventType: 'OWNER_DRAWING_POSTED',
      accountingDate: draft.drawingDate,
      journalEntry: journal,
      payload: {
        'voucher_id': voucherId.value,
        'voucher_type': PaymentVoucherType.ownerDrawing.dbValue,
        'account_id': draft.accountId.value,
        'destination_account_id': null,
        'party_id': null,
        'deal_id': null,
        'amount_paisa': draft.amount.paisa,
        'payment_date': draft.drawingDate.toIsoDate(),
        'notes': draft.notes,
        'dealer_id': account.dealerId,
      },
      action: (ctx) async {
        await ctx.db
            .into(ctx.db.paymentVouchers)
            .insert(
              PaymentVouchersCompanion.insert(
                id: voucherId.value.toLowerCase(),
                operationId: effectiveOpId.value.toLowerCase(),
                dealerId: account.dealerId,
                voucherType: PaymentVoucherType.ownerDrawing.dbValue,
                accountId: draft.accountId.value.toLowerCase(),
                destinationAccountId: const Value(null),
                partyId: const Value(null),
                dealId: const Value(null),
                amountPaisa: draft.amount.paisa,
                paymentDate: draft.drawingDate.toIsoDate(),
                notes: Value(draft.notes),
                isReversed: const Value(false),
                createdAt: now,
              ),
            );
      },
    );

    return PaymentVoucher(
      id: voucherId,
      operationId: effectiveOpId,
      dealerId: account.dealerId,
      voucherType: PaymentVoucherType.ownerDrawing,
      accountId: draft.accountId,
      partyId: null,
      dealId: null,
      amount: draft.amount,
      paymentDate: draft.drawingDate,
      notes: draft.notes,
      isReversed: false,
      createdAt: now,
    );
  }

  /// Retrieves a payment voucher by its unique UUID.
  Future<PaymentVoucher?> getVoucher(VoucherId id) async {
    final row = await (_db.select(
      _db.paymentVouchers,
    )..where((tbl) => tbl.id.equals(id.value.toLowerCase()))).getSingleOrNull();

    return row != null ? _mapToModel(row) : null;
  }

  /// Streams all payment vouchers ordered by payment date descending.
  Stream<List<PaymentVoucher>> watchVouchers() {
    return (_db.select(_db.paymentVouchers)..orderBy([
          (tbl) => OrderingTerm(
            expression: tbl.paymentDate,
            mode: OrderingMode.desc,
          ),
          (tbl) =>
              OrderingTerm(expression: tbl.createdAt, mode: OrderingMode.desc),
        ]))
        .watch()
        .map((rows) => rows.map(_mapToModel).toList());
  }

  /// Streams payment vouchers for a specific party.
  Stream<List<PaymentVoucher>> watchVouchersForParty(PartyId partyId) {
    return (_db.select(_db.paymentVouchers)
          ..where((tbl) => tbl.partyId.equals(partyId.value.toLowerCase()))
          ..orderBy([
            (tbl) => OrderingTerm(
              expression: tbl.paymentDate,
              mode: OrderingMode.desc,
            ),
          ]))
        .watch()
        .map((rows) => rows.map(_mapToModel).toList());
  }

  /// Streams payment vouchers explicitly linked to a deal.
  Stream<List<PaymentVoucher>> watchVouchersForDeal(DealId dealId) {
    return (_db.select(_db.paymentVouchers)
          ..where((tbl) => tbl.dealId.equals(dealId.value.toLowerCase()))
          ..orderBy([
            (tbl) => OrderingTerm(
              expression: tbl.paymentDate,
              mode: OrderingMode.desc,
            ),
          ]))
        .watch()
        .map((rows) => rows.map(_mapToModel).toList());
  }

  PaymentVoucher _mapToModel(db.PaymentVoucher row) {
    return PaymentVoucher(
      id: VoucherId(row.id),
      operationId: OperationId(row.operationId),
      dealerId: row.dealerId,
      voucherType: PaymentVoucherType.parse(row.voucherType),
      accountId: AccountId(row.accountId),
      destinationAccountId: row.destinationAccountId != null
          ? AccountId(row.destinationAccountId!)
          : null,
      partyId: row.partyId != null ? PartyId(row.partyId!) : null,
      dealId: row.dealId != null ? DealId(row.dealId!) : null,
      amount: PkrAmount.fromPaisa(row.amountPaisa),
      paymentDate: BusinessDate.parse(row.paymentDate),
      notes: row.notes,
      isReversed: row.isReversed,
      reversalOfId: row.reversalOfId,
      createdAt: row.createdAt,
    );
  }
}
