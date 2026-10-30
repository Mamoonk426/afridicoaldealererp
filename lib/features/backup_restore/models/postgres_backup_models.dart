import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Manifest metadata for an independent PostgreSQL/Supabase remote snapshot (CT-086 / Architecture §11 / SY-09).
///
/// Invariants:
/// - Independent from live database operational sync. "A live Supabase database is NOT itself a backup."
/// - Contains immutable snapshot UUID, UTC creation timestamp, and dealer owner UUID.
/// - Contains exact entity counts per table and pre-computed double-entry GL balance.
/// - Contains cryptographic SHA-256 payload checksum for tamper detection.
/// - Tracks retention tier (`daily`, `weekly`, `monthly`, `manual` per SY-10).
class PostgresBackupSnapshot {
  const PostgresBackupSnapshot({
    required this.snapshotId,
    required this.dealerId,
    required this.dealerBusinessName,
    required this.createdAt,
    required this.schemaVersion,
    required this.sourceDatabase,
    required this.retentionTier,
    required this.totalRecords,
    required this.entityCounts,
    required this.payloadChecksumSha256,
    required this.glTotalDebitsPaisa,
    required this.glTotalCreditsPaisa,
    required this.glIsBalanced,
    required this.remoteStorageUri,
    this.manifestChecksumSha256,
  });

  /// Unique RFC 4122 UUID for this independent remote snapshot.
  final String snapshotId;

  /// Dealer owner UUID (tenant isolation).
  final String dealerId;

  /// Business trading name at time of snapshot.
  final String dealerBusinessName;

  /// UTC timestamp when snapshot was captured.
  final DateTime createdAt;

  /// Database schema version (e.g. 1).
  final int schemaVersion;

  /// Source database identifier (e.g. 'supabase_postgresql').
  final String sourceDatabase;

  /// Retention tier: 'daily', 'weekly', 'monthly', 'manual'.
  final String retentionTier;

  /// Total count of records across all tables.
  final int totalRecords;

  /// Record counts mapped per table name.
  final Map<String, int> entityCounts;

  /// SHA-256 hex digest of the canonical payload JSON.
  final String payloadChecksumSha256;

  /// Total debits across all journal lines in paisas.
  final int glTotalDebitsPaisa;

  /// Total credits across all journal lines in paisas.
  final int glTotalCreditsPaisa;

  /// Pre-verified flag confirming total debits equal total credits.
  final bool glIsBalanced;

  /// Storage location URI in remote independent backup storage.
  final String remoteStorageUri;

  /// Cryptographic SHA-256 checksum over this manifest's metadata.
  final String? manifestChecksumSha256;

  /// Computes a canonical SHA-256 digest over the manifest fields.
  String calculateManifestChecksum() {
    final map = {
      'createdAt': createdAt.toUtc().toIso8601String(),
      'dealerBusinessName': dealerBusinessName,
      'dealerId': dealerId,
      'entityCounts': entityCounts,
      'glIsBalanced': glIsBalanced,
      'glTotalCreditsPaisa': glTotalCreditsPaisa,
      'glTotalDebitsPaisa': glTotalDebitsPaisa,
      'payloadChecksumSha256': payloadChecksumSha256,
      'remoteStorageUri': remoteStorageUri,
      'retentionTier': retentionTier,
      'schemaVersion': schemaVersion,
      'snapshotId': snapshotId,
      'sourceDatabase': sourceDatabase,
      'totalRecords': totalRecords,
    };
    final jsonStr = jsonEncode(map);
    return sha256.convert(utf8.encode(jsonStr)).toString();
  }

  /// Copies this snapshot manifest with a computed checksum attached.
  PostgresBackupSnapshot withComputedChecksum() {
    return copyWith(manifestChecksumSha256: calculateManifestChecksum());
  }

  PostgresBackupSnapshot copyWith({
    String? snapshotId,
    String? dealerId,
    String? dealerBusinessName,
    DateTime? createdAt,
    int? schemaVersion,
    String? sourceDatabase,
    String? retentionTier,
    int? totalRecords,
    Map<String, int>? entityCounts,
    String? payloadChecksumSha256,
    int? glTotalDebitsPaisa,
    int? glTotalCreditsPaisa,
    bool? glIsBalanced,
    String? remoteStorageUri,
    String? manifestChecksumSha256,
  }) {
    return PostgresBackupSnapshot(
      snapshotId: snapshotId ?? this.snapshotId,
      dealerId: dealerId ?? this.dealerId,
      dealerBusinessName: dealerBusinessName ?? this.dealerBusinessName,
      createdAt: createdAt ?? this.createdAt,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      sourceDatabase: sourceDatabase ?? this.sourceDatabase,
      retentionTier: retentionTier ?? this.retentionTier,
      totalRecords: totalRecords ?? this.totalRecords,
      entityCounts: entityCounts ?? this.entityCounts,
      payloadChecksumSha256:
          payloadChecksumSha256 ?? this.payloadChecksumSha256,
      glTotalDebitsPaisa: glTotalDebitsPaisa ?? this.glTotalDebitsPaisa,
      glTotalCreditsPaisa: glTotalCreditsPaisa ?? this.glTotalCreditsPaisa,
      glIsBalanced: glIsBalanced ?? this.glIsBalanced,
      remoteStorageUri: remoteStorageUri ?? this.remoteStorageUri,
      manifestChecksumSha256:
          manifestChecksumSha256 ?? this.manifestChecksumSha256,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'snapshotId': snapshotId,
      'dealerId': dealerId,
      'dealerBusinessName': dealerBusinessName,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'schemaVersion': schemaVersion,
      'sourceDatabase': sourceDatabase,
      'retentionTier': retentionTier,
      'totalRecords': totalRecords,
      'entityCounts': entityCounts,
      'payloadChecksumSha256': payloadChecksumSha256,
      'glTotalDebitsPaisa': glTotalDebitsPaisa,
      'glTotalCreditsPaisa': glTotalCreditsPaisa,
      'glIsBalanced': glIsBalanced,
      'remoteStorageUri': remoteStorageUri,
      'manifestChecksumSha256': manifestChecksumSha256,
    };
  }

  factory PostgresBackupSnapshot.fromJson(Map<String, dynamic> json) {
    return PostgresBackupSnapshot(
      snapshotId: json['snapshotId'] as String? ?? '',
      dealerId: json['dealerId'] as String? ?? '',
      dealerBusinessName: json['dealerBusinessName'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      sourceDatabase:
          json['sourceDatabase'] as String? ?? 'supabase_postgresql',
      retentionTier: json['retentionTier'] as String? ?? 'manual',
      totalRecords: json['totalRecords'] as int? ?? 0,
      entityCounts:
          (json['entityCounts'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), (v as num).toInt()),
          ) ??
          {},
      payloadChecksumSha256: json['payloadChecksumSha256'] as String? ?? '',
      glTotalDebitsPaisa: json['glTotalDebitsPaisa'] as int? ?? 0,
      glTotalCreditsPaisa: json['glTotalCreditsPaisa'] as int? ?? 0,
      glIsBalanced: json['glIsBalanced'] as bool? ?? false,
      remoteStorageUri: json['remoteStorageUri'] as String? ?? '',
      manifestChecksumSha256: json['manifestChecksumSha256'] as String?,
    );
  }
}

/// Structured business data payload extracted from remote PostgreSQL tables (CT-086 / SEC-AUTH-02).
///
/// Invariants:
/// - Contains zero auth tokens, plaintext passwords, or device PIN verifiers.
/// - Contains immutable double-entry journal lines for financial reconciliation.
class PostgresBackupPayload {
  const PostgresBackupPayload({
    this.dealerProfile,
    this.devices = const [],
    this.systemSettings = const [],
    this.accountingPeriods = const [],
    this.parties = const [],
    this.trucks = const [],
    this.drivers = const [],
    this.bankAccounts = const [],
    this.deals = const [],
    this.purchases = const [],
    this.sales = const [],
    this.weighments = const [],
    this.virtualInventoryLots = const [],
    this.paymentVouchers = const [],
    this.expenseVouchers = const [],
    this.expenseLines = const [],
    this.ownerDrawings = const [],
    this.journalEntries = const [],
    this.journalLines = const [],
    this.syncEvents = const [],
  });

  final Map<String, dynamic>? dealerProfile;
  final List<Map<String, dynamic>> devices;
  final List<Map<String, dynamic>> systemSettings;
  final List<Map<String, dynamic>> accountingPeriods;
  final List<Map<String, dynamic>> parties;
  final List<Map<String, dynamic>> trucks;
  final List<Map<String, dynamic>> drivers;
  final List<Map<String, dynamic>> bankAccounts;
  final List<Map<String, dynamic>> deals;
  final List<Map<String, dynamic>> purchases;
  final List<Map<String, dynamic>> sales;
  final List<Map<String, dynamic>> weighments;
  final List<Map<String, dynamic>> virtualInventoryLots;
  final List<Map<String, dynamic>> paymentVouchers;
  final List<Map<String, dynamic>> expenseVouchers;
  final List<Map<String, dynamic>> expenseLines;
  final List<Map<String, dynamic>> ownerDrawings;
  final List<Map<String, dynamic>> journalEntries;
  final List<Map<String, dynamic>> journalLines;
  final List<Map<String, dynamic>> syncEvents;

  Map<String, int> getEntityCounts() {
    return {
      'dealerProfile': dealerProfile != null ? 1 : 0,
      'devices': devices.length,
      'systemSettings': systemSettings.length,
      'accountingPeriods': accountingPeriods.length,
      'parties': parties.length,
      'trucks': trucks.length,
      'drivers': drivers.length,
      'bankAccounts': bankAccounts.length,
      'deals': deals.length,
      'purchases': purchases.length,
      'sales': sales.length,
      'weighments': weighments.length,
      'virtualInventoryLots': virtualInventoryLots.length,
      'paymentVouchers': paymentVouchers.length,
      'expenseVouchers': expenseVouchers.length,
      'expenseLines': expenseLines.length,
      'ownerDrawings': ownerDrawings.length,
      'journalEntries': journalEntries.length,
      'journalLines': journalLines.length,
      'syncEvents': syncEvents.length,
    };
  }

  int get totalRecords =>
      getEntityCounts().values.fold(0, (sum, count) => sum + count);

  ({int totalDebits, int totalCredits, bool isBalanced})
  calculateJournalTotals() {
    int debits = 0;
    int credits = 0;

    for (final line in journalLines) {
      final debit =
          (line['debitPaisa'] ??
                  line['debit_paisa'] ??
                  line['debitAmount'] ??
                  0)
              as num;
      final credit =
          (line['creditPaisa'] ??
                  line['credit_paisa'] ??
                  line['creditAmount'] ??
                  0)
              as num;
      debits += debit.toInt();
      credits += credit.toInt();
    }

    return (
      totalDebits: debits,
      totalCredits: credits,
      isBalanced: debits == credits,
    );
  }

  /// Scans payload for forbidden credential and secret fields (SEC-AUTH-02).
  List<String> scanForCredentialLeaks() {
    final leaks = <String>[];
    final forbiddenKeys = [
      'password',
      'password_hash',
      'pin',
      'pin_hash',
      'pin_salt',
      'secret_key',
      'service_role',
      'access_token',
      'refresh_token',
    ];

    void inspect(dynamic value, String path) {
      if (value is Map) {
        for (final entry in value.entries) {
          final key = entry.key.toString().toLowerCase();
          final isForbidden =
              forbiddenKeys.contains(key) ||
              key.contains('password') ||
              key == 'pin';
          if (isForbidden) {
            leaks.add('Forbidden credential field found at: $path.$key');
          }
          inspect(entry.value, '$path.$key');
        }
      } else if (value is List) {
        for (var i = 0; i < value.length; i++) {
          inspect(value[i], '$path[$i]');
        }
      }
    }

    inspect(toJson(), 'payload');
    return leaks;
  }

  Map<String, dynamic> toJson() {
    return {
      if (dealerProfile != null) 'dealerProfile': dealerProfile,
      'devices': devices,
      'systemSettings': systemSettings,
      'accountingPeriods': accountingPeriods,
      'parties': parties,
      'trucks': trucks,
      'drivers': drivers,
      'bankAccounts': bankAccounts,
      'deals': deals,
      'purchases': purchases,
      'sales': sales,
      'weighments': weighments,
      'virtualInventoryLots': virtualInventoryLots,
      'paymentVouchers': paymentVouchers,
      'expenseVouchers': expenseVouchers,
      'expenseLines': expenseLines,
      'ownerDrawings': ownerDrawings,
      'journalEntries': journalEntries,
      'journalLines': journalLines,
      'syncEvents': syncEvents,
    };
  }

  factory PostgresBackupPayload.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> parseList(String key) {
      final list = json[key] as List?;
      if (list == null) return [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }

    return PostgresBackupPayload(
      dealerProfile: json['dealerProfile'] != null
          ? Map<String, dynamic>.from(json['dealerProfile'] as Map)
          : null,
      devices: parseList('devices'),
      systemSettings: parseList('systemSettings'),
      accountingPeriods: parseList('accountingPeriods'),
      parties: parseList('parties'),
      trucks: parseList('trucks'),
      drivers: parseList('drivers'),
      bankAccounts: parseList('bankAccounts'),
      deals: parseList('deals'),
      purchases: parseList('purchases'),
      sales: parseList('sales'),
      weighments: parseList('weighments'),
      virtualInventoryLots: parseList('virtualInventoryLots'),
      paymentVouchers: parseList('paymentVouchers'),
      expenseVouchers: parseList('expenseVouchers'),
      expenseLines: parseList('expenseLines'),
      ownerDrawings: parseList('ownerDrawings'),
      journalEntries: parseList('journalEntries'),
      journalLines: parseList('journalLines'),
      syncEvents: parseList('syncEvents'),
    );
  }
}

/// Complete bundle of manifest metadata and payload for independent PostgreSQL snapshot (CT-086).
class PostgresBackupPackage {
  const PostgresBackupPackage({required this.manifest, required this.payload});

  final PostgresBackupSnapshot manifest;
  final PostgresBackupPayload payload;

  /// Generates the canonical SHA-256 checksum for a payload.
  static String calculatePayloadChecksum(PostgresBackupPayload payload) {
    final jsonStr = jsonEncode(payload.toJson());
    return sha256.convert(utf8.encode(jsonStr)).toString();
  }

  Map<String, dynamic> toJson() {
    return {'manifest': manifest.toJson(), 'payload': payload.toJson()};
  }

  factory PostgresBackupPackage.fromJson(Map<String, dynamic> json) {
    return PostgresBackupPackage(
      manifest: PostgresBackupSnapshot.fromJson(
        Map<String, dynamic>.from(json['manifest'] as Map),
      ),
      payload: PostgresBackupPayload.fromJson(
        Map<String, dynamic>.from(json['payload'] as Map),
      ),
    );
  }

  String toJsonString({bool pretty = false}) {
    if (pretty) {
      return const JsonEncoder.withIndent('  ').convert(toJson());
    }
    return jsonEncode(toJson());
  }

  factory PostgresBackupPackage.fromJsonString(String jsonString) {
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    return PostgresBackupPackage.fromJson(decoded);
  }
}

/// Result of an isolated test restore from a remote snapshot (CT-086 Acceptance).
///
/// Acceptance criteria: "Test restore from remote snapshot works in isolated environment."
class IsolatedRestoreVerificationResult {
  const IsolatedRestoreVerificationResult({
    required this.isSuccess,
    required this.targetEnvironment,
    required this.snapshotId,
    required this.dealerId,
    required this.recordsRestored,
    required this.restoredEntityCounts,
    required this.glTotalDebitsPaisa,
    required this.glTotalCreditsPaisa,
    required this.glIsBalanced,
    required this.verificationTimestamp,
    this.diagnostics = const [],
    this.errorMessage,
  });

  /// True if snapshot passed all integrity checks and successfully hydrated the isolated sandbox.
  final bool isSuccess;

  /// Identifier for the isolated sandbox environment (e.g. 'isolated_sqlite_sandbox').
  final String targetEnvironment;

  /// Snapshot ID verified.
  final String snapshotId;

  /// Dealer ID verified.
  final String dealerId;

  /// Total count of rows inserted and verified in the isolated sandbox.
  final int recordsRestored;

  /// Entity counts restored per table.
  final Map<String, int> restoredEntityCounts;

  /// Debit amount in paisa queried from the restored isolated ledger.
  final int glTotalDebitsPaisa;

  /// Credit amount in paisa queried from the restored isolated ledger.
  final int glTotalCreditsPaisa;

  /// Confirms that debit and credit balances in the isolated sandbox are equal.
  final bool glIsBalanced;

  /// Timestamp when isolated test restore was performed.
  final DateTime verificationTimestamp;

  /// Step-by-step diagnostic verification checklist messages.
  final List<String> diagnostics;

  /// Error message if verification or isolated restore failed.
  final String? errorMessage;
}
