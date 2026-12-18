import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../accounting/projections_providers.dart';
import '../../database/app_database.dart';
import '../../identity/deal_number.dart';
import '../../identity/uuid_service.dart';
import '../../types/business_date.dart';
import '../../supabase_client/providers/supabase_providers.dart';
import '../models/cloud_sync_event.dart';
import '../models/payload_hash.dart';
import '../models/sync_conflict.dart';
import '../providers/sync_providers.dart';
import 'cloud_pull_client.dart';
import 'cloud_master_data_pull.dart';
import 'correction_history_outbox.dart';
import 'dependency_ordering_service.dart';
import 'network_connectivity_service.dart';
import 'remote_financial_references.dart';
import 'mutable_record_replay.dart';
import 'mutable_record_sync.dart';
import 'sync_conflict_policy.dart';

/// Result summary of a cloud pull and projection replay execution (CT-080 / CT-081).
@immutable
class CloudPullResult {
  const CloudPullResult({
    required this.eventsPulled,
    required this.eventsApplied,
    required this.eventsSkippedDuplicate,
    this.eventsConflictFlagged = 0,
    this.eventsRequeued = 0,
    this.lastCursor,
    this.errorMessage,
    this.isSuccess = true,
    this.isComplete = true,
  });

  const CloudPullResult.offline()
    : eventsPulled = 0,
      eventsApplied = 0,
      eventsSkippedDuplicate = 0,
      eventsConflictFlagged = 0,
      eventsRequeued = 0,
      lastCursor = null,
      errorMessage = 'Device is currently offline.',
      isSuccess = false,
      isComplete = false;

  const CloudPullResult.failure(this.errorMessage)
    : eventsPulled = 0,
      eventsApplied = 0,
      eventsSkippedDuplicate = 0,
      eventsConflictFlagged = 0,
      eventsRequeued = 0,
      lastCursor = null,
      isSuccess = false,
      isComplete = false;

  final int eventsPulled;
  final int eventsApplied;
  final int eventsSkippedDuplicate;
  final int eventsConflictFlagged;
  final int eventsRequeued;
  final String? lastCursor;
  final String? errorMessage;
  final bool isSuccess;

  /// False when the page limit was reached before the cloud stream was drained.
  final bool isComplete;
}

/// Thrown when a reversal event fails replay validation before any local
/// write. [isTransientParent] marks failures caused by a parent record that
/// has not been replayed yet; those events are requeued instead of flagged.
class ReversalReplayException implements Exception {
  const ReversalReplayException(this.message, {this.isTransientParent = false});

  final String message;
  final bool isTransientParent;

  @override
  String toString() => message;
}

/// Service orchestrating incremental cloud event pulls, deduplication, conflict policy, and projection replay (CT-080 / CT-081 / SY-03 / SY-04).
///
/// Invariants:
/// - Pulls ordered events chronologically by cursor/watermark.
/// - Duplicate operations already processed in local inbox_dedup are skipped without re-posting.
/// - Never overwrites absolute balances directly; applies append-only journal legs so projections
///   naturally converge to mathematical consistency across devices (SY-03).
/// - Divergent mutations against posted financial records are flagged as conflicts; NO Last-Write-Wins (CT-081 / SY-04).
/// - Events referencing missing parent aggregates are requeued until the parent is available (CT-081).
class CloudPullService {
  CloudPullService({
    required this.db,
    required this.pullClient,
    required this.projectionsService,
    this._masterDataPull,
    this._masterDataPublisher,
    DependencyOrderingService? dependencyService,
    SyncConflictPolicy? conflictPolicy,
    NetworkConnectivityService? connectivityService,
  }) : _dependencyService =
           dependencyService ?? DependencyOrderingService(db: db),
       _conflictPolicy = conflictPolicy ?? SyncConflictPolicy(db: db),
       _connectivity =
           connectivityService ?? ControllableNetworkConnectivityService();

  final AppDatabase db;
  final CloudPullClient pullClient;
  final ProjectionsService projectionsService;
  final CloudMasterDataPull? _masterDataPull;
  final SupabaseRemoteFinancialReferences? _masterDataPublisher;
  final DependencyOrderingService _dependencyService;
  final SyncConflictPolicy _conflictPolicy;
  final NetworkConnectivityService _connectivity;
  Future<CloudPullResult>? _activePull;

  /// Whether a pull-and-replay run is currently in flight.
  bool get isPulling => _activePull != null;

  /// Pulls all events after the current local watermark cursor and replays them into local SQLite.
  Future<CloudPullResult> pullAndReplay({
    required String dealerId,
    int limit = 100,
    int maxPages = 50,
  }) {
    final active = _activePull;
    if (active != null) return active;
    late final Future<CloudPullResult> pull;
    pull = _pullAndReplay(dealerId: dealerId, limit: limit, maxPages: maxPages)
        .whenComplete(() {
          if (identical(_activePull, pull)) {
            _activePull = null;
          }
        });
    _activePull = pull;
    return pull;
  }

  /// Repairs draft rows left behind by older replay code after their posted
  /// financial events were already applied. The cloud event and local journal
  /// are required; this never creates another posting or changes posted rows.
  Future<int> repairCompletedDealDrafts({required String dealerId}) async {
    final needed = <String, Set<String>>{};
    final expectedIds = <String, String>{};
    for (final deal
        in await (db.select(db.deals)..where(
              (d) => d.dealerId.equals(dealerId) & d.status.equals('completed'),
            ))
            .get()) {
      final purchase = await (db.select(
        db.purchases,
      )..where((p) => p.dealId.equals(deal.id))).getSingleOrNull();
      final sale =
          await (db.select(db.sales)..where(
                (s) => s.dealId.equals(deal.id) & s.status.equals('finalized'),
              ))
              .getSingleOrNull();
      final missing = <String>{};
      if (purchase == null || purchase.status == 'draft') {
        missing.add('PURCHASE_CONFIRMED');
        if (purchase != null) {
          expectedIds['${deal.id}:PURCHASE_CONFIRMED'] = purchase.id;
        }
      } else if (purchase.status != 'posted') {
        throw StateError(
          'Deal ${deal.dealNumber} has a non-draft purchase conflict.',
        );
      }
      if (sale == null || sale.status == 'draft') {
        missing.add('SALE_FINALIZED');
        if (sale != null) {
          expectedIds['${deal.id}:SALE_FINALIZED'] = sale.id;
        }
      } else if (sale.status != 'finalized') {
        throw StateError(
          'Deal ${deal.dealNumber} has a non-draft sale conflict.',
        );
      }
      if (missing.isNotEmpty) {
        needed[deal.id] = missing;
      }
    }
    if (needed.isEmpty) return 0;

    final found = <String, CloudSyncEvent>{};
    String? cursor;
    for (var pageNumber = 0; pageNumber < 1000; pageNumber++) {
      final page = await pullClient.pullEvents(
        dealerId: dealerId,
        afterCursor: cursor,
        limit: 100,
      );
      if (page.isEmpty) break;
      for (final event in page) {
        final dealId =
            event.payload['deal_id']?.toString() ?? event.aggregateId;
        final requiredTypes = needed[dealId];
        if (event.dealerId != dealerId ||
            requiredTypes == null ||
            !requiredTypes.contains(event.eventType)) {
          continue;
        }
        final key = '$dealId:${event.eventType}';
        final recordId = event
            .payload[event.eventType == 'SALE_FINALIZED'
                ? 'sale_id'
                : 'purchase_id']
            ?.toString();
        final expectedId = expectedIds[key];
        if (expectedId != null && recordId != expectedId) continue;
        if (found.containsKey(key) && expectedId == null) {
          throw StateError(
            'More than one cloud event could repair deal $dealId.',
          );
        }
        found[key] = event;
      }
      cursor = page.last.cursor;
      if (page.length < 100) break;
    }

    for (final entry in needed.entries) {
      for (final type in entry.value) {
        final event = found['${entry.key}:$type'];
        if (event == null) {
          throw StateError(
            'Cloud history cannot repair completed deal ${entry.key}.',
          );
        }
        final localJournal =
            await (db.select(db.journalEntries)..where(
                  (j) => j.operationId.equals(event.operationId.toLowerCase()),
                ))
                .getSingleOrNull();
        if (localJournal == null) {
          throw StateError('Posted journal is missing for deal ${entry.key}.');
        }
      }
    }

    await db.transaction(() async {
      for (final entry in needed.entries) {
        for (final type in ['PURCHASE_CONFIRMED', 'SALE_FINALIZED']) {
          if (!entry.value.contains(type)) continue;
          await _applyDomainPayload(found['${entry.key}:$type']!);
        }
      }
    });
    return needed.length;
  }

  // Scan historical events once per service instance/dealer, after the
  // normal pull has drained.
  final _reconciledDealers = <String>{};

  // Dealers whose repair pass raised on genuinely corrupt data during this
  // app session. Recorded so the audit is not retried (or logged) every pull
  // cycle; a fresh service instance (next app start) retries it.
  final _failedRepairDealers = <String>{};

  /// Repair previously processed pure purchase/sale reversals produced by
  /// older clients. Only mutable domain projections are corrected; neither
  /// financial journal entries nor their lines are rewritten.
  Future<int> repairHistoricalDealReversals({required String dealerId}) async {
    final events = <CloudSyncEvent>[];
    String? cursor;
    while (true) {
      final page = await pullClient.pullEvents(
        dealerId: dealerId,
        afterCursor: cursor,
        limit: 100,
      );
      if (page.isEmpty) break;
      if (page.any((event) => event.dealerId != dealerId) ||
          page.last.cursor == cursor) {
        throw StateError('Invalid cloud history during financial review.');
      }
      events.addAll(page);
      cursor = page.last.cursor;
      if (page.length < 100) break;
    }
    final byOperation = {
      for (final event in events) event.operationId.toLowerCase(): event,
    };
    final byJournal = {
      for (final event in events)
        if (event.journalEntry != null) event.journalEntry!.id: event,
    };

    List<String> cloudLegs(
      CloudJournalEntryDto journal, {
      bool inverse = false,
    }) {
      return [
        for (final line in journal.lines)
          jsonEncode([
            line.accountId?.toLowerCase(),
            line.partyId?.toLowerCase(),
            line.accountType,
            inverse ? line.creditPaisa : line.debitPaisa,
            inverse ? line.debitPaisa : line.creditPaisa,
          ]),
      ]..sort();
    }

    Future<List<String>> localLegs(String id) async {
      final lines = await (db.select(
        db.journalLines,
      )..where((line) => line.entryId.equals(id))).get();
      return [
        for (final line in lines)
          jsonEncode([
            line.accountId?.toLowerCase(),
            line.partyId?.toLowerCase(),
            line.accountType,
            line.debitPaisa,
            line.creditPaisa,
          ]),
      ]..sort();
    }

    return db.transaction(() async {
      var repaired = 0;
      for (final event in events) {
        if (event.eventType != 'FINANCIAL_REVERSAL_POSTED' ||
            event.payload['has_replacement'] == true ||
            event.payload['reopen_sale'] == true) {
          continue;
        }
        // Do not repair events that arrived after this pull's watermark.
        // Their normal replay will apply both the posting and its projection.
        final processed =
            await (db.select(db.inboxDedup)..where(
                  (row) =>
                      row.operationId.equals(event.operationId.toLowerCase()),
                ))
                .getSingleOrNull();
        if (processed == null) continue;
        final incoming = event.journalEntry;
        final originalOp = event.payload['original_operation_id']
            ?.toString()
            .toLowerCase();
        final linkedId = incoming?.reversalOfEntryId;
        final original = originalOp == null
            ? byJournal[linkedId]
            : byOperation[originalOp];
        if (original == null ||
            (original.eventType != 'SALE_FINALIZED' &&
                original.eventType != 'PURCHASE_CONFIRMED')) {
          continue;
        }
        final isSale = original.eventType == 'SALE_FINALIZED';
        final targetType = isSale ? 'sale' : 'purchase';
        final targetId = original.payload[isSale ? 'sale_id' : 'purchase_id']
            ?.toString();
        final dealId = original.payload['deal_id']?.toString();
        if (targetId == null || dealId == null) {
          throw StateError('Historical reversal is missing its original deal.');
        }
        final deal =
            await (db.select(db.deals)..where(
                  (row) =>
                      row.id.equals(dealId) & row.dealerId.equals(dealerId),
                ))
                .getSingleOrNull();
        if (deal == null) {
          final localOriginalJournal =
              await (db.select(db.journalEntries)..where(
                    (row) => row.operationId.equals(
                      original.operationId.toLowerCase(),
                    ),
                  ))
                  .getSingleOrNull();
          final localReversalJournal =
              await (db.select(db.journalEntries)..where(
                    (row) =>
                        row.operationId.equals(event.operationId.toLowerCase()),
                  ))
                  .getSingleOrNull();
          if (localOriginalJournal == null && localReversalJournal == null) {
            // Neither the deal nor either journal was replayed locally, so
            // there is no historical posting to reconcile.
            continue;
          }
          // The deal is gone while financial journals remain: flag a single
          // review item and keep the pull healthy. Never rewrite journals.
          await _recordOrphanedReversalConflict(
            dealId: dealId,
            originalOperationId: original.operationId.toLowerCase(),
            reversalOperationId: event.operationId.toLowerCase(),
          );
          continue;
        }
        final sale = isSale
            ? await (db.select(db.sales)..where(
                    (row) =>
                        row.id.equals(targetId) & row.dealId.equals(dealId),
                  ))
                  .getSingleOrNull()
            : null;
        final purchase = await (db.select(
          db.purchases,
        )..where((row) => row.dealId.equals(dealId))).getSingleOrNull();
        if (purchase == null ||
            (isSale && sale == null) ||
            (!isSale && purchase.id != targetId)) {
          throw StateError('Historical reversal record is missing locally.');
        }
        final status = isSale ? sale!.status : purchase.status;
        if (status == 'reversed') continue;
        final source = original.journalEntry;
        final expectedOperation = original.operationId.toLowerCase();
        final recordOperation = isSale
            ? sale!.operationId
            : purchase.operationId;
        final localOriginal =
            await (db.select(db.journalEntries)
                  ..where((row) => row.operationId.equals(expectedOperation)))
                .getSingleOrNull();
        final localReversal =
            await (db.select(db.journalEntries)..where(
                  (row) =>
                      row.operationId.equals(event.operationId.toLowerCase()),
                ))
                .getSingleOrNull();

        // Local journal UUIDs may differ from server UUIDs on the authoring
        // device. Match operations, then compare every financial leg.
        if (source == null ||
            incoming == null ||
            source.lines.isEmpty ||
            incoming.lines.isEmpty ||
            source.reversalOfEntryId != null ||
            (linkedId != null && linkedId != source.id) ||
            (event.payload['domain_target_type'] != null &&
                event.payload['domain_target_type'] != targetType) ||
            (event.payload['domain_target_id'] != null &&
                event.payload['domain_target_id'] != targetId) ||
            (event.payload['deal_id'] != null &&
                event.payload['deal_id'] != dealId) ||
            recordOperation != expectedOperation ||
            localOriginal == null ||
            localReversal == null ||
            (localReversal.reversalOfEntryId != null &&
                localReversal.reversalOfEntryId != localOriginal.id) ||
            !listEquals(
              cloudLegs(source, inverse: true),
              cloudLegs(incoming),
            ) ||
            !listEquals(await localLegs(localOriginal.id), cloudLegs(source)) ||
            !listEquals(
              await localLegs(localReversal.id),
              cloudLegs(incoming),
            )) {
          throw StateError(
            'Financial review required for deal ${deal.dealNumber}. '
            'The original and reversal records do not agree.',
          );
        }
        final linkedReversals =
            await (db.select(db.journalEntries)..where(
                  (row) => row.reversalOfEntryId.equals(localOriginal.id),
                ))
                .get();
        if (linkedReversals.any((row) => row.id != localReversal.id)) {
          throw StateError('Duplicate reversal for deal ${deal.dealNumber}.');
        }
        if ((isSale &&
                (status != 'finalized' || purchase.status != 'posted')) ||
            (!isSale && status != 'posted')) {
          throw StateError('Unexpected status for deal ${deal.dealNumber}.');
        }
        final active =
            await (db.select(db.sales)..where(
                  (row) =>
                      row.dealId.equals(dealId) &
                      row.status.equals('finalized'),
                ))
                .get();
        if (isSale
            ? active.length != 1 || active.single.id != targetId
            : active.isNotEmpty) {
          throw StateError(
            'Conflicting active sale for deal ${deal.dealNumber}.',
          );
        }
        final lots = await (db.select(
          db.virtualInventoryLots,
        )..where((row) => row.dealId.equals(dealId))).get();
        if (lots.length != 1) {
          throw StateError('Inventory review required for ${deal.dealNumber}.');
        }
        await _applyReversalDomainPayload(
          CloudSyncEvent(
            id: event.id,
            operationId: event.operationId,
            dealerId: event.dealerId,
            aggregateType: event.aggregateType,
            aggregateId: event.aggregateId,
            eventType: event.eventType,
            payload: {
              ...event.payload,
              'domain_target_type': targetType,
              'domain_target_id': targetId,
              'deal_id': dealId,
            },
            createdAt: event.createdAt,
            cursor: event.cursor,
            journalEntry: incoming,
          ),
        );
        repaired++;
      }
      return repaired;
    });
  }

  /// Records a single financial-review item when a historical reversal
  /// references a deal that is absent locally but whose journals were already
  /// replayed. Journal rows are never modified. Deduplicated by reversal
  /// operation so repeated audits cannot spam the conflicts table.
  Future<void> _recordOrphanedReversalConflict({
    required String dealId,
    required String originalOperationId,
    required String reversalOperationId,
  }) async {
    final existing =
        await (db.select(db.syncConflicts)..where(
              (row) =>
                  row.operationId.equals(reversalOperationId) &
                  row.conflictType.equals(
                    ConflictType.postedFinancialDivergence.dbValue,
                  ),
            ))
            .getSingleOrNull();
    if (existing != null) return;
    await db
        .into(db.syncConflicts)
        .insert(
          SyncConflictsCompanion.insert(
            id: const UuidService().generate(),
            operationId: reversalOperationId,
            conflictType: ConflictType.postedFinancialDivergence.dbValue,
            detailsJson: jsonEncode({
              'aggregate_type': 'DEAL',
              'aggregate_id': dealId,
              'deal_id': dealId,
              'original_operation_id': originalOperationId,
              'reversal_operation_id': reversalOperationId,
              'reason':
                  'Historical reversal deal is missing locally while its '
                  'journal entries exist. Financial review required.',
            }),
            createdAt: DateTime.now(),
          ),
        );
  }

  Future<CloudPullResult> _pullAndReplay({
    required String dealerId,
    required int limit,
    required int maxPages,
  }) async {
    // 1. Connectivity check
    if (!_connectivity.isOnline) {
      return const CloudPullResult.offline();
    }

    try {
      await _queueLegacyExpenseDetails(dealerId);
      await CorrectionHistoryOutbox(db: db).enqueueMissingForDealer(dealerId);
      await _masterDataPublisher?.publishAllMasters();
      await _masterDataPull?.pull(dealerId: dealerId);
      for (final queued in await db.select(db.syncDependencyQueue).get()) {
        await _processResolvedDependencies(
          queued.missingAggregateType,
          queued.missingAggregateId,
        );
      }
      // 2. Fetch current pull watermark cursor
      final watermark = await getPullWatermark();
      String? latestCursor = watermark?.lastCursor;

      int totalPulled = 0;
      int totalApplied = 0;
      int totalDuplicates = 0;
      int totalConflicts = 0;
      int totalRequeued = 0;

      bool hasMore = true;
      int pageCount = 0;

      while (hasMore && pageCount < maxPages) {
        pageCount++;

        // 3. Pull events from remote stream
        final events = await pullClient.pullEvents(
          dealerId: dealerId,
          afterCursor: latestCursor,
          limit: limit,
        );

        if (events.isEmpty) {
          hasMore = false;
          break;
        }

        totalPulled += events.length;

        // 4. Process events in chronological causal order
        for (final event in events) {
          final opId = event.operationId.toLowerCase();

          // Check local inbox_dedup
          final existing = await (db.select(
            db.inboxDedup,
          )..where((tbl) => tbl.operationId.equals(opId))).getSingleOrNull();

          if (existing != null) {
            if (existing.payloadHash != null &&
                existing.payloadHash != _cloudEventIntegrityHash(event)) {
              totalConflicts++;
              await _recordIntegrityConflict(
                event,
                'Cloud payload differs from the operation already applied '
                'under this operation ID.',
              );
              await _updatePullWatermark(opId, event.cursor);
              latestCursor = event.cursor;
              continue;
            }
            // Event already applied or authored locally
            totalDuplicates++;
            latestCursor = event.cursor;
            // Advance cursor watermark to avoid re-fetching
            await _updatePullWatermark(opId, event.cursor);
            continue;
          }

          if (event.eventType == MutableRecordSync.eventType) {
            final applied = await db.transaction(() async {
              final accepted = await MutableRecordReplay(db).apply(event);
              if (!accepted) return false;
              await db
                  .into(db.inboxDedup)
                  .insert(
                    InboxDedupCompanion.insert(
                      operationId: opId,
                      processedAt: DateTime.now(),
                      payloadHash: Value(_cloudEventIntegrityHash(event)),
                    ),
                  );
              await _updatePullWatermark(opId, event.cursor);
              return true;
            });
            latestCursor = event.cursor;
            if (applied) {
              totalApplied++;
              await _processResolvedDependencies(
                event.aggregateType.toUpperCase(),
                event.aggregateId,
              );
              if (event.aggregateType.toUpperCase() == 'BANK_ACCOUNT') {
                await _processResolvedDependencies(
                  'ACCOUNT',
                  event.aggregateId,
                );
              }
              if (event.aggregateType.toUpperCase() == 'DRAFT_DEAL') {
                await _processResolvedDependencies('DEAL', event.aggregateId);
              }
            } else {
              totalConflicts++;
              await _updatePullWatermark(opId, event.cursor);
            }
            continue;
          }

          // 1. Conflict Evaluation: No Financial Last-Write-Wins (CT-081 / SEC-FIN-04)
          final conflictEval = await _conflictPolicy.evaluateFinancialMutation(
            event,
          );
          if (conflictEval.hasConflict) {
            totalConflicts++;
            latestCursor = event.cursor;
            // Advance watermark so sync does not stall, but do NOT apply the divergent financial mutation
            await _updatePullWatermark(opId, event.cursor);
            continue;
          }
          if (conflictEval.status == FinancialConflictStatus.idempotentMatch) {
            totalDuplicates++;
            await db.transaction(() async {
              await db
                  .into(db.inboxDedup)
                  .insert(
                    InboxDedupCompanion.insert(
                      operationId: opId,
                      processedAt: DateTime.now(),
                      payloadHash: Value(_cloudEventIntegrityHash(event)),
                    ),
                  );
              await _updatePullWatermark(opId, event.cursor);
            });
            latestCursor = event.cursor;
            continue;
          }

          // 2. Dependency Check: Requeue missing parents (CT-081)
          final depCheck = await _dependencyService.checkDependencies(event);
          if (!depCheck.isSatisfied) {
            totalRequeued++;
            await _dependencyService.requeueEvent(
              event,
              missingType: depCheck.missingAggregateType!,
              missingId: depCheck.missingAggregateId!,
            );
            latestCursor = event.cursor;
            await _updatePullWatermark(opId, event.cursor);
            continue;
          }

          // Resolve legacy reversal metadata and verify reversal integrity
          // before any local write. Invalid reversal events are requeued or
          // flagged as conflicts; they are never silently applied.
          CloudSyncEvent replayEvent;
          try {
            replayEvent = await _prepareReversalForReplay(event);
            await _validateReversalIntegrity(replayEvent);
          } on ReversalReplayException catch (e) {
            if (e.isTransientParent) {
              totalRequeued++;
              await _dependencyService.requeueEvent(
                event,
                missingType: 'JOURNAL_ENTRY',
                missingId:
                    event.journalEntry?.reversalOfEntryId ??
                    event.payload['original_entry_id']?.toString() ??
                    opId,
              );
              latestCursor = event.cursor;
              await _updatePullWatermark(opId, event.cursor);
              continue;
            }
            totalConflicts++;
            await _recordIntegrityConflict(event, e.message);
            await _updatePullWatermark(opId, event.cursor);
            latestCursor = event.cursor;
            continue;
          }

          // Apply new event atomically in local transaction
          await db.transaction(() async {
            // A. Insert Double-Entry Journal Entry & Lines (if present)
            final je = replayEvent.journalEntry;
            if (je != null) {
              await db
                  .into(db.journalEntries)
                  .insert(
                    JournalEntriesCompanion.insert(
                      id: je.id,
                      operationId: opId,
                      accountingDate: je.accountingDate,
                      memo: Value(je.memo),
                      reversalOfEntryId: Value(je.reversalOfEntryId),
                      isReversed: Value(je.isReversed),
                      createdAt: event.createdAt,
                    ),
                  );

              for (final line in je.lines) {
                await db
                    .into(db.journalLines)
                    .insert(
                      JournalLinesCompanion.insert(
                        id: line.id,
                        entryId: je.id,
                        accountId: Value(line.accountId),
                        partyId: Value(line.partyId),
                        accountType: line.accountType,
                        debitPaisa: Value(line.debitPaisa),
                        creditPaisa: Value(line.creditPaisa),
                        memo: Value(line.memo),
                      ),
                    );
              }
            }

            // B. Idempotently update domain entities from payload (if applicable)
            await _applyDomainPayload(replayEvent);

            // C. Record in local inbox_dedup
            await db
                .into(db.inboxDedup)
                .insert(
                  InboxDedupCompanion.insert(
                    operationId: opId,
                    processedAt: DateTime.now(),
                    payloadHash: Value(_cloudEventIntegrityHash(event)),
                  ),
                );

            // D. Record pull watermark
            await _updatePullWatermark(opId, event.cursor);
          });

          // 3. Process any child events that were waiting for this parent aggregate
          await _processResolvedDependencies(
            event.aggregateType.toUpperCase(),
            event.aggregateId,
          );
          await _processResolvedDependencies('OPERATION', opId);
          final appliedJournalId = replayEvent.journalEntry?.id;
          if (appliedJournalId != null && appliedJournalId.isNotEmpty) {
            await _processResolvedDependencies(
              'JOURNAL_ENTRY',
              appliedJournalId,
            );
          }
          if (event.eventType == CorrectionHistoryOutbox.eventType) {
            final correctionId =
                event.payload['correction_id']?.toString() ?? event.aggregateId;
            await _processResolvedDependencies('CORRECTION', correctionId);
          }
          if (event.eventType == 'deal.delivery_confirmed') {
            final deliveryId = event.payload['deliveryId']?.toString();
            if (deliveryId != null) {
              await _processResolvedDependencies('DELIVERY', deliveryId);
            }
          }

          latestCursor = event.cursor;
          totalApplied++;
        }

        if (events.length < limit) {
          hasMore = false;
        }
      }

      final unresolved = await db.select(db.syncDependencyQueue).get();
      if (!hasMore &&
          unresolved.isEmpty &&
          totalConflicts == 0 &&
          !_reconciledDealers.contains(dealerId) &&
          !_failedRepairDealers.contains(dealerId)) {
        try {
          await repairHistoricalDealReversals(dealerId: dealerId);
          _reconciledDealers.add(dealerId);
        } catch (e) {
          // Historical repair is a best-effort audit over immutable posted
          // data. A corrupt-data failure must not fail the whole pull, and it
          // is logged at most once per dealer per app session.
          _failedRepairDealers.add(dealerId);
          debugPrint(
            'Historical reversal repair failed for dealer $dealerId; '
            'will retry on next app start: $e',
          );
        }
      }
      return CloudPullResult(
        eventsPulled: totalPulled,
        eventsApplied: totalApplied,
        eventsSkippedDuplicate: totalDuplicates,
        eventsConflictFlagged: totalConflicts,
        eventsRequeued: totalRequeued,
        lastCursor: latestCursor,
        isSuccess: unresolved.isEmpty,
        isComplete: !hasMore,
        errorMessage: unresolved.isEmpty
            ? null
            : '${unresolved.length} cloud event(s) are waiting for missing records.',
      );
    } catch (e) {
      return CloudPullResult.failure(e.toString());
    }
  }

  /// Old expense events carried only a total. Publish the actual local lines
  /// once as a metadata event, with no journal or money movement.
  Future<void> _queueLegacyExpenseDetails(String dealerId) async {
    const uuid = UuidService();
    for (final voucher in await db.select(db.expenseVouchers).get()) {
      if (voucher.dealerId.toLowerCase() != dealerId) continue;
      final original =
          await (db.select(db.syncOutbox)
                ..where((o) => o.operationId.equals(voucher.operationId)))
              .getSingleOrNull();
      if (original == null) continue; // This device did not author the voucher.
      final originalPayload = jsonDecode(original.payloadJson);
      if (originalPayload is Map && originalPayload['lines'] is List) continue;
      final existing =
          await (db.select(db.syncOutbox)..where(
                (o) =>
                    o.aggregateId.equals(voucher.id) &
                    o.eventType.equals('EXPENSE_LINES_SNAPSHOT'),
              ))
              .getSingleOrNull();
      if (existing != null) continue;
      final lines = await (db.select(
        db.expenseLines,
      )..where((l) => l.expenseVoucherId.equals(voucher.id))).get();
      if (lines.isEmpty ||
          lines.fold<int>(0, (sum, line) => sum + line.amountPaisa) !=
              voucher.totalAmountPaisa) {
        throw StateError(
          'Local expense details do not balance for ${voucher.id}.',
        );
      }
      final payload = <String, dynamic>{
        'voucher_id': voucher.id,
        'source_operation_id': voucher.operationId,
        'total_amount_paisa': voucher.totalAmountPaisa,
        'lines': [
          for (final line in lines)
            {
              'id': line.id,
              'category': line.category,
              'deal_id': line.dealId,
              'amount_paisa': line.amountPaisa,
              'notes': line.notes,
            },
        ],
      };
      final operationId = uuid.generateOperationId().value.toLowerCase();
      await db.transaction(() async {
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: uuid.generate(),
                operationId: operationId,
                aggregateType: 'expense_lines',
                aggregateId: voucher.id,
                eventType: 'EXPENSE_LINES_SNAPSHOT',
                payloadJson: jsonEncode(payload),
                payloadHash: Value(computePayloadHash(payload)),
                dealerId: Value(dealerId),
                createdAt: DateTime.now(),
              ),
            );
        await db
            .into(db.inboxDedup)
            .insert(
              InboxDedupCompanion.insert(
                operationId: operationId,
                processedAt: DateTime.now(),
              ),
            );
      });
    }
  }

  /// Updates the stream cursor in sync_watermarks.
  Future<void> _updatePullWatermark(String opId, String cursor) async {
    await db
        .into(db.syncWatermarks)
        .insertOnConflictUpdate(
          SyncWatermarksCompanion.insert(
            streamName: 'cloud_pull',
            lastAckOperationId: Value(opId),
            lastCursor: Value(cursor),
            updatedAt: DateTime.now(),
          ),
        );
  }

  /// Applies specific domain entities from event payloads if present.
  Future<void> _applyDomainPayload(CloudSyncEvent event) async {
    final payload = event.payload;
    if (payload.isEmpty) return;

    if (event.eventType == CorrectionHistoryOutbox.eventType) {
      await _applyCorrectionHistory(event);
      return;
    }

    if (event.eventType == 'FINANCIAL_REVERSAL_POSTED' ||
        event.eventType == 'FINANCIAL_REVERSAL_REISSUED') {
      await _applyReversalDomainPayload(event);
      return;
    }

    if (event.eventType.startsWith('OPENING_BALANCE_')) {
      final goLiveDate = payload['go_live_date']?.toString();
      if (goLiveDate != null) {
        const key = 'GO_LIVE_DATE';
        final existing = await (db.select(
          db.systemSettings,
        )..where((s) => s.key.equals(key))).getSingleOrNull();
        if (existing != null && existing.value != goLiveDate) {
          throw StateError(
            'Cloud go-live date conflicts with this installation.',
          );
        }
        if (existing == null) {
          await db
              .into(db.systemSettings)
              .insert(
                SystemSettingsCompanion.insert(
                  key: key,
                  value: goLiveDate,
                  updatedAt: event.createdAt,
                ),
              );
        }
      }
    }

    final type = event.aggregateType.toUpperCase();

    if (type == 'PAYMENT_VOUCHER' ||
        event.eventType == 'PAYMENT_RECEIVED' ||
        event.eventType == 'PAYMENT_MADE') {
      final voucherId = payload['voucher_id']?.toString() ?? event.aggregateId;
      final existingVoucher = await (db.select(
        db.paymentVouchers,
      )..where((tbl) => tbl.id.equals(voucherId))).getSingleOrNull();

      if (existingVoucher == null &&
          payload.containsKey('account_id') &&
          payload.containsKey('amount_paisa')) {
        await db
            .into(db.paymentVouchers)
            .insert(
              PaymentVouchersCompanion.insert(
                id: voucherId,
                operationId: event.operationId.toLowerCase(),
                dealerId: payload['dealer_id']?.toString() ?? event.dealerId,
                voucherType:
                    payload['voucher_type']?.toString() ??
                    (event.eventType == 'PAYMENT_RECEIVED'
                        ? 'party_receipt_received'
                        : 'party_payment_made'),
                accountId: payload['account_id'].toString(),
                destinationAccountId: Value(
                  payload['destination_account_id']?.toString(),
                ),
                partyId: Value(payload['party_id']?.toString()),
                dealId: Value(payload['deal_id']?.toString()),
                amountPaisa: (payload['amount_paisa'] as num).toInt(),
                paymentDate:
                    payload['payment_date']?.toString() ??
                    event.createdAt.toIso8601String().substring(0, 10),
                notes: Value(payload['notes']?.toString()),
                createdAt: event.createdAt,
              ),
            );
      }
    } else if (type == 'DEAL') {
      final dealId = payload['deal_id']?.toString() ?? event.aggregateId;
      if (event.eventType == 'deal.delivery_confirmed') {
        final id = payload['deliveryId']?.toString();
        if (id == null || id.isEmpty) {
          throw StateError('Delivery event is missing its recorded UUID.');
        }
        await db
            .into(db.deliveries)
            .insert(
              DeliveriesCompanion.insert(
                id: id,
                dealId: dealId,
                deliveredWeightKg: (payload['deliveredWeightKg'] as num)
                    .toInt(),
                shortageKg: Value((payload['shortageKg'] as num).toInt()),
                deliveryDate: payload['deliveryDate'] as String,
                status: payload['status'] as String,
                receiverName: Value(payload['receiverName']?.toString()),
                destinationLocation: Value(
                  payload['destinationLocation']?.toString(),
                ),
                receivingSlipNumber: Value(
                  payload['receivingSlipNumber']?.toString(),
                ),
                notes: Value(payload['notes']?.toString()),
                confirmedAt: DateTime.parse(payload['confirmedAt'] as String),
                createdAt: event.createdAt,
              ),
              mode: InsertMode.insertOrIgnore,
            );
        return;
      }
      if (event.eventType == 'deal.weighment_recorded') {
        final id = payload['weighmentId']?.toString();
        if (id == null || id.isEmpty) {
          throw StateError('Weighment event is missing its recorded UUID.');
        }
        await db
            .into(db.weighments)
            .insert(
              WeighmentsCompanion.insert(
                id: id,
                dealId: dealId,
                grossWeightKg: Value(
                  (payload['grossWeightKg'] as num?)?.toInt(),
                ),
                tareWeightKg: Value((payload['tareWeightKg'] as num?)?.toInt()),
                netWeightKg: (payload['netWeightKg'] as num).toInt(),
                shortageKg: Value((payload['shortageKg'] as num).toInt()),
                weighmentDate: payload['weighmentDate'] as String,
                scaleName: Value(payload['scaleName']?.toString()),
                slipNumber: Value(payload['slipNumber']?.toString()),
                createdAt: DateTime.parse(payload['recordedAt'] as String),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        return;
      }
      if (event.eventType == 'deal.shortage_approved') {
        final deliveryId = payload['deliveryId'] as String;
        final delivery = await (db.select(
          db.deliveries,
        )..where((d) => d.id.equals(deliveryId))).getSingle();
        final reviewNotes = payload['notes']?.toString().trim();
        final reviewDate = payload['reviewDate'] as String;
        await (db.update(
          db.deliveries,
        )..where((d) => d.id.equals(deliveryId))).write(
          DeliveriesCompanion(
            status: const Value('shortage_approved'),
            notes: reviewNotes == null || reviewNotes.isEmpty
                ? const Value.absent()
                : Value(
                    '${delivery.notes ?? ""}\n[Shortage Review Approved $reviewDate]: $reviewNotes'
                        .trim(),
                  ),
          ),
        );
        return;
      }
      if (event.eventType != 'PURCHASE_CONFIRMED' &&
          event.eventType != 'SALE_FINALIZED' &&
          event.eventType != 'OPENING_BALANCE_INVENTORY') {
        return;
      }
      final existingDeal = await (db.select(
        db.deals,
      )..where((tbl) => tbl.id.equals(dealId))).getSingleOrNull();

      final dealNumber = payload['deal_number']?.toString();
      if (dealNumber == null || dealNumber.isEmpty) {
        throw StateError('Deal event is missing its permanent number.');
      }
      final parsedNumber = DealNumber.parse(dealNumber);

      if (existingDeal == null) {
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: dealId,
                dealerId: payload['dealer_id']?.toString() ?? event.dealerId,
                dealNumber: dealNumber,
                devicePrefix: parsedNumber.devicePrefix,
                localSequence: parsedNumber.sequence,
                status: event.eventType == 'SALE_FINALIZED'
                    ? 'completed'
                    : 'pending_sale',
                createdAt: event.createdAt,
                updatedAt: event.createdAt,
              ),
            );
      } else {
        if (existingDeal.dealNumber != dealNumber ||
            existingDeal.dealerId != event.dealerId) {
          throw StateError('Cloud deal identity does not match local deal.');
        }
        if (event.eventType == 'SALE_FINALIZED') {
          await (db.update(
            db.deals,
          )..where((tbl) => tbl.id.equals(dealId))).write(
            DealsCompanion(
              status: const Value('completed'),
              updatedAt: Value(event.createdAt),
              closedAt: Value(event.createdAt),
            ),
          );
        } else if (event.eventType == 'PURCHASE_CONFIRMED' &&
            existingDeal.status == 'draft') {
          await (db.update(
            db.deals,
          )..where((tbl) => tbl.id.equals(dealId))).write(
            DealsCompanion(
              status: const Value('pending_sale'),
              updatedAt: Value(event.createdAt),
            ),
          );
        }
      }

      if (event.eventType == 'OPENING_BALANCE_INVENTORY') {
        final purchaseId = payload['purchase_id']?.toString();
        final supplierId = payload['supplier_party_id']?.toString();
        if (purchaseId == null || supplierId == null) {
          throw StateError(
            'Opening inventory event is missing its purchase record.',
          );
        }
        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: purchaseId,
                operationId: Value(event.operationId.toLowerCase()),
                dealId: dealId,
                supplierPartyId: supplierId,
                purchaseDate: payload['go_live_date'] as String,
                purchasedWeightKg: (payload['weight_kg'] as num).toInt(),
                ratePaisaPerMt: (payload['rate_paisa_per_mt'] as num).toInt(),
                totalAmountPaisa: (payload['cost_basis_paisa'] as num).toInt(),
                mineName: Value(payload['mine_name']?.toString()),
                status: 'posted',
                createdAt: event.createdAt,
              ),
              mode: InsertMode.insertOrIgnore,
            );
        await db
            .into(db.virtualInventoryLots)
            .insert(
              VirtualInventoryLotsCompanion.insert(
                id: payload['inventory_lot_id']?.toString() ?? dealId,
                dealId: dealId,
                weightKg: (payload['weight_kg'] as num).toInt(),
                costBasisPaisa: (payload['cost_basis_paisa'] as num).toInt(),
                createdAt: event.createdAt,
              ),
              mode: InsertMode.insertOrIgnore,
            );
        return;
      }

      if (event.eventType == 'PURCHASE_CONFIRMED' ||
          payload.containsKey('purchase_id')) {
        final purchaseId = payload['purchase_id']?.toString();
        if (purchaseId == null || purchaseId.isEmpty) {
          throw StateError('Purchase event is missing its recorded UUID.');
        }
        final existingPurchase = await (db.select(
          db.purchases,
        )..where((tbl) => tbl.id.equals(purchaseId))).getSingleOrNull();
        final purchaseForDeal = await (db.select(
          db.purchases,
        )..where((tbl) => tbl.dealId.equals(dealId))).getSingleOrNull();
        if (purchaseForDeal != null && purchaseForDeal.id != purchaseId) {
          throw StateError(
            'Cloud purchase UUID differs from the deal purchase.',
          );
        }
        if (existingPurchase == null) {
          await db
              .into(db.purchases)
              .insert(
                PurchasesCompanion.insert(
                  id: purchaseId,
                  operationId: Value(event.operationId.toLowerCase()),
                  dealId: dealId,
                  supplierPartyId: payload['supplier_party_id'] as String,
                  truckId: Value(payload['truck_id']?.toString()),
                  driverId: Value(payload['driver_id']?.toString()),
                  purchaseDate:
                      payload['purchase_date']?.toString() ??
                      event.createdAt.toIso8601String().substring(0, 10),
                  purchasedWeightKg: (payload['purchased_weight_kg'] as num)
                      .toInt(),
                  ratePaisaPerMt: (payload['rate_paisa_per_mt'] as num).toInt(),
                  totalAmountPaisa: (payload['total_amount_paisa'] as num)
                      .toInt(),
                  mineName: Value(payload['mine_name']?.toString()),
                  status: 'posted',
                  createdAt: event.createdAt,
                ),
              );
        } else if (existingPurchase.status == 'draft') {
          if (existingPurchase.dealId != dealId) {
            throw StateError('Draft purchase belongs to another deal.');
          }
          await (db.update(
            db.purchases,
          )..where((tbl) => tbl.id.equals(purchaseId))).write(
            PurchasesCompanion(
              operationId: Value(event.operationId.toLowerCase()),
              supplierPartyId: Value(payload['supplier_party_id'] as String),
              truckId: Value(payload['truck_id']?.toString()),
              driverId: Value(payload['driver_id']?.toString()),
              purchaseDate: Value(
                payload['purchase_date']?.toString() ??
                    event.createdAt.toIso8601String().substring(0, 10),
              ),
              purchasedWeightKg: Value(
                (payload['purchased_weight_kg'] as num).toInt(),
              ),
              ratePaisaPerMt: Value(
                (payload['rate_paisa_per_mt'] as num).toInt(),
              ),
              totalAmountPaisa: Value(
                (payload['total_amount_paisa'] as num).toInt(),
              ),
              mineName: Value(payload['mine_name']?.toString()),
              status: const Value('posted'),
            ),
          );
        } else if (existingPurchase.status != 'posted') {
          throw StateError(
            'Cannot replace a non-draft purchase during replay.',
          );
        }
        await db
            .into(db.virtualInventoryLots)
            .insert(
              VirtualInventoryLotsCompanion.insert(
                id: payload['inventory_lot_id']?.toString() ?? purchaseId,
                dealId: dealId,
                weightKg: (payload['purchased_weight_kg'] as num).toInt(),
                costBasisPaisa: (payload['total_amount_paisa'] as num).toInt(),
                createdAt: event.createdAt,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      if (event.eventType == 'SALE_FINALIZED' ||
          payload.containsKey('sale_id')) {
        final saleId = payload['sale_id']?.toString();
        if (saleId == null || saleId.isEmpty) {
          throw StateError('Sale event is missing its recorded UUID.');
        }
        final existingSale = await (db.select(
          db.sales,
        )..where((tbl) => tbl.id.equals(saleId))).getSingleOrNull();
        final saleForDeal =
            await (db.select(db.sales)..where(
                  (tbl) =>
                      tbl.dealId.equals(dealId) &
                      tbl.status.equals('finalized'),
                ))
                .getSingleOrNull();
        if (saleForDeal != null && saleForDeal.id != saleId) {
          throw StateError('Cloud sale UUID differs from the deal sale.');
        }
        if (existingSale == null) {
          await db
              .into(db.sales)
              .insert(
                SalesCompanion.insert(
                  id: saleId,
                  operationId: Value(event.operationId.toLowerCase()),
                  dealId: dealId,
                  customerPartyId: payload['customer_party_id'] as String,
                  saleDate:
                      payload['sale_date']?.toString() ??
                      event.createdAt.toIso8601String().substring(0, 10),
                  soldWeightKg: (payload['sold_weight_kg'] as num).toInt(),
                  ratePaisaPerMt: (payload['rate_paisa_per_mt'] as num).toInt(),
                  totalAmountPaisa: (payload['total_amount_paisa'] as num)
                      .toInt(),
                  mineNo: Value(payload['mine_no']?.toString()),
                  status: 'finalized',
                  paymentStatus:
                      payload['payment_status']?.toString() ?? 'unpaid',
                  createdAt: event.createdAt,
                ),
              );
        } else if (existingSale.status == 'draft') {
          if (existingSale.dealId != dealId) {
            throw StateError('Draft sale belongs to another deal.');
          }
          await (db.update(
            db.sales,
          )..where((tbl) => tbl.id.equals(saleId))).write(
            SalesCompanion(
              operationId: Value(event.operationId.toLowerCase()),
              customerPartyId: Value(payload['customer_party_id'] as String),
              saleDate: Value(
                payload['sale_date']?.toString() ??
                    event.createdAt.toIso8601String().substring(0, 10),
              ),
              soldWeightKg: Value((payload['sold_weight_kg'] as num).toInt()),
              ratePaisaPerMt: Value(
                (payload['rate_paisa_per_mt'] as num).toInt(),
              ),
              totalAmountPaisa: Value(
                (payload['total_amount_paisa'] as num).toInt(),
              ),
              mineNo: Value(payload['mine_no']?.toString()),
              status: const Value('finalized'),
              paymentStatus: Value(
                payload['payment_status']?.toString() ?? 'unpaid',
              ),
            ),
          );
        } else if (existingSale.status != 'finalized') {
          throw StateError('Cannot replace a non-draft sale during replay.');
        }
        await (db.update(
          db.virtualInventoryLots,
        )..where((lot) => lot.dealId.equals(dealId))).write(
          VirtualInventoryLotsCompanion(
            isReleased: const Value(true),
            releasedAt: Value(event.createdAt),
            cogsAmountPaisa: Value(
              (payload['cogs_amount_paisa'] as num).toInt(),
            ),
          ),
        );
      }
    } else if (type == 'EXPENSE_VOUCHER') {
      final voucherId = payload['voucher_id']?.toString();
      if (voucherId == null || voucherId.isEmpty) {
        throw StateError('Expense event is missing its recorded UUID.');
      }
      final rawAccountId = payload['account_id']?.toString();
      final accountId = (rawAccountId == null || rawAccountId.isEmpty)
          ? null
          : rawAccountId;
      final rawPayeeId = payload['payee_party_id']?.toString();
      final payeePartyId = (rawPayeeId == null || rawPayeeId.isEmpty)
          ? null
          : rawPayeeId;
      final settlementMode =
          payload['settlement_mode']?.toString() ??
          (payeePartyId != null ? 'on_account' : 'paid');
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: voucherId,
              operationId: event.operationId.toLowerCase(),
              dealerId: event.dealerId,
              accountId: Value(accountId),
              settlementMode: Value(settlementMode),
              payeePartyId: Value(payeePartyId),
              totalAmountPaisa: (payload['total_amount_paisa'] as num).toInt(),
              expenseDate: payload['expense_date'] as String,
              description: Value(payload['description']?.toString()),
              createdAt: event.createdAt,
            ),
            mode: InsertMode.insertOrIgnore,
          );
      final lines = payload['lines'];
      if (lines is List) {
        final parsed = lines.cast<Map>();
        final sum = parsed.fold<int>(
          0,
          (total, line) => total + (line['amount_paisa'] as num).toInt(),
        );
        if (sum != (payload['total_amount_paisa'] as num).toInt()) {
          throw StateError('Expense line total does not match its voucher.');
        }
        for (final line in parsed) {
          await db
              .into(db.expenseLines)
              .insert(
                ExpenseLinesCompanion.insert(
                  id: line['id'] as String,
                  expenseVoucherId: voucherId,
                  category: line['category'] as String,
                  dealId: Value(line['deal_id'] as String?),
                  amountPaisa: (line['amount_paisa'] as num).toInt(),
                  notes: Value(line['notes'] as String?),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }
    } else if (event.eventType == 'EXPENSE_LINES_SNAPSHOT') {
      final voucherId = payload['voucher_id'] as String;
      final voucher = await (db.select(
        db.expenseVouchers,
      )..where((v) => v.id.equals(voucherId))).getSingleOrNull();
      if (voucher == null) {
        throw StateError('Expense detail arrived before its voucher.');
      }
      final lines = (payload['lines'] as List).cast<Map>();
      if (lines.fold<int>(
            0,
            (sum, line) => sum + (line['amount_paisa'] as num).toInt(),
          ) !=
          voucher.totalAmountPaisa) {
        throw StateError('Expense detail total does not match its voucher.');
      }
      for (final line in lines) {
        await db
            .into(db.expenseLines)
            .insert(
              ExpenseLinesCompanion.insert(
                id: line['id'] as String,
                expenseVoucherId: voucherId,
                category: line['category'] as String,
                dealId: Value(line['deal_id'] as String?),
                amountPaisa: (line['amount_paisa'] as num).toInt(),
                notes: Value(line['notes'] as String?),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    }
  }

  Future<void> _applyCorrectionHistory(CloudSyncEvent event) async {
    final payload = event.payload;
    final correctionId = payload['correction_id']?.toString();
    if (correctionId == null || correctionId.isEmpty) {
      throw StateError(
        'Correction history event is missing its correction ID.',
      );
    }
    if (event.aggregateId.isNotEmpty && event.aggregateId != correctionId) {
      throw StateError(
        'Correction history event ID does not match its payload.',
      );
    }
    final payloadDealer = payload['dealer_id']?.toString();
    if (payloadDealer != null &&
        payloadDealer.isNotEmpty &&
        payloadDealer.toLowerCase() != event.dealerId.toLowerCase()) {
      throw StateError('Correction history dealer does not match the event.');
    }
    final transactionType = payload['transaction_type']?.toString();
    final originalTransactionId = payload['original_transaction_id']
        ?.toString();
    final reason = payload['reason']?.toString();
    final postingDateRaw = payload['posting_date']?.toString();
    final status = payload['status']?.toString() ?? 'completed';
    if (transactionType == null ||
        transactionType.isEmpty ||
        originalTransactionId == null ||
        originalTransactionId.isEmpty ||
        reason == null ||
        reason.isEmpty ||
        postingDateRaw == null ||
        postingDateRaw.isEmpty ||
        status != 'completed') {
      throw StateError('Correction history event is incomplete.');
    }
    final postingDate = BusinessDate.parse(postingDateRaw).formatIso();
    final rawCreatedAt = payload['created_at']?.toString();
    final createdAt = (DateTime.tryParse(rawCreatedAt ?? '') ?? event.createdAt)
        .toUtc();

    final originalOperationId = payload['original_operation_id']
        ?.toString()
        .toLowerCase();
    final reversalOperationId = payload['reversal_operation_id']
        ?.toString()
        .toLowerCase();
    if (originalOperationId == null ||
        originalOperationId.isEmpty ||
        reversalOperationId == null ||
        reversalOperationId.isEmpty) {
      throw StateError('Correction history event is missing journal links.');
    }
    final originalEntry =
        await (db.select(db.journalEntries)..where(
              (row) =>
                  row.operationId.equals(originalOperationId) &
                  row.reversalOfEntryId.isNull(),
            ))
            .getSingleOrNull();
    final reversalEntry =
        await (db.select(db.journalEntries)
              ..where((row) => row.operationId.equals(reversalOperationId)))
            .getSingleOrNull();
    if (originalEntry == null ||
        reversalEntry == null ||
        reversalEntry.reversalOfEntryId != originalEntry.id) {
      throw StateError('Correction history reversal links do not match.');
    }

    final rawReplacementOperationId = payload['replacement_operation_id']
        ?.toString()
        .toLowerCase();
    final replacementOperationId =
        rawReplacementOperationId == null || rawReplacementOperationId.isEmpty
        ? null
        : rawReplacementOperationId;
    JournalEntry? replacementEntry;
    if (replacementOperationId != null) {
      replacementEntry = replacementOperationId == reversalOperationId
          ? reversalEntry
          : await (db.select(db.journalEntries)..where(
                  (row) => row.operationId.equals(replacementOperationId),
                ))
                .getSingleOrNull();
      if (replacementEntry == null ||
          (replacementEntry.id != reversalEntry.id &&
              replacementEntry.reversalOfEntryId != null)) {
        throw StateError('Correction history replacement link is invalid.');
      }
    }

    final previousCorrectionId = payload['previous_correction_id']?.toString();
    if (previousCorrectionId != null &&
        previousCorrectionId.isNotEmpty &&
        previousCorrectionId == correctionId) {
      throw StateError('Correction history cannot reference itself.');
    }
    if (previousCorrectionId != null && previousCorrectionId.isNotEmpty) {
      final seen = <String>{correctionId};
      String? cursor = previousCorrectionId;
      while (cursor != null && cursor.isNotEmpty) {
        if (!seen.add(cursor)) {
          throw StateError('Correction history contains a predecessor cycle.');
        }
        final previous = await (db.select(
          db.transactionCorrections,
        )..where((row) => row.id.equals(cursor!))).getSingleOrNull();
        if (previous == null) {
          throw StateError('Correction history predecessor is missing.');
        }
        cursor = previous.previousCorrectionId;
      }
    }

    final relatedDealId = payload['related_deal_id']?.toString();
    final replacementDealId = payload['replacement_deal_id']?.toString();
    final replacementTransactionId = payload['replacement_transaction_id']
        ?.toString();
    final replacementSummaryJson = payload['replacement_summary_json']
        ?.toString();

    String? nonEmpty(String? value) =>
        value == null || value.isEmpty ? null : value;

    final companion = TransactionCorrectionsCompanion.insert(
      id: correctionId,
      dealerId: Value(event.dealerId),
      transactionType: transactionType,
      originalTransactionId: originalTransactionId,
      originalOperationId: Value(originalOperationId),
      originalJournalEntryId: Value(originalEntry.id),
      reversalJournalEntryId: Value(reversalEntry.id),
      reversalOperationId: Value(reversalOperationId),
      replacementTransactionId: Value(nonEmpty(replacementTransactionId)),
      replacementOperationId: Value(replacementOperationId),
      replacementJournalEntryId: Value(replacementEntry?.id),
      relatedDealId: Value(nonEmpty(relatedDealId)),
      replacementDealId: Value(nonEmpty(replacementDealId)),
      reason: reason,
      postingDate: postingDate,
      status: Value(status),
      previousCorrectionId: Value(nonEmpty(previousCorrectionId)),
      replacementSummaryJson: Value(nonEmpty(replacementSummaryJson)),
      createdAt: createdAt,
    );

    final existing = await (db.select(
      db.transactionCorrections,
    )..where((row) => row.id.equals(correctionId))).getSingleOrNull();
    if (existing != null) {
      if (!_sameReplayedCorrection(existing, companion)) {
        throw StateError(
          'Correction history $correctionId conflicts with local history.',
        );
      }
      return;
    }
    await db.into(db.transactionCorrections).insert(companion);
    final inserted = await (db.select(
      db.transactionCorrections,
    )..where((row) => row.id.equals(correctionId))).getSingle();
    await CorrectionHistoryOutbox(db: db).trackReplayed(
      inserted,
      operationId: event.operationId,
      payload: payload,
      dealerId: event.dealerId,
      syncedAt: event.createdAt,
    );
  }

  bool _sameReplayedCorrection(
    TransactionCorrection existing,
    TransactionCorrectionsCompanion incoming,
  ) {
    bool eq<T>(Value<T> value, T current) {
      if (!value.present) return true;
      final incomingValue = value.value;
      if (incomingValue is DateTime && current is DateTime) {
        return incomingValue.isAtSameMomentAs(current);
      }
      return incomingValue == current;
    }

    return eq(incoming.transactionType, existing.transactionType) &&
        eq(incoming.originalTransactionId, existing.originalTransactionId) &&
        eq(incoming.originalOperationId, existing.originalOperationId) &&
        eq(incoming.originalJournalEntryId, existing.originalJournalEntryId) &&
        eq(incoming.reversalJournalEntryId, existing.reversalJournalEntryId) &&
        eq(incoming.reversalOperationId, existing.reversalOperationId) &&
        eq(
          incoming.replacementTransactionId,
          existing.replacementTransactionId,
        ) &&
        eq(incoming.replacementOperationId, existing.replacementOperationId) &&
        eq(
          incoming.replacementJournalEntryId,
          existing.replacementJournalEntryId,
        ) &&
        eq(incoming.relatedDealId, existing.relatedDealId) &&
        eq(incoming.replacementDealId, existing.replacementDealId) &&
        eq(incoming.reason, existing.reason) &&
        eq(incoming.postingDate, existing.postingDate) &&
        eq(incoming.status, existing.status) &&
        eq(incoming.previousCorrectionId, existing.previousCorrectionId) &&
        eq(incoming.replacementSummaryJson, existing.replacementSummaryJson) &&
        eq(incoming.dealerId, existing.dealerId) &&
        eq(incoming.createdAt, existing.createdAt);
  }

  Future<void> _applyReversalDomainPayload(CloudSyncEvent event) async {
    final payload = event.payload;
    final targetType = payload['domain_target_type']?.toString();
    final targetId = payload['domain_target_id']?.toString();
    if (targetType == null ||
        targetType.isEmpty ||
        targetId == null ||
        targetId.isEmpty) {
      throw StateError('Reversal event is missing its domain target.');
    }
    final reason = payload['reason']?.toString().trim();
    final dealId = payload['deal_id']?.toString();

    switch (targetType) {
      case 'purchase':
        if (dealId == null || dealId.isEmpty) {
          throw StateError('Purchase reversal is missing its deal reference.');
        }
        final purchase = await (db.select(
          db.purchases,
        )..where((row) => row.id.equals(targetId))).getSingleOrNull();
        if (purchase == null || purchase.dealId != dealId) {
          throw StateError('Purchase reversal target does not match its deal.');
        }
        await (db.update(db.purchases)..where((row) => row.id.equals(targetId)))
            .write(const PurchasesCompanion(status: Value('reversed')));
        await (db.update(
          db.virtualInventoryLots,
        )..where((row) => row.dealId.equals(dealId))).write(
          const VirtualInventoryLotsCompanion(
            isReleased: Value(true),
            releasedAt: Value(null),
            cogsAmountPaisa: Value(null),
          ),
        );
        await _markReplayedDealReversed(dealId, reason, event.createdAt);
        break;
      case 'sale':
        if (dealId == null || dealId.isEmpty) {
          throw StateError('Sale reversal is missing its deal reference.');
        }
        final sale = await (db.select(
          db.sales,
        )..where((row) => row.id.equals(targetId))).getSingleOrNull();
        if (sale == null || sale.dealId != dealId) {
          throw StateError('Sale reversal target does not match its deal.');
        }
        await (db.update(db.sales)..where((row) => row.id.equals(targetId)))
            .write(const SalesCompanion(status: Value('reversed')));
        await (db.update(
          db.virtualInventoryLots,
        )..where((row) => row.dealId.equals(dealId))).write(
          const VirtualInventoryLotsCompanion(
            isReleased: Value(false),
            releasedAt: Value(null),
            cogsAmountPaisa: Value(null),
          ),
        );
        if (payload['reopen_sale'] == true) {
          final purchase =
              await (db.select(db.purchases)..where(
                    (row) =>
                        row.dealId.equals(dealId) & row.status.equals('posted'),
                  ))
                  .getSingleOrNull();
          if (purchase == null) {
            throw StateError('Cannot reopen sale without an active purchase.');
          }
          final activeSale =
              await (db.select(db.sales)..where(
                    (row) =>
                        row.dealId.equals(dealId) &
                        row.status.equals('finalized'),
                  ))
                  .getSingleOrNull();
          if (activeSale != null) {
            throw StateError('Cannot reopen a deal with another active sale.');
          }
          await (db.update(
            db.deals,
          )..where((row) => row.id.equals(dealId))).write(
            DealsCompanion(
              status: const Value('pending_sale'),
              isReversed: const Value(false),
              reversalReason: const Value(null),
              closedAt: const Value(null),
              updatedAt: Value(event.createdAt),
            ),
          );
        } else {
          await _markReplayedDealReversed(dealId, reason, event.createdAt);
        }
        break;
      case 'paymentVoucher':
        await (db.update(
          db.paymentVouchers,
        )..where((row) => row.id.equals(targetId))).write(
          PaymentVouchersCompanion(
            isReversed: const Value(true),
            reversalOfId: Value(payload['original_entry_id']?.toString()),
          ),
        );
        break;
      case 'expenseVoucher':
        await (db.update(db.expenseVouchers)
              ..where((row) => row.id.equals(targetId)))
            .write(const ExpenseVouchersCompanion(isReversed: Value(true)));
        break;
      case 'ownerDrawing':
        await (db.update(db.ownerDrawings)
              ..where((row) => row.id.equals(targetId)))
            .write(const OwnerDrawingsCompanion(isReversed: Value(true)));
        break;
      case 'shortage':
        final delivery = await (db.select(
          db.deliveries,
        )..where((row) => row.id.equals(targetId))).getSingleOrNull();
        if (delivery == null) {
          throw StateError('Shortage reversal target delivery is missing.');
        }
        if (dealId != null && dealId.isNotEmpty && delivery.dealId != dealId) {
          throw StateError('Shortage reversal target does not match its deal.');
        }
        await (db.update(
          db.deliveries,
        )..where((row) => row.id.equals(targetId))).write(
          DeliveriesCompanion(
            status: Value(
              delivery.shortageKg > 0 ? 'delivered_with_shortage' : 'confirmed',
            ),
          ),
        );
        break;
      case 'journalOnly':
        break;
      default:
        throw StateError('Unsupported reversal domain target: $targetType.');
    }
  }

  String _cloudEventIntegrityHash(CloudSyncEvent event) => computePayloadHash({
    'event_type': event.eventType,
    'aggregate_type': event.aggregateType,
    'aggregate_id': event.aggregateId,
    'payload': event.payload,
  });

  Future<void> _recordIntegrityConflict(
    CloudSyncEvent event,
    String reason,
  ) async {
    final operationId = event.operationId.toLowerCase();
    final existing =
        await (db.select(db.syncConflicts)..where(
              (row) =>
                  row.operationId.equals(operationId) &
                  row.conflictType.equals(
                    ConflictType.postedFinancialDivergence.dbValue,
                  ),
            ))
            .getSingleOrNull();
    if (existing != null) return;
    await db
        .into(db.syncConflicts)
        .insert(
          SyncConflictsCompanion.insert(
            id: const UuidService().generate(),
            operationId: operationId,
            conflictType: ConflictType.postedFinancialDivergence.dbValue,
            detailsJson: jsonEncode({
              'aggregate_type': event.aggregateType,
              'aggregate_id': event.aggregateId,
              'event_type': event.eventType,
              'reason': reason,
            }),
            createdAt: DateTime.now(),
          ),
        );
  }

  /// Verifies that a reversal event's original journal link, domain target
  /// and aggregate identifiers agree with locally replayed records before any
  /// immutable journal row is written. Posted journals are never modified.
  Future<void> _validateReversalIntegrity(CloudSyncEvent event) async {
    if (event.eventType != 'FINANCIAL_REVERSAL_POSTED' &&
        event.eventType != 'FINANCIAL_REVERSAL_REISSUED') {
      return;
    }
    final payload = event.payload;
    final targetType = payload['domain_target_type']?.toString() ?? '';
    final targetId = payload['domain_target_id']?.toString() ?? '';
    Never fail(String reason) =>
        throw ReversalReplayException('Reversal ${event.operationId}: $reason');
    Never missing(String reason) => throw ReversalReplayException(
      'Reversal ${event.operationId}: $reason',
      isTransientParent: true,
    );

    if (targetType.isEmpty || targetId.isEmpty) {
      fail('event is missing its domain target.');
    }
    final originalId = event.journalEntry?.reversalOfEntryId ?? '';
    if (originalId.isEmpty) {
      fail('event is missing its original journal link.');
    }
    final original = await (db.select(
      db.journalEntries,
    )..where((row) => row.id.equals(originalId))).getSingleOrNull();
    if (original == null) {
      missing('original journal has not been replayed.');
    }

    final aggregateType = event.aggregateType.toUpperCase();
    final aggregateId = event.aggregateId.toLowerCase();
    final targetLower = targetId.toLowerCase();
    final dealId = payload['deal_id']?.toString() ?? '';

    switch (targetType) {
      case 'purchase':
        final row = await (db.select(
          db.purchases,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        if (row == null) missing('purchase target has not been replayed.');
        if ((row.operationId ?? '').toLowerCase() !=
            original.operationId.toLowerCase()) {
          fail('purchase target does not match its original journal.');
        }
        if (dealId.isEmpty || row.dealId != dealId) {
          fail('purchase target does not match its deal.');
        }
        if (aggregateType == 'DEAL' && aggregateId != dealId.toLowerCase()) {
          fail('aggregate does not match its deal.');
        }
        break;
      case 'sale':
        final row = await (db.select(
          db.sales,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        if (row == null) missing('sale target has not been replayed.');
        if ((row.operationId ?? '').toLowerCase() !=
            original.operationId.toLowerCase()) {
          fail('sale target does not match its original journal.');
        }
        if (dealId.isEmpty || row.dealId != dealId) {
          fail('sale target does not match its deal.');
        }
        if (aggregateType == 'DEAL' && aggregateId != dealId.toLowerCase()) {
          fail('aggregate does not match its deal.');
        }
        break;
      case 'paymentVoucher':
        final row = await (db.select(
          db.paymentVouchers,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        if (row == null) missing('payment target has not been replayed.');
        if (row.operationId.toLowerCase() !=
            original.operationId.toLowerCase()) {
          fail('payment target does not match its original journal.');
        }
        if (row.dealerId.toLowerCase() != event.dealerId.toLowerCase()) {
          fail('payment target belongs to another dealer.');
        }
        if (aggregateType == 'PAYMENT_VOUCHER' && aggregateId != targetLower) {
          fail('aggregate does not match its payment target.');
        }
        break;
      case 'expenseVoucher':
        final row = await (db.select(
          db.expenseVouchers,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        if (row == null) missing('expense target has not been replayed.');
        if (row.operationId.toLowerCase() !=
            original.operationId.toLowerCase()) {
          fail('expense target does not match its original journal.');
        }
        if (row.dealerId.toLowerCase() != event.dealerId.toLowerCase()) {
          fail('expense target belongs to another dealer.');
        }
        if (aggregateType == 'EXPENSE_VOUCHER' && aggregateId != targetLower) {
          fail('aggregate does not match its expense target.');
        }
        break;
      case 'ownerDrawing':
        final row = await (db.select(
          db.ownerDrawings,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        if (row == null) missing('drawing target has not been replayed.');
        if (row.operationId.toLowerCase() !=
            original.operationId.toLowerCase()) {
          fail('drawing target does not match its original journal.');
        }
        if (row.dealerId.toLowerCase() != event.dealerId.toLowerCase()) {
          fail('drawing target belongs to another dealer.');
        }
        if (aggregateType == 'OWNER_DRAWING' && aggregateId != targetLower) {
          fail('aggregate does not match its drawing target.');
        }
        break;
      case 'shortage':
        final row = await (db.select(
          db.deliveries,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        if (row == null) {
          missing('shortage delivery target has not been replayed.');
        }
        if (dealId.isNotEmpty && row.dealId != dealId) {
          fail('shortage delivery does not match its deal.');
        }
        if (aggregateId != targetLower) {
          fail('aggregate does not match its delivery target.');
        }
        break;
      case 'journalOnly':
        break;
      default:
        fail('has an unsupported domain target: $targetType.');
    }
  }

  /// Normalize legacy reversal metadata before any journal row is inserted.
  /// The posted journal headers and lines are never updated or deleted.
  Future<CloudSyncEvent> _prepareReversalForReplay(CloudSyncEvent event) async {
    if (event.eventType != 'FINANCIAL_REVERSAL_POSTED' &&
        event.eventType != 'FINANCIAL_REVERSAL_REISSUED') {
      return event;
    }
    final payload = Map<String, dynamic>.of(event.payload);
    final targetType = payload['domain_target_type']?.toString();
    final targetId = payload['domain_target_id']?.toString();
    if (targetType != null &&
        targetType.isNotEmpty &&
        targetId != null &&
        targetId.isNotEmpty) {
      return event;
    }

    final originalJournalId = await _resolveLegacyReversal(event, payload);
    final journal = event.journalEntry!;
    return CloudSyncEvent(
      id: event.id,
      operationId: event.operationId,
      dealerId: event.dealerId,
      aggregateType: event.aggregateType,
      aggregateId: event.aggregateId,
      eventType: event.eventType,
      payload: payload,
      createdAt: event.createdAt,
      cursor: event.cursor,
      journalEntry: CloudJournalEntryDto(
        id: journal.id,
        operationId: journal.operationId,
        accountingDate: journal.accountingDate,
        memo: journal.memo,
        reversalOfEntryId: originalJournalId,
        isReversed: journal.isReversed,
        lines: journal.lines,
      ),
    );
  }

  /// Legacy clients emitted journal-only reversal metadata even for domain
  /// transactions. Recover the target from the original authoritative event,
  /// never by guessing a domain type or skipping a financial posting.
  ///
  /// Resolution runs before any local write. Transient parent failures are
  /// requeued for a later pull; permanent failures become flagged integrity
  /// conflicts. Posted journals are never modified.
  Future<String> _resolveLegacyReversal(
    CloudSyncEvent event,
    Map<String, dynamic> payload,
  ) async {
    Never fail(String reason, {bool transientParent = false}) =>
        throw ReversalReplayException(
          'Legacy reversal ${event.operationId}: $reason. '
          'Recovery requires review.',
          isTransientParent: transientParent,
        );

    final reversal = event.journalEntry;
    final oldEntryId = payload['original_entry_id']?.toString();
    final oldOperationId = payload['original_operation_id']?.toString();
    final originalDate = payload['original_accounting_date']?.toString();
    if (event.eventType != 'FINANCIAL_REVERSAL_POSTED' ||
        event.aggregateType.toUpperCase() != 'JOURNAL_ENTRY' ||
        payload['has_replacement'] != false ||
        reversal == null ||
        reversal.lines.isEmpty ||
        oldEntryId == null ||
        oldEntryId.isEmpty ||
        originalDate == null ||
        originalDate.isEmpty) {
      fail('unsupported or incomplete historical reversal');
    }

    // Compare the complete multiset of journal legs, including account and
    // party identities. Equal totals alone cannot establish a reversal.
    List<String> signature(
      CloudJournalEntryDto journal, {
      bool inverse = false,
    }) {
      final legs = <String>[
        for (final line in journal.lines)
          jsonEncode([
            line.accountId?.toLowerCase(),
            line.partyId?.toLowerCase(),
            line.accountType,
            inverse ? line.creditPaisa : line.debitPaisa,
            inverse ? line.debitPaisa : line.creditPaisa,
          ]),
      ];
      legs.sort();
      return legs;
    }

    final reversedSignature = signature(reversal);
    bool isExactInverse(CloudJournalEntryDto original) {
      if (original.lines.isEmpty ||
          original.accountingDate != originalDate ||
          original.reversalOfEntryId != null) {
        return false;
      }
      final expected = signature(original, inverse: true);
      return listEquals(expected, reversedSignature);
    }

    // The server's journal FK is authoritative; older payloads may refer to
    // a device-local UUID instead. An explicit operation ID must also agree.
    final linkedId = reversal.reversalOfEntryId;
    final history = <CloudSyncEvent>[];
    String? cursor;
    var reachedReversal = false;
    for (var pageNumber = 0; pageNumber < 1000; pageNumber++) {
      final page = await pullClient.pullEvents(
        dealerId: event.dealerId,
        afterCursor: cursor,
        limit: 100,
      );
      if (page.isEmpty) break;
      for (final candidate in page) {
        if (candidate.dealerId != event.dealerId) {
          fail('cloud history belongs to a different dealer');
        }
        if (candidate.id == event.id &&
            candidate.operationId == event.operationId) {
          reachedReversal = true;
          break;
        }
        if (candidate.journalEntry != null) history.add(candidate);
      }
      if (reachedReversal) break;
      if (page.last.cursor == cursor) {
        fail('cloud history cursor did not advance', transientParent: true);
      }
      cursor = page.last.cursor;
      if (page.length < 100) break;
    }
    if (!reachedReversal) {
      fail('original cloud history is incomplete', transientParent: true);
    }

    bool sameId(String? a, String? b) =>
        a != null && b != null && a.toLowerCase() == b.toLowerCase();

    final direct = history.where((candidate) {
      final journal = candidate.journalEntry!;
      if (linkedId != null && linkedId.isNotEmpty) {
        return sameId(journal.id, linkedId);
      }
      if (oldOperationId != null && oldOperationId.isNotEmpty) {
        return sameId(candidate.operationId, oldOperationId);
      }
      return sameId(journal.id, oldEntryId);
    }).toList();

    // Only the old no-FK/no-operation-ID format may use the fallback.
    // The legacy ID must not resolve to another journal. Require exactly one
    // preceding same-dealer, same-date, exact inverse across the whole history.
    final hasExplicitReference =
        (linkedId != null && linkedId.isNotEmpty) ||
        (oldOperationId != null && oldOperationId.isNotEmpty);
    final candidates = direct.isNotEmpty || hasExplicitReference
        ? direct
        : history
              .where((candidate) => isExactInverse(candidate.journalEntry!))
              .toList();

    if (candidates.length != 1) {
      fail(
        'original journal is missing or ambiguous',
        transientParent: candidates.isEmpty,
      );
    }
    final original = candidates.single;
    final journal = original.journalEntry!;
    if (!isExactInverse(journal) ||
        (oldOperationId != null &&
            oldOperationId.isNotEmpty &&
            !sameId(original.operationId, oldOperationId)) ||
        history.any(
          (candidate) =>
              sameId(candidate.journalEntry!.id, oldEntryId) &&
              !sameId(candidate.journalEntry!.id, journal.id),
        )) {
      fail('original journal references or financial legs disagree');
    }

    final originalPayload = original.payload;
    final (targetType, targetKey) = switch (original.eventType) {
      'PURCHASE_CONFIRMED' => ('purchase', 'purchase_id'),
      'SALE_FINALIZED' => ('sale', 'sale_id'),
      'PAYMENT_MADE' ||
      'PAYMENT_RECEIVED' ||
      'INTERNAL_TRANSFER_POSTED' => ('paymentVoucher', 'voucher_id'),
      'DIRECT_EXPENSE_POSTED' ||
      'TRANSPORT_FREIGHT_PAID' ||
      'GENERAL_EXPENSE_POSTED' => ('expenseVoucher', 'voucher_id'),
      'OWNER_DRAWING_POSTED' => ('ownerDrawing', 'drawing_id'),
      _ => fail('unsupported original event type ${original.eventType}'),
    };
    final targetId = originalPayload[targetKey]?.toString();
    final dealId = originalPayload['deal_id']?.toString();
    if (targetId == null ||
        targetId.isEmpty ||
        ((targetType == 'purchase' || targetType == 'sale') &&
            (dealId == null || dealId.isEmpty))) {
      fail('original event does not identify its domain record');
    }
    final suppliedType = payload['domain_target_type']?.toString();
    final suppliedId = payload['domain_target_id']?.toString();
    final suppliedDeal = payload['deal_id']?.toString();
    if ((suppliedType != null &&
            suppliedType.isNotEmpty &&
            suppliedType != targetType) ||
        (suppliedId != null &&
            suppliedId.isNotEmpty &&
            !sameId(suppliedId, targetId)) ||
        (suppliedDeal != null &&
            suppliedDeal.isNotEmpty &&
            !sameId(suppliedDeal, dealId))) {
      fail('supplied domain reference contradicts the original event');
    }

    final opId = original.operationId.toLowerCase();
    final localJournal =
        await (db.select(db.journalEntries)..where(
              (row) => row.id.equals(journal.id) & row.operationId.equals(opId),
            ))
            .getSingleOrNull();
    if (localJournal == null) {
      fail('original journal has not been replayed', transientParent: true);
    }
    final priorReversals = await (db.select(
      db.journalEntries,
    )..where((row) => row.reversalOfEntryId.equals(journal.id))).get();
    if (priorReversals.any((row) => row.id != reversal.id)) {
      fail('original journal already has another reversal');
    }

    // Confirm the locally replayed domain row belongs to the same original
    // operation. Never let an UPDATE silently affect zero or unrelated rows.
    final bool domainExists;
    switch (targetType) {
      case 'purchase':
        final row = await (db.select(
          db.purchases,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        domainExists =
            row != null && row.operationId == opId && row.dealId == dealId;
        break;
      case 'sale':
        final row = await (db.select(
          db.sales,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        domainExists =
            row != null && row.operationId == opId && row.dealId == dealId;
        break;
      case 'paymentVoucher':
        final row = await (db.select(
          db.paymentVouchers,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        domainExists =
            row != null &&
            row.operationId == opId &&
            row.dealerId == event.dealerId;
        break;
      case 'expenseVoucher':
        final row = await (db.select(
          db.expenseVouchers,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        domainExists =
            row != null &&
            row.operationId == opId &&
            row.dealerId == event.dealerId;
        break;
      case 'ownerDrawing':
        final row = await (db.select(
          db.ownerDrawings,
        )..where((r) => r.id.equals(targetId))).getSingleOrNull();
        domainExists =
            row != null &&
            row.operationId == opId &&
            row.dealerId == event.dealerId;
        break;
      default:
        domainExists = false;
    }
    if (!domainExists) {
      fail(
        'original domain record has not been replayed',
        transientParent: true,
      );
    }

    // Build a normalized envelope for the upcoming INSERT. The original
    // journal remains immutable; the linked reversal represents correction.
    payload['domain_target_type'] = targetType;
    payload['domain_target_id'] = targetId;
    payload['original_entry_id'] = journal.id;
    if (dealId != null) payload['deal_id'] = dealId;
    return journal.id;
  }

  Future<void> _markReplayedDealReversed(
    String dealId,
    String? reason,
    DateTime reversedAt,
  ) async {
    final deal = await (db.select(
      db.deals,
    )..where((row) => row.id.equals(dealId))).getSingleOrNull();
    if (deal == null) {
      throw StateError('Reversal arrived before its deal.');
    }
    await (db.update(db.deals)..where((row) => row.id.equals(dealId))).write(
      DealsCompanion(
        status: const Value('reversed'),
        isReversed: const Value(true),
        reversalReason: Value(
          reason == null || reason.isEmpty
              ? 'Linked financial reversal'
              : reason,
        ),
        updatedAt: Value(reversedAt),
        closedAt: Value(reversedAt),
      ),
    );
  }

  /// Processes any child events that were held in the dependency queue awaiting this parent aggregate (CT-081).
  Future<void> _processResolvedDependencies(
    String parentType,
    String parentId,
  ) async {
    final waitingEvents = await _dependencyService.getPendingEventsForParent(
      parentType,
      parentId,
    );
    for (final childEvent in waitingEvents) {
      final check = await _dependencyService.checkDependencies(childEvent);
      if (check.isSatisfied) {
        final conflict = await _conflictPolicy.evaluateFinancialMutation(
          childEvent,
        );
        if (conflict.status == FinancialConflictStatus.idempotentMatch) {
          await db
              .into(db.inboxDedup)
              .insert(
                InboxDedupCompanion.insert(
                  operationId: childEvent.operationId.toLowerCase(),
                  processedAt: DateTime.now(),
                  payloadHash: Value(_cloudEventIntegrityHash(childEvent)),
                ),
              );
          await _dependencyService.removeResolvedEvent(childEvent.operationId);
          continue;
        }
        if (!conflict.hasConflict) {
          CloudSyncEvent replayEvent;
          try {
            replayEvent = await _prepareReversalForReplay(childEvent);
            await _validateReversalIntegrity(replayEvent);
          } on ReversalReplayException catch (e) {
            if (e.isTransientParent) {
              continue;
            }
            await _recordIntegrityConflict(childEvent, e.message);
            await _dependencyService.removeResolvedEvent(
              childEvent.operationId,
            );
            continue;
          }
          await db.transaction(() async {
            final je = replayEvent.journalEntry;
            if (je != null) {
              await db
                  .into(db.journalEntries)
                  .insert(
                    JournalEntriesCompanion.insert(
                      id: je.id,
                      operationId: childEvent.operationId.toLowerCase(),
                      accountingDate: je.accountingDate,
                      memo: Value(je.memo),
                      reversalOfEntryId: Value(je.reversalOfEntryId),
                      isReversed: Value(je.isReversed),
                      createdAt: childEvent.createdAt,
                    ),
                  );
              for (final line in je.lines) {
                await db
                    .into(db.journalLines)
                    .insert(
                      JournalLinesCompanion.insert(
                        id: line.id,
                        entryId: je.id,
                        accountId: Value(line.accountId),
                        partyId: Value(line.partyId),
                        accountType: line.accountType,
                        debitPaisa: Value(line.debitPaisa),
                        creditPaisa: Value(line.creditPaisa),
                        memo: Value(line.memo),
                      ),
                    );
              }
            }
            await _applyDomainPayload(replayEvent);
            await db
                .into(db.inboxDedup)
                .insert(
                  InboxDedupCompanion.insert(
                    operationId: childEvent.operationId.toLowerCase(),
                    processedAt: DateTime.now(),
                    payloadHash: Value(_cloudEventIntegrityHash(childEvent)),
                  ),
                );
          });
        }
        if (!conflict.hasConflict) {
          await _dependencyService.removeResolvedEvent(childEvent.operationId);
          final childOperationId = childEvent.operationId.toLowerCase();
          await _processResolvedDependencies('OPERATION', childOperationId);
          final childJournalId = childEvent.journalEntry?.id;
          if (childJournalId != null && childJournalId.isNotEmpty) {
            await _processResolvedDependencies('JOURNAL_ENTRY', childJournalId);
          }
          if (childEvent.eventType == CorrectionHistoryOutbox.eventType) {
            final childCorrectionId =
                childEvent.payload['correction_id']?.toString() ??
                childEvent.aggregateId;
            await _processResolvedDependencies('CORRECTION', childCorrectionId);
          }
        }
      } else {
        await _dependencyService.requeueEvent(
          childEvent,
          missingType: check.missingAggregateType!,
          missingId: check.missingAggregateId!,
        );
      }
    }
  }

  /// Retrieves the current pull watermark record.
  Future<SyncWatermark?> getPullWatermark() async {
    return (db.select(
      db.syncWatermarks,
    )..where((tbl) => tbl.streamName.equals('cloud_pull'))).getSingleOrNull();
  }
}

/// Provider for DependencyOrderingService.
final dependencyOrderingServiceProvider = Provider<DependencyOrderingService>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  return DependencyOrderingService(db: db);
});

/// Provider for SyncConflictPolicy.
final syncConflictPolicyProvider = Provider<SyncConflictPolicy>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SyncConflictPolicy(db: db);
});

/// Provider for CloudPullService.
final cloudPullServiceProvider = Provider<CloudPullService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final pullClient = ref.watch(cloudPullClientProvider);
  final projections = ref.watch(projectionsServiceProvider);
  final dependencyService = ref.watch(dependencyOrderingServiceProvider);
  final conflictPolicy = ref.watch(syncConflictPolicyProvider);
  final connectivity = ref.watch(connectivityServiceProvider);
  final client = ref.watch(supabaseClientProvider);

  return CloudPullService(
    db: db,
    pullClient: pullClient,
    projectionsService: projections,
    dependencyService: dependencyService,
    conflictPolicy: conflictPolicy,
    connectivityService: connectivity,
    masterDataPull: SupabaseCloudMasterDataPull(db: db, client: client),
    masterDataPublisher: SupabaseRemoteFinancialReferences(
      db: db,
      client: client,
    ),
  );
});

/// Provider for CloudPullClient.
final cloudPullClientProvider = Provider<CloudPullClient>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return SupabaseCloudPullClient(client: client);
});
