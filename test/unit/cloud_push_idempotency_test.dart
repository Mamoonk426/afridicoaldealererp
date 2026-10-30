import 'dart:convert';
import 'dart:io';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/payload_hash.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_push_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_retry_policy.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_retry_worker.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Simulated remote Supabase / Postgres store executing identical semantics to
/// `public.commit_financial_operation` in `20261027000003_financial_operation_rpc.sql`.
class MockRemoteSupabaseServer implements OutboxDispatcher {
  // Remote cloud tables
  final Set<String> inboxDedup = {};
  final List<Map<String, dynamic>> cloudJournalEntries = [];
  final List<Map<String, dynamic>> cloudJournalLines = [];
  final List<Map<String, dynamic>> cloudSyncEvents = [];

  int totalPushCalls = 0;

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData record) async {
    totalPushCalls++;
    final opId = record.operationId.toLowerCase();

    // 1. Idempotency & Deduplication Check (lines 44-56 of Postgres RPC)
    if (inboxDedup.contains(opId)) {
      return OutboxDispatchResult.success(
        remoteCommitId: 'cloud-je-$opId',
        message: 'Operation has already been committed.',
        isDuplicate: true,
        processedAt: DateTime.now(),
        rawResponse: {
          'status': 'duplicate',
          'operation_id': opId,
          'message': 'Operation has already been committed.',
          'processed_at': DateTime.now().toIso8601String(),
        },
      );
    }

    // 2. Commit cloud journal entry and lines (lines 114-173 of Postgres RPC)
    final cloudJournalId = 'cloud-je-$opId';
    cloudJournalEntries.add({
      'id': cloudJournalId,
      'operation_id': opId,
      'accounting_date': record.createdAt.toIso8601String().substring(0, 10),
      'created_at': DateTime.now(),
    });

    // Cloud records double-entry lines for payment
    cloudJournalLines.add({
      'id': 'line-debit-$opId',
      'entry_id': cloudJournalId,
      'account_type': 'asset',
      'debit_paisa': 168840000,
      'credit_paisa': 0,
      'memo': 'Cash receipt',
    });
    cloudJournalLines.add({
      'id': 'line-credit-$opId',
      'entry_id': cloudJournalId,
      'account_type': 'asset',
      'debit_paisa': 0,
      'credit_paisa': 168840000,
      'memo': 'Customer balance reduction',
    });

    // 3. Record domain event in cloud sync_events (lines 175-198 of Postgres RPC)
    cloudSyncEvents.add({
      'operation_id': opId,
      'aggregate_type': record.aggregateType,
      'aggregate_id': record.aggregateId,
      'event_type': record.eventType,
      'created_at': DateTime.now(),
    });

    // 4. Record operation in cloud inbox_dedup (lines 200-209 of Postgres RPC)
    inboxDedup.add(opId);

    // 5. Return atomic success response (lines 211-217 of Postgres RPC)
    return OutboxDispatchResult.success(
      remoteCommitId: cloudJournalId,
      message: 'Financial operation committed successfully.',
      isDuplicate: false,
      processedAt: DateTime.now(),
      rawResponse: {
        'status': 'applied',
        'operation_id': opId,
        'journal_entry_id': cloudJournalId,
        'committed_at': DateTime.now().toIso8601String(),
      },
    );
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('CT-079 Cloud Push Idempotency Tests', () {
    late AppDatabase db;
    late MockRemoteSupabaseServer remoteServer;
    late ControllableNetworkConnectivityService connectivity;
    late CloudPushService pushService;
    late OutboxRetryWorker worker;
    const uuidService = UuidService();

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      remoteServer = MockRemoteSupabaseServer();
      connectivity = ControllableNetworkConnectivityService(
        initialOnline: true,
      );
      pushService = CloudPushService(
        db: db,
        dispatcher: remoteServer,
        connectivityService: connectivity,
        retryPolicy: const OutboxRetryPolicy(),
      );
      worker = OutboxRetryWorker(
        db: db,
        dispatcher: remoteServer,
        connectivityService: connectivity,
        retryPolicy: const OutboxRetryPolicy(),
      );
    });

    tearDown(() async {
      worker.stopPeriodicSync();
      await db.close();
    });

    test('Re-push same payment three times -> exactly one cloud posting (ACCEPTANCE)', () async {
      final paymentOpId = uuidService.generateOperationId();
      final voucherId = uuidService.generate();
      final accountId = uuidService.generateAccountId();
      final partyId = uuidService.generatePartyId();

      final paymentPayload = {
        'voucher_id': voucherId,
        'voucher_type': 'party_receipt_received',
        'account_id': accountId.value,
        'party_id': partyId.value,
        'amount_paisa': 168840000,
        'payment_date': '2026-10-29',
      };
      final payloadHash = computePayloadHash(paymentPayload);

      // Pre-seed referenced Party and Bank Account in SQLite
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-quetta-1',
              name: 'Lucky Cement',
              normalizedName: 'lucky cement',
              isCustomer: const Value(true),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-quetta-1',
              accountType: 'CASH',
              accountLabel: 'Cash In Hand',
              isSystemCash: const Value(true),
              createdAt: DateTime.now(),
            ),
          );

      // 1. Locally commit payment operation in Outbox via UnitOfWork
      final uow = UnitOfWork(db: db, uuidService: uuidService);
      await uow.executeCommand<void>(
        operationId: paymentOpId,
        aggregateType: 'PAYMENT_VOUCHER',
        aggregateId: voucherId,
        eventType: 'PAYMENT_RECEIVED',
        accountingDate: const BusinessDate(2026, 10, 29),
        payload: paymentPayload,
        action: (ctx) async {
          // Local voucher write
          await ctx.db
              .into(ctx.db.paymentVouchers)
              .insert(
                PaymentVouchersCompanion.insert(
                  id: voucherId,
                  operationId: ctx.operationId.value.toLowerCase(),
                  dealerId: 'dealer-quetta-1',
                  voucherType: 'party_receipt_received',
                  partyId: Value(partyId.value),
                  accountId: accountId.value,
                  amountPaisa: 168840000,
                  paymentDate: '2026-10-29',
                  createdAt: DateTime.now(),
                ),
              );
        },
      );

      final outboxRecord = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(paymentOpId.value))).getSingle();

      expect(outboxRecord.operationId, equals(paymentOpId.value.toLowerCase()));
      expect(outboxRecord.payloadHash, equals(payloadHash));
      expect(outboxRecord.status, equals('pending'));

      // =========================================================================
      // PUSH 1: Initial push to cloud
      // =========================================================================
      final result1 = await pushService.pushOperation(outboxRecord);

      expect(result1.isSuccess, isTrue);
      expect(result1.isApplied, isTrue);
      expect(result1.isDuplicate, isFalse);
      expect(
        result1.remoteCommitId,
        equals('cloud-je-${paymentOpId.value.toLowerCase()}'),
      );

      // Invariant: Cloud now has exactly 1 posting
      expect(remoteServer.totalPushCalls, equals(1));
      expect(remoteServer.inboxDedup.length, equals(1));
      expect(remoteServer.cloudJournalEntries.length, equals(1));
      expect(remoteServer.cloudJournalLines.length, equals(2));
      expect(remoteServer.cloudSyncEvents.length, equals(1));

      // Local outbox is marked synced with remote commit ID & ack JSON
      final syncedOutbox1 = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(paymentOpId.value))).getSingle();
      expect(syncedOutbox1.status, equals('synced'));
      expect(
        syncedOutbox1.remoteCommitId,
        equals('cloud-je-${paymentOpId.value.toLowerCase()}'),
      );
      expect(syncedOutbox1.remoteAckJson, contains('"status":"applied"'));

      // Push cursor watermark is recorded
      final watermark1 = await pushService.getPushWatermark();
      expect(watermark1, isNotNull);
      expect(watermark1!.streamName, equals('cloud_push'));
      expect(
        watermark1.lastAckOperationId,
        equals(paymentOpId.value.toLowerCase()),
      );
      expect(
        watermark1.lastCursor,
        equals('cloud-je-${paymentOpId.value.toLowerCase()}'),
      );

      // =========================================================================
      // PUSH 2: Second push (simulating network retry / re-send)
      // =========================================================================
      final result2 = await pushService.pushOperation(syncedOutbox1);

      expect(result2.isSuccess, isTrue);
      expect(result2.isApplied, isFalse);
      expect(result2.isDuplicate, isTrue);
      expect(result2.message, contains('already been committed'));

      // INVARIANT: Cloud STILL has exactly 1 posting (NO duplicate journals or events)
      expect(remoteServer.totalPushCalls, equals(2));
      expect(remoteServer.inboxDedup.length, equals(1));
      expect(remoteServer.cloudJournalEntries.length, equals(1));
      expect(remoteServer.cloudJournalLines.length, equals(2));
      expect(remoteServer.cloudSyncEvents.length, equals(1));

      // =========================================================================
      // PUSH 3: Third push (simulating worker cycle / restart retry)
      // =========================================================================
      final result3 = await pushService.pushOperation(syncedOutbox1);

      expect(result3.isSuccess, isTrue);
      expect(result3.isApplied, isFalse);
      expect(result3.isDuplicate, isTrue);
      expect(result3.message, contains('already been committed'));

      // INVARIANT: Cloud STILL has exactly 1 posting!
      expect(remoteServer.totalPushCalls, equals(3));
      expect(remoteServer.inboxDedup.length, equals(1));
      expect(remoteServer.cloudJournalEntries.length, equals(1));
      expect(remoteServer.cloudJournalLines.length, equals(2));
      expect(remoteServer.cloudSyncEvents.length, equals(1));

      // Local outbox remains synced with identical immutable UUID and payload hash
      final finalOutbox = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(paymentOpId.value))).getSingle();
      expect(finalOutbox.operationId, equals(paymentOpId.value.toLowerCase()));
      expect(finalOutbox.payloadHash, equals(payloadHash));
      expect(finalOutbox.status, equals('synced'));
      expect(
        finalOutbox.remoteCommitId,
        equals('cloud-je-${paymentOpId.value.toLowerCase()}'),
      );
    });

    test('OutboxRetryWorker acknowledges duplicate operations gracefully without failure', () async {
      final opId = uuidService.generateOperationId();

      // Pre-seed operation on the remote server
      remoteServer.inboxDedup.add(opId.value.toLowerCase());

      // Insert into local outbox as pending
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'pending-dup-op-1',
              operationId: opId.value.toLowerCase(),
              aggregateType: 'EXPENSE',
              aggregateId: 'exp-1',
              eventType: 'EXPENSE_POSTED',
              payloadJson: jsonEncode({'amount': 2500}),
              payloadHash: Value(computePayloadHash({'amount': 2500})),
              status: const Value('pending'),
              createdAt: DateTime.now(),
            ),
          );

      // Process pending queue via worker
      final syncedCount = await worker.processPendingQueue();
      expect(syncedCount, equals(1));

      // Invariant: Marked synced with remote ack
      final row = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.id.equals('pending-dup-op-1'))).getSingle();

      expect(row.status, equals('synced'));
      expect(
        row.remoteCommitId,
        equals('cloud-je-${opId.value.toLowerCase()}'),
      );
      expect(row.lastError, isNull);

      // Watermark updated
      final watermark = await (db.select(
        db.syncWatermarks,
      )..where((tbl) => tbl.streamName.equals('cloud_push'))).getSingle();
      expect(watermark.lastAckOperationId, equals(opId.value.toLowerCase()));
    });

    test(
      'offline guard blocks cloud push and preserves pending status',
      () async {
        connectivity.setOnline(false);

        final opId = uuidService.generateOperationId();
        final record = SyncOutboxData(
          id: 'test-offline-1',
          operationId: opId.value.toLowerCase(),
          aggregateType: 'PAYMENT_VOUCHER',
          aggregateId: 'v-1',
          eventType: 'PAYMENT_RECEIVED',
          payloadJson: '{}',
          payloadHash: 'hash',
          status: 'pending',
          retryCount: 0,
          schemaVersion: 1,
          createdAt: DateTime.now(),
        );

        final result = await pushService.pushOperation(record);
        expect(result.status, equals(CloudPushStatus.failed));
        expect(result.isTransient, isTrue);
        expect(result.errorMessage, contains('offline'));
        expect(remoteServer.totalPushCalls, equals(0));
      },
    );

    test('PostgreSQL migration file verifies server-side inbox_dedup short-circuit', () {
      final migrationFile = File(
        'supabase_migrations/migrations/20261027000003_financial_operation_rpc.sql',
      );
      expect(migrationFile.existsSync(), isTrue);

      final sql = migrationFile.readAsStringSync();

      // Server deduplication invariant:
      // Must query inbox_dedup and return 'duplicate' before inserting into journal_entries
      final dedupIndex = sql.indexOf('FROM public.inbox_dedup');
      final duplicateReturnIndex = sql.indexOf("'status', 'duplicate'");
      final journalInsertIndex = sql.indexOf(
        'INSERT INTO public.journal_entries',
      );

      expect(dedupIndex, isNot(equals(-1)));
      expect(duplicateReturnIndex, isNot(equals(-1)));
      expect(journalInsertIndex, isNot(equals(-1)));

      // Assert deduplication guard occurs BEFORE any journal write
      expect(dedupIndex < duplicateReturnIndex, isTrue);
      expect(duplicateReturnIndex < journalInsertIndex, isTrue);
    });
  });
}
