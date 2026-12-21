import 'package:drift/drift.dart';

import '../../../core/accounting/journal_draft.dart';
import '../../../core/accounting/projections_service.dart';
import '../../../core/database/app_database.dart'
    hide ExpenseVoucher, ExpenseLine;
import '../../../core/database/unit_of_work.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../deals/models/deal_status.dart';
import '../models/expense_category.dart';
import '../models/expense_line_draft.dart';
import '../models/expense_voucher.dart';
import '../models/expense_voucher_draft.dart';
import '../models/freight_payment_draft.dart';

/// Domain service for recording itemized direct and general expenses (CT-051 / CT-052).
///
/// Invariants (FN-10 / FN-12):
/// - Paid direct & general expenses require an active bank/cash account with sufficient funds.
/// - On-account ("pay later") mode is permitted for direct deal expenses only
///   (credited to an active transporter or service-provider party liability).
/// - General expenses remain strictly paid-only.
/// - Unsold deal: direct expenses capitalize to Virtual Coal Inventory (Asset).
/// - Completed deal: direct expenses adjust Cost of Goods Sold (COGS Expense).
/// - General expenses debit Operating Expenses without deal attribution.
/// - Itemized lines and deal aggregate never double-count.
class ExpenseService {
  ExpenseService({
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

  /// Posts an itemized direct expense voucher (paid or on-account) tied to a specific deal (CT-051 / CT-065).
  ///
  /// Invariants:
  /// - Paid mode: owned account decreases once (Asset Credit) after insufficient-funds check.
  /// - On-account mode: active transporter or service-provider party increases payable
  ///   (Liability Credit), with no bank/cash line and no funds check.
  /// - If deal is unsold: capitalizes to Virtual Coal Inventory (Asset Debit).
  /// - If deal is sold/completed: adjusts Cost of Goods Sold directly (COGS Expense Debit).
  /// - Drafts post nothing; rejected if deal is draft.
  Future<ExpenseVoucher> postDirectExpenseVoucher({
    required ExpenseVoucherDraft draft,
    required DealId dealId,
    OperationId? operationId,
    String customEventType = 'DIRECT_EXPENSE_POSTED',
    Map<String, dynamic>? extraPayload,
  }) async {
    // 1. Domain validation
    draft.validate();

    // 2. Validate settlement target (paid bank/cash account OR on-account payee)
    BankAccount? account;
    Party? payee;
    if (draft.isOnAccount) {
      final payeeIdLower = draft.payeeId!.value.toLowerCase();
      payee = await (_db.select(
        _db.parties,
      )..where((tbl) => tbl.id.equals(payeeIdLower))).getSingleOrNull();

      if (payee == null) {
        throw const InvalidReferenceFailure(
          referenceType: 'Party',
          message: 'Selected payee party does not exist.',
        );
      }
      if (payee.archivedAt != null) {
        throw const ValidationFailure(
          message: 'Cannot post on-account expense to an archived party.',
        );
      }
      if (!payee.isTransporter && !payee.isServiceProvider) {
        throw const ValidationFailure(
          message: 'On-account direct expense payee must be a transporter or service provider.',
        );
      }
    } else {
      final accountIdLower = draft.accountId!.value.toLowerCase();
      account = await (_db.select(
        _db.bankAccounts,
      )..where((tbl) => tbl.id.equals(accountIdLower))).getSingleOrNull();

      if (account == null) {
        throw const InvalidReferenceFailure(
          referenceType: 'BankAccount',
          message: 'Selected paying bank or cash account does not exist.',
        );
      }
      if (account.archivedAt != null) {
        throw const ValidationFailure(
          message: 'Cannot pay expenses from an archived account.',
        );
      }
    }

    // 3. Validate deal exists and is not an uncommitted draft
    final deal =
        await (_db.select(_db.deals)
              ..where((tbl) => tbl.id.equals(dealId.value.toLowerCase())))
            .getSingleOrNull();

    if (deal == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'Deal',
        message: 'Referenced coal deal does not exist.',
      );
    }

    if (deal.status == DealStatus.draft.dbValue ||
        deal.status == DealStatus.draft.name) {
      throw const ValidationFailure(
        message: 'Drafts post nothing. Cannot post direct expenses or freight for an uncommitted deal draft.',
      );
    }

    // 4. Strict Insufficient Funds Check (paid mode only)
    final totalAmount = draft.totalAmount;
    if (!draft.isOnAccount) {
      final accountBalance = await _projectionsService.getAccountBalance(
        draft.accountId!,
      );
      if (accountBalance.currentBalance.paisa < totalAmount.paisa) {
        throw InsufficientFundsFailure(
          availableFunds: accountBalance.currentBalance,
          requestedAmount: totalAmount,
          message:
              'Insufficient funds in ${account!.accountLabel}: Available ${accountBalance.currentBalance.formatPkr()}, expense requested ${totalAmount.formatPkr()}.',
        );
      }
    }

    // 5. Determine whether deal is sold (COGS) or unsold (Inventory Capitalization)
    final isSold =
        deal.status == DealStatus.completed.dbValue ||
        deal.status == DealStatus.completed.name;

    // 6. Generate unique identities
    final voucherId = _uuidService.generate();
    final effectiveOpId = operationId ?? _uuidService.generateOperationId();
    final lineIds = [for (final _ in draft.lines) _uuidService.generate()];

    // 7. Build balanced double-entry journal draft
    // Unsold: Dr. Virtual Coal Inventory (Asset +), Cr. Cash/Bank (Asset -) OR Payee (Liability -)
    // Sold: Dr. Cost of Goods Sold (Expense +), Cr. Cash/Bank (Asset -) OR Payee (Liability -)
    final debitAccountType = isSold ? AccountType.expense : AccountType.asset;
    final debitMemo = isSold
        ? 'Direct landed cost for completed Deal ${deal.dealNumber} (COGS)'
        : 'Direct landed cost capitalized to Inventory for Deal ${deal.dealNumber}';

    final creditLine = draft.isOnAccount
        ? JournalLineDraft.credit(
            partyId: draft.payeeId,
            accountType: AccountType.liability,
            amount: totalAmount,
            memo: 'On-account payable to ${payee!.name}',
          )
        : JournalLineDraft.credit(
            accountId: draft.accountId,
            accountType: AccountType.asset,
            amount: totalAmount,
            memo: 'Paid from ${account!.accountLabel}',
          );

    final journal = JournalEntryDraft(
      memo:
          'Direct expenses for Deal ${deal.dealNumber} (${draft.description ?? "Landed costs"})',
      lines: [
        JournalLineDraft.debit(
          accountType: debitAccountType,
          amount: totalAmount,
          memo: debitMemo,
        ),
        creditLine,
      ],
    );

    final now = DateTime.now();
    final dealerId = draft.isOnAccount ? payee!.dealerId : account!.dealerId;

    final payload = {
      'voucher_id': voucherId,
      'deal_id': dealId.value,
      'account_id': draft.accountId?.value,
      if (draft.isOnAccount) 'settlement_mode': 'on_account',
      if (draft.isOnAccount) 'payee_party_id': draft.payeeId!.value,
      'total_amount_paisa': totalAmount.paisa,
      'expense_date': draft.expenseDate.toIsoDate(),
      'description': draft.description,
      'is_sold': isSold,
      'dealer_id': dealerId,
      'lines_count': draft.lines.length,
      'lines': [
        for (var i = 0; i < draft.lines.length; i++)
          {
            'id': lineIds[i],
            'category': draft.lines[i].category.name,
            'deal_id': dealId.value,
            'amount_paisa': draft.lines[i].amount.paisa,
            'notes': draft.lines[i].notes,
          },
      ],
      ...?extraPayload,
    };

    // 8. Execute atomically inside UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: effectiveOpId,
      aggregateType: 'expense_voucher',
      aggregateId: voucherId,
      eventType: customEventType,
      accountingDate: draft.expenseDate,
      journalEntry: journal,
      payload: payload,
      action: (ctx) async {
        // Insert header
        await ctx.db
            .into(ctx.db.expenseVouchers)
            .insert(
              ExpenseVouchersCompanion.insert(
                id: voucherId.toLowerCase(),
                operationId: effectiveOpId.value.toLowerCase(),
                dealerId: dealerId,
                accountId: Value(draft.accountId?.value.toLowerCase()),
                settlementMode: Value(draft.settlementMode),
                payeePartyId: Value(draft.payeeId?.value.toLowerCase()),
                totalAmountPaisa: totalAmount.paisa,
                expenseDate: draft.expenseDate.toIsoDate(),
                description: Value(draft.description),
                isReversed: const Value(false),
                createdAt: now,
              ),
            );

        // Insert itemized lines
        for (var i = 0; i < draft.lines.length; i++) {
          final line = draft.lines[i];
          final lineId = lineIds[i];
          await ctx.db
              .into(ctx.db.expenseLines)
              .insert(
                ExpenseLinesCompanion.insert(
                  id: lineId.toLowerCase(),
                  expenseVoucherId: voucherId.toLowerCase(),
                  category: line.category.name,
                  dealId: Value(dealId.value.toLowerCase()),
                  amountPaisa: line.amount.paisa,
                  notes: Value(line.notes),
                ),
              );
        }
      },
    );

    final lineModels = draft.lines.indexed.map((item) {
      final (index, l) = item;
      return ExpenseLine(
        id: lineIds[index],
        expenseVoucherId: voucherId,
        category: l.category,
        dealId: dealId,
        amount: l.amount,
        notes: l.notes,
        operationId: effectiveOpId.value,
      );
    }).toList();

    return ExpenseVoucher(
      id: voucherId,
      operationId: effectiveOpId,
      dealerId: dealerId,
      accountId: draft.accountId,
      settlementMode: draft.settlementMode,
      payeeId: draft.payeeId,
      totalAmount: totalAmount,
      expenseDate: draft.expenseDate,
      description: draft.description,
      isReversed: false,
      createdAt: now,
      lines: lineModels,
    );
  }

  /// Posts a paid transport freight voucher linked to a deal and owning payment account (CT-065).
  ///
  /// Invariants:
  /// - Cash decreases once (Cr. Bank/Cash).
  /// - Classifies expense as direct landed cost (ExpenseCategory.freight).
  /// - Unsold deal cost is capitalized to Virtual Coal Inventory (Dr. Inventory).
  /// - Post-sale additional freight adjusts Cost of Goods Sold directly (Dr. COGS) without double-counting inventory.
  /// - Strict insufficient funds check.
  /// - Cannot post to uncommitted deal draft.
  Future<ExpenseVoucher> postTransportFreightPayment({
    required FreightPaymentDraft draft,
    OperationId? operationId,
  }) async {
    draft.validate();

    final deal =
        await (_db.select(_db.deals)
              ..where((tbl) => tbl.id.equals(draft.dealId.value.toLowerCase())))
            .getSingleOrNull();

    if (deal == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'Deal',
        message: 'Referenced coal deal does not exist.',
      );
    }

    if (deal.status == DealStatus.draft.dbValue ||
        deal.status == DealStatus.draft.name) {
      throw const ValidationFailure(
        message: 'Drafts post nothing. Cannot post freight payment for an uncommitted draft deal.',
      );
    }

    final formattedNotes = draft.formatNotes();

    final voucherDraft = ExpenseVoucherDraft(
      accountId: draft.accountId,
      payeeId: draft.payeeId,
      expenseDate: draft.paymentDate,
      description:
          'Transport Freight: ${deal.dealNumber}${draft.truckPlate != null ? " (${draft.truckPlate})" : ""}',
      lines: [
        ExpenseLineDraft(
          category: ExpenseCategory.freight,
          amount: draft.amount,
          notes: formattedNotes.isNotEmpty ? formattedNotes : null,
        ),
      ],
    );

    return postDirectExpenseVoucher(
      draft: voucherDraft,
      dealId: draft.dealId,
      operationId: operationId,
      customEventType: 'TRANSPORT_FREIGHT_PAID',
      extraPayload: {
        'bilty_number': draft.biltyNumber,
        'truck_plate': draft.truckPlate,
        'driver_name': draft.driverName,
        'driver_phone': draft.driverPhone,
        'transporter_name': draft.transporterName,
        'rate_paisa_per_mt': draft.ratePerMt?.paisa,
        'weight_kg': draft.weightMt?.inKg,
      },
    );
  }

  /// Posts an itemized paid general operating expense voucher without deal attribution (CT-052).
  ///
  /// Invariants:
  /// - Owned account decreases once (Asset Credit).
  /// - General Operating Expense increases (Expense Debit).
  /// - No deal required. Zero party ledger effect.
  Future<ExpenseVoucher> postGeneralExpenseVoucher({
    required ExpenseVoucherDraft draft,
    OperationId? operationId,
  }) async {
    draft.validate();
    if (draft.accountId == null || draft.payeeId != null) {
      throw const ValidationFailure(
        message: 'General operating expenses must be paid immediately from a bank or cash account; on-account mode is only allowed for direct deal expenses.',
      );
    }
    final accountId = draft.accountId!;

    final account =
        await (_db.select(_db.bankAccounts)
              ..where((tbl) => tbl.id.equals(accountId.value.toLowerCase())))
            .getSingleOrNull();

    if (account == null) {
      throw const InvalidReferenceFailure(
        referenceType: 'BankAccount',
        message: 'Selected paying bank or cash account does not exist.',
      );
    }
    if (account.archivedAt != null) {
      throw const ValidationFailure(
        message: 'Cannot pay expenses from an archived account.',
      );
    }

    final totalAmount = draft.totalAmount;
    final accountBalance = await _projectionsService.getAccountBalance(
      accountId,
    );
    if (accountBalance.currentBalance.paisa < totalAmount.paisa) {
      throw InsufficientFundsFailure(
        availableFunds: accountBalance.currentBalance,
        requestedAmount: totalAmount,
        message:
            'Insufficient funds in ${account.accountLabel}: Available ${accountBalance.currentBalance.formatPkr()}, expense requested ${totalAmount.formatPkr()}.',
      );
    }

    final voucherId = _uuidService.generate();
    final effectiveOpId = operationId ?? _uuidService.generateOperationId();
    final lineIds = [for (final _ in draft.lines) _uuidService.generate()];

    final journal = JournalEntryDraft(
      memo: 'General operating expenses (${draft.description ?? "Overhead"})',
      lines: [
        JournalLineDraft.debit(
          accountType: AccountType.expense,
          amount: totalAmount,
          memo: 'General operating overhead',
        ),
        JournalLineDraft.credit(
          accountId: accountId,
          accountType: AccountType.asset,
          amount: totalAmount,
          memo: 'Paid from ${account.accountLabel}',
        ),
      ],
    );

    final now = DateTime.now();

    await _unitOfWork.executeCommand(
      operationId: effectiveOpId,
      aggregateType: 'expense_voucher',
      aggregateId: voucherId,
      eventType: 'GENERAL_EXPENSE_POSTED',
      accountingDate: draft.expenseDate,
      journalEntry: journal,
      payload: {
        'voucher_id': voucherId,
        'account_id': accountId.value,
        'total_amount_paisa': totalAmount.paisa,
        'expense_date': draft.expenseDate.toIsoDate(),
        'description': draft.description,
        'dealer_id': account.dealerId,
        'lines_count': draft.lines.length,
        'lines': [
          for (var i = 0; i < draft.lines.length; i++)
            {
              'id': lineIds[i],
              'category': draft.lines[i].category.name,
              'deal_id': null,
              'amount_paisa': draft.lines[i].amount.paisa,
              'notes': draft.lines[i].notes,
            },
        ],
      },
      action: (ctx) async {
        await ctx.db
            .into(ctx.db.expenseVouchers)
            .insert(
              ExpenseVouchersCompanion.insert(
                id: voucherId.toLowerCase(),
                operationId: effectiveOpId.value.toLowerCase(),
                dealerId: account.dealerId,
                accountId: Value(accountId.value.toLowerCase()),
                totalAmountPaisa: totalAmount.paisa,
                expenseDate: draft.expenseDate.toIsoDate(),
                description: Value(draft.description),
                isReversed: const Value(false),
                createdAt: now,
              ),
            );

        for (var i = 0; i < draft.lines.length; i++) {
          final line = draft.lines[i];
          final lineId = lineIds[i];
          await ctx.db
              .into(ctx.db.expenseLines)
              .insert(
                ExpenseLinesCompanion.insert(
                  id: lineId.toLowerCase(),
                  expenseVoucherId: voucherId.toLowerCase(),
                  category: line.category.name,
                  dealId: const Value(null),
                  amountPaisa: line.amount.paisa,
                  notes: Value(line.notes),
                ),
              );
        }
      },
    );

    final lineModels = draft.lines.indexed.map((item) {
      final (index, l) = item;
      return ExpenseLine(
        id: lineIds[index],
        expenseVoucherId: voucherId,
        category: l.category,
        dealId: null,
        amount: l.amount,
        notes: l.notes,
        operationId: effectiveOpId.value,
      );
    }).toList();

    return ExpenseVoucher(
      id: voucherId,
      operationId: effectiveOpId,
      dealerId: account.dealerId,
      accountId: draft.accountId,
      totalAmount: totalAmount,
      expenseDate: draft.expenseDate,
      description: draft.description,
      isReversed: false,
      createdAt: now,
      lines: lineModels,
    );
  }

  /// Streams all transport freight expense lines for a specific deal (CT-065).
  Stream<List<ExpenseLine>> watchFreightExpensesForDeal(DealId dealId) {
    return (_db.select(_db.expenseLines).join([
          innerJoin(
            _db.expenseVouchers,
            _db.expenseVouchers.id.equalsExp(_db.expenseLines.expenseVoucherId),
          ),
        ])..where(
          _db.expenseLines.dealId.equals(dealId.value.toLowerCase()) &
              _db.expenseLines.category.equals(ExpenseCategory.freight.name) &
              _db.expenseVouchers.isReversed.equals(false),
        ))
        .watch()
        .map((rows) {
          return rows.map((row) {
            final r = row.readTable(_db.expenseLines);
            final voucher = row.readTable(_db.expenseVouchers);
            return ExpenseLine(
              id: r.id,
              expenseVoucherId: r.expenseVoucherId,
              category: ExpenseCategory.freight,
              dealId: dealId,
              amount: PkrAmount.fromPaisa(r.amountPaisa),
              notes: r.notes,
              operationId: voucher.operationId,
            );
          }).toList();
        });
  }

  /// Streams all itemized direct expense lines for a specific deal.
  // Active vouchers only; reversed expenses remain in history, not profit.
  Stream<List<ExpenseLine>> watchDirectExpensesForDeal(DealId dealId) {
    return (_db.select(_db.expenseLines).join([
          innerJoin(
            _db.expenseVouchers,
            _db.expenseVouchers.id.equalsExp(_db.expenseLines.expenseVoucherId),
          ),
        ])..where(
          _db.expenseLines.dealId.equals(dealId.value.toLowerCase()) &
              _db.expenseVouchers.isReversed.equals(false),
        ))
        .watch()
        .map((rows) {
          return rows.map((row) {
            final r = row.readTable(_db.expenseLines);
            final voucher = row.readTable(_db.expenseVouchers);
            return ExpenseLine(
              id: r.id,
              expenseVoucherId: r.expenseVoucherId,
              category: ExpenseCategory.parse(r.category),
              dealId: dealId,
              amount: PkrAmount.fromPaisa(r.amountPaisa),
              notes: r.notes,
              operationId: voucher.operationId,
            );
          }).toList();
        });
  }

  /// Enriches direct expense lines with voucher settlement metadata (`on_account` + payee).
  Future<List<DealDirectExpenseLineView>>
  enrichDirectExpenseLinesWithSettlement(List<ExpenseLine> lines) async {
    if (lines.isEmpty) return const <DealDirectExpenseLineView>[];
    final voucherIds = lines
        .map((l) => l.expenseVoucherId.toLowerCase())
        .toSet()
        .toList();
    final voucherRows = await (_db.select(
      _db.expenseVouchers,
    )..where((tbl) => tbl.id.isIn(voucherIds))).get();
    final voucherById = {for (final v in voucherRows) v.id.toLowerCase(): v};

    final payeeIds = voucherRows
        .map((v) => v.payeePartyId?.toLowerCase())
        .whereType<String>()
        .toSet()
        .toList();
    final payeeById = <String, String>{};
    if (payeeIds.isNotEmpty) {
      final payeeRows = await (_db.select(
        _db.parties,
      )..where((tbl) => tbl.id.isIn(payeeIds))).get();
      for (final p in payeeRows) {
        payeeById[p.id.toLowerCase()] = p.name;
      }
    }

    return lines.map((line) {
      final voucher = voucherById[line.expenseVoucherId.toLowerCase()];
      final payeeId = voucher?.payeePartyId?.toLowerCase();
      return DealDirectExpenseLineView(
        line: line,
        isOnAccount: voucher?.settlementMode == 'on_account',
        payeeName: payeeId != null ? payeeById[payeeId] : null,
      );
    }).toList();
  }

  /// Calculates active direct expenses attributed to a specific deal.
  Future<PkrAmount> getTotalDirectExpensesForDeal(DealId dealId) async {
    final rows =
        await (_db.select(_db.expenseLines).join([
              innerJoin(
                _db.expenseVouchers,
                _db.expenseVouchers.id.equalsExp(
                  _db.expenseLines.expenseVoucherId,
                ),
              ),
            ])..where(
              _db.expenseLines.dealId.equals(dealId.value.toLowerCase()) &
                  _db.expenseVouchers.isReversed.equals(false),
            ))
            .get();
    var sumPaisa = 0;
    for (final row in rows) {
      sumPaisa += row.readTable(_db.expenseLines).amountPaisa;
    }
    return PkrAmount.fromPaisa(sumPaisa);
  }

  /// Streams total direct expenses attributed to a specific deal.
  Stream<PkrAmount> watchTotalDirectExpensesForDeal(DealId dealId) {
    return watchDirectExpensesForDeal(dealId).map((lines) {
      var sumPaisa = 0;
      for (final l in lines) {
        sumPaisa += l.amount.paisa;
      }
      return PkrAmount.fromPaisa(sumPaisa);
    });
  }

  /// Streams all expense vouchers ordered by date descending with lines populated.
  Stream<List<ExpenseVoucher>> watchAllExpenseVouchers() {
    return (_db.select(_db.expenseVouchers)..orderBy([
          (tbl) => OrderingTerm(
            expression: tbl.expenseDate,
            mode: OrderingMode.desc,
          ),
          (tbl) =>
              OrderingTerm(expression: tbl.createdAt, mode: OrderingMode.desc),
        ]))
        .watch()
        .asyncMap((vouchers) async {
          final List<ExpenseVoucher> result = [];
          for (final v in vouchers) {
            final lines = await (_db.select(
              _db.expenseLines,
            )..where((tbl) => tbl.expenseVoucherId.equals(v.id))).get();
            result.add(
              ExpenseVoucher(
                id: v.id,
                operationId: OperationId(v.operationId),
                dealerId: v.dealerId,
                accountId: v.accountId != null ? AccountId(v.accountId!) : null,
                settlementMode: v.settlementMode,
                payeeId: v.payeePartyId != null
                    ? PartyId(v.payeePartyId!)
                    : null,
                totalAmount: PkrAmount.fromPaisa(v.totalAmountPaisa),
                expenseDate: BusinessDate.parse(v.expenseDate),
                description: v.description,
                isReversed: v.isReversed,
                createdAt: v.createdAt,
                lines: lines
                    .map(
                      (l) => ExpenseLine(
                        id: l.id,
                        expenseVoucherId: l.expenseVoucherId,
                        category: ExpenseCategory.parse(l.category),
                        dealId: l.dealId != null ? DealId(l.dealId!) : null,
                        amount: PkrAmount.fromPaisa(l.amountPaisa),
                        notes: l.notes,
                        operationId: v.operationId,
                      ),
                    )
                    .toList(),
              ),
            );
          }
          return result;
        });
  }

  /// Streams general operating expense vouchers (where lines have no dealId).
  Stream<List<ExpenseVoucher>> watchGeneralExpenseVouchers() {
    return watchAllExpenseVouchers().map(
      (list) =>
          list.where((v) => v.lines.every((l) => l.dealId == null)).toList(),
    );
  }
}
