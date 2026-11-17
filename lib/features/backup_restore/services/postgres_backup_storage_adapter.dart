import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/postgres_backup_models.dart';

/// Interface for independent remote storage of PostgreSQL database snapshots (CT-086 / SY-09).
///
/// Invariants:
/// - Independent from live database tables. "A live Supabase database is NOT itself a backup."
/// - Isolated per dealer ID.
/// - Preserves manifest and cryptographic checksums.
abstract class PostgresBackupStorageAdapter {
  /// Stores a snapshot package in independent remote storage.
  Future<void> storeSnapshot(PostgresBackupPackage package);

  /// Lists all available independent snapshots for a dealer.
  Future<List<PostgresBackupSnapshot>> listSnapshots({
    required String dealerId,
  });

  /// Fetches a complete snapshot package by ID.
  Future<PostgresBackupPackage?> fetchSnapshot({
    required String dealerId,
    required String snapshotId,
  });

  /// Deletes a snapshot from independent remote storage.
  Future<bool> deleteSnapshot({
    required String dealerId,
    required String snapshotId,
  });
}

/// In-memory storage adapter for independent PostgreSQL backups (useful for isolated tests & offline mode).
class InMemoryPostgresBackupStorageAdapter
    implements PostgresBackupStorageAdapter {
  final Map<String, Map<String, PostgresBackupPackage>> _storage = {};

  @override
  Future<void> storeSnapshot(PostgresBackupPackage package) async {
    final dealerId = package.manifest.dealerId;
    final snapshotId = package.manifest.snapshotId;

    _storage.putIfAbsent(dealerId, () => {});
    _storage[dealerId]![snapshotId] = package;
  }

  @override
  Future<List<PostgresBackupSnapshot>> listSnapshots({
    required String dealerId,
  }) async {
    final dealerMap = _storage[dealerId];
    if (dealerMap == null) return [];

    final list = dealerMap.values.map((pkg) => pkg.manifest).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<PostgresBackupPackage?> fetchSnapshot({
    required String dealerId,
    required String snapshotId,
  }) async {
    return _storage[dealerId]?[snapshotId];
  }

  @override
  Future<bool> deleteSnapshot({
    required String dealerId,
    required String snapshotId,
  }) async {
    final dealerMap = _storage[dealerId];
    if (dealerMap == null) return false;
    return dealerMap.remove(snapshotId) != null;
  }

  void clear() {
    _storage.clear();
  }
}

/// Supabase Storage bucket implementation for independent PostgreSQL backups.
///
/// Stores snapshots as canonical JSON objects under `dealer-backups/<dealerId>/<snapshotId>.cpg.json`.
class SupabaseStoragePostgresBackupAdapter
    implements PostgresBackupStorageAdapter {
  SupabaseStoragePostgresBackupAdapter({
    this.client,
    this.bucketName = 'dealer-backups',
  });

  final SupabaseClient? client;
  final String bucketName;

  String _buildPath(String dealerId, String snapshotId) {
    return '$dealerId/$snapshotId.cpg.json';
  }

  @override
  Future<void> storeSnapshot(PostgresBackupPackage package) async {
    final supabase = client;
    if (supabase == null) {
      throw StateError('SupabaseClient is not initialized.');
    }

    final path = _buildPath(
      package.manifest.dealerId,
      package.manifest.snapshotId,
    );
    final jsonBytes = utf8.encode(package.toJsonString());

    await supabase.storage
        .from(bucketName)
        .uploadBinary(
          path,
          jsonBytes,
          fileOptions: const FileOptions(
            contentType: 'application/json',
            upsert: true,
          ),
        );
  }

  @override
  Future<List<PostgresBackupSnapshot>> listSnapshots({
    required String dealerId,
  }) async {
    final supabase = client;
    if (supabase == null) return [];

    final fileObjects = await supabase.storage
        .from(bucketName)
        .list(path: dealerId);
    final snapshots = <PostgresBackupSnapshot>[];

    for (final obj in fileObjects) {
      if (!obj.name.endsWith('.cpg.json')) continue;
      final snapshotId = obj.name.replaceAll('.cpg.json', '');

      // Fetch package to construct manifest. Storage and integrity failures must
      // remain visible instead of being misreported as an empty backup list.
      final pkg = await fetchSnapshot(
        dealerId: dealerId,
        snapshotId: snapshotId,
      );
      if (pkg != null) {
        snapshots.add(pkg.manifest);
      }
    }

    snapshots.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return snapshots;
  }

  @override
  Future<PostgresBackupPackage?> fetchSnapshot({
    required String dealerId,
    required String snapshotId,
  }) async {
    final supabase = client;
    if (supabase == null) return null;

    final path = _buildPath(dealerId, snapshotId);
    try {
      final bytes = await supabase.storage.from(bucketName).download(path);
      final jsonStr = utf8.decode(bytes);
      return PostgresBackupPackage.fromJsonString(jsonStr);
    } on StorageException catch (error) {
      if (error.statusCode == '404') return null;
      rethrow;
    }
  }

  @override
  Future<bool> deleteSnapshot({
    required String dealerId,
    required String snapshotId,
  }) async {
    final supabase = client;
    if (supabase == null) return false;

    final path = _buildPath(dealerId, snapshotId);
    final res = await supabase.storage.from(bucketName).remove([path]);
    return res.isNotEmpty;
  }
}
