import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide ExpenseVoucher, ExpenseLine;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/operation_dedup_service.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_line_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';

void main() {
  group('CT-051: Itemized Paid Direct Expenses Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ExpenseService expenseService;
    late ProjectionsService projections;

    final accountId = AccountId(
      '11111111-1111-4111-8111-111111111111',
    ); // Meezan Bank
    final pendingDealId = DealId('22222222-2222-4222-8222-222222222222');
    final completedDealId = DealId('33333333-3333-4333-8333-333333333333');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      projections = ProjectionsService(db);
      expenseService = ExpenseService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );

      final now = DateTime(2026, 10, 25);

      // Seed bank account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              createdAt: now,
            ),
          );

      // Fund account with Rs 1,000,000
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Capital injection',
          lines: [
            JournalLineDraft.debit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(1000000),
            ),
          ],
        ),
        payload: {},
        action: (_) async {},
      );

      // Seed Unsold Deal (Pending Sale)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: pendingDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000051',
              devicePrefix: 'DSK',
              localSequence: 51,
              status: DealStatus.pendingSale.name,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Completed Deal (Sale Finalized)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: completedDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000052',
              devicePrefix: 'DSK',
              localSequence: 52,
              status: DealStatus.completed.name,
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('unsold deal direct expenses capitalize to virtual inventory asset (FN-12 / CT-051)', () async {
      final balBefore = await projections.getAccountBalance(accountId);
      expect(balBefore.currentBalance.paisa, equals(100000000));

      final draft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 10, 26),
        description: 'Landed transport and loading costs',
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.freight,
            amount: PkrAmount.fromRupees(120000), // Rs 120,000
            notes: 'Quetta to Dera Ghazi Khan freight',
          ),
          ExpenseLineDraft(
            category: ExpenseCategory.loading,
            amount: PkrAmount.fromRupees(30000), // Rs 30,000
            notes: 'Mine loading labour',
          ),
          ExpenseLineDraft(
            category: ExpenseCategory.weighbridge,
            amount: PkrAmount.fromRupees(5000), // Rs 5,000
            notes: 'Origin weighbridge slip',
          ),
        ],
      );

      // Total = Rs 155,000
      expect(draft.totalAmount.paisa, equals(15500000));

      final voucher = await expenseService.postDirectExpenseVoucher(
        draft: draft,
        dealId: pendingDealId,
      );

      // 1. Verify Voucher fields
      expect(voucher.id, isNotEmpty);
      expect(voucher.totalAmount.paisa, equals(15500000));
      expect(voucher.lines, hasLength(3));

      // 2. Acceptance: Owned account decreases once (from 1,000,000 to 845,000)
      final balAfter = await projections.getAccountBalance(accountId);
      expect(balAfter.currentBalance.paisa, equals(84500000));

      // 3. Acceptance: Capitalizes to Virtual Coal Inventory (Asset Debit)
      final journalEntries =
          await (db.select(db.journalEntries)..where(
                (e) => e.operationId.equals(
                  voucher.operationId.value.toLowerCase(),
                ),
              ))
              .get();
      expect(journalEntries, hasLength(1));

      final lines = await (db.select(
        db.journalLines,
      )..where((l) => l.entryId.equals(journalEntries.first.id))).get();
      expect(lines, hasLength(2));

      // Debit line: Virtual Inventory Asset
      final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
      expect(debitLine.accountType, equals(AccountType.asset.name));
      expect(debitLine.debitPaisa, equals(15500000));
      expect(debitLine.memo, contains('capitalized to Inventory'));

      // Credit line: Cash/Bank Asset
      final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
      expect(creditLine.accountId, equals(accountId.value));
      expect(creditLine.creditPaisa, equals(15500000));

      // Zero expense lines posted (since coal is unsold inventory)
      final expenseLinesInJournal = await (db.select(
        db.journalLines,
      )..where((l) => l.accountType.equals(AccountType.expense.name))).get();
      expect(expenseLinesInJournal, isEmpty);

      // 4. Verify itemized direct expenses query and stream
      final directLines = await expenseService
          .watchDirectExpensesForDeal(pendingDealId)
          .first;
      expect(directLines, hasLength(3));
      expect(
        directLines.map((l) => l.category),
        containsAll([
          ExpenseCategory.freight,
          ExpenseCategory.loading,
          ExpenseCategory.weighbridge,
        ]),
      );

      // 5. Verify total direct expense aggregate
      final totalDirect = await expenseService.getTotalDirectExpensesForDeal(
        pendingDealId,
      );
      expect(totalDirect.paisa, equals(15500000));
    });

    test('completed deal direct expense adjusts COGS directly without double-counting inventory (FN-12 / CT-051)', () async {
      // Completed deal late freight invoice arrives: Rs 45,000
      final draft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 10, 27),
        description: 'Late freight adjustment post-sale',
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.freight,
            amount: PkrAmount.fromRupees(45000),
            notes: 'Dumper balance adjustment',
          ),
        ],
      );

      final voucher = await expenseService.postDirectExpenseVoucher(
        draft: draft,
        dealId: completedDealId,
      );

      expect(voucher.totalAmount.paisa, equals(4500000));

      // Acceptance: Post-sale direct expense debits Cost of Goods Sold (Expense Debit)
      final journalEntries =
          await (db.select(db.journalEntries)..where(
                (e) => e.operationId.equals(
                  voucher.operationId.value.toLowerCase(),
                ),
              ))
              .get();
      final lines = await (db.select(
        db.journalLines,
      )..where((l) => l.entryId.equals(journalEntries.first.id))).get();

      final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
      expect(debitLine.accountType, equals(AccountType.expense.name));
      expect(debitLine.debitPaisa, equals(4500000));
      expect(debitLine.memo, contains('COGS'));

      // Credit line: Cash/Bank Asset
      final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
      expect(creditLine.accountId, equals(accountId.value));
      expect(creditLine.creditPaisa, equals(4500000));
    });

    test('STRICT INSUFFICIENT FUNDS CHECK: blocks direct expense when account balance < amount (FN-10 / CT-051)', () async {
      // Available funds: Rs 1,000,000. Requesting Rs 1,500,000.
      final overDraft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 10, 26),
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.freight,
            amount: PkrAmount.fromRupees(1500000),
          ),
        ],
      );

      expect(
        () => expenseService.postDirectExpenseVoucher(
          draft: overDraft,
          dealId: pendingDealId,
        ),
        throwsA(
          isA<InsufficientFundsFailure>().having(
            (e) => e.availableFunds.paisa,
            'availableFunds',
            equals(100000000),
          ),
        ),
      );

      // Account balance remains Rs 1,000,000
      final bal = await projections.getAccountBalance(accountId);
      expect(bal.currentBalance.paisa, equals(100000000));

      // No vouchers or lines created
      expect(await db.select(db.expenseVouchers).get(), isEmpty);
      expect(await db.select(db.expenseLines).get(), isEmpty);
    });

    test('validation: rejects empty lines and non-positive amounts', () async {
      // Empty lines
      final emptyDraft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 10, 26),
        lines: [],
      );

      expect(
        () => expenseService.postDirectExpenseVoucher(
          draft: emptyDraft,
          dealId: pendingDealId,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('at least one itemized line'),
          ),
        ),
      );

      // Zero amount line
      final zeroDraft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 10, 26),
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.freight,
            amount: const PkrAmount.zero(),
          ),
        ],
      );

      expect(
        () => expenseService.postDirectExpenseVoucher(
          draft: zeroDraft,
          dealId: pendingDealId,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('greater than zero'),
          ),
        ),
      );
    });

    test('enforces idempotency: duplicate operationId is rejected', () async {
      final opId = uuidService.generateOperationId();

      final draft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 10, 26),
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.weighbridge,
            amount: PkrAmount.fromRupees(5000),
          ),
        ],
      );

      await expenseService.postDirectExpenseVoucher(
        draft: draft,
        dealId: pendingDealId,
        operationId: opId,
      );

      expect(
        () => expenseService.postDirectExpenseVoucher(
          draft: draft,
          dealId: pendingDealId,
          operationId: opId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );
    });
  });
}
