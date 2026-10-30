import 'dart:io';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/payload_hash.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_retry_policy.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_retry_worker.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Test dispatcher that records dispatched items and allows configuring simulated responses.
class MockOutboxDispatcher implements OutboxDispatcher {
  final List<SyncOutboxData> dispatchedRecords = [];
  OutboxDispatchResult Function(SyncOutboxData record)? dispatchHandler;

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData record) async {
    dispatchedRecords.add(record);
    if (dispatchHandler != null) {
      return dispatchHandler!(record);
    }
    return const OutboxDispatchResult.success(remoteCommitId: 'srv-ack-100');
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('CT-078 Deterministic Payload Hash Tests', () {
    test('canonicalizes json keys and generates identical SHA-256 hash regardless of key order', () {
      final map1 = {
        'zeta': 100,
        'alpha': 'first',
        'nested': {'gamma': true, 'beta': 42},
      };

      final map2 = {
        'alpha': 'first',
        'nested': {'beta': 42, 'gamma': true},
        'zeta': 100,
      };

      final hash1 = computePayloadHash(map1);
      final hash2 = computePayloadHash(map2);

      // Invariant: Exact same SHA-256 64-char hex string
      expect(hash1, equals(hash2));
      expect(hash1.length, equals(64));
      expect(RegExp(r'^[a-f0-9]{64}$').hasMatch(hash1), isTrue);

      // Modified payload produces a different hash
      final map3 = Map<String, dynamic>.from(map1)..['zeta'] = 101;
      final hash3 = computePayloadHash(map3);
      expect(hash3, isNot(equals(hash1)));
    });
  });

  group('CT-078 Bounded Exponential Backoff Policy Tests', () {
    const policy = OutboxRetryPolicy(
      initialDelay: Duration(seconds: 1),
      multiplier: 2.0,
      maxDelay: Duration(seconds: 30),
      maxRetries: 5,
    );

    test('calculates correct exponential delays and caps at maxDelay', () {
      expect(policy.calculateDelay(0), Duration.zero);
      expect(policy.calculateDelay(1), const Duration(seconds: 1));
      expect(policy.calculateDelay(2), const Duration(seconds: 2));
      expect(policy.calculateDelay(3), const Duration(seconds: 4));
      expect(policy.calculateDelay(4), const Duration(seconds: 8));
      expect(policy.calculateDelay(5), const Duration(seconds: 16));
      // Exceeds maxDelay (32s > 30s) -> capped at 30s
      expect(policy.calculateDelay(6), const Duration(seconds: 30));
      expect(policy.calculateDelay(10), const Duration(seconds: 30));
    });

    test('computes next retry timestamp from reference time', () {
      final base = DateTime(2026, 10, 29, 12, 0, 0);
      final next1 = policy.calculateNextRetryAt(1, from: base);
      expect(next1, DateTime(2026, 10, 29, 12, 0, 1));

      final next3 = policy.calculateNextRetryAt(3, from: base);
      expect(next3, DateTime(2026, 10, 29, 12, 0, 4));
    });

    test('enforces max retries threshold', () {
      expect(policy.canRetry(0), isTrue);
      expect(policy.canRetry(4), isTrue);
      expect(policy.canRetry(5), isFalse);
    });
  });

  group('CT-078 Crash/Restart Retention Acceptance Tests', () {
    late Directory tempDir;
    late File dbFile;
    const uuidService = UuidService();

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('coal_erp_crash_test_');
      dbFile = File('${tempDir.path}/offline_outbox.db');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('Crash/restart retains queued event with identical operation UUID and payload hash (ACCEPTANCE)', () async {
      final opId = uuidService.generateOperationId();
      final dealId = uuidService.generateDealId();
      final partyId = uuidService.generatePartyId();
      final payload = {
        'deal_id': dealId.value,
        'supplier_id': partyId.value,
        'rate_paisa': 3500000,
        'net_weight_mt': 40.5,
      };
      final expectedPayloadHash = computePayloadHash(payload);

      // Phase 1: Open DB session 1, execute atomic command via UnitOfWork
      var dbSession1 = AppDatabase.forTesting(NativeDatabase(dbFile));
      var uow1 = UnitOfWork(db: dbSession1, uuidService: uuidService);

      await uow1.executeCommand<void>(
        operationId: opId,
        aggregateType: 'DEAL',
        aggregateId: dealId.value,
        eventType: 'DEAL_PURCHASE_CONFIRMED',
        accountingDate: const BusinessDate(2026, 10, 29),
        dealerId: 'dealer-quetta-1',
        deviceId: 'DSK-01',
        payload: payload,
        action: (ctx) async {
          // Domain write inside transaction
          await ctx.db
              .into(ctx.db.deals)
              .insert(
                DealsCompanion.insert(
                  id: dealId.value,
                  dealerId: 'dealer-quetta-1',
                  dealNumber: 'D-DSK-000099',
                  devicePrefix: 'DSK',
                  localSequence: 99,
                  status: 'pending_sale',
                  createdAt: DateTime.now(),
                  updatedAt: DateTime.now(),
                ),
              );
        },
      );

      // Read outbox in session 1
      final outbox1 = await (dbSession1.select(
        dbSession1.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(opId.value))).getSingle();

      expect(outbox1.operationId, equals(opId.value.toLowerCase()));
      expect(outbox1.payloadHash, equals(expectedPayloadHash));
      expect(outbox1.status, equals('pending'));
      expect(outbox1.retryCount, equals(0));

      // SIMULATE APP CRASH / PROCESS TERMINATION: close session abruptly
      await dbSession1.close();

      // Phase 2: RESTART APP — Open brand-new database session 2 from the same on-disk file
      var dbSession2 = AppDatabase.forTesting(NativeDatabase(dbFile));

      // ACCEPTANCE CRITERIA VERIFICATION:
      // "Crash/restart retains queued event, same UUID and payload hash."
      final outboxAfterRestart = await (dbSession2.select(
        dbSession2.syncOutbox,
      )..where((tbl) => tbl.operationId.equals(opId.value))).getSingle();

      expect(outboxAfterRestart.id, equals(outbox1.id));
      expect(outboxAfterRestart.operationId, equals(opId.value.toLowerCase()));
      expect(outboxAfterRestart.payloadHash, equals(expectedPayloadHash));
      expect(outboxAfterRestart.aggregateType, equals('DEAL'));
      expect(outboxAfterRestart.aggregateId, equals(dealId.value));
      expect(outboxAfterRestart.eventType, equals('DEAL_PURCHASE_CONFIRMED'));
      expect(outboxAfterRestart.status, equals('pending'));
      expect(outboxAfterRestart.retryCount, equals(0));
      expect(outboxAfterRestart.dealerId, equals('dealer-quetta-1'));
      expect(outboxAfterRestart.deviceId, equals('DSK-01'));
      expect(outboxAfterRestart.schemaVersion, equals(1));

      // Deal entity also intact
      final dealAfterRestart = await (dbSession2.select(
        dbSession2.deals,
      )..where((tbl) => tbl.id.equals(dealId.value))).getSingle();
      expect(dealAfterRestart.dealNumber, equals('D-DSK-000099'));

      await dbSession2.close();
    });
  });

  group(
    'CT-078 OutboxRetryWorker In-Flight Recovery and Synchronization Tests',
    () {
      late AppDatabase db;
      late MockOutboxDispatcher dispatcher;
      late ControllableNetworkConnectivityService connectivity;
      late OutboxRetryWorker worker;
      const uuidService = UuidService();

      setUp(() {
        db = AppDatabase.forTesting(NativeDatabase.memory());
        dispatcher = MockOutboxDispatcher();
        connectivity = ControllableNetworkConnectivityService(
          initialOnline: true,
        );
        worker = OutboxRetryWorker(
          db: db,
          dispatcher: dispatcher,
          connectivityService: connectivity,
          retryPolicy: const OutboxRetryPolicy(
            initialDelay: Duration(seconds: 2),
            multiplier: 2.0,
            maxDelay: Duration(seconds: 10),
          ),
        );
      });

      tearDown(() async {
        worker.stopPeriodicSync();
        await db.close();
      });

      test('recoverInFlight resets crashed in_flight operations to pending with preserved UUID and hash', () async {
        final opId = uuidService.generateOperationId();
        final payload = {'test': 'data'};
        final hash = computePayloadHash(payload);

        // Insert an operation stuck in 'in_flight' due to simulated crash mid-dispatch
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'stalled-op-1',
                operationId: opId.value.toLowerCase(),
                aggregateType: 'DEAL',
                aggregateId: 'deal-1',
                eventType: 'DEAL_CREATED',
                payloadJson: '{"test":"data"}',
                payloadHash: Value(hash),
                status: const Value('in_flight'),
                retryCount: const Value(1),
                createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
              ),
            );

        final recoveredCount = await worker.recoverInFlight();
        expect(recoveredCount, equals(1));

        final item = await (db.select(
          db.syncOutbox,
        )..where((tbl) => tbl.id.equals('stalled-op-1'))).getSingle();

        expect(item.status, equals('pending'));
        expect(item.operationId, equals(opId.value.toLowerCase()));
        expect(item.payloadHash, equals(hash));
        expect(item.lastError, contains('crash/restart recovery'));
      });

      test(
        'offline worker does not dispatch or increment retry counts',
        () async {
          connectivity.setOnline(false);

          final opId = uuidService.generateOperationId();
          await db
              .into(db.syncOutbox)
              .insert(
                SyncOutboxCompanion.insert(
                  id: 'offline-op-1',
                  operationId: opId.value.toLowerCase(),
                  aggregateType: 'PAYMENT',
                  aggregateId: 'pmt-1',
                  eventType: 'PAYMENT_RECEIVED',
                  payloadJson: '{"amount":5000}',
                  payloadHash: Value(computePayloadHash({'amount': 5000})),
                  status: const Value('pending'),
                  createdAt: DateTime.now(),
                ),
              );

          final synced = await worker.processPendingQueue();
          expect(synced, equals(0));
          expect(dispatcher.dispatchedRecords, isEmpty);

          // Verify status and retry count untouched
          final item = await (db.select(
            db.syncOutbox,
          )..where((tbl) => tbl.id.equals('offline-op-1'))).getSingle();
          expect(item.status, equals('pending'));
          expect(item.retryCount, equals(0));
        },
      );

      test(
        'successful dispatch transitions outbox event to synced with timestamp',
        () async {
          final opId = uuidService.generateOperationId();
          await db
              .into(db.syncOutbox)
              .insert(
                SyncOutboxCompanion.insert(
                  id: 'sync-op-1',
                  operationId: opId.value.toLowerCase(),
                  aggregateType: 'EXPENSE',
                  aggregateId: 'exp-1',
                  eventType: 'EXPENSE_RECORDED',
                  payloadJson: '{"amount":1200}',
                  payloadHash: Value(computePayloadHash({'amount': 1200})),
                  status: const Value('pending'),
                  createdAt: DateTime.now(),
                ),
              );

          final synced = await worker.processPendingQueue();
          expect(synced, equals(1));
          expect(dispatcher.dispatchedRecords.length, equals(1));

          final item = await (db.select(
            db.syncOutbox,
          )..where((tbl) => tbl.id.equals('sync-op-1'))).getSingle();
          expect(item.status, equals('synced'));
          expect(item.syncedAt, isNotNull);
          expect(item.lastError, isNull);
        },
      );

      test('transient error transitions to failed, increments retryCount, and sets nextRetryAt', () async {
        dispatcher.dispatchHandler = (record) =>
            const OutboxDispatchResult.failure(
              'HTTP 503 Server Unavailable',
              isTransient: true,
            );

        final before = DateTime.now().subtract(const Duration(seconds: 1));
        final opId = uuidService.generateOperationId();
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'retry-op-1',
                operationId: opId.value.toLowerCase(),
                aggregateType: 'DEAL',
                aggregateId: 'deal-2',
                eventType: 'DEAL_FINALIZED',
                payloadJson: '{"dealId":"deal-2"}',
                payloadHash: Value(computePayloadHash({'dealId': 'deal-2'})),
                status: const Value('pending'),
                createdAt: DateTime.now(),
              ),
            );

        final synced = await worker.processPendingQueue();
        expect(synced, equals(0));

        final failedItem = await (db.select(
          db.syncOutbox,
        )..where((tbl) => tbl.id.equals('retry-op-1'))).getSingle();

        expect(failedItem.status, equals('failed'));
        expect(failedItem.retryCount, equals(1));
        expect(failedItem.lastError, equals('HTTP 503 Server Unavailable'));
        expect(failedItem.nextRetryAt, isNotNull);
        expect(failedItem.nextRetryAt!.isAfter(before), isTrue);

        // Verify that while nextRetryAt is set to the future, subsequent calls don't re-dispatch
        // Explicitly set nextRetryAt to +1 hour
        await (db.update(
          db.syncOutbox,
        )..where((tbl) => tbl.id.equals('retry-op-1'))).write(
          SyncOutboxCompanion(
            nextRetryAt: Value(DateTime.now().add(const Duration(hours: 1))),
          ),
        );

        final secondSync = await worker.processPendingQueue();
        expect(secondSync, equals(0));
        expect(
          dispatcher.dispatchedRecords.length,
          equals(1),
        ); // No extra dispatch attempt
      });

      test('preserves causal ordering by dispatching oldest events first (createdAt ASC)', () async {
        final now = DateTime.now();

        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'event-2-newer',
                operationId: uuidService
                    .generateOperationId()
                    .value
                    .toLowerCase(),
                aggregateType: 'DEAL',
                aggregateId: 'deal-b',
                eventType: 'DEAL_SALE_FINALIZED',
                payloadJson: '{}',
                payloadHash: const Value('hash2'),
                status: const Value('pending'),
                createdAt: now.add(const Duration(seconds: 10)),
              ),
            );

        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'event-1-older',
                operationId: uuidService
                    .generateOperationId()
                    .value
                    .toLowerCase(),
                aggregateType: 'DEAL',
                aggregateId: 'deal-a',
                eventType: 'DEAL_PURCHASE_CONFIRMED',
                payloadJson: '{}',
                payloadHash: const Value('hash1'),
                status: const Value('pending'),
                createdAt: now.subtract(const Duration(seconds: 10)),
              ),
            );

        await worker.processPendingQueue();

        expect(dispatcher.dispatchedRecords.length, equals(2));
        // First dispatched must be the older event
        expect(dispatcher.dispatchedRecords[0].id, equals('event-1-older'));
        expect(dispatcher.dispatchedRecords[1].id, equals('event-2-newer'));
      });
    },
  );
}
