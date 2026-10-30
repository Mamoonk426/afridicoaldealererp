import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/rate_per_mt.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/opening_balances/models/opening_balance_models.dart';
import 'package:afridicoaldealererp/features/opening_balances/services/opening_balance_service.dart';

void main() {
  group('CT-054: Go-Live Opening-Balance Wizard Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PeriodManagementService periodService;
    late OpeningBalanceService openingBalanceService;
    late ProjectionsService projections;

    final cashAccountId = AccountId('11111111-1111-4111-8111-111111111111');
    final bankAccountId = AccountId('22222222-2222-4222-8222-222222222222');
    final customerPartyId = PartyId('33333333-3333-4333-8333-333333333333');
    final supplierPartyId = PartyId('44444444-4444-4444-8444-444444444444');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      periodService = PeriodManagementService(db);
      uow = UnitOfWork(
        db: db,
        uuidService: uuidService,
        periodService: periodService,
      );
      projections = ProjectionsService(db);
      openingBalanceService = OpeningBalanceService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        periodService: periodService,
        dealerId: 'dealer-1',
      );

      final now = DateTime(2026, 9, 30);

      // Seed bank accounts
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: cashAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Office Cash Drawer',
              createdAt: now,
            ),
          );

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Ops',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-99998888'),
              createdAt: now,
            ),
          );

      // Seed parties
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: 'dealer-1',
              name: 'Lucky Cement Industries',
              normalizedName: 'lucky cement industries',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mines Corp',
              normalizedName: 'balochistan mines corp',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('isGoLiveConfigured returns false initially, then true after wizard execution', () async {
      expect(await openingBalanceService.isGoLiveConfigured(), isFalse);
      expect(await openingBalanceService.getGoLiveDate(), isNull);

      final setup = OpeningBalanceSetup(
        goLiveDate: const BusinessDate(2026, 10, 1),
        accountBalances: [
          AccountOpeningBalanceDraft(
            accountId: cashAccountId,
            accountLabel: 'Office Cash Drawer',
            type: OwnedAccountType.cash,
            balance: PkrAmount.fromRupees(100000),
          ),
        ],
      );

      await openingBalanceService.postOpeningBalances(setup);

      expect(await openingBalanceService.isGoLiveConfigured(), isTrue);
      final liveDate = await openingBalanceService.getGoLiveDate();
      expect(liveDate, const BusinessDate(2026, 10, 1));
    });

    test('posts balanced opening journals for accounts, parties, and legacy inventory (CT-054 Acceptance)', () async {
      final setup = OpeningBalanceSetup(
        goLiveDate: const BusinessDate(2026, 10, 1),
        accountBalances: [
          AccountOpeningBalanceDraft(
            accountId: cashAccountId,
            accountLabel: 'Office Cash Drawer',
            type: OwnedAccountType.cash,
            balance: PkrAmount.fromRupees(250000), // Rs. 250,000 cash
          ),
          AccountOpeningBalanceDraft(
            accountId: bankAccountId,
            accountLabel: 'Meezan Bank Ops',
            type: OwnedAccountType.bank,
            balance: PkrAmount.fromRupees(750000), // Rs. 750,000 bank
          ),
        ],
        partyBalances: [
          PartyOpeningBalanceDraft(
            partyId: customerPartyId,
            partyName: 'Lucky Cement Industries',
            isSupplier: false,
            isCustomer: true,
            signedNetBalance: PkrAmount.fromRupees(
              500000,
            ), // Rs. 500,000 customer receivable (+)
          ),
          PartyOpeningBalanceDraft(
            partyId: supplierPartyId,
            partyName: 'Balochistan Mines Corp',
            isSupplier: true,
            isCustomer: false,
            signedNetBalance: PkrAmount.fromRupees(
              -300000,
            ), // Rs. 300,000 supplier payable (-)
          ),
        ],
        inventoryLots: [
          InventoryOpeningLotDraft.create(
            dealNumber: 'D-OPEN-001',
            supplierPartyId: supplierPartyId,
            mineName: 'Chamalang Mine A',
            weightMt: WeightMt.fromMt(40.0),
            ratePerMt: RatePerMt.fromRupees(25000), // Rs. 1,000,000 inventory
          ),
        ],
      );

      // Verify trial balance calculation before posting:
      // Total Assets = 250,000 (Cash) + 750,000 (Bank) + 500,000 (Receivable) + 1,000,000 (Inventory) = 2,500,000
      // Total Liabilities = 300,000 (Payable)
      // Net Opening Equity = 2,200,000
      expect(setup.totalAccountFunds, PkrAmount.fromRupees(1000000));
      expect(setup.totalReceivables, PkrAmount.fromRupees(500000));
      expect(setup.totalPayables, PkrAmount.fromRupees(300000));
      expect(setup.totalInventoryValuation, PkrAmount.fromRupees(1000000));
      expect(setup.totalAssets, PkrAmount.fromRupees(2500000));
      expect(setup.totalLiabilities, PkrAmount.fromRupees(300000));
      expect(setup.netOpeningEquity, PkrAmount.fromRupees(2200000));

      final summary = await openingBalanceService.postOpeningBalances(setup);

      expect(summary.accountsCount, 2);
      expect(summary.partiesCount, 2);
      expect(summary.inventoryLotsCount, 1);
      expect(summary.netOpeningEquity, PkrAmount.fromRupees(2200000));

      // 1. Verify Cash & Bank Account Balances in Projections
      final cashBal = await projections.getAccountBalance(cashAccountId);
      expect(cashBal.currentBalance, PkrAmount.fromRupees(250000));

      final bankBal = await projections.getAccountBalance(bankAccountId);
      expect(bankBal.currentBalance, PkrAmount.fromRupees(750000));

      // 2. Verify Signed Party Balances in Projections
      final customerBal = await projections.getPartyBalance(customerPartyId);
      expect(
        customerBal.signedNetBalance,
        PkrAmount.fromRupees(500000),
      ); // Positive = Receivable

      final supplierBal = await projections.getPartyBalance(supplierPartyId);
      expect(
        supplierBal.signedNetBalance,
        PkrAmount.fromRupees(-300000),
      ); // Negative = Payable

      // 3. Verify Virtual Inventory Lot in Projections
      final invPos = await projections.getVirtualInventoryPosition();
      expect(invPos.totalWeight.inMt, 40.0);
      expect(invPos.totalCostBasis, PkrAmount.fromRupees(1000000));
      expect(invPos.activeLotsCount, 1);

      // 4. Verify all posted journal entries have equal Debits and Credits
      final allEntries = await db.select(db.journalEntries).get();
      // 2 accounts + 2 parties + 1 inventory lot = 5 opening journal entries
      expect(allEntries, hasLength(5));

      for (final entry in allEntries) {
        expect(entry.accountingDate, '2026-10-01');
        final lines = await (db.select(
          db.journalLines,
        )..where((l) => l.entryId.equals(entry.id))).get();
        expect(lines, hasLength(2));
        final debit = lines.fold<int>(0, (sum, l) => sum + l.debitPaisa);
        final credit = lines.fold<int>(0, (sum, l) => sum + l.creditPaisa);
        expect(
          debit,
          credit,
          reason: 'Journal entry ${entry.id} must be balanced',
        );
      }
    });

    test('blocks routine business transactions dated prior to go_live_date (CT-054 Invariant)', () async {
      final setup = OpeningBalanceSetup(
        goLiveDate: const BusinessDate(2026, 10, 1),
        accountBalances: [
          AccountOpeningBalanceDraft(
            accountId: cashAccountId,
            accountLabel: 'Office Cash Drawer',
            type: OwnedAccountType.cash,
            balance: PkrAmount.fromRupees(100000),
          ),
        ],
      );

      await openingBalanceService.postOpeningBalances(setup);

      // Attempt routine payment dated prior to go-live cutoff (2026-09-28)
      expect(
        () => uow.executeCommand<void>(
          operationId: uuidService.generateOperationId(),
          aggregateType: 'payment',
          aggregateId: 'pay-1',
          eventType:
              'PAYMENT_RECORDED', // Standard routine voucher, not OPENING
          accountingDate: const BusinessDate(2026, 9, 28), // Before 2026-10-01!
          payload: {},
          action: (_) async {},
        ),
        throwsA(isA<PreCutoffPostingException>()),
      );
    });

    test('re-running opening balance wizard after establishment is strictly prohibited (CT-054 Acceptance)', () async {
      final setup = OpeningBalanceSetup(
        goLiveDate: const BusinessDate(2026, 10, 1),
        accountBalances: [
          AccountOpeningBalanceDraft(
            accountId: cashAccountId,
            accountLabel: 'Office Cash Drawer',
            type: OwnedAccountType.cash,
            balance: PkrAmount.fromRupees(50000),
          ),
        ],
      );

      // First run succeeds
      await openingBalanceService.postOpeningBalances(setup);

      // Second attempt is rejected
      expect(
        () => openingBalanceService.postOpeningBalances(setup),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('already been established'),
          ),
        ),
      );
    });
  });
}
