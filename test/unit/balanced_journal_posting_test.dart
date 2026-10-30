import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/operation_dedup_service.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';

void main() {
  group('CT-042: Balanced Journal Posting Core Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
    });

    tearDown(() async {
      await db.close();
    });

    test('valid balanced journal posts atomically with debit and credit legs (CT-042 Acceptance)', () async {
      final opId = uuidService.generateOperationId();
      final journal = JournalEntryDraft(
        memo: 'Standard operating transaction',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.expense,
            amount: PkrAmount.fromRupees(25000),
            memo: 'Office utilities expense',
          ),
          JournalLineDraft.credit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(25000),
            memo: 'Cash drawer credit',
          ),
        ],
      );

      await uow.executeCommand<void>(
        operationId: opId,
        aggregateType: 'EXPENSE',
        aggregateId: 'exp-1',
        eventType: 'EXPENSE_POSTED',
        accountingDate: const BusinessDate(2026, 10, 28),
        journalEntry: journal,
        payload: {'amountPaisa': 2500000},
        action: (_) async {},
      );

      final entries = await (db.select(
        db.journalEntries,
      )..where((tbl) => tbl.operationId.equals(opId.value))).get();
      expect(entries, hasLength(1));
      expect(entries.first.accountingDate, '2026-10-28');

      final lines = await (db.select(
        db.journalLines,
      )..where((tbl) => tbl.entryId.equals(entries.first.id))).get();
      expect(lines, hasLength(2));

      final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
      final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
      expect(debitLine.debitPaisa, 2500000);
      expect(debitLine.accountType, 'expense');
      expect(creditLine.creditPaisa, 2500000);
      expect(creditLine.accountType, 'asset');
    });

    test('unbalanced journal entry (debits != credits) is strictly rejected before write (CT-042 Acceptance)', () async {
      final opId = uuidService.generateOperationId();
      final unbalancedJournal = JournalEntryDraft(
        memo: 'Faulty journal',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(10000),
          ),
          JournalLineDraft.credit(
            accountType: AccountType.liability,
            amount: PkrAmount.fromRupees(8000), // Rs 2000 mismatch!
          ),
        ],
      );

      expect(
        () => uow.executeCommand<void>(
          operationId: opId,
          aggregateType: 'TRANSACTION',
          aggregateId: 'tx-1',
          eventType: 'TX_POSTED',
          journalEntry: unbalancedJournal,
          payload: {},
          action: (_) async {},
        ),
        throwsA(isA<UnbalancedJournalException>()),
      );

      // Verify no row was inserted into journal_entries
      final entries = await db.select(db.journalEntries).get();
      expect(entries, isEmpty);
    });

    test('journal line with negative amount or both debit/credit is rejected (CT-042 Invariant)', () {
      // Both debit and credit
      final dualLine = JournalLineDraft(
        accountType: AccountType.asset,
        debit: PkrAmount.fromRupees(100),
        credit: PkrAmount.fromRupees(100),
      );
      expect(
        () => dualLine.validate(),
        throwsA(isA<InvalidJournalLineException>()),
      );

      // Both zero
      const zeroLine = JournalLineDraft(
        accountType: AccountType.asset,
        debit: PkrAmount.zero(),
        credit: PkrAmount.zero(),
      );
      expect(
        () => zeroLine.validate(),
        throwsA(isA<InvalidJournalLineException>()),
      );
    });

    test('reversal journal entry links to original entry and preserves audit history (CT-042 Acceptance)', () async {
      final origOpId = uuidService.generateOperationId();
      final revOpId = uuidService.generateOperationId();

      // 1. Post original entry
      final origJournal = JournalEntryDraft(
        memo: 'Original payment voucher',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.liability,
            amount: PkrAmount.fromRupees(50000),
          ),
          JournalLineDraft.credit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(50000),
          ),
        ],
      );

      await uow.executeCommand<void>(
        operationId: origOpId,
        aggregateType: 'PAYMENT',
        aggregateId: 'pay-1',
        eventType: 'PAYMENT_POSTED',
        accountingDate: const BusinessDate(2026, 10, 25),
        journalEntry: origJournal,
        payload: {},
        action: (_) async {},
      );

      final origEntry = await (db.select(
        db.journalEntries,
      )..where((tbl) => tbl.operationId.equals(origOpId.value))).getSingle();

      // 2. Post reversal entry linking to original entry ID
      final revJournal = JournalEntryDraft(
        memo: 'Reversal of payment voucher pay-1',
        reversalOfEntryId: JournalEntryId(origEntry.id),
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(50000),
          ),
          JournalLineDraft.credit(
            accountType: AccountType.liability,
            amount: PkrAmount.fromRupees(50000),
          ),
        ],
      );

      await uow.executeCommand<void>(
        operationId: revOpId,
        aggregateType: 'PAYMENT',
        aggregateId: 'pay-1',
        eventType: 'PAYMENT_REVERSED',
        accountingDate: const BusinessDate(2026, 10, 26),
        journalEntry: revJournal,
        payload: {'original_entry_id': origEntry.id},
        action: (_) async {},
      );

      // Verify reversal record links to original entry
      final revEntry = await (db.select(
        db.journalEntries,
      )..where((tbl) => tbl.operationId.equals(revOpId.value))).getSingle();

      expect(revEntry.reversalOfEntryId, origEntry.id);
      expect(origEntry.reversalOfEntryId, isNull);

      // Both entries remain in the append-only ledger
      final allEntries = await db.select(db.journalEntries).get();
      expect(allEntries, hasLength(2));
    });

    test('duplicate operation execution is blocked idempotently (CT-042 Invariant)', () async {
      final opId = uuidService.generateOperationId();
      final journal = JournalEntryDraft(
        memo: 'Test idempotency',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(1000),
          ),
          JournalLineDraft.credit(
            accountType: AccountType.equity,
            amount: PkrAmount.fromRupees(1000),
          ),
        ],
      );

      // First run succeeds
      await uow.executeCommand<void>(
        operationId: opId,
        aggregateType: 'EQUITY',
        aggregateId: 'eq-1',
        eventType: 'EQUITY_INJECTION',
        journalEntry: journal,
        payload: {},
        action: (_) async {},
      );

      // Second identical run fails
      expect(
        () => uow.executeCommand<void>(
          operationId: opId,
          aggregateType: 'EQUITY',
          aggregateId: 'eq-1',
          eventType: 'EQUITY_INJECTION',
          journalEntry: journal,
          payload: {},
          action: (_) async {},
        ),
        throwsA(isA<DuplicateOperationException>()),
      );
    });

    test('posted journal entries and lines cannot be mutated or deleted (CT-042 Acceptance)', () async {
      final opId = uuidService.generateOperationId();
      await uow.executeCommand<void>(
        operationId: opId,
        aggregateType: 'PAYMENT',
        aggregateId: 'pay-immutable',
        eventType: 'PAYMENT_POSTED',
        journalEntry: JournalEntryDraft(
          memo: 'Immutable journal',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(1000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000),
            ),
          ],
        ),
        payload: const {},
        action: (_) async {},
      );

      final entry = (await db.select(db.journalEntries).get()).single;
      final line = (await (db.select(
        db.journalLines,
      )..where((row) => row.entryId.equals(entry.id))).get()).first;

      expect(
        () =>
            (db.update(db.journalEntries)
                  ..where((row) => row.id.equals(entry.id)))
                .write(const JournalEntriesCompanion(memo: Value('tampered'))),
        throwsA(isA<Exception>()),
      );
      expect(
        () => (db.delete(
          db.journalEntries,
        )..where((row) => row.id.equals(entry.id))).go(),
        throwsA(isA<Exception>()),
      );
      expect(
        () =>
            (db.update(db.journalLines)..where((row) => row.id.equals(line.id)))
                .write(const JournalLinesCompanion(memo: Value('tampered'))),
        throwsA(isA<Exception>()),
      );
      expect(
        () => (db.delete(
          db.journalLines,
        )..where((row) => row.id.equals(line.id))).go(),
        throwsA(isA<Exception>()),
      );
    });
  });
}
