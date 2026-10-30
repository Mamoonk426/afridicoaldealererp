import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('CT-056: Financial reversal/reissue workflow', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PeriodManagementService periodService;
    late FinancialReversalService service;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      periodService = PeriodManagementService(db);
      uow = UnitOfWork(
        db: db,
        uuidService: uuidService,
        periodService: periodService,
      );
      service = FinancialReversalService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        periodService: periodService,
        today: () => const BusinessDate(2026, 11, 2),
      );
    });

    tearDown(() => db.close());

    Future<JournalEntryId> postOriginal({
      String memo = 'Original expense',
      OperationId? opId,
      BusinessDate date = const BusinessDate(2026, 10, 10),
    }) async {
      final op = opId ?? uuidService.generateOperationId();
      await uow.executeCommand<void>(
        operationId: op,
        aggregateType: 'expense',
        aggregateId: 'expense-1',
        eventType: 'EXPENSE_POSTED',
        accountingDate: date,
        journalEntry: JournalEntryDraft(
          memo: memo,
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.expense,
              amount: PkrAmount.fromRupees(1000),
              memo: 'Original expense leg',
            ),
            JournalLineDraft.credit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000),
              memo: 'Original cash leg',
            ),
          ],
        ),
        payload: const {},
        action: (_) async {},
      );
      final entry =
          (await (db.select(
                    db.journalEntries,
                  )..where((e) => e.operationId.equals(op.value.toLowerCase())))
                  .get())
              .single;
      return JournalEntryId(entry.id);
    }

    test(
      'pure reversal cancels transaction with inverse lines only (CT-056)',
      () async {
        final originalId = await postOriginal();

        final result = await service.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: originalId,
            reason: 'Duplicate voucher entered in error',
            // No replacement provided -> Pure Cancellation
          ),
        );

        expect(result.hasReplacement, isFalse);
        expect(result.isClosedPeriodAdjustment, isFalse);
        expect(result.postingDate, const BusinessDate(2026, 10, 10));

        final entries = await db.select(db.journalEntries).get();
        expect(entries, hasLength(2));

        final reversalEntry = entries.firstWhere(
          (e) => e.id == result.reversalEntryId.value,
        );
        expect(reversalEntry.reversalOfEntryId, originalId.value);
        expect(
          reversalEntry.memo,
          contains('Duplicate voucher entered in error'),
        );

        // Inverse lines: 2 lines total (Credit expense, Debit asset)
        final lines = await (db.select(
          db.journalLines,
        )..where((l) => l.entryId.equals(reversalEntry.id))).get();
        expect(lines, hasLength(2));

        final creditExpense = lines.firstWhere(
          (l) => l.accountType == 'expense',
        );
        expect(creditExpense.creditPaisa, 100000);
        expect(creditExpense.debitPaisa, 0);

        final debitAsset = lines.firstWhere((l) => l.accountType == 'asset');
        expect(debitAsset.debitPaisa, 100000);
        expect(debitAsset.creditPaisa, 0);
      },
    );

    test('reversal and reissue posts inverse and replacement legs linked to original', () async {
      final originalId = await postOriginal();

      final result = await service.reverseAndReissue(
        FinancialReversalRequest(
          originalEntryId: originalId,
          reason: 'Corrected expense classification',
          replacement: JournalEntryDraft(
            memo: 'Corrected expense',
            lines: [
              JournalLineDraft.debit(
                accountType: AccountType.asset,
                amount: PkrAmount.fromRupees(1000),
              ),
              JournalLineDraft.credit(
                accountType: AccountType.revenue,
                amount: PkrAmount.fromRupees(1000),
              ),
            ],
          ),
        ),
      );

      expect(result.hasReplacement, isTrue);

      final entries = await db.select(db.journalEntries).get();
      expect(entries, hasLength(2));
      final original = entries.firstWhere(
        (entry) => entry.id == originalId.value,
      );
      final correction = entries.firstWhere(
        (entry) => entry.id != originalId.value,
      );
      expect(original.memo, 'Original expense');
      expect(correction.reversalOfEntryId, original.id);
      expect(correction.accountingDate, '2026-10-10');
      expect(result.reversalEntryId.value, correction.id);

      final lines = await (db.select(
        db.journalLines,
      )..where((line) => line.entryId.equals(correction.id))).get();
      expect(lines, hasLength(4));
      expect(lines.fold<int>(0, (sum, line) => sum + line.debitPaisa), 200000);
      expect(lines.fold<int>(0, (sum, line) => sum + line.creditPaisa), 200000);
    });

    test('closed original period automatically posts correction in current open period (CT-056 Acceptance)', () async {
      final originalId = await postOriginal();
      await periodService.getOrCreatePeriodForDate(
        const BusinessDate(2026, 10, 15),
      );
      await periodService.closePeriod('2026-10', closedBy: 'auditor');

      final result = await service.reverseAndReissue(
        FinancialReversalRequest(
          originalEntryId: originalId,
          reason: 'Closed-period correction per policy',
        ),
      );

      expect(result.isClosedPeriodAdjustment, isTrue);
      expect(
        result.postingDate,
        const BusinessDate(2026, 11, 2),
      ); // Advanced to current open period

      // Original journal accounting date remains untouched in 2026-10-10
      final original = (await (db.select(
        db.journalEntries,
      )..where((e) => e.id.equals(originalId.value))).get()).single;
      expect(original.accountingDate, '2026-10-10');
    });

    test(
      'rejects attempt to post reversal into a closed accounting period',
      () async {
        final originalId = await postOriginal();
        await periodService.getOrCreatePeriodForDate(
          const BusinessDate(2026, 10, 15),
        );
        await periodService.closePeriod('2026-10', closedBy: 'auditor');

        // Attempt to explicitly backdate reversal into closed month 2026-10
        final request = FinancialReversalRequest(
          originalEntryId: originalId,
          reason: 'Illegal backdated attempt',
          postingDate: const BusinessDate(2026, 10, 15),
        );

        expect(
          () => service.reverseAndReissue(request),
          throwsA(isA<LockedPeriodFailure>()),
        );
      },
    );

    test(
      'rejects reversing an already-reversed entry or a reversal entry itself',
      () async {
        final originalId = await postOriginal();
        final request = FinancialReversalRequest(
          originalEntryId: originalId,
          reason: 'First valid reversal',
        );

        final result = await service.reverseAndReissue(request);

        // Attempting to reverse original again throws
        expect(
          () => service.reverseAndReissue(request),
          throwsA(isA<ValidationFailure>()),
        );

        // Attempting to reverse the reversal entry itself throws
        final reverseTheReversal = FinancialReversalRequest(
          originalEntryId: result.reversalEntryId,
          reason: 'Attempting to reverse reversal',
        );
        expect(
          () => service.reverseAndReissue(reverseTheReversal),
          throwsA(isA<ValidationFailure>()),
        );
      },
    );

    test(
      'getReversibleJournalEntries only returns active unreversed entries',
      () async {
        final id1 = await postOriginal(
          memo: 'Entry 1',
          date: const BusinessDate(2026, 10, 1),
        );
        final id2 = await postOriginal(
          memo: 'Entry 2',
          date: const BusinessDate(2026, 10, 2),
        );

        var reversible = await service.getReversibleJournalEntries();
        expect(reversible, hasLength(2));

        // Reverse entry 1
        await service.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: id1,
            reason: 'Reversing entry 1',
          ),
        );

        // Reversible list should now ONLY include entry 2 (not entry 1, and not the new reversal entry)
        reversible = await service.getReversibleJournalEntries();
        expect(reversible, hasLength(1));
        expect(reversible.single.id, id2.value);
      },
    );

    test(
      'marks matching domain payment voucher isReversed on reversal',
      () async {
        final now = DateTime(2026, 10, 1);
        final cashAccountId = AccountId('11111111-1111-4111-8111-111111111111');

        await db
            .into(db.bankAccounts)
            .insert(
              BankAccountsCompanion.insert(
                id: cashAccountId.value,
                dealerId: 'dealer-1',
                accountType: 'CASH',
                accountLabel: 'Cash Drawer',
                createdAt: now,
              ),
            );

        final voucherOpId = uuidService.generateOperationId();
        final voucherId = uuidService.generate();

        // Seed payment voucher
        await db
            .into(db.paymentVouchers)
            .insert(
              PaymentVouchersCompanion.insert(
                id: voucherId,
                operationId: voucherOpId.value,
                dealerId: 'dealer-1',
                voucherType: 'party_payment_made',
                accountId: cashAccountId.value,
                amountPaisa: 500000,
                paymentDate: '2026-10-05',
                createdAt: now,
              ),
            );

        // Post matching journal entry with same operationId
        await uow.executeCommand<void>(
          operationId: voucherOpId,
          aggregateType: 'payment_voucher',
          aggregateId: voucherId,
          eventType: 'PAYMENT_VOUCHER_POSTED',
          accountingDate: const BusinessDate(2026, 10, 5),
          journalEntry: JournalEntryDraft(
            memo: 'Payment to supplier',
            lines: [
              JournalLineDraft.debit(
                accountType: AccountType.liability,
                amount: PkrAmount.fromRupees(5000),
              ),
              JournalLineDraft.credit(
                accountId: cashAccountId,
                accountType: AccountType.asset,
                amount: PkrAmount.fromRupees(5000),
              ),
            ],
          ),
          payload: const {},
          action: (_) async {},
        );

        final journal = (await (db.select(
          db.journalEntries,
        )..where((e) => e.operationId.equals(voucherOpId.value))).get()).single;

        // Reverse the journal entry
        await service.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: JournalEntryId(journal.id),
            reason: 'Check bounced and canceled payment',
          ),
        );

        // Verify domain payment voucher is updated to isReversed = true
        final updatedVoucher = (await (db.select(
          db.paymentVouchers,
        )..where((pv) => pv.id.equals(voucherId))).get()).single;
        expect(updatedVoucher.isReversed, isTrue);
        expect(updatedVoucher.reversalOfId, journal.id);
      },
    );
  });
}
