import 'dart:async';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/types.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CT-008 Atomic Unit of Work Tests', () {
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

    test('successful command commits business entity, balanced journal, outbox and dedup atomically', () async {
      final opId = uuidService.generateOperationId();
      final dealId = uuidService.generateDealId();
      final partyId = uuidService.generatePartyId();

      final now = DateTime.now();

      // Pre-create party in database
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-1',
              name: 'Quetta Mining',
              normalizedName: 'quetta mining',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      final journal = JournalEntryDraft(
        memo: 'Confirm purchase for deal D-DSK-000001',
        lines: [
          // Debit Virtual Coal Inventory (Asset) Rs. 1,470,000.00
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(1470000),
            memo: 'Virtual inventory lot',
          ),
          // Credit Supplier Payable (Liability) Rs. 1,470,000.00
          JournalLineDraft.credit(
            partyId: partyId,
            accountType: AccountType.liability,
            amount: PkrAmount.fromRupees(1470000),
            memo: 'Supplier payable control',
          ),
        ],
      );

      final returnedDealNumber = await uow.executeCommand<String>(
        operationId: opId,
        aggregateType: 'DEAL',
        aggregateId: dealId.value,
        eventType: 'DEAL_PURCHASE_CONFIRMED',
        accountingDate: const BusinessDate(2026, 10, 27),
        journalEntry: journal,
        payload: {
          'dealId': dealId.value,
          'supplierId': partyId.value,
          'amountPaisa': 147000000,
        },
        action: (ctx) async {
          await ctx.db
              .into(ctx.db.deals)
              .insert(
                DealsCompanion.insert(
                  id: dealId.value,
                  dealerId: 'dealer-1',
                  dealNumber: 'D-DSK-000001',
                  devicePrefix: 'DSK',
                  localSequence: 1,
                  status: 'pending_sale',
                  createdAt: now,
                  updatedAt: now,
                ),
              );

          await ctx.db
              .into(ctx.db.purchases)
              .insert(
                PurchasesCompanion.insert(
                  id: ctx.uuidService.generate(),
                  dealId: dealId.value,
                  supplierPartyId: partyId.value,
                  purchaseDate: '2026-10-27',
                  purchasedWeightKg: 42000,
                  ratePaisaPerMt: 3500000,
                  totalAmountPaisa: 147000000,
                  status: 'posted',
                  createdAt: now,
                ),
              );

          return 'D-DSK-000001';
        },
      );

      expect(returnedDealNumber, 'D-DSK-000001');

      // 1. Verify Deal was committed
      final deal = await (db.select(
        db.deals,
      )..where((tbl) => tbl.id.equals(dealId.value))).getSingle();
      expect(deal.dealNumber, 'D-DSK-000001');
      expect(deal.status, 'pending_sale');

      // 2. Verify Journal entry and lines were committed with matching operation_id
      final je = await (db.select(
        db.journalEntries,
      )..where((tbl) => tbl.operationId.equals(opId.value))).getSingle();
      expect(je.operationId, opId.value);
      expect(je.accountingDate, '2026-10-27');

      final lines = await (db.select(
        db.journalLines,
      )..where((tbl) => tbl.entryId.equals(je.id))).get();
      expect(lines.length, 2);
      expect(lines[0].debitPaisa, 147000000);
      expect(lines[0].creditPaisa, 0);
      expect(lines[1].debitPaisa, 0);
      expect(lines[1].creditPaisa, 147000000);

      // 3. Verify Sync Outbox was committed with matching operation_id
      final outbox = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(opId.value))).getSingle();
      expect(outbox.aggregateType, 'DEAL');
      expect(outbox.aggregateId, dealId.value);
      expect(outbox.eventType, 'DEAL_PURCHASE_CONFIRMED');
      expect(outbox.status, 'pending');

      // 4. Verify Inbox Dedup was committed with matching operation_id
      final dedup = await (db.select(
        db.inboxDedup,
      )..where((tbl) => tbl.operationId.equals(opId.value))).getSingle();
      expect(dedup.operationId, opId.value);
    });

    test('forced exception in business action rolls back deal, purchase, journal, and outbox writes', () async {
      final opId = uuidService.generateOperationId();
      final dealId = uuidService.generateDealId();

      final now = DateTime.now();

      final journal = JournalEntryDraft(
        memo: 'Test failure journal',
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

      // Attempt command that throws halfway through
      expect(() async {
        await uow.executeCommand<void>(
          operationId: opId,
          aggregateType: 'DEAL',
          aggregateId: dealId.value,
          eventType: 'DEAL_PURCHASE_CONFIRMED',
          journalEntry: journal,
          payload: {'dealId': dealId.value},
          action: (ctx) async {
            // Write a row
            await ctx.db
                .into(ctx.db.deals)
                .insert(
                  DealsCompanion.insert(
                    id: dealId.value,
                    dealerId: 'dealer-1',
                    dealNumber: 'D-DSK-000002',
                    devicePrefix: 'DSK',
                    localSequence: 2,
                    status: 'pending_sale',
                    createdAt: now,
                    updatedAt: now,
                  ),
                );

            // Force failure
            throw const FormatException(
              'Simulated crash during write operation',
            );
          },
        );
      }, throwsA(isA<FormatException>()));

      // Verify that NO partial state exists anywhere in the database
      final deals = await (db.select(
        db.deals,
      )..where((tbl) => tbl.id.equals(dealId.value))).get();
      expect(deals, isEmpty);

      final journalEntries = await (db.select(
        db.journalEntries,
      )..where((tbl) => tbl.operationId.equals(opId.value))).get();
      expect(journalEntries, isEmpty);

      final outboxEntries = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(opId.value))).get();
      expect(outboxEntries, isEmpty);

      final dedupEntries = await (db.select(
        db.inboxDedup,
      )..where((tbl) => tbl.operationId.equals(opId.value))).get();
      expect(dedupEntries, isEmpty);
    });

    test('unbalanced journal entry is rejected before transaction execution begins', () async {
      final opId = uuidService.generateOperationId();

      final unbalancedJournal = JournalEntryDraft(
        memo: 'Unbalanced journal',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(10000),
          ),
          JournalLineDraft.credit(
            accountType: AccountType.liability,
            amount: PkrAmount.fromRupees(9500), // Rs. 500 deficit!
          ),
        ],
      );

      expect(() async {
        await uow.executeCommand<void>(
          operationId: opId,
          aggregateType: 'EXPENSE',
          aggregateId: 'exp-1',
          eventType: 'EXPENSE_POSTED',
          journalEntry: unbalancedJournal,
          payload: {},
          action: (ctx) async {},
        );
      }, throwsA(isA<UnbalancedJournalException>()));
    });

    test('duplicate operation execution is blocked idempotently', () async {
      final opId = uuidService.generateOperationId();

      // First run succeeds
      await uow.executeCommand<void>(
        operationId: opId,
        aggregateType: 'EXPENSE',
        aggregateId: 'exp-1',
        eventType: 'EXPENSE_POSTED',
        payload: {},
        action: (ctx) async {},
      );

      // Second run with the same OperationId is rejected
      expect(() async {
        await uow.executeCommand<void>(
          operationId: opId,
          aggregateType: 'EXPENSE',
          aggregateId: 'exp-1',
          eventType: 'EXPENSE_POSTED',
          payload: {},
          action: (ctx) async {},
        );
      }, throwsA(isA<DuplicateOperationException>()));
    });

    test('two concurrent executeCommand calls with same operationId commit once and reject duplicate', () async {
      final opId = uuidService.generateOperationId();
      final dealId = uuidService.generateDealId();
      final partyId = uuidService.generatePartyId();
      final now = DateTime.now();

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-1',
              name: 'Concurrent Supplier',
              normalizedName: 'concurrent supplier',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      JournalEntryDraft buildJournal() => JournalEntryDraft(
        memo: 'Concurrent test',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(10000),
          ),
          JournalLineDraft.credit(
            partyId: partyId,
            accountType: AccountType.liability,
            amount: PkrAmount.fromRupees(10000),
          ),
        ],
      );

      final firstEnteredAction = Completer<void>();
      final allowFirstToFinish = Completer<void>();

      final firstCall = uow.executeCommand<String>(
        operationId: opId,
        aggregateType: 'DEAL',
        aggregateId: dealId.value,
        eventType: 'DEAL_PURCHASE_CONFIRMED',
        accountingDate: const BusinessDate(2026, 10, 27),
        journalEntry: buildJournal(),
        payload: {'dealId': dealId.value},
        action: (ctx) async {
          if (!firstEnteredAction.isCompleted) {
            firstEnteredAction.complete();
          }
          await allowFirstToFinish.future;
          await ctx.db
              .into(ctx.db.deals)
              .insert(
                DealsCompanion.insert(
                  id: dealId.value,
                  dealerId: 'dealer-1',
                  dealNumber: 'D-DSK-000099',
                  devicePrefix: 'DSK',
                  localSequence: 99,
                  status: 'pending_sale',
                  createdAt: now,
                  updatedAt: now,
                ),
              );
          return 'first-committed';
        },
      );

      await firstEnteredAction.future;

      var actionRunCountForSecond = 0;
      final secondCall = uow.executeCommand<String>(
        operationId: opId,
        aggregateType: 'DEAL',
        aggregateId: dealId.value,
        eventType: 'DEAL_PURCHASE_CONFIRMED',
        accountingDate: const BusinessDate(2026, 10, 27),
        journalEntry: buildJournal(),
        payload: {'dealId': dealId.value},
        action: (ctx) async {
          actionRunCountForSecond++;
          return 'second-should-not-commit';
        },
      );

      // Let secondCall queue on the transaction lock before releasing firstCall
      await Future<void>.delayed(const Duration(milliseconds: 20));
      allowFirstToFinish.complete();

      expect(await firstCall, equals('first-committed'));
      await expectLater(
        secondCall,
        throwsA(isA<DuplicateOperationException>()),
      );
      expect(actionRunCountForSecond, equals(0));

      final deals = await (db.select(
        db.deals,
      )..where((tbl) => tbl.id.equals(dealId.value))).get();
      expect(deals, hasLength(1));

      final journals = await (db.select(
        db.journalEntries,
      )..where((tbl) => tbl.operationId.equals(opId.value))).get();
      expect(journals, hasLength(1));

      final outboxRows = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(opId.value))).get();
      expect(outboxRows, hasLength(1));

      final dedupRows = await (db.select(
        db.inboxDedup,
      )..where((tbl) => tbl.operationId.equals(opId.value))).get();
      expect(dedupRows, hasLength(1));
    });

    test('converts UNIQUE operation_id insert violation into DuplicateOperationException and rolls back', () async {
      final opId = uuidService.generateOperationId();
      final dealId = uuidService.generateDealId();
      final now = DateTime.now();

      await expectLater(
        uow.executeCommand<void>(
          operationId: opId,
          aggregateType: 'DEAL',
          aggregateId: dealId.value,
          eventType: 'DEAL_CREATED',
          payload: {'dealId': dealId.value},
          action: (ctx) async {
            await ctx.db
                .into(ctx.db.deals)
                .insert(
                  DealsCompanion.insert(
                    id: dealId.value,
                    dealerId: 'dealer-1',
                    dealNumber: 'D-DSK-000100',
                    devicePrefix: 'DSK',
                    localSequence: 100,
                    status: 'draft',
                    createdAt: now,
                    updatedAt: now,
                  ),
                );
            // Simulate a racing insert into inbox_dedup before Step D executes
            await ctx.db
                .into(ctx.db.inboxDedup)
                .insert(
                  InboxDedupCompanion.insert(
                    operationId: opId.value.toLowerCase(),
                    processedAt: now,
                  ),
                );
          },
        ),
        throwsA(isA<DuplicateOperationException>()),
      );

      final deals = await (db.select(
        db.deals,
      )..where((tbl) => tbl.id.equals(dealId.value))).get();
      expect(deals, isEmpty);

      final outboxRows = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(opId.value))).get();
      expect(outboxRows, isEmpty);
    });
  });
}
