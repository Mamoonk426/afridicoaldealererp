import 'package:drift/drift.dart' hide isNull;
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
  group('CT-052: Itemized Paid General Operating Expenses Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ExpenseService expenseService;
    late ProjectionsService projections;

    final accountId = AccountId(
      '11111111-1111-4111-8111-111111111111',
    ); // Cash drawer
    final emptyAccountId = AccountId(
      '22222222-2222-4222-8222-222222222222',
    ); // Bank account with 0 balance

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

      // Seed paying cash account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Main Office Cash Drawer',
              createdAt: now,
            ),
          );

      // Seed empty bank account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: emptyAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'HBL Operating Account',
              bankName: const Value('Habib Bank Limited'),
              accountNumber: const Value('9999-88887777'),
              createdAt: now,
            ),
          );

      // Fund cash account with Rs 150,000
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Cash opening float',
          lines: [
            JournalLineDraft.debit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(150000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(150000),
            ),
          ],
        ),
        payload: {'account_id': accountId.value, 'amount_paisa': 15000000},
        action: (_) async {},
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('posts itemized general overhead expenses without deal attribution (Dr. Expense, Cr. Cash)', () async {
      final draft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 10, 28),
        description: 'Monthly office expenses & utility bills',
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.officeRent,
            amount: PkrAmount.fromRupees(45000),
            notes: 'October office rent',
          ),
          ExpenseLineDraft(
            category: ExpenseCategory.utilities,
            amount: PkrAmount.fromRupees(12500),
            notes: 'Electricity bill',
          ),
          ExpenseLineDraft(
            category: ExpenseCategory.teaRefreshment,
            amount: PkrAmount.fromRupees(3500),
            notes: 'Guest & staff tea',
          ),
        ],
      );

      final voucher = await expenseService.postGeneralExpenseVoucher(
        draft: draft,
      );

      expect(voucher.id, isNotEmpty);
      expect(voucher.totalAmount, PkrAmount.fromRupees(61000));
      expect(voucher.lines.length, 3);
      expect(voucher.lines.every((l) => l.dealId == null), isTrue);

      // 1. Verify owned account balance decreased by exactly Rs 61,000
      final accountBalance = await projections.getAccountBalance(accountId);
      expect(
        accountBalance.currentBalance,
        PkrAmount.fromRupees(89000),
      ); // 150,000 - 61,000

      // 2. Verify posted journal entry lines
      final journals =
          await (db.select(db.journalEntries)..where(
                (e) => e.operationId.equals(
                  voucher.operationId.value.toLowerCase(),
                ),
              ))
              .get();
      expect(journals, hasLength(1));

      final lines = await (db.select(
        db.journalLines,
      )..where((tbl) => tbl.entryId.equals(journals.first.id))).get();

      expect(lines, hasLength(2));
      final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
      final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);

      expect(debitLine.accountType, AccountType.expense.name);
      expect(debitLine.debitPaisa, 6100000);

      expect(creditLine.accountType, AccountType.asset.name);
      expect(creditLine.accountId, accountId.value);
      expect(creditLine.creditPaisa, 6100000);

      // 3. Verify line item rows in DB have null dealId
      final dbLines = await (db.select(
        db.expenseLines,
      )..where((tbl) => tbl.expenseVoucherId.equals(voucher.id))).get();
      expect(dbLines, hasLength(3));
      for (final l in dbLines) {
        expect(l.dealId, isNull);
      }
    });

    test(
      'general expenses do not affect deal inventories or deal gross margins',
      () async {
        // Seed a pending deal to verify it is completely unaffected
        final dealId = DealId(uuidService.generate());
        final now = DateTime(2026, 10, 26);
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: dealId.value,
                dealNumber: 'D-KHI-000001',
                dealerId: 'dealer-1',
                devicePrefix: 'KHI',
                localSequence: 1,
                status: DealStatus.pendingSale.name,
                createdAt: now,
                updatedAt: now,
              ),
            );

        final draft = ExpenseVoucherDraft(
          accountId: accountId,
          expenseDate: BusinessDate(2026, 10, 28),
          description: 'Office stationery and internet',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.generalOverhead,
              amount: PkrAmount.fromRupees(8000),
              notes: 'Internet package and papers',
            ),
          ],
        );

        await expenseService.postGeneralExpenseVoucher(draft: draft);

        // Check deal direct expenses is still 0
        final dealExpenses = await expenseService.getTotalDirectExpensesForDeal(
          dealId,
        );
        expect(dealExpenses.paisa, 0);

        // Check streamed direct expense lines for deal is empty
        final streamLines = await expenseService
            .watchDirectExpensesForDeal(dealId)
            .first;
        expect(streamLines, isEmpty);
      },
    );

    test('enforces strict funds validation and rejects when account has insufficient funds', () async {
      final draft = ExpenseVoucherDraft(
        accountId: emptyAccountId, // 0 balance
        expenseDate: BusinessDate(2026, 10, 28),
        description: 'Generator fuel',
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.generalOverhead,
            amount: PkrAmount.fromRupees(15000),
          ),
        ],
      );

      expect(
        () => expenseService.postGeneralExpenseVoucher(draft: draft),
        throwsA(isA<InsufficientFundsFailure>()),
      );
    });

    test(
      'enforces operation idempotency: duplicate operationId is rejected',
      () async {
        final opId = uuidService.generateOperationId();
        final draft = ExpenseVoucherDraft(
          accountId: accountId,
          expenseDate: BusinessDate(2026, 10, 28),
          description: 'Office tea',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.teaRefreshment,
              amount: PkrAmount.fromRupees(2000),
            ),
          ],
        );

        // First execution succeeds
        await expenseService.postGeneralExpenseVoucher(
          draft: draft,
          operationId: opId,
        );

        // Second identical execution fails
        expect(
          () => expenseService.postGeneralExpenseVoucher(
            draft: draft,
            operationId: opId,
          ),
          throwsA(isA<DuplicateOperationException>()),
        );
      },
    );

    test('streams general expense vouchers correctly', () async {
      final draft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 10, 28),
        description: 'Staff salaries advance',
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.salaries,
            amount: PkrAmount.fromRupees(25000),
          ),
        ],
      );

      await expenseService.postGeneralExpenseVoucher(draft: draft);

      final list = await expenseService.watchGeneralExpenseVouchers().first;
      expect(list.length, 1);
      expect(list.first.totalAmount, PkrAmount.fromRupees(25000));
      expect(list.first.lines.first.category, ExpenseCategory.salaries);
    });
  });
}
