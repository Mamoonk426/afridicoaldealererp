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
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/opening_balances/models/opening_balance_models.dart';
import 'package:afridicoaldealererp/features/opening_balances/services/opening_balance_service.dart';

void main() {
  group('CT-055: Opening-Balance Adjustment Voucher Unit Tests', () {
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
              accountLabel: 'Meezan Bank Operations',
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

      // Post initial go-live setup on 2026-10-01 (CT-054)
      final setup = OpeningBalanceSetup(
        goLiveDate: const BusinessDate(2026, 10, 1),
        accountBalances: [
          AccountOpeningBalanceDraft(
            accountId: cashAccountId,
            accountLabel: 'Office Cash Drawer',
            type: OwnedAccountType.cash,
            balance: PkrAmount.fromRupees(100000), // Rs. 100,000
          ),
          AccountOpeningBalanceDraft(
            accountId: bankAccountId,
            accountLabel: 'Meezan Bank Operations',
            type: OwnedAccountType.bank,
            balance: PkrAmount.fromRupees(500000), // Rs. 500,000
          ),
        ],
        partyBalances: [
          PartyOpeningBalanceDraft(
            partyId: customerPartyId,
            partyName: 'Lucky Cement Industries',
            isSupplier: false,
            isCustomer: true,
            signedNetBalance: PkrAmount.fromRupees(
              400000,
            ), // Rs. 400,000 customer receivable (+)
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
      );

      await openingBalanceService.postOpeningBalances(setup);
    });

    tearDown(() async {
      await db.close();
    });

    test('party receivable upward adjustment posts delta journal without modifying original opening entry (CT-055 Acceptance)', () async {
      // Customer audited statements show opening receivable was actually Rs. 500,000 (+100,000 correction)
      final draft = OpeningBalanceAdjustmentDraft(
        targetType: OpeningAdjustmentTargetType.party,
        partyId: customerPartyId,
        targetLabel: 'Lucky Cement Industries',
        currentBalance: PkrAmount.fromRupees(400000),
        adjustedBalance: PkrAmount.fromRupees(500000),
        adjustmentDate: const BusinessDate(2026, 10, 5),
        reason: 'Audit invoice #LC-99 confirmed higher opening balance',
        actor: 'dealer-1',
        deviceId: 'DSK-01',
      );

      expect(draft.difference, PkrAmount.fromRupees(100000));

      final adjustment = await openingBalanceService.postOpeningAdjustment(
        draft: draft,
      );

      expect(adjustment.id, isNotEmpty);
      expect(adjustment.difference, PkrAmount.fromRupees(100000));

      // 1. Acceptance: Original opening journal entries remain completely unchanged
      final allJournals = await db.select(db.journalEntries).get();
      // 2 accounts + 2 parties initial = 4 journals; plus 1 adjustment journal = 5 journals
      expect(allJournals, hasLength(5));

      final originalCustomerJournal = allJournals.firstWhere(
        (j) => j.memo?.contains('Opening balance: Lucky Cement') ?? false,
      );
      expect(originalCustomerJournal.accountingDate, '2026-10-01');

      // 2. Acceptance: Corrected signed balance is traceable and reflects new total (Rs. 500,000)
      final partyBal = await projections.getPartyBalance(customerPartyId);
      expect(partyBal.signedNetBalance, PkrAmount.fromRupees(500000));

      // 3. Traceability in detailed party ledger statement
      final ledger = await projections.getPartyLedgerStatement(customerPartyId);
      expect(ledger.entries, hasLength(2));
      expect(
        ledger.entries[0].entryMemo,
        contains('Opening balance: Lucky Cement'),
      );
      expect(
        ledger.entries[0].runningSignedBalance,
        PkrAmount.fromRupees(400000),
      );
      expect(ledger.entries[1].entryMemo, contains('Audit invoice #LC-99'));
      expect(
        ledger.entries[1].runningSignedBalance,
        PkrAmount.fromRupees(500000),
      );
    });

    test(
      'supplier payable downward adjustment posts delta journal accurately',
      () async {
        // Supplier statement reconciliation shows dealer owed Rs. 350,000 instead of Rs. 300,000 (-50,000 correction)
        final draft = OpeningBalanceAdjustmentDraft(
          targetType: OpeningAdjustmentTargetType.party,
          partyId: supplierPartyId,
          targetLabel: 'Balochistan Mines Corp',
          currentBalance: PkrAmount.fromRupees(-300000),
          adjustedBalance: PkrAmount.fromRupees(-350000),
          adjustmentDate: const BusinessDate(2026, 10, 6),
          reason: 'Reconciliation with mine statement',
        );

        expect(draft.difference, PkrAmount.fromRupees(-50000));

        await openingBalanceService.postOpeningAdjustment(draft: draft);

        final partyBal = await projections.getPartyBalance(supplierPartyId);
        expect(partyBal.signedNetBalance, PkrAmount.fromRupees(-350000));
      },
    );

    test(
      'bank account funds adjustment posts delta and updates account balance',
      () async {
        // Bank statement shows Rs. 525,000 instead of Rs. 500,000 (+25,000 correction)
        final draft = OpeningBalanceAdjustmentDraft(
          targetType: OpeningAdjustmentTargetType.account,
          accountId: bankAccountId,
          targetLabel: 'Meezan Bank Operations',
          currentBalance: PkrAmount.fromRupees(500000),
          adjustedBalance: PkrAmount.fromRupees(525000),
          adjustmentDate: const BusinessDate(2026, 10, 7),
          reason: 'Bank clearance of late deposit',
        );

        await openingBalanceService.postOpeningAdjustment(draft: draft);

        final bal = await projections.getAccountBalance(bankAccountId);
        expect(bal.currentBalance, PkrAmount.fromRupees(525000));
      },
    );

    test('validates mandatory reason and non-zero difference', () async {
      // Empty reason
      final noReasonDraft = OpeningBalanceAdjustmentDraft(
        targetType: OpeningAdjustmentTargetType.party,
        partyId: customerPartyId,
        targetLabel: 'Lucky Cement',
        currentBalance: PkrAmount.fromRupees(400000),
        adjustedBalance: PkrAmount.fromRupees(450000),
        adjustmentDate: const BusinessDate(2026, 10, 5),
        reason: '   ',
      );
      expect(
        () => openingBalanceService.postOpeningAdjustment(draft: noReasonDraft),
        throwsA(isA<ArgumentError>()),
      );

      // Zero difference
      final zeroDiffDraft = OpeningBalanceAdjustmentDraft(
        targetType: OpeningAdjustmentTargetType.party,
        partyId: customerPartyId,
        targetLabel: 'Lucky Cement',
        currentBalance: PkrAmount.fromRupees(400000),
        adjustedBalance: PkrAmount.fromRupees(400000),
        adjustmentDate: const BusinessDate(2026, 10, 5),
        reason: 'No change',
      );
      expect(
        () => openingBalanceService.postOpeningAdjustment(draft: zeroDiffDraft),
        throwsA(isA<ArgumentError>()),
      );
    });

    test(
      'enforces closed-period lock for adjustments (CT-055 Period Policy)',
      () async {
        // Create and close period 2026-10
        await periodService.getOrCreatePeriodForDate(
          const BusinessDate(2026, 10, 15),
        );
        await periodService.closePeriod('2026-10', closedBy: 'auditor-1');

        final draft = OpeningBalanceAdjustmentDraft(
          targetType: OpeningAdjustmentTargetType.party,
          partyId: customerPartyId,
          targetLabel: 'Lucky Cement',
          currentBalance: PkrAmount.fromRupees(400000),
          adjustedBalance: PkrAmount.fromRupees(450000),
          adjustmentDate: const BusinessDate(
            2026,
            10,
            15,
          ), // In closed month 2026-10!
          reason: 'Attempted backdated adjustment',
        );

        // Attempting to post in closed period is rejected
        expect(
          () => openingBalanceService.postOpeningAdjustment(draft: draft),
          throwsA(isA<LockedPeriodFailure>()),
        );

        // Posting in current open period (e.g. 2026-11) succeeds
        final openPeriodDraft = OpeningBalanceAdjustmentDraft(
          targetType: OpeningAdjustmentTargetType.party,
          partyId: customerPartyId,
          targetLabel: 'Lucky Cement',
          currentBalance: PkrAmount.fromRupees(400000),
          adjustedBalance: PkrAmount.fromRupees(450000),
          adjustmentDate: const BusinessDate(2026, 11, 2), // Open period!
          reason: 'Current period correction of opening balance',
        );

        final adj = await openingBalanceService.postOpeningAdjustment(
          draft: openPeriodDraft,
        );
        expect(adj.adjustmentDate, const BusinessDate(2026, 11, 2));
      },
    );
  });
}
