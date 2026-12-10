import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cloud client backed by a fixed event list. Tracks how many times the
/// service asks for events so tests can prove the repair pass is not rerun.
class _CountingPullClient implements CloudPullClient {
  _CountingPullClient(this.events);

  final List<CloudSyncEvent> events;
  int pullCount = 0;

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    pullCount++;
    var filtered = events.where((event) => event.dealerId == dealerId).toList();
    if (afterCursor != null && afterCursor.isNotEmpty) {
      final afterIndex = filtered.indexWhere(
        (event) => event.cursor == afterCursor,
      );
      if (afterIndex != -1) {
        filtered = filtered.sublist(afterIndex + 1);
      }
    }
    return filtered.take(limit).toList();
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  const dealerId = 'dealer-repair-01';
  const dealId = 'e0000000-0000-4000-8000-000000000021';
  const saleId = 'e0000000-0000-4000-8000-000000000022';
  const originalOp = 'e0000000-0000-4000-8000-000000000023';
  const reversalOp = 'e0000000-0000-4000-8000-000000000024';
  final now = DateTime(2026, 11, 12);

  late AppDatabase db;
  late _CountingPullClient client;
  late CloudPullService service;

  Future<void> boot({
    Map<String, dynamic>? originalPayload,
    bool seedJournals = false,
  }) async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    client = _CountingPullClient([
      CloudSyncEvent(
        id: 'original-event',
        operationId: originalOp,
        dealerId: dealerId,
        aggregateType: 'deal',
        aggregateId: dealId,
        eventType: 'SALE_FINALIZED',
        payload:
            originalPayload ?? const {'deal_id': dealId, 'sale_id': saleId},
        createdAt: now,
        cursor: 'cursor-original',
      ),
      CloudSyncEvent(
        id: 'reversal-event',
        operationId: reversalOp,
        dealerId: dealerId,
        aggregateType: 'journal_entry',
        aggregateId: dealId,
        eventType: 'FINANCIAL_REVERSAL_POSTED',
        payload: const {
          'original_operation_id': originalOp,
          'has_replacement': false,
          'reason': 'Wrong data entry',
        },
        createdAt: now,
        cursor: 'cursor-reversal',
      ),
    ]);
    service = CloudPullService(
      db: db,
      pullClient: client,
      projectionsService: ProjectionsService(db),
      connectivityService: ControllableNetworkConnectivityService(
        initialOnline: true,
      ),
    );

    // Normal replay already drained the stream; the historical audit scans
    // independently from the start of history.
    await db
        .into(db.syncWatermarks)
        .insert(
          SyncWatermarksCompanion.insert(
            streamName: 'cloud_pull',
            lastCursor: const Value('cursor-reversal'),
            updatedAt: now,
          ),
        );
    await db
        .into(db.inboxDedup)
        .insert(
          InboxDedupCompanion.insert(operationId: originalOp, processedAt: now),
        );
    await db
        .into(db.inboxDedup)
        .insert(
          InboxDedupCompanion.insert(operationId: reversalOp, processedAt: now),
        );

    if (seedJournals) {
      for (final (id, op) in [
        ('journal-original', originalOp),
        ('journal-reversal', reversalOp),
      ]) {
        await db
            .into(db.journalEntries)
            .insert(
              JournalEntriesCompanion.insert(
                id: id,
                operationId: op,
                accountingDate: '2026-11-12',
                createdAt: now,
              ),
            );
      }
    }
  }

  tearDown(() async {
    await db.close();
  });

  test(
    'missing deal with no local journals is skipped and the pull succeeds',
    () async {
      await boot();

      final result = await service.pullAndReplay(dealerId: dealerId);

      expect(result.isSuccess, isTrue, reason: result.errorMessage);
      expect(await db.select(db.deals).get(), isEmpty);
      expect(await db.select(db.syncConflicts).get(), isEmpty);
      expect(await db.select(db.journalEntries).get(), isEmpty);
    },
  );

  test(
    'missing deal with local journals records one review item and succeeds',
    () async {
      await boot(seedJournals: true);

      final result = await service.pullAndReplay(dealerId: dealerId);

      expect(result.isSuccess, isTrue, reason: result.errorMessage);
      final conflicts = await db.select(db.syncConflicts).get();
      expect(conflicts, hasLength(1));
      expect(conflicts.single.operationId, reversalOp);
      expect(conflicts.single.conflictType, 'POSTED_FINANCIAL_DIVERGENCE');
      expect(conflicts.single.detailsJson, contains(dealId));
      expect(
        conflicts.single.detailsJson,
        contains('Financial review required'),
      );
      // Journals are never rewritten by the audit.
      expect(await db.select(db.journalEntries).get(), hasLength(2));
    },
  );

  test(
    'repeated pulls neither rerun the audit nor duplicate the review item',
    () async {
      await boot(seedJournals: true);

      await service.pullAndReplay(dealerId: dealerId);
      final pullsAfterFirst = client.pullCount;
      final conflictsAfterFirst = await db.select(db.syncConflicts).get();

      await service.pullAndReplay(dealerId: dealerId);
      final pullsAfterSecond = client.pullCount;
      final conflictsAfterSecond = await db.select(db.syncConflicts).get();

      // First pull = normal page + one audit scan; the second only fetches the
      // normal page because the dealer is already reconciled.
      expect(pullsAfterFirst, 2);
      expect(pullsAfterSecond, 3);
      expect(conflictsAfterFirst, hasLength(1));
      expect(conflictsAfterSecond, hasLength(1));
    },
  );

  test('a corrupt-data repair failure never fails the pull and retries once per session', () async {
    // Original event omits deal_id: genuinely corrupt history that makes the
    // audit throw.
    await boot(originalPayload: const {'sale_id': saleId});

    final logs = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
    try {
      final first = await service.pullAndReplay(dealerId: dealerId);
      expect(first.isSuccess, isTrue, reason: first.errorMessage);
      expect(
        logs.where((log) => log.contains('Historical reversal repair failed')),
        hasLength(1),
      );
      final pullsAfterFirst = client.pullCount;

      final second = await service.pullAndReplay(dealerId: dealerId);
      expect(second.isSuccess, isTrue, reason: second.errorMessage);
      expect(
        logs.where((log) => log.contains('Historical reversal repair failed')),
        hasLength(1),
      );
      // The failed audit is not retried in the same app session.
      expect(client.pullCount, pullsAfterFirst + 1);
    } finally {
      debugPrint = originalDebugPrint;
    }
  });
}
