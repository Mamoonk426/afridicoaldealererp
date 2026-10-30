import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/types.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CT-010 Projection Rebuild and Reconciliation Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ProjectionsService projections;
    late ReconciliationService reconciliation;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      projections = ProjectionsService(db);
      reconciliation = ReconciliationService(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('signed party balance projection adheres to FN-01 invariants across purchase, payment, sale, receipt', () async {
      final partyId = uuidService.generatePartyId();
      final now = DateTime.now();

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-1',
              name: 'Unified Trading Partner',
              normalizedName: 'unified trading partner',
              isSupplier: const Value(true),
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Initially settled (0 balance)
      var balance = await projections.getPartyBalance(partyId);
      expect(balance.isSettled, isTrue);
      expect(balance.signedNetBalance.paisa, 0);

      // 1. Confirm Purchase of Rs. 1,000,000 -> Credit Payable -> Net = -Rs. 1,000,000 (Payable)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'PURCHASE',
        aggregateId: uuidService.generate(),
        eventType: 'PURCHASE_CONFIRMED',
        journalEntry: JournalEntryDraft(
          memo: 'Purchase coal',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000),
            ),
            JournalLineDraft.credit(
              partyId: partyId,
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(1000000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      balance = await projections.getPartyBalance(partyId);
      expect(balance.isPayable, isTrue);
      expect(balance.signedNetBalance.paisa, -100000000); // -1,000,000.00 PKR

      // 2. Make Payment of Rs. 400,000 -> Debit Payable -> Net = -Rs. 600,000 (Payable)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'PAYMENT',
        aggregateId: uuidService.generate(),
        eventType: 'PAYMENT_MADE',
        journalEntry: JournalEntryDraft(
          memo: 'Partial payment to supplier',
          lines: [
            JournalLineDraft.debit(
              partyId: partyId,
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(400000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(400000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      balance = await projections.getPartyBalance(partyId);
      expect(balance.isPayable, isTrue);
      expect(balance.signedNetBalance.paisa, -60000000); // -600,000.00 PKR

      // 3. Finalize Sale of Rs. 1,500,000 -> Debit Receivable -> Net = +Rs. 900,000 (Receivable)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'SALE',
        aggregateId: uuidService.generate(),
        eventType: 'SALE_FINALIZED',
        journalEntry: JournalEntryDraft(
          memo: 'Sale finalized',
          lines: [
            JournalLineDraft.debit(
              partyId: partyId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1500000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.revenue,
              amount: PkrAmount.fromRupees(1500000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      balance = await projections.getPartyBalance(partyId);
      expect(balance.isReceivable, isTrue);
      expect(balance.signedNetBalance.paisa, 90000000); // +900,000.00 PKR

      // 4. Customer Receipt received of Rs. 900,000 -> Credit Receivable -> Net = Rs. 0 (Settled)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'RECEIPT',
        aggregateId: uuidService.generate(),
        eventType: 'RECEIPT_RECEIVED',
        journalEntry: JournalEntryDraft(
          memo: 'Customer full settlement',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(900000),
            ),
            JournalLineDraft.credit(
              partyId: partyId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(900000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      balance = await projections.getPartyBalance(partyId);
      expect(balance.isSettled, isTrue);
      expect(balance.signedNetBalance.paisa, 0);
    });

    test('owned account balance projection accurately tracks receipts, expenses, and drawings', () async {
      final accountId = uuidService.generateAccountId();
      final now = DateTime.now();

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Current',
              bankName: const Value('Meezan Bank'),
              createdAt: now,
            ),
          );

      // Initial opening deposit of Rs. 500,000
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'OPENING',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_RECORDED',
        journalEntry: JournalEntryDraft(
          memo: 'Opening bank balance',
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
        action: (ctx) async {},
      );

      var accountBalance = await projections.getAccountBalance(accountId);
      expect(accountBalance.currentBalance.paisa, 50000000); // Rs. 500,000

      // Operating expense of Rs. 50,000 paid from bank
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'EXPENSE',
        aggregateId: uuidService.generate(),
        eventType: 'GENERAL_EXPENSE_PAID',
        journalEntry: JournalEntryDraft(
          memo: 'Office electricity',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.expense,
              amount: PkrAmount.fromRupees(50000),
            ),
            JournalLineDraft.credit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(50000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      accountBalance = await projections.getAccountBalance(accountId);
      expect(accountBalance.currentBalance.paisa, 45000000); // Rs. 450,000

      // Owner Drawing (equity reduction) of Rs. 100,000
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'DRAWING',
        aggregateId: uuidService.generate(),
        eventType: 'OWNER_DRAWING_RECORDED',
        journalEntry: JournalEntryDraft(
          memo: 'Personal withdrawal',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(100000),
            ),
            JournalLineDraft.credit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(100000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      accountBalance = await projections.getAccountBalance(accountId);
      expect(accountBalance.currentBalance.paisa, 35000000); // Rs. 350,000
    });

    test('virtual inventory projection tracks committed positions and cost basis', () async {
      final dealId1 = uuidService.generateDealId();
      final dealId2 = uuidService.generateDealId();
      final now = DateTime.now();

      // Pre-create deals
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId1.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'pending_sale',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId2.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: 'pending_sale',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Add two inventory lots: 40 MT (Rs. 1,400,000) and 35 MT (Rs. 1,225,000)
      await db
          .into(db.virtualInventoryLots)
          .insert(
            VirtualInventoryLotsCompanion.insert(
              id: uuidService.generate(),
              dealId: dealId1.value,
              weightKg: 40000,
              costBasisPaisa: 140000000,
              createdAt: now,
            ),
          );
      await db
          .into(db.virtualInventoryLots)
          .insert(
            VirtualInventoryLotsCompanion.insert(
              id: uuidService.generate(),
              dealId: dealId2.value,
              weightKg: 35000,
              costBasisPaisa: 122500000,
              createdAt: now,
            ),
          );

      var inv = await projections.getVirtualInventoryPosition();
      expect(inv.totalWeight.inKg, 75000); // 75 MT
      expect(inv.totalCostBasis.paisa, 262500000); // Rs. 2,625,000
      expect(inv.activeLotsCount, 2);

      // Release first lot on sale finalization
      await (db.update(
        db.virtualInventoryLots,
      )..where((tbl) => tbl.dealId.equals(dealId1.value))).write(
        VirtualInventoryLotsCompanion(
          isReleased: const Value(true),
          releasedAt: Value(DateTime.now()),
          cogsAmountPaisa: const Value(140000000),
        ),
      );

      inv = await projections.getVirtualInventoryPosition();
      expect(inv.totalWeight.inKg, 35000); // 35 MT remaining
      expect(inv.totalCostBasis.paisa, 122500000);
      expect(inv.activeLotsCount, 1);
    });

    test('deal payment status projection adheres to FN-04 and FN-05: unreferenced payments do not alter deal status', () async {
      final dealId = uuidService.generateDealId();
      final customerPartyId = uuidService.generatePartyId();
      final accountId = uuidService.generateAccountId();
      final now = DateTime.now();

      // Create Deal, Party, Account, and Sale
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: 'dealer-1',
              name: 'Brick Kiln Customer',
              normalizedName: 'brick kiln customer',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Cash Drawer',
              isSystemCash: const Value(true),
              createdAt: now,
            ),
          );
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000010',
              devicePrefix: 'DSK',
              localSequence: 10,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: uuidService.generate(),
              dealId: dealId.value,
              customerPartyId: customerPartyId.value,
              saleDate: '2026-10-27',
              soldWeightKg: 40000,
              ratePaisaPerMt: 4000000,
              totalAmountPaisa: 160000000, // Rs. 1,600,000.00
              status: 'finalized',
              paymentStatus: 'unpaid',
              createdAt: now,
            ),
          );

      // Initially no linked payments -> Unpaid
      var dealStatus = await projections.getDealPaymentStatus(dealId);
      expect(dealStatus.status, DealPaymentStatus.unpaid);
      expect(dealStatus.totalPaid.paisa, 0);
      expect(dealStatus.billableTotal.paisa, 160000000);

      // 1. Unreferenced payment received of Rs. 1,000,000 (deal_id == null)
      // Must NOT change the deal status per FN-04 and FN-05!
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: uuidService.generate(),
              operationId: uuidService.generate(),
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: accountId.value,
              partyId: Value(customerPartyId.value),
              dealId: const Value(null), // UNREFERENCED!
              amountPaisa: 100000000,
              paymentDate: '2026-10-27',
              createdAt: now,
            ),
          );

      dealStatus = await projections.getDealPaymentStatus(dealId);
      expect(dealStatus.status, DealPaymentStatus.unpaid); // STILL UNPAID!
      expect(dealStatus.totalPaid.paisa, 0);

      // 2. Explicitly linked receipt of Rs. 600,000 (deal_id == deal.id)
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: uuidService.generate(),
              operationId: uuidService.generate(),
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: accountId.value,
              partyId: Value(customerPartyId.value),
              dealId: Value(dealId.value), // LINKED!
              amountPaisa: 60000000,
              paymentDate: '2026-10-27',
              createdAt: now,
            ),
          );

      dealStatus = await projections.getDealPaymentStatus(dealId);
      expect(dealStatus.status, DealPaymentStatus.partial);
      expect(dealStatus.totalPaid.paisa, 60000000);
      expect(dealStatus.remainingBalance.paisa, 100000000);

      // 3. Additional explicitly linked receipt of Rs. 1,000,000 -> Reaches billable total -> Paid!
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: uuidService.generate(),
              operationId: uuidService.generate(),
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: accountId.value,
              partyId: Value(customerPartyId.value),
              dealId: Value(dealId.value), // LINKED!
              amountPaisa: 100000000,
              paymentDate: '2026-10-27',
              createdAt: now,
            ),
          );

      dealStatus = await projections.getDealPaymentStatus(dealId);
      expect(dealStatus.status, DealPaymentStatus.paid);
      expect(dealStatus.totalPaid.paisa, 160000000);
      expect(dealStatus.remainingBalance.paisa, 0);
    });

    test('reconciliation service verifies global trial balance and detects ledger discrepancies', () async {
      // 1. Balanced journal entry
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'VOUCHER',
        aggregateId: uuidService.generate(),
        eventType: 'TRANSFER',
        journalEntry: JournalEntryDraft(
          memo: 'Balanced transfer',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(15000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(15000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      var report = await reconciliation.reconcileAll();
      expect(report.isBalanced, isTrue);
      expect(report.variance.paisa, 0);
      expect(report.totalDebits.paisa, 1500000);
      expect(report.totalCredits.paisa, 1500000);
      expect(report.discrepancies, isEmpty);

      // 2. Artificially insert an unbalanced line directly into SQLite to test discrepancy detection
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: (await db.select(db.journalEntries).get()).first.id,
              accountType: 'asset',
              debitPaisa: const Value(50000), // Extra 500 Rs debit!
            ),
          );

      report = await reconciliation.reconcileAll();
      expect(report.isBalanced, isFalse);
      expect(report.variance.paisa, 50000);
      expect(report.discrepancies.length, greaterThanOrEqualTo(1));
      expect(report.discrepancies.first, contains('is unbalanced'));
    });
  });
}
