import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../accounting/projections_providers.dart';
import '../../database/app_database.dart';
import '../../supabase_client/providers/supabase_providers.dart';
import '../models/cloud_sync_event.dart';
import '../providers/sync_providers.dart';
import 'cloud_pull_client.dart';
import 'dependency_ordering_service.dart';
import 'network_connectivity_service.dart';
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
  });

  const CloudPullResult.offline()
    : eventsPulled = 0,
      eventsApplied = 0,
      eventsSkippedDuplicate = 0,
      eventsConflictFlagged = 0,
      eventsRequeued = 0,
      lastCursor = null,
      errorMessage = 'Device is currently offline.',
      isSuccess = false;

  const CloudPullResult.failure(this.errorMessage)
    : eventsPulled = 0,
      eventsApplied = 0,
      eventsSkippedDuplicate = 0,
      eventsConflictFlagged = 0,
      eventsRequeued = 0,
      lastCursor = null,
      isSuccess = false;

  final int eventsPulled;
  final int eventsApplied;
  final int eventsSkippedDuplicate;
  final int eventsConflictFlagged;
  final int eventsRequeued;
  final String? lastCursor;
  final String? errorMessage;
  final bool isSuccess;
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
  final DependencyOrderingService _dependencyService;
  final SyncConflictPolicy _conflictPolicy;
  final NetworkConnectivityService _connectivity;

  /// Pulls all events after the current local watermark cursor and replays them into local SQLite.
  Future<CloudPullResult> pullAndReplay({
    required String dealerId,
    int limit = 100,
    int maxPages = 50,
  }) async {
    // 1. Connectivity check
    if (!_connectivity.isOnline) {
      return const CloudPullResult.offline();
    }

    try {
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
            // Event already applied or authored locally
            totalDuplicates++;
            latestCursor = event.cursor;
            // Advance cursor watermark to avoid re-fetching
            await _updatePullWatermark(opId, event.cursor);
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

          // Apply new event atomically in local transaction
          await db.transaction(() async {
            // A. Insert Double-Entry Journal Entry & Lines (if present)
            final je = event.journalEntry;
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
            await _applyDomainPayload(event);

            // C. Record in local inbox_dedup
            await db
                .into(db.inboxDedup)
                .insert(
                  InboxDedupCompanion.insert(
                    operationId: opId,
                    processedAt: DateTime.now(),
                  ),
                );

            // D. Record pull watermark
            await _updatePullWatermark(opId, event.cursor);
          });

          // 3. Process any child events that were waiting for this parent aggregate
          await _processResolvedDependencies(
            event.aggregateType,
            event.aggregateId,
          );

          latestCursor = event.cursor;
          totalApplied++;
        }

        if (events.length < limit) {
          hasMore = false;
        }
      }

      return CloudPullResult(
        eventsPulled: totalPulled,
        eventsApplied: totalApplied,
        eventsSkippedDuplicate: totalDuplicates,
        eventsConflictFlagged: totalConflicts,
        eventsRequeued: totalRequeued,
        lastCursor: latestCursor,
      );
    } catch (e) {
      return CloudPullResult.failure(e.toString());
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
      final existingDeal = await (db.select(
        db.deals,
      )..where((tbl) => tbl.id.equals(dealId))).getSingleOrNull();

      final dealNumber =
          payload['deal_number']?.toString() ?? 'D-REMOTE-$dealId';
      final parts = dealNumber.split('-');
      final devicePrefix = parts.length >= 2 ? parts[1] : 'REM';
      final localSeq = parts.length >= 3 ? int.tryParse(parts[2]) ?? 0 : 0;

      if (existingDeal == null) {
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: dealId,
                dealerId: payload['dealer_id']?.toString() ?? event.dealerId,
                dealNumber: dealNumber,
                devicePrefix: devicePrefix,
                localSequence: localSeq,
                status: event.eventType == 'SALE_FINALIZED'
                    ? 'completed'
                    : 'pending_sale',
                createdAt: event.createdAt,
                updatedAt: event.createdAt,
              ),
            );
      } else if (event.eventType == 'SALE_FINALIZED') {
        await (db.update(db.deals)..where((tbl) => tbl.id.equals(dealId)))
            .write(const DealsCompanion(status: Value('completed')));
      }

      if (event.eventType == 'PURCHASE_CONFIRMED' ||
          payload.containsKey('purchase_id')) {
        final purchaseId = payload['purchase_id']?.toString() ?? 'pur_$dealId';
        final existingPurchase = await (db.select(
          db.purchases,
        )..where((tbl) => tbl.id.equals(purchaseId))).getSingleOrNull();
        if (existingPurchase == null &&
            payload.containsKey('supplier_party_id')) {
          await db
              .into(db.purchases)
              .insert(
                PurchasesCompanion.insert(
                  id: purchaseId,
                  dealId: dealId,
                  supplierPartyId: payload['supplier_party_id'].toString(),
                  truckId: Value(payload['truck_id']?.toString()),
                  driverId: Value(payload['driver_id']?.toString()),
                  purchaseDate:
                      payload['purchase_date']?.toString() ??
                      event.createdAt.toIso8601String().substring(0, 10),
                  purchasedWeightKg:
                      (payload['purchased_weight_kg'] as num?)?.toInt() ?? 0,
                  ratePaisaPerMt:
                      (payload['rate_paisa_per_mt'] as num?)?.toInt() ?? 0,
                  totalAmountPaisa:
                      (payload['total_amount_paisa'] as num?)?.toInt() ?? 0,
                  mineName: Value(payload['mine_name']?.toString()),
                  status: 'posted',
                  createdAt: event.createdAt,
                ),
              );
        }
      }

      if (event.eventType == 'SALE_FINALIZED' ||
          payload.containsKey('sale_id')) {
        final saleId = payload['sale_id']?.toString() ?? 'sale_$dealId';
        final existingSale = await (db.select(
          db.sales,
        )..where((tbl) => tbl.id.equals(saleId))).getSingleOrNull();
        if (existingSale == null && payload.containsKey('customer_party_id')) {
          await db
              .into(db.sales)
              .insert(
                SalesCompanion.insert(
                  id: saleId,
                  dealId: dealId,
                  customerPartyId: payload['customer_party_id'].toString(),
                  saleDate:
                      payload['sale_date']?.toString() ??
                      event.createdAt.toIso8601String().substring(0, 10),
                  soldWeightKg:
                      (payload['sold_weight_kg'] as num?)?.toInt() ?? 0,
                  ratePaisaPerMt:
                      (payload['rate_paisa_per_mt'] as num?)?.toInt() ?? 0,
                  totalAmountPaisa:
                      (payload['total_amount_paisa'] as num?)?.toInt() ?? 0,
                  mineNo: Value(payload['mine_no']?.toString()),
                  status: 'finalized',
                  paymentStatus:
                      payload['payment_status']?.toString() ?? 'unpaid',
                  createdAt: event.createdAt,
                ),
              );
        }
      }
    }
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
        if (!conflict.hasConflict) {
          await db.transaction(() async {
            final je = childEvent.journalEntry;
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
            await _applyDomainPayload(childEvent);
            await db
                .into(db.inboxDedup)
                .insert(
                  InboxDedupCompanion.insert(
                    operationId: childEvent.operationId.toLowerCase(),
                    processedAt: DateTime.now(),
                  ),
                );
          });
        }
        await _dependencyService.removeResolvedEvent(childEvent.operationId);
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

  return CloudPullService(
    db: db,
    pullClient: pullClient,
    projectionsService: projections,
    dependencyService: dependencyService,
    conflictPolicy: conflictPolicy,
    connectivityService: connectivity,
  );
});

/// Provider for CloudPullClient.
final cloudPullClientProvider = Provider<CloudPullClient>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return SupabaseCloudPullClient(client: client);
});
