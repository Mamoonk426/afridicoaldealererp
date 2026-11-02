import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_line_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/purchases/services/purchase_expense_flow_service.dart';

void main() {
  test(
    'draft sale saves without posting and direct confirmation finalizes once',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const uuid = UuidService();
      final dealService = DealService(database: db, uuidService: uuid);
      final flow = PurchaseExpenseFlowService(
        db: db,
        dealService: dealService,
        expenseService: ExpenseService(db: db, uuidService: uuid),
      );
      final now = DateTime(2026, 11, 1);
      final supplier = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
      final customer = PartyId('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
      for (final (id, name) in [
        (supplier, 'Supplier'),
        (customer, 'Customer'),
      ]) {
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: id.value,
                dealerId: 'dealer',
                name: name,
                normalizedName: name.toLowerCase(),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'TST',
        localSequence: 2,
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplier,
        purchaseDate: BusinessDate(2026, 11, 1),
        purchasedWeight: WeightMt.fromMt(10),
        ratePaisaPerMt: 10000,
        isDraft: true,
      );
      await dealService.saveDraftSale(
        dealId: deal.id,
        customerPartyId: customer,
        saleDate: BusinessDate(2026, 11, 1),
        soldWeight: WeightMt.fromMt(9),
        ratePaisaPerMt: 15000,
        mineNo: 'Mine 1',
      );
      await dealService.saveDraftSale(
        dealId: deal.id,
        customerPartyId: customer,
        saleDate: BusinessDate(2026, 11, 1),
        soldWeight: WeightMt.fromMt(8),
        ratePaisaPerMt: 16000,
        mineNo: 'Mine 2',
      );
      expect((await db.select(db.sales).get()).single.status, 'draft');
      expect((await db.select(db.sales).get()).single.soldWeightKg, 8000);
      expect(await db.select(db.journalEntries).get(), isEmpty);
      expect(
        (await db.select(db.syncOutbox).get()).where(
          (event) => event.eventType != 'MUTABLE_RECORD_CHANGED',
        ),
        isEmpty,
      );

      await db
          .update(db.sales)
          .write(const SalesCompanion(ratePaisaPerMt: Value(0)));
      await expectLater(
        flow.confirmPurchaseWithExpensesAndSale(deal.id),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        (await dealService.getDealAggregate(deal.id))!.deal.isDraft,
        isTrue,
      );
      expect(await db.select(db.journalEntries).get(), isEmpty);
      expect(
        (await db.select(db.syncOutbox).get()).where(
          (event) => event.eventType != 'MUTABLE_RECORD_CHANGED',
        ),
        isEmpty,
      );
      await dealService.saveDraftSale(
        dealId: deal.id,
        customerPartyId: customer,
        saleDate: BusinessDate(2026, 11, 1),
        soldWeight: WeightMt.fromMt(8),
        ratePaisaPerMt: 16000,
        mineNo: 'Mine 2',
      );

      final completed = await flow.confirmPurchaseWithExpensesAndSale(deal.id);
      expect(completed.deal.isCompleted, isTrue);
      expect(completed.sale!.mineNo, 'Mine 2');
      expect((await db.select(db.sales).get()).length, 1);
      expect((await db.select(db.deliveries).get()).single.shortageKg, 2000);
      expect((await db.select(db.journalEntries).get()).length, 3);
      expect(
        (await db.select(db.syncOutbox).get())
            .where((event) => event.eventType != 'MUTABLE_RECORD_CHANGED')
            .length,
        4,
      );
      await expectLater(
        flow.confirmPurchaseWithExpensesAndSale(deal.id),
        throwsA(isA<ValidationFailure>()),
      );
      expect((await db.select(db.journalEntries).get()).length, 3);

      final discarded = await dealService.createDraftDeal(
        devicePrefix: 'TST',
        localSequence: 3,
      );
      await dealService.recordPurchase(
        dealId: discarded.id,
        supplierPartyId: supplier,
        purchaseDate: BusinessDate(2026, 11, 1),
        purchasedWeight: WeightMt.fromMt(10),
        ratePaisaPerMt: 10000,
        isDraft: true,
      );
      await dealService.saveDraftSale(
        dealId: discarded.id,
        customerPartyId: customer,
        saleDate: BusinessDate(2026, 11, 1),
        soldWeight: WeightMt.fromMt(9),
        ratePaisaPerMt: 15000,
        mineNo: 'Mine 3',
      );
      await dealService.deleteDraftDeal(discarded.id);
      expect(await dealService.getDealAggregate(discarded.id), isNull);
      expect((await db.select(db.sales).get()).length, 1);
      expect((await db.select(db.journalEntries).get()).length, 3);
    },
  );

  test('saved purchase expenses post once and failed voucher rolls back all posting', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    const uuid = UuidService();
    final dealService = DealService(database: db, uuidService: uuid);
    final expenseService = ExpenseService(db: db, uuidService: uuid);
    final flow = PurchaseExpenseFlowService(
      db: db,
      dealService: dealService,
      expenseService: expenseService,
    );
    final now = DateTime(2026, 10, 20);
    final partyId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final accountId = AccountId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: partyId.value,
            dealerId: 'dealer',
            name: 'Mine Supplier',
            normalizedName: 'mine supplier',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: accountId.value,
            dealerId: 'dealer',
            accountType: 'BANK',
            accountLabel: 'Purchase Cash',
            createdAt: now,
          ),
        );
    await db
        .into(db.journalEntries)
        .insert(
          JournalEntriesCompanion.insert(
            id: 'opening',
            operationId: 'opening-operation',
            accountingDate: '2026-10-20',
            createdAt: now,
          ),
        );
    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: 'opening-cash',
            entryId: 'opening',
            accountId: Value(accountId.value),
            accountType: 'asset',
            debitPaisa: const Value(50000),
          ),
        );
    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: 'opening-equity',
            entryId: 'opening',
            accountType: 'equity',
            creditPaisa: const Value(50000),
          ),
        );

    final deal = await dealService.createDraftDeal(
      devicePrefix: 'TST',
      localSequence: 1,
    );
    await dealService.recordPurchase(
      dealId: deal.id,
      supplierPartyId: partyId,
      purchaseDate: BusinessDate.today(),
      purchasedWeight: WeightMt.fromMt(10),
      ratePaisaPerMt: 10000,
      isDraft: true,
    );

    ExpenseVoucherDraft voucher(int rupees) => ExpenseVoucherDraft(
      accountId: accountId,
      expenseDate: BusinessDate.today(),
      lines: [
        ExpenseLineDraft(
          category: ExpenseCategory.freight,
          amount: PkrAmount.fromRupees(rupees),
        ),
      ],
    );

    await flow.saveDraftExpenses(deal.id, [voucher(100), voucher(600)]);
    expect((await flow.getDraftExpenses(deal.id)).length, 2);
    expect(await db.select(db.expenseVouchers).get(), isEmpty);
    expect((await db.select(db.journalEntries).get()).length, 1);

    await expectLater(
      flow.confirmPurchaseWithExpenses(deal.id),
      throwsA(isA<InsufficientFundsFailure>()),
    );
    expect((await dealService.getDealAggregate(deal.id))!.deal.isDraft, isTrue);
    expect(await db.select(db.expenseVouchers).get(), isEmpty);
    expect((await db.select(db.journalEntries).get()).length, 1);
    expect(
      (await db.select(db.syncOutbox).get()).where(
        (event) => event.eventType != 'MUTABLE_RECORD_CHANGED',
      ),
      isEmpty,
    );
    expect((await flow.getDraftExpenses(deal.id)).length, 2);

    await flow.saveDraftExpenses(deal.id, [voucher(100), voucher(200)]);
    final posted = await flow.confirmPurchaseWithExpenses(deal.id);
    expect(posted.deal.isPendingSale, isTrue);
    expect((await db.select(db.expenseVouchers).get()).length, 2);
    expect((await db.select(db.expenseLines).get()).length, 2);
    expect((await db.select(db.journalEntries).get()).length, 4);
    final queuedOperations = (await db.select(db.syncOutbox).get())
        .where((event) => event.eventType != 'MUTABLE_RECORD_CHANGED')
        .toList();
    expect(queuedOperations.length, 3);
    expect(
      queuedOperations.every((event) => event.status == 'pending'),
      isTrue,
    );
    expect(
      queuedOperations.map((event) => event.operationId).toSet().length,
      3,
    );
    expect(
      (await ProjectionsService(db).getAccountBalance(accountId))
          .currentBalance
          .paisa,
      20000,
    );
    expect(
      (await ProjectionsService(db).getPartyBalance(partyId))
          .signedNetBalance
          .paisa,
      -100000,
    );
    expect(await flow.getDraftExpenses(deal.id), isEmpty);
    await expectLater(
      flow.confirmPurchaseWithExpenses(deal.id),
      throwsA(isA<ValidationFailure>()),
    );
    expect((await db.select(db.expenseVouchers).get()).length, 2);
  });
}
