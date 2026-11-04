import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/app_database.dart';
import '../../identity/device_enrollment_service.dart';
import 'cloud_pull_client.dart';
import 'cloud_pull_service.dart';

abstract class RecoveryCloudSource {
  Future<bool> hasDealerProfile(String dealerId);
  Future<int> eventCount(String dealerId);
}

class SupabaseRecoveryCloudSource implements RecoveryCloudSource {
  const SupabaseRecoveryCloudSource(this.client);
  final SupabaseClient client;

  @override
  Future<bool> hasDealerProfile(String dealerId) async {
    if (client.auth.currentUser?.id != dealerId) {
      throw StateError('Sign in as the dealer before recovering data.');
    }
    final row = await client
        .from('dealer_profiles')
        .select('id')
        .eq('id', dealerId)
        .maybeSingle();
    return row != null;
  }

  @override
  Future<int> eventCount(String dealerId) async {
    if (client.auth.currentUser?.id != dealerId) {
      throw StateError('Cloud event owner does not match the session.');
    }
    return client
        .from('sync_events')
        .count(CountOption.exact)
        .eq('dealer_id', dealerId);
  }
}

enum RecoveryDisposition { existingLocalData, newAccount, recovered }

class FreshInstallRecoveryResult {
  const FreshInstallRecoveryResult(this.disposition, this.eventsApplied);
  final RecoveryDisposition disposition;
  final int eventsApplied;
}

/// Rebuilds a new installation from the dealer's cloud history before posting.
/// A durable pending marker makes an interrupted replay resume on next launch.
class FreshInstallRecoveryService {
  const FreshInstallRecoveryService({
    required this.db,
    required this.cloudSource,
    required this.pullService,
    required this.pullClient,
    required this.enrollmentService,
  });

  final AppDatabase db;
  final RecoveryCloudSource cloudSource;
  final CloudPullService pullService;
  final CloudPullClient pullClient;
  final DeviceEnrollmentService enrollmentService;

  Future<FreshInstallRecoveryResult> recover({
    required String dealerId,
    void Function(int applied)? onProgress,
  }) async {
    final markerKey = 'FRESH_RECOVERY:$dealerId';
    final marker = await (db.select(
      db.systemSettings,
    )..where((s) => s.key.equals(markerKey))).getSingleOrNull();
    if (marker?.value == 'complete') {
      await pullService.repairCompletedDealDrafts(dealerId: dealerId);
      return const FreshInstallRecoveryResult(
        RecoveryDisposition.existingLocalData,
        0,
      );
    }

    if (marker == null) {
      final profiles = await db.select(db.dealerProfiles).get();
      final foreignProfiles = profiles.where(
        (p) => p.id != dealerId && p.id != '00000000-0000-0000-0000-000000000001',
      );
      if (foreignProfiles.isNotEmpty) {
        throw StateError('Local data belongs to another dealer.');
      }
      // Remove bootstrap placeholder if present so recovery can populate the real cloud profile cleanly
      await (db.delete(db.dealerProfiles)
            ..where((p) => p.id.equals('00000000-0000-0000-0000-000000000001')))
          .go();
      final remainingProfiles = await db.select(db.dealerProfiles).get();
      final hasLocalData =
          remainingProfiles.isNotEmpty ||
          (await db.select(db.deals).get()).isNotEmpty ||
          (await (db.select(db.syncOutbox)
                ..where((o) => o.dealerId.equals(dealerId)))
              .get())
              .isNotEmpty;
      if (hasLocalData) {
        // A validated backup may have restored business rows onto a different
        // installation. It still needs its own server-allocated prefix.
        if ((await db.select(db.devices).get()).isEmpty) {
          await enrollmentService.getOrEnrollDevice(dealerId: dealerId);
        }
        await pullService.repairCompletedDealDrafts(dealerId: dealerId);
        return const FreshInstallRecoveryResult(
          RecoveryDisposition.existingLocalData,
          0,
        );
      }
      if (!await cloudSource.hasDealerProfile(dealerId)) {
        return const FreshInstallRecoveryResult(
          RecoveryDisposition.newAccount,
          0,
        );
      }
      await _setMarker(markerKey, 'pending');
    }

    var applied = 0;
    String? lastCursor;
    // One pull is bounded to 50 pages. Keep draining until a short/empty page.
    for (var round = 0; round < 1000; round++) {
      final result = await pullService.pullAndReplay(dealerId: dealerId);
      if (!result.isSuccess && result.eventsPulled == 0) {
        throw StateError(result.errorMessage ?? 'Cloud recovery failed.');
      }
      applied += result.eventsApplied;
      onProgress?.call(applied);
      lastCursor = result.lastCursor;
      if (result.eventsConflictFlagged > 0) {
        throw StateError('Cloud history has a conflict requiring review.');
      }
      if (result.isComplete) break;
      if (round == 999 || result.eventsPulled == 0) {
        throw StateError('Cloud recovery did not reach the end of history.');
      }
    }

    if ((await db.select(db.syncDependencyQueue).get()).isNotEmpty) {
      throw StateError(
        'Some cloud records are waiting for missing dependencies.',
      );
    }
    final openConflicts = await (db.select(
      db.syncConflicts,
    )..where((c) => c.status.equals('open'))).get();
    if (openConflicts.isNotEmpty) {
      throw StateError('Cloud recovery has unresolved conflicts.');
    }
    await _verifyCloudHistory(dealerId, lastCursor);
    await _verifyBalancedJournals();
    await pullService.repairCompletedDealDrafts(dealerId: dealerId);
    await enrollmentService.getOrEnrollDevice(dealerId: dealerId);
    await _setMarker(markerKey, 'complete');
    return FreshInstallRecoveryResult(RecoveryDisposition.recovered, applied);
  }

  /// Called after a user-confirmed backup restore on a fresh installation.
  /// The cloud history must be replayed again before posting is enabled.
  Future<void> requireReconciliation(String dealerId) async {
    await db.transaction(() async {
      await (db.delete(
        db.syncWatermarks,
      )..where((w) => w.streamName.equals('cloud_pull'))).go();
      await _setMarker('FRESH_RECOVERY:$dealerId', 'pending');
    });
  }

  Future<void> _verifyCloudHistory(String dealerId, String? localCursor) async {
    final expectedCount = await cloudSource.eventCount(dealerId);
    var verifiedCount = 0;
    String? remoteCursor;
    while (true) {
      final page = await pullClient.pullEvents(
        dealerId: dealerId,
        afterCursor: remoteCursor,
        limit: 100,
      );
      if (page.isEmpty) break;
      for (final event in page) {
        final operationId = event.operationId.toLowerCase();
        final applied = await (db.select(
          db.inboxDedup,
        )..where((d) => d.operationId.equals(operationId))).getSingleOrNull();
        if (applied == null) {
          throw StateError('Cloud operation is missing from the local replay.');
        }
        if (event.journalEntry != null) {
          final journal = await (db.select(
            db.journalEntries,
          )..where((j) => j.operationId.equals(operationId))).getSingleOrNull();
          if (journal == null) {
            throw StateError('A recovered financial journal is missing.');
          }
        }
        verifiedCount++;
        remoteCursor = event.cursor;
      }
      if (page.length < 100) break;
    }
    final finalCount = await cloudSource.eventCount(dealerId);
    if (verifiedCount != expectedCount ||
        expectedCount != finalCount ||
        remoteCursor != localCursor) {
      throw StateError(
        'Cloud history changed or was incomplete. Retry recovery.',
      );
    }
  }

  Future<void> _verifyBalancedJournals() async {
    final entries = await db.select(db.journalEntries).get();
    final lines = await db.select(db.journalLines).get();
    final totals = <String, (int, int)>{};
    for (final line in lines) {
      final old = totals[line.entryId] ?? (0, 0);
      totals[line.entryId] = (
        old.$1 + line.debitPaisa,
        old.$2 + line.creditPaisa,
      );
    }
    for (final entry in entries) {
      final total = totals[entry.id];
      if (total == null || total.$1 != total.$2) {
        throw StateError('Recovered journal is incomplete or unbalanced.');
      }
    }
  }

  Future<void> _setMarker(String key, String value) async {
    await db
        .into(db.systemSettings)
        .insertOnConflictUpdate(
          SystemSettingsCompanion.insert(
            key: key,
            value: value,
            updatedAt: DateTime.now(),
          ),
        );
  }
}
