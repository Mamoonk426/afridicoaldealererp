import 'package:drift/drift.dart' as drift show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/rate_per_mt.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_line_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/opening_balances/models/opening_balance_models.dart';
import 'package:afridicoaldealererp/features/opening_balances/services/opening_balance_service.dart';
import 'package:afridicoaldealererp/features/payments/models/internal_transfer_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/owner_drawing_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

/// Exhaustive financial invariant test suite (CT-089 / Requirements §3 / Architecture §6, §7).
///
/// Acceptance Requirement:
/// "Automated assertion debits=credits, cash/party changes exactly once."
///
/// Invariants Tested:
/// 1. GL Posting Matrix Rows (Rows 1–10: Purchase, Sale, COGS, Receipts, Payments, Expenses, Landed Cost, Transfers, Drawings, Openings).
/// 2. Double-entry equality: sum(debit_paisa) == sum(credit_paisa) verified across all journal entries and the entire ledger.
/// 3. Exactly-once balance mutation: Cash and party balances mutate exactly once per transaction; idempotency blocks second mutation.
/// 4. Reversal invariance: Linked reversals restore original balances with exact mirror postings; triggers block direct edits/deletes.
/// 5. Paisa integer precision: Zero floating-point rounding drift.
/// 6. Drawings equity isolation: Owner drawings reduce cash and equity, NEVER reducing operating profit or overhead expenses.
void main() {
  drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('CT-089: Finance Invariant Automated Assertions', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PeriodManagementService periodService;
    late ProjectionsService projections;
    late DealService dealService;
    late PaymentService paymentService;
    late ExpenseService expenseService;
    late OpeningBalanceService openingService;
    late FinancialReversalService reversalService;

    const dealerId = '11111111-1111-4111-8111-111111111111';
    final supplierPartyId = PartyId('22222222-2222-4222-8222-222222222222');
    final customerPartyId = PartyId('33333333-3333-4333-8333-333333333333');
    final bankAccountId = AccountId('44444444-4444-4444-8444-444444444444');
    final cashAccountId = AccountId('55555555-5555-4555-8555-555555555555');
    final truckId = TruckId('66666666-6666-4666-8666-666666666666');
    final driverId = DriverId('77777777-7777-4777-8777-777777777777');

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      periodService = PeriodManagementService(db);
      uow = UnitOfWork(
        db: db,
        uuidService: uuidService,
        periodService: periodService,
      );
      projections = ProjectionsService(db);
      dealService = DealService(
        database: db,
        uuidService: uuidService,
        unitOfWork: uow,
      );
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );
      expenseService = ExpenseService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );
      openingService = OpeningBalanceService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        periodService: periodService,
        dealerId: dealerId,
      );
      reversalService = FinancialReversalService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        periodService: periodService,
        today: () => const BusinessDate(2026, 10, 29),
      );

      // Seed Dealer Profile
      await db
          .into(db.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: dealerId,
              businessName: 'Afridi Coal Traders',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed Device
      await db
          .into(db.devices)
          .insert(
            DevicesCompanion.insert(
              id: '88888888-8888-4888-8888-888888888888',
              deviceUuid: '99999999-9999-4999-8999-999999999999',
              devicePrefix: 'DSK1',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed Supplier Party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: dealerId,
              name: 'Chamalang Mines Co',
              normalizedName: 'chamalang mines co',
              isSupplier: const drift.Value(true),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed Customer Party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: dealerId,
              name: 'Lucky Cement Plant',
              normalizedName: 'lucky cement plant',
              isCustomer: const drift.Value(true),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed Bank Account (Initial Capital: Rs. 10,000,000)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: dealerId,
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Quetta',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed Cash Account (Initial Capital: Rs. 2,000,000)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: cashAccountId.value,
              dealerId: dealerId,
              accountType: 'CASH',
              accountLabel: 'Cash in Hand Safe',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Fund accounts with initial capital entries
      final fundJeId = uuidService.generate();
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: fundJeId,
              operationId: 'op_initial_capital',
              accountingDate: '2026-01-01',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: fundJeId,
              accountId: drift.Value(bankAccountId.value),
              accountType: 'asset',
              debitPaisa: const drift.Value(1000000000), // Rs. 10,000,000
              creditPaisa: const drift.Value(0),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: fundJeId,
              accountId: drift.Value(cashAccountId.value),
              accountType: 'asset',
              debitPaisa: const drift.Value(200000000), // Rs. 2,000,000
              creditPaisa: const drift.Value(0),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: fundJeId,
              accountType: 'equity',
              debitPaisa: const drift.Value(0),
              creditPaisa: const drift.Value(
                1200000000,
              ), // Rs. 12,000,000 Capital
            ),
          );

      // Seed Logistics
      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: truckId.value,
              plateNumber: 'TK-7788',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: driverId.value,
              name: 'Khan Muhammad',
              phone: const drift.Value('03001234567'),
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    /// Automated assertion verifying that sum of debits strictly equals sum of credits across all lines in SQLite.
    Future<void> assertGlobalGeneralLedgerIsBalanced() async {
      final rows = await db
          .customSelect(
            'SELECT COALESCE(SUM(debit_paisa), 0) AS total_debits, '
            '       COALESCE(SUM(credit_paisa), 0) AS total_credits '
            'FROM journal_lines;',
          )
          .getSingle();

      final debits = rows.read<int>('total_debits');
      final credits = rows.read<int>('total_credits');
      expect(
        debits,
        equals(credits),
        reason:
            'Double-entry invariant violated: debits ($debits) != credits ($credits)',
      );
    }

    test('Matrix Row 1: Confirmed purchase debits Virtual Inventory, credits Supplier Payable, and mutates party balance exactly once', () async {
      final initialSupplierBal = await projections.getPartyBalance(
        supplierPartyId,
      );
      final initialBankBal = await projections.getAccountBalance(bankAccountId);

      // 1. Create deal & record draft purchase
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK1',
        localSequence: 1,
        dealNumber: 'D-DSK1-000001',
      );

      final weightMt = WeightMt.fromMt(40.0);
      final ratePerMt = RatePerMt.fromRupees(
        35000,
      ); // Rs. 35,000 / MT -> Rs. 1,400,000
      final expectedPurchasePaisa = (40.0 * 35000 * 100).toInt();

      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 10, 20),
        purchasedWeight: weightMt,
        ratePaisaPerMt: ratePerMt.paisaPerMt,
        mineName: 'Duki Pit 3',
        isDraft: true,
      );

      // Verify zero financial movement while draft
      expect(
        await projections.getPartyBalance(supplierPartyId),
        equals(initialSupplierBal),
      );

      // 2. Confirm purchase
      final opId = uuidService.generateOperationId();
      await dealService.confirmPurchasePosting(
        dealId: deal.id,
        operationId: opId,
      );

      // 3. Automated Assertion: Global General Ledger Balanced
      await assertGlobalGeneralLedgerIsBalanced();

      // 4. Automated Assertion: Cash unchanged, Supplier balance decreased exactly once
      final postSupplierBal = await projections.getPartyBalance(
        supplierPartyId,
      );
      final postBankBal = await projections.getAccountBalance(bankAccountId);

      // Cash changed 0 times
      expect(postBankBal.currentBalance, equals(initialBankBal.currentBalance));

      // Supplier payable increased by Rs. 1,400,000 (signed balance: -Rs. 1,400,000)
      expect(
        postSupplierBal.signedNetBalance.paisa,
        equals(
          initialSupplierBal.signedNetBalance.paisa - expectedPurchasePaisa,
        ),
      );

      // 5. Automated Assertion: Idempotency (retry mutates zero additional times)
      expect(
        () => dealService.confirmPurchasePosting(
          dealId: deal.id,
          operationId: opId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );
      expect(
        (await projections.getPartyBalance(supplierPartyId)).signedNetBalance,
        equals(postSupplierBal.signedNetBalance),
      );
    });

    test('Matrix Row 2 & 3: Finalized sale debits Customer Receivable, credits Revenue, releases Virtual Inventory to COGS, and mutates party exactly once', () async {
      // 1. Setup confirmed purchase first
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK1',
        localSequence: 2,
        dealNumber: 'D-DSK1-000002',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 10, 20),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000, // Cost = Rs. 1,400,000
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      final initialCustomerBal = await projections.getPartyBalance(
        customerPartyId,
      );
      final initialInventory = await projections.getVirtualInventoryPosition();

      // 2. Finalize Sale: 40 MT @ Rs. 42,000 / MT = Rs. 1,680,000
      final saleOpId = uuidService.generateOperationId();
      const saleRatePerMt = 4200000;
      final expectedSalePaisa = (40.0 * 42000 * 100).toInt();

      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 22),
        soldWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: saleRatePerMt,
        operationId: saleOpId,
      );

      // 3. Automated Assertion: Global General Ledger Balanced
      await assertGlobalGeneralLedgerIsBalanced();

      // 4. Automated Assertion: Customer signed net balance increased exactly once (+Rs. 1,680,000)
      final postCustomerBal = await projections.getPartyBalance(
        customerPartyId,
      );
      expect(
        postCustomerBal.signedNetBalance.paisa,
        equals(initialCustomerBal.signedNetBalance.paisa + expectedSalePaisa),
      );

      // 5. Automated Assertion: Virtual Inventory released to COGS
      final postInventory = await projections.getVirtualInventoryPosition();
      expect(
        postInventory.totalWeight.inMt,
        equals(initialInventory.totalWeight.inMt - 40.0),
      );
      expect(
        postInventory.activeLotsCount,
        equals(initialInventory.activeLotsCount - 1),
      );

      // Operating Profit: Revenue (1,680,000) - COGS (1,400,000) = Rs. 280,000
      final pnl = await projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      expect(pnl.totalRevenue.paisa, equals(expectedSalePaisa));
      expect(pnl.totalCogs.paisa, equals(140000000));
      expect(pnl.netOperatingProfit.paisa, equals(28000000));
    });

    test('Matrix Row 4: Payment received debits Bank, credits Customer Receivable, and mutates cash/party exactly once', () async {
      // 1. Establish initial customer receivable of Rs. 1,000,000
      final customerJeId = uuidService.generate();
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: customerJeId,
              operationId: 'op_setup_cust_receivable',
              accountingDate: '2026-10-20',
              createdAt: DateTime.utc(2026, 10, 20),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: customerJeId,
              partyId: drift.Value(customerPartyId.value),
              accountType: 'asset',
              debitPaisa: const drift.Value(
                100000000,
              ), // Rs. 1,000,000 Receivable
              creditPaisa: const drift.Value(0),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: customerJeId,
              accountType: 'revenue',
              debitPaisa: const drift.Value(0),
              creditPaisa: const drift.Value(100000000),
            ),
          );

      final preCustomerBal = await projections.getPartyBalance(customerPartyId);
      final preBankBal = await projections.getAccountBalance(bankAccountId);
      expect(preCustomerBal.signedNetBalance.paisa, equals(100000000));

      // 2. Receive Payment of Rs. 400,000 into Meezan Bank
      final receiptAmount = PkrAmount.fromRupees(400000);
      final opId = uuidService.generateOperationId();

      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          partyId: customerPartyId,
          accountId: bankAccountId,
          amount: receiptAmount,
          paymentDate: const BusinessDate(2026, 10, 25),
        ),
        operationId: opId,
      );

      // 3. Automated Assertion: Global General Ledger Balanced
      await assertGlobalGeneralLedgerIsBalanced();

      // 4. Automated Assertion: Bank increased exactly once, Customer balance decreased exactly once
      final postBankBal = await projections.getAccountBalance(bankAccountId);
      final postCustomerBal = await projections.getPartyBalance(
        customerPartyId,
      );

      expect(
        postBankBal.currentBalance.paisa,
        equals(preBankBal.currentBalance.paisa + receiptAmount.paisa),
      );
      expect(
        postCustomerBal.signedNetBalance.paisa,
        equals(preCustomerBal.signedNetBalance.paisa - receiptAmount.paisa),
      );

      // 5. Automated Assertion: Idempotency (duplicate operationId mutates zero times)
      expect(
        () => paymentService.postReceivePaymentVoucher(
          draft: ReceivePaymentDraft(
            partyId: customerPartyId,
            accountId: bankAccountId,
            amount: receiptAmount,
            paymentDate: const BusinessDate(2026, 10, 25),
          ),
          operationId: opId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );
      expect(
        (await projections.getAccountBalance(bankAccountId)).currentBalance,
        equals(postBankBal.currentBalance),
      );
      expect(
        (await projections.getPartyBalance(customerPartyId)).signedNetBalance,
        equals(postCustomerBal.signedNetBalance),
      );
    });

    test('Matrix Row 5: Payment made debits Supplier Payable, credits Bank, and mutates cash/party exactly once', () async {
      // 1. Establish initial supplier payable of Rs. 800,000
      final suppJeId = uuidService.generate();
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: suppJeId,
              operationId: 'op_setup_supp_payable',
              accountingDate: '2026-10-20',
              createdAt: DateTime.utc(2026, 10, 20),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: suppJeId,
              accountType: 'asset',
              debitPaisa: const drift.Value(80000000),
              creditPaisa: const drift.Value(0),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: suppJeId,
              partyId: drift.Value(supplierPartyId.value),
              accountType: 'liability',
              debitPaisa: const drift.Value(0),
              creditPaisa: const drift.Value(80000000), // Rs. 800,000 Payable
            ),
          );

      final preSuppBal = await projections.getPartyBalance(supplierPartyId);
      final preBankBal = await projections.getAccountBalance(bankAccountId);
      expect(preSuppBal.signedNetBalance.paisa, equals(-80000000));

      // 2. Make Payment of Rs. 500,000 from Bank to Supplier
      final payAmount = PkrAmount.fromRupees(500000);
      final opId = uuidService.generateOperationId();

      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          partyId: supplierPartyId,
          accountId: bankAccountId,
          amount: payAmount,
          paymentDate: const BusinessDate(2026, 10, 25),
        ),
        operationId: opId,
      );

      // 3. Automated Assertion: Global General Ledger Balanced
      await assertGlobalGeneralLedgerIsBalanced();

      // 4. Automated Assertion: Bank decreased exactly once, Supplier payable reduced exactly once (+500,000)
      final postBankBal = await projections.getAccountBalance(bankAccountId);
      final postSuppBal = await projections.getPartyBalance(supplierPartyId);

      expect(
        postBankBal.currentBalance.paisa,
        equals(preBankBal.currentBalance.paisa - payAmount.paisa),
      );
      expect(
        postSuppBal.signedNetBalance.paisa,
        equals(preSuppBal.signedNetBalance.paisa + payAmount.paisa),
      );
      expect(
        postSuppBal.signedNetBalance.paisa,
        equals(-30000000),
      ); // Rs. -300,000 remaining
    });

    test('Matrix Row 6: General operating expense debits Expense, credits Cash/Bank, and mutates cash exactly once while party changes zero', () async {
      final preCashBal = await projections.getAccountBalance(cashAccountId);
      final preSuppBal = await projections.getPartyBalance(supplierPartyId);
      final preCustBal = await projections.getPartyBalance(customerPartyId);

      final expenseAmount = PkrAmount.fromRupees(45000);
      final opId = uuidService.generateOperationId();

      await expenseService.postGeneralExpenseVoucher(
        draft: ExpenseVoucherDraft(
          accountId: cashAccountId,
          expenseDate: const BusinessDate(2026, 10, 26),
          description: 'Office internet and generator diesel',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.generalOverhead,
              amount: expenseAmount,
              notes: 'Monthly billing',
            ),
          ],
        ),
        operationId: opId,
      );

      // Automated Assertions:
      await assertGlobalGeneralLedgerIsBalanced();

      final postCashBal = await projections.getAccountBalance(cashAccountId);
      expect(
        postCashBal.currentBalance.paisa,
        equals(preCashBal.currentBalance.paisa - expenseAmount.paisa),
      );

      // Party balances strictly unaffected (0 change)
      expect(
        await projections.getPartyBalance(supplierPartyId),
        equals(preSuppBal),
      );
      expect(
        await projections.getPartyBalance(customerPartyId),
        equals(preCustBal),
      );
    });

    test('Matrix Row 7: Direct landed cost on unsold coal capitalizes to Virtual Inventory and reduces Cash without party movement', () async {
      // 1. Setup deal with confirmed purchase of 40 MT
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK1',
        localSequence: 3,
        dealNumber: 'D-DSK1-000003',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 10, 20),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000, // Base Cost = Rs. 1,400,000
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      final preCashBal = await projections.getAccountBalance(cashAccountId);

      // 2. Pay Freight Landed Cost: Rs. 120,000
      final freightAmount = PkrAmount.fromRupees(120000);
      final opId = uuidService.generateOperationId();

      await expenseService.postDirectExpenseVoucher(
        dealId: deal.id,
        draft: ExpenseVoucherDraft(
          accountId: cashAccountId,
          expenseDate: const BusinessDate(2026, 10, 21),
          description: 'Transport freight from Duki to Quetta',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.freight,
              amount: freightAmount,
              dealId: deal.id,
            ),
          ],
        ),
        operationId: opId,
      );

      // Automated Assertions:
      await assertGlobalGeneralLedgerIsBalanced();

      // Cash reduced exactly once
      final postCashBal = await projections.getAccountBalance(cashAccountId);
      expect(
        postCashBal.currentBalance.paisa,
        equals(preCashBal.currentBalance.paisa - freightAmount.paisa),
      );

      // Deal landed cost tracks direct capitalized expense (purchase + freight)
      final dealProfitability = await projections.getDealProfitability(deal.id);
      expect(
        dealProfitability.directExpenses.paisa,
        equals(freightAmount.paisa),
      );
      expect(
        dealProfitability.totalLandedCogs.paisa,
        equals(dealProfitability.purchaseCost.paisa + freightAmount.paisa),
      );
    });

    test('Matrix Row 8: Internal transfer debits destination, credits source, preserves total liquid funds, and mutates party zero times', () async {
      final preBankBal = await projections.getAccountBalance(bankAccountId);
      final preCashBal = await projections.getAccountBalance(cashAccountId);
      final preTotalLiquid =
          preBankBal.currentBalance.paisa + preCashBal.currentBalance.paisa;

      final transferAmount = PkrAmount.fromRupees(250000);
      final opId = uuidService.generateOperationId();

      // Transfer from Bank to Cash
      await paymentService.postInternalTransferVoucher(
        draft: InternalTransferDraft(
          sourceAccountId: bankAccountId,
          destinationAccountId: cashAccountId,
          amount: transferAmount,
          transferDate: const BusinessDate(2026, 10, 27),
          notes: 'Atm withdrawal for cash safe',
        ),
        operationId: opId,
      );

      // Automated Assertions:
      await assertGlobalGeneralLedgerIsBalanced();

      final postBankBal = await projections.getAccountBalance(bankAccountId);
      final postCashBal = await projections.getAccountBalance(cashAccountId);

      expect(
        postBankBal.currentBalance.paisa,
        equals(preBankBal.currentBalance.paisa - transferAmount.paisa),
      );
      expect(
        postCashBal.currentBalance.paisa,
        equals(preCashBal.currentBalance.paisa + transferAmount.paisa),
      );

      // Consolidated liquid funds completely unchanged (0 net delta)
      expect(
        postBankBal.currentBalance.paisa + postCashBal.currentBalance.paisa,
        equals(preTotalLiquid),
      );
    });

    test('Matrix Row 9: Owner personal withdrawal (Drawings) reduces Cash/Bank and Equity, NEVER altering operating profit or party ledgers (FN-11)', () async {
      final preBankBal = await projections.getAccountBalance(bankAccountId);
      final preSuppBal = await projections.getPartyBalance(supplierPartyId);
      final preCustBal = await projections.getPartyBalance(customerPartyId);

      final drawingAmount = PkrAmount.fromRupees(150000);
      final opId = uuidService.generateOperationId();

      await paymentService.postOwnerDrawingVoucher(
        draft: OwnerDrawingDraft(
          accountId: bankAccountId,
          amount: drawingAmount,
          drawingDate: const BusinessDate(2026, 10, 28),
          notes: 'Personal home utility expense',
        ),
        operationId: opId,
      );

      // Automated Assertions:
      await assertGlobalGeneralLedgerIsBalanced();

      // Bank reduced exactly once
      final postBankBal = await projections.getAccountBalance(bankAccountId);
      expect(
        postBankBal.currentBalance.paisa,
        equals(preBankBal.currentBalance.paisa - drawingAmount.paisa),
      );

      // Party ledgers strictly unaffected
      expect(
        await projections.getPartyBalance(supplierPartyId),
        equals(preSuppBal),
      );
      expect(
        await projections.getPartyBalance(customerPartyId),
        equals(preCustBal),
      );

      // HARD INVARIANT: Operating Net Profit is NOT reduced by owner personal drawings!
      final pnl = await projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      expect(pnl.generalOperatingExpenses.paisa, equals(0));
      expect(pnl.netOperatingProfit.paisa, equals(0));
      expect(pnl.ownerDrawings.paisa, equals(drawingAmount.paisa));
    });

    test('Matrix Row 10: Opening balances migration creates balanced journals with opening equity clearing', () async {
      final newPartyId = PartyId('99999999-9999-4999-8999-999999999999');
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: newPartyId.value,
              dealerId: dealerId,
              name: 'Historical Partner Co',
              normalizedName: 'historical partner co',
              isCustomer: const drift.Value(true),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      final openingReceivable = PkrAmount.fromRupees(350000);
      final setup = OpeningBalanceSetup(
        goLiveDate: const BusinessDate(2026, 1, 1),
        partyBalances: [
          PartyOpeningBalanceDraft(
            partyId: newPartyId,
            partyName: 'Historical Partner Co',
            isSupplier: false,
            isCustomer: true,
            signedNetBalance: openingReceivable,
          ),
        ],
      );
      await openingService.postOpeningBalances(setup);

      // Automated Assertions:
      await assertGlobalGeneralLedgerIsBalanced();

      final partyBal = await projections.getPartyBalance(newPartyId);
      expect(partyBal.signedNetBalance, equals(openingReceivable));
    });

    test('Paisa Integer Precision & Half-Up Rounding Invariant (DL-09): zero fractional paisa drift across all multiplications', () async {
      // 43.345 MT @ Rs. 37,250.50 / MT
      // Mathematical exact: 43.345 * 37250.50 = 1,614,622.9225 PKR
      // Half-up rounding to paisa (2 decimals): 1,614,622.92 PKR = 161,462,292 paisas
      final weightMt = WeightMt.fromMt(43.345);
      final ratePerMt = RatePerMt.fromRupees(37250.50);

      final calculatedAmount = ratePerMt.calculateTotal(weightMt);

      expect(calculatedAmount.paisa, equals(161462292));
      expect(calculatedAmount.inRupees, equals(1614622.92));
    });

    test('Reversal Invariance Matrix: linked reversals produce exact mirror journals, cancel balance deltas, and SQLite triggers block direct edits (FN-14 / CT-056)', () async {
      final initialBankBal = await projections.getAccountBalance(bankAccountId);
      final initialSuppBal = await projections.getPartyBalance(supplierPartyId);

      // 1. Post a payment voucher of Rs. 300,000 to supplier
      final payAmount = PkrAmount.fromRupees(300000);
      final originalOpId = uuidService.generateOperationId();

      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          partyId: supplierPartyId,
          accountId: bankAccountId,
          amount: payAmount,
          paymentDate: const BusinessDate(2026, 10, 20),
        ),
        operationId: originalOpId,
      );

      // Verify mid-state
      final midBankBal = await projections.getAccountBalance(bankAccountId);
      final midSuppBal = await projections.getPartyBalance(supplierPartyId);
      expect(
        midBankBal.currentBalance.paisa,
        equals(initialBankBal.currentBalance.paisa - payAmount.paisa),
      );
      expect(
        midSuppBal.signedNetBalance.paisa,
        equals(initialSuppBal.signedNetBalance.paisa + payAmount.paisa),
      );

      // Find original journal entry
      final originalJe =
          await (db.select(db.journalEntries)..where(
                (t) => t.operationId.equals(originalOpId.value.toLowerCase()),
              ))
              .getSingle();

      // 2. Post Linked Reversal
      final reversalResult = await reversalService.reverseAndReissue(
        FinancialReversalRequest(
          originalEntryId: JournalEntryId(originalJe.id),
          reason: 'Cheque returned by bank insufficient drawer funds',
        ),
      );

      // 3. Automated Assertion: Global General Ledger Balanced
      await assertGlobalGeneralLedgerIsBalanced();

      // 4. Automated Assertion: Reversal restored original balances exactly (delta cancelled exactly once)
      final finalBankBal = await projections.getAccountBalance(bankAccountId);
      final finalSuppBal = await projections.getPartyBalance(supplierPartyId);
      expect(
        finalBankBal.currentBalance,
        equals(initialBankBal.currentBalance),
      );
      expect(
        finalSuppBal.signedNetBalance,
        equals(initialSuppBal.signedNetBalance),
      );

      // 5. Automated Assertion: Reversal is linked to original entry ID
      final reversalJe =
          await (db.select(db.journalEntries)..where(
                (t) => t.id.equals(reversalResult.reversalEntryId.value),
              ))
              .getSingle();
      expect(reversalJe.reversalOfEntryId, equals(originalJe.id));

      // 6. Automated Assertion: Reversing an already-reversed voucher is strictly rejected
      expect(
        () => reversalService.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: JournalEntryId(originalJe.id),
            reason: 'Duplicate reversal attempt',
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );

      // 7. Automated Assertion: SQLite Delete-Prevention Triggers block direct deletion on posted journals
      expect(
        () => db.customStatement('DELETE FROM journal_entries WHERE id = ?;', [
          originalJe.id,
        ]),
        throwsA(anything),
      );
      expect(
        () => db.customStatement(
          'DELETE FROM journal_lines WHERE entry_id = ?;',
          [originalJe.id],
        ),
        throwsA(anything),
      );
    });
  });
}
