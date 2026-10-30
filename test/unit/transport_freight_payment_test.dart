import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/freight_payment_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';

void main() {
  group('CT-065 Transport Freight Payment Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ProjectionsService projections;
    late ExpenseService expenseService;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final draftDealId = DealId('22222222-2222-4222-8222-222222222221');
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

      // Fund account with Rs 500,000 opening capital
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: const BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Capital injection',
          lines: [
            JournalLineDraft.debit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(500000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(500000),
            ),
          ],
        ),
        payload: {},
        action: (_) async {},
      );

      // Seed Draft Deal (uncommitted)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: draftDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000050',
              devicePrefix: 'DSK',
              localSequence: 50,
              status: DealStatus.draft.dbValue,
              createdAt: now,
              updatedAt: now,
            ),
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

    test('rejects freight payment on an uncommitted deal draft (Drafts post nothing)', () async {
      final freightDraft = FreightPaymentDraft(
        dealId: draftDealId,
        accountId: accountId,
        amount: PkrAmount.fromRupees(65000),
        paymentDate: const BusinessDate(2026, 10, 26),
        truckPlate: 'TK-8899',
        driverName: 'Sher Khan',
      );

      expect(
        () => expenseService.postTransportFreightPayment(draft: freightDraft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Drafts post nothing'),
          ),
        ),
      );
    });

    test('unsold deal freight payment: decreases bank once and capitalizes to Virtual Inventory (FN-12 / CT-065)', () async {
      final balBefore = await projections.getAccountBalance(accountId);
      expect(balBefore.currentBalance.paisa, equals(50000000)); // Rs 500,000

      // Pay transport freight: Rs 75,000 (calculated as Rs 2,500/MT x 30.0 MT)
      final freightDraft = FreightPaymentDraft(
        dealId: pendingDealId,
        accountId: accountId,
        amount: PkrAmount.fromRupees(75000),
        paymentDate: const BusinessDate(2026, 10, 26),
        truckPlate: 'JU-5522',
        driverName: 'Lal Din',
        driverPhone: '03009988776',
        transporterName: 'Quetta Goods',
        biltyNumber: 'BL-9901',
        ratePerMt: PkrAmount.fromRupees(2500),
        weightMt: WeightMt.fromMt(30.0),
        notes: 'Diesel advance and trip freight',
      );

      final voucher = await expenseService.postTransportFreightPayment(
        draft: freightDraft,
      );

      // 1. Verify Voucher fields
      expect(voucher.totalAmount, equals(PkrAmount.fromRupees(75000)));
      expect(voucher.lines.length, equals(1));
      expect(voucher.lines.first.category, equals(ExpenseCategory.freight));
      expect(voucher.lines.first.notes, contains('Bilty/LR #BL-9901'));
      expect(voucher.lines.first.notes, contains('Truck: JU-5522'));
      expect(
        voucher.lines.first.notes,
        contains('Driver: Lal Din (03009988776)'),
      );
      expect(voucher.lines.first.notes, contains('Transporter: Quetta Goods'));

      // 2. Acceptance: Owned account decreases once (from 500,000 to 425,000)
      final balAfter = await projections.getAccountBalance(accountId);
      expect(balAfter.currentBalance.paisa, equals(42500000));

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

      final debitLeg = lines.firstWhere((l) => l.debitPaisa > 0);
      final creditLeg = lines.firstWhere((l) => l.creditPaisa > 0);

      expect(debitLeg.accountType, equals('asset'));
      expect(debitLeg.memo, contains('capitalized to Inventory'));
      expect(debitLeg.debitPaisa, equals(7500000));

      expect(creditLeg.accountType, equals('asset'));
      expect(creditLeg.accountId, equals(accountId.value));
      expect(creditLeg.creditPaisa, equals(7500000));

      // 4. Verify outbox event emitted: TRANSPORT_FREIGHT_PAID
      final outboxEvents = await db.select(db.syncOutbox).get();
      final freightEvent = outboxEvents.firstWhere(
        (e) => e.eventType == 'TRANSPORT_FREIGHT_PAID',
      );
      expect(freightEvent.aggregateType, equals('expense_voucher'));
      expect(freightEvent.payloadJson, contains('BL-9901'));
      expect(freightEvent.payloadJson, contains('JU-5522'));
    });

    test('completed deal post-sale freight adjusts COGS directly without double-counting (FN-12 / CT-065)', () async {
      final freightDraft = FreightPaymentDraft(
        dealId: completedDealId,
        accountId: accountId,
        amount: PkrAmount.fromRupees(60000),
        paymentDate: const BusinessDate(2026, 10, 26),
        truckPlate: 'FD-1234',
        driverName: 'Ghulam Rasool',
        biltyNumber: 'LR-1100',
        notes: 'Final dumper freight settlement',
      );

      final voucher = await expenseService.postTransportFreightPayment(
        draft: freightDraft,
      );

      // Verify double-entry journal for completed deal: Dr. Expense (COGS), Cr. Bank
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

      final debitLeg = lines.firstWhere((l) => l.debitPaisa > 0);
      final creditLeg = lines.firstWhere((l) => l.creditPaisa > 0);

      expect(debitLeg.accountType, equals('expense'));
      expect(debitLeg.memo, contains('(COGS)'));
      expect(debitLeg.debitPaisa, equals(6000000));

      expect(creditLeg.accountType, equals('asset'));
      expect(creditLeg.creditPaisa, equals(6000000));
    });

    test('STRICT INSUFFICIENT FUNDS CHECK: blocks freight payment when account balance is less than freight amount', () async {
      // Account has Rs 500,000 available. Requesting Rs 600,000 freight
      final excessiveDraft = FreightPaymentDraft(
        dealId: pendingDealId,
        accountId: accountId,
        amount: PkrAmount.fromRupees(600000),
        paymentDate: const BusinessDate(2026, 10, 26),
      );

      expect(
        () => expenseService.postTransportFreightPayment(draft: excessiveDraft),
        throwsA(
          isA<InsufficientFundsFailure>().having(
            (e) => e.requestedAmount,
            'requestedAmount',
            equals(PkrAmount.fromRupees(600000)),
          ),
        ),
      );
    });

    test('watchFreightExpensesForDeal streams freight expenses specifically for the deal', () async {
      // Post freight
      await expenseService.postTransportFreightPayment(
        draft: FreightPaymentDraft(
          dealId: pendingDealId,
          accountId: accountId,
          amount: PkrAmount.fromRupees(50000),
          paymentDate: const BusinessDate(2026, 10, 26),
          biltyNumber: 'LR-1',
        ),
      );

      // Stream freight expenses
      final streamResult = await expenseService
          .watchFreightExpensesForDeal(pendingDealId)
          .first;
      expect(streamResult.length, equals(1));
      expect(streamResult.first.category, equals(ExpenseCategory.freight));
      expect(streamResult.first.amount, equals(PkrAmount.fromRupees(50000)));
    });
  });
}
