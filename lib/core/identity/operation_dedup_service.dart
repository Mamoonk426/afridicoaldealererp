import '../database/app_database.dart';
import 'identifiers.dart';

/// Exception thrown when an operation UUID has already been processed or committed.
class DuplicateOperationException implements Exception {
  final OperationId operationId;
  final String details;

  DuplicateOperationException(this.operationId, [this.details = '']);

  @override
  String toString() =>
      'DuplicateOperationException: Operation with ID "$operationId" has already been processed. $details';
}

/// Service enforcing deduplication invariants across offline commands and sync operations.
class OperationDedupService {
  const OperationDedupService(this._db);

  final AppDatabase _db;

  /// Checks if the given operation ID has already been recorded in local outbox, journal entries, or inbox dedup.
  Future<bool> isOperationProcessed(OperationId operationId) async {
    final opIdStr = operationId.value.toLowerCase();

    // 1. Check inbox dedup table
    final inboxMatch =
        await (_db.select(_db.inboxDedup)
              ..where((tbl) => tbl.operationId.equals(opIdStr))
              ..limit(1))
            .getSingleOrNull();
    if (inboxMatch != null) return true;

    // 2. Check local sync outbox
    final outboxMatch =
        await (_db.select(_db.syncOutbox)
              ..where((tbl) => tbl.operationId.equals(opIdStr))
              ..limit(1))
            .getSingleOrNull();
    if (outboxMatch != null) return true;

    // 3. Check committed journal entries
    final journalMatch =
        await (_db.select(_db.journalEntries)
              ..where((tbl) => tbl.operationId.equals(opIdStr))
              ..limit(1))
            .getSingleOrNull();
    if (journalMatch != null) return true;

    return false;
  }

  /// Ensures an operation has not yet been processed. Throws [DuplicateOperationException] if it has.
  Future<void> ensureNotProcessed(OperationId operationId) async {
    final processed = await isOperationProcessed(operationId);
    if (processed) {
      throw DuplicateOperationException(
        operationId,
        'Idempotent guard blocked duplicate command execution.',
      );
    }
  }

  /// Marks an operation as processed in the local deduplication registry.
  Future<void> recordProcessedOperation(OperationId operationId) async {
    final opIdStr = operationId.value.toLowerCase();
    await _db
        .into(_db.inboxDedup)
        .insertOnConflictUpdate(
          InboxDedupCompanion.insert(
            operationId: opIdStr,
            processedAt: DateTime.now(),
          ),
        );
  }
}
