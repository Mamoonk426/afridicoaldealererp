import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  group('CT-049: Bounced Cheque Reversal & Financial Workflow', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PeriodManagementService periodService;
    late FinancialReversalService reversalService;
    late PaymentService paymentService;
    late ProjectionsService projections;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final partyId = PartyId('22222222-2222-4222-8222-222222222222');
    final dealId = DealId('33333333-3333-4333-8333-333333333333');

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

      reversalService = FinancialReversalService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        periodService: periodService,
        today: () => const BusinessDate(2026, 10, 28),
      );

      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );

      final now = DateTime(2026, 10, 1);

      // Seed bank account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank - Main Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              createdAt: now,
            ),
          );

      // Seed customer party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-1',
              name: 'Fauji Fertilizer Company',
              normalizedName: 'fauji fertilizer company',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed completed deal
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: DealStatus.completed.name,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed initial sale invoice to establish customer receivable: 500,000 PKR
      // Dr. Customer (Receivable +500,000)
      // Cr. Sales Revenue (Revenue +500,000)
      final saleOpId = uuidService.generateOperationId();
      await uow.executeCommand<void>(
        operationId: saleOpId,
        aggregateType: 'deal',
        aggregateId: dealId.value,
        eventType: 'SALE_FINALIZED',
        accountingDate: const BusinessDate(2026, 10, 5),
        journalEntry: JournalEntryDraft(
          memo: 'Sale Finalized for Deal D-DSK-000001',
          lines: [
            JournalLineDraft.debit(
              partyId: partyId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(500000),
              memo: 'Receivable for Coal Deal D-DSK-000001',
            ),
            JournalLineDraft.credit(
              accountType: AccountType.revenue,
              amount: PkrAmount.fromRupees(500000),
              memo: 'Coal Sales Revenue',
            ),
          ],
        ),
        payload: const {},
        action: (_) async {},
      );
    });

    tearDown(() => db.close());

    test('customer payment by cheque followed by bounce cleanly reverses both bank and party positions', () async {
      // 1. Initial verification: Customer owes 500,000 PKR, Bank is 0 PKR
      final initCustBal = await projections.getPartyBalance(partyId);
      expect(initCustBal.signedNetBalance, PkrAmount.fromRupees(500000));
      expect(initCustBal.isReceivable, isTrue);

      final initBankBal = await projections.getAccountBalance(accountId);
      expect(initBankBal.currentBalance, const PkrAmount.zero());

      // 2. Receive payment voucher with cheque details
      final paymentOpId = uuidService.generateOperationId();
      final draft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: partyId,
        dealId: dealId,
        amount: PkrAmount.fromRupees(500000),
        paymentDate: const BusinessDate(2026, 10, 10),
        notes: 'Received Cheque #CHQ-991288 drawn on HBL',
      );

      final voucher = await paymentService.postReceivePaymentVoucher(
        draft: draft,
        operationId: paymentOpId,
      );

      // 3. Verify positions after cheque receipt:
      // Customer balance should be 0 (fully settled)
      final postPayCustBal = await projections.getPartyBalance(partyId);
      expect(postPayCustBal.signedNetBalance, const PkrAmount.zero());
      expect(postPayCustBal.isSettled, isTrue);

      // Bank account should reflect +500,000 PKR
      final postPayBankBal = await projections.getAccountBalance(accountId);
      expect(postPayBankBal.currentBalance, PkrAmount.fromRupees(500000));

      // 4. Locate posted journal entry for the receipt
      final entry =
          (await (db.select(db.journalEntries)..where(
                    (e) =>
                        e.operationId.equals(paymentOpId.value.toLowerCase()),
                  ))
                  .get())
              .single;
      final originalEntryId = JournalEntryId(entry.id);

      // 5. Simulate Cheque Bounce: Reverse the journal entry using FinancialReversalService
      final reversalResult = await reversalService.reverseAndReissue(
        FinancialReversalRequest(
          originalEntryId: originalEntryId,
          reason: 'Cheque #CHQ-991288 returned unpaid / bounced due to insufficient funds',
        ),
      );

      expect(reversalResult.hasReplacement, isFalse);
      expect(reversalResult.isClosedPeriodAdjustment, isFalse);
      expect(reversalResult.postingDate, const BusinessDate(2026, 10, 10));

      // 6. Verify positions after bounce reversal:
      // Bank account should return to 0 PKR (funds withdrawn/cancelled)
      final postBounceBankBal = await projections.getAccountBalance(accountId);
      expect(postBounceBankBal.currentBalance, const PkrAmount.zero());

      // Customer receivable must be restored to 500,000 PKR (party still owes money)
      final postBounceCustBal = await projections.getPartyBalance(partyId);
      expect(postBounceCustBal.signedNetBalance, PkrAmount.fromRupees(500000));
      expect(postBounceCustBal.isReceivable, isTrue);

      // 7. Verify historical audit trail is preserved (no deletions or modifications)
      final allVouchers = await db.select(db.paymentVouchers).get();
      expect(allVouchers, hasLength(1));
      expect(allVouchers.first.id, voucher.id.value.toLowerCase());

      final allEntries = await db.select(db.journalEntries).get();
      // Total entries: 1 (Sale) + 1 (Receipt) + 1 (Reversal) = 3
      expect(allEntries, hasLength(3));

      final reversalEntry = allEntries.firstWhere(
        (e) => e.id == reversalResult.reversalEntryId.value,
      );
      expect(reversalEntry.reversalOfEntryId, originalEntryId.value);
      expect(
        reversalEntry.memo,
        contains('Cheque #CHQ-991288 returned unpaid / bounced'),
      );

      // Check reversal lines: inverse of receipt (Credit bank, Debit party)
      final reversalLines = await (db.select(
        db.journalLines,
      )..where((l) => l.entryId.equals(reversalEntry.id))).get();
      expect(reversalLines, hasLength(2));

      final bankLine = reversalLines.firstWhere(
        (l) => l.accountId == accountId.value.toLowerCase(),
      );
      expect(bankLine.creditPaisa, 50000000);
      expect(bankLine.debitPaisa, 0);

      final partyLine = reversalLines.firstWhere(
        (l) => l.partyId == partyId.value.toLowerCase(),
      );
      expect(partyLine.debitPaisa, 50000000);
      expect(partyLine.creditPaisa, 0);
    });

    test('reversing an already-reversed bounced cheque is rejected (INV-04 idempotency)', () async {
      final paymentOpId = uuidService.generateOperationId();
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: partyId,
          amount: PkrAmount.fromRupees(250000),
          paymentDate: const BusinessDate(2026, 10, 12),
          notes: 'Cheque #CHQ-112233',
        ),
        operationId: paymentOpId,
      );

      final entry =
          (await (db.select(db.journalEntries)..where(
                    (e) =>
                        e.operationId.equals(paymentOpId.value.toLowerCase()),
                  ))
                  .get())
              .single;
      final originalEntryId = JournalEntryId(entry.id);

      // First reversal succeeds
      await reversalService.reverseAndReissue(
        FinancialReversalRequest(
          originalEntryId: originalEntryId,
          reason: 'Cheque #CHQ-112233 bounced',
        ),
      );

      // Second attempt to reverse the same entry must fail
      expect(
        () => reversalService.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: originalEntryId,
            reason: 'Attempt duplicate reversal',
          ),
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('already has a linked reversal'),
          ),
        ),
      );
    });

    test('reversal of cheque received in a closed period posts in current open period (CT-049 / FN-05)', () async {
      // 1. Post cheque receipt in September 2026
      final paymentOpId = uuidService.generateOperationId();
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: partyId,
          amount: PkrAmount.fromRupees(300000),
          paymentDate: const BusinessDate(2026, 9, 20),
          notes: 'September Cheque #CHQ-SEP-001',
        ),
        operationId: paymentOpId,
      );

      // 2. Close September 2026 accounting period
      await periodService.getOrCreatePeriodForDate(
        const BusinessDate(2026, 9, 20),
      );
      await periodService.closePeriod('2026-09', closedBy: 'dealer-1');

      final entry =
          (await (db.select(db.journalEntries)..where(
                    (e) =>
                        e.operationId.equals(paymentOpId.value.toLowerCase()),
                  ))
                  .get())
              .single;
      final originalEntryId = JournalEntryId(entry.id);

      // 3. Attempting to backdate reversal into closed September period is strictly denied
      expect(
        () => reversalService.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: originalEntryId,
            reason: 'Cheque bounced late notice',
            postingDate: const BusinessDate(2026, 9, 25),
          ),
        ),
        throwsA(isA<LockedPeriodFailure>()),
      );

      // 4. Clean reversal posts in current open period (October 28, 2026)
      final result = await reversalService.reverseAndReissue(
        FinancialReversalRequest(
          originalEntryId: originalEntryId,
          reason: 'Cheque #CHQ-SEP-001 bounced in October clearings',
        ),
      );

      expect(result.isClosedPeriodAdjustment, isTrue);
      expect(result.postingDate, const BusinessDate(2026, 10, 28));

      // 5. Check resulting balances
      final postBankBal = await projections.getAccountBalance(accountId);
      expect(postBankBal.currentBalance, const PkrAmount.zero());

      final postCustBal = await projections.getPartyBalance(partyId);
      // Customer had initial 500k sale - 300k payment = 200k; after reversal, restores back to 500k
      expect(postCustBal.signedNetBalance, PkrAmount.fromRupees(500000));
    });
  });
}
