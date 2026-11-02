import 'dart:convert';
import 'dart:typed_data';

import '../../../core/database/app_database.dart';
import '../../../core/identity/device_enrollment_service.dart';
import '../../../core/identity/uuid_service.dart';
import '../models/backup_manifest.dart';
import '../models/backup_package.dart';
import '../models/backup_payload.dart';

/// Service responsible for generating consistent, versioned, cryptographic database exports (CT-084).
///
/// Invariants (Architecture §11, SEC-AUTH-02, AGENTS.md):
/// - Executes within an atomic read-only database transaction for snapshot consistency.
/// - Excludes sensitive local authentication materials (PINs, PIN hashes/salts, JWTs, OAuth tokens).
/// - Automatically computes SHA-256 canonical payload checksum and manifest metadata checksum.
/// - Pure read-only operation: performs zero mutations to ledger or business tables.
class BackupExportService {
  const BackupExportService({
    required AppDatabase database,
    required this.uuidService,
    required this.deviceEnrollmentService,
  }) : _db = database;

  final AppDatabase _db;
  final UuidService uuidService;
  final DeviceEnrollmentService deviceEnrollmentService;

  /// Prohibited substrings in keys/values that indicate a credential leak.
  static final List<RegExp> _credentialPatterns = [
    RegExp(r'pin_hash', caseSensitive: false),
    RegExp(r'pin_salt', caseSensitive: false),
    RegExp(r'local_pin', caseSensitive: false),
    RegExp(r'service_role', caseSensitive: false),
    RegExp(r'refresh_token', caseSensitive: false),
    RegExp(r'access_token', caseSensitive: false),
    RegExp(r'bearer\s+[a-zA-Z0-9\._\-]+', caseSensitive: false),
  ];

  /// Creates a consistent, point-in-time [BackupPackage] snapshot of the local database.
  Future<BackupPackage> createBackupPackage({
    String appVersion = '1.0.0+1',
  }) async {
    return _db.transaction(() async {
      // 1. Snapshot all business domain tables inside an isolated transaction
      final profileRows = await _db.select(_db.dealerProfiles).get();
      final systemSettingsRows = await _db.select(_db.systemSettings).get();
      final accountingPeriodsRows = await _db
          .select(_db.accountingPeriods)
          .get();
      final partiesRows = await _db.select(_db.parties).get();
      final trucksRows = await _db.select(_db.trucks).get();
      final driversRows = await _db.select(_db.drivers).get();
      final bankAccountsRows = await _db.select(_db.bankAccounts).get();
      final dealsRows = await _db.select(_db.deals).get();
      final purchasesRows = await _db.select(_db.purchases).get();
      final salesRows = await _db.select(_db.sales).get();
      final weighmentsRows = await _db.select(_db.weighments).get();
      final deliveriesRows = await _db.select(_db.deliveries).get();
      final inventoryLotsRows = await _db
          .select(_db.virtualInventoryLots)
          .get();
      final paymentVouchersRows = await _db.select(_db.paymentVouchers).get();
      final expenseVouchersRows = await _db.select(_db.expenseVouchers).get();
      final expenseLinesRows = await _db.select(_db.expenseLines).get();
      final ownerDrawingsRows = await _db.select(_db.ownerDrawings).get();
      final journalEntriesRows = await _db.select(_db.journalEntries).get();
      final journalLinesRows = await _db.select(_db.journalLines).get();
      final devicesRows = await _db.select(_db.devices).get();

      // An empty installation has no enrolled device yet. A pre-restore safety
      // export must not create one merely to describe an empty database.
      final currentDevice = devicesRows.isEmpty
          ? null
          : await deviceEnrollmentService.getOrEnrollDevice();

      final activeProfile = profileRows.isNotEmpty ? profileRows.first : null;
      final dealerId =
          activeProfile?.id ?? '00000000-0000-0000-0000-000000000000';
      final businessName = activeProfile?.businessName ?? 'Afridi Coal Traders';

      // 2. Build BackupPayload
      final payload = BackupPayload(
        dealerProfile: activeProfile?.toJson(),
        systemSettings: systemSettingsRows.map((r) => r.toJson()).toList(),
        accountingPeriods: accountingPeriodsRows
            .map((r) => r.toJson())
            .toList(),
        parties: partiesRows.map((r) => r.toJson()).toList(),
        trucks: trucksRows.map((r) => r.toJson()).toList(),
        drivers: driversRows.map((r) => r.toJson()).toList(),
        bankAccounts: bankAccountsRows.map((r) => r.toJson()).toList(),
        deals: dealsRows.map((r) => r.toJson()).toList(),
        purchases: purchasesRows.map((r) => r.toJson()).toList(),
        sales: salesRows.map((r) => r.toJson()).toList(),
        weighments: weighmentsRows.map((r) => r.toJson()).toList(),
        deliveries: deliveriesRows.map((r) => r.toJson()).toList(),
        virtualInventoryLots: inventoryLotsRows.map((r) => r.toJson()).toList(),
        paymentVouchers: paymentVouchersRows.map((r) => r.toJson()).toList(),
        expenseVouchers: expenseVouchersRows.map((r) => r.toJson()).toList(),
        expenseLines: expenseLinesRows.map((r) => r.toJson()).toList(),
        ownerDrawings: ownerDrawingsRows.map((r) => r.toJson()).toList(),
        journalEntries: journalEntriesRows.map((r) => r.toJson()).toList(),
        journalLines: journalLinesRows.map((r) => r.toJson()).toList(),
        devices: devicesRows.map((r) => r.toJson()).toList(),
      );

      // 3. Security invariant scan (SEC-AUTH-02): Verify zero credentials present
      _assertNoCredentialLeak(payload.toJson());

      // 4. Calculate cryptographic SHA-256 hash of canonical payload
      final payloadChecksum = BackupPackage.calculatePayloadChecksum(payload);

      // 5. Construct metadata manifest
      final manifest = BackupManifest(
        manifestVersion: 1,
        schemaVersion: _db.schemaVersion,
        exportId: uuidService.generate(),
        exportedAt: DateTime.now().toUtc(),
        dealerId: dealerId,
        dealerBusinessName: businessName,
        deviceId: currentDevice?.deviceUuid ?? '',
        devicePrefix: currentDevice?.devicePrefix ?? '',
        appVersion: appVersion,
        entityCounts: payload.getEntityCounts(),
        payloadChecksumSha256: payloadChecksum,
      ).withComputedChecksum();

      return BackupPackage(manifest: manifest, payload: payload);
    });
  }

  /// Exports the backup as a UTF-8 JSON string.
  Future<String> exportToJsonString({
    bool pretty = true,
    String appVersion = '1.0.0+1',
  }) async {
    final package = await createBackupPackage(appVersion: appVersion);
    return package.toFormattedJson(pretty: pretty);
  }

  /// Exports the backup package as raw byte array (for file saving / cloud upload).
  Future<Uint8List> exportToBytes({
    bool pretty = true,
    String appVersion = '1.0.0+1',
  }) async {
    final jsonString = await exportToJsonString(
      pretty: pretty,
      appVersion: appVersion,
    );
    return Uint8List.fromList(utf8.encode(jsonString));
  }

  /// Recursively inspects data to ensure NO passwords, tokens, or PIN hashes are exported.
  void _assertNoCredentialLeak(dynamic data) {
    if (data is Map) {
      for (final entry in data.entries) {
        final keyStr = entry.key.toString();
        for (final pattern in _credentialPatterns) {
          if (pattern.hasMatch(keyStr)) {
            throw StateError(
              'Security violation (SEC-AUTH-02): Export key "$keyStr" contains sensitive credential data.',
            );
          }
        }
        _assertNoCredentialLeak(entry.value);
      }
    } else if (data is List) {
      for (final item in data) {
        _assertNoCredentialLeak(item);
      }
    } else if (data is String) {
      for (final pattern in _credentialPatterns) {
        if (pattern.hasMatch(data)) {
          throw StateError(
            'Security violation (SEC-AUTH-02): Export value contains prohibited credential pattern.',
          );
        }
      }
    }
  }
}
