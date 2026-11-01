import 'dart:convert';

import '../../../core/database/app_database.dart';
import '../models/backup_package.dart';
import '../models/backup_validation_result.dart';

/// Dry-run verification service that validates backup integrity and invariants before any restore operation (CT-084 / CT-087).
///
/// Invariants (Architecture §11, SEC-AUTH-02, AGENTS.md):
/// - Rejects incomplete, altered, corrupted, or schema-incompatible exports.
/// - Validates canonical SHA-256 cryptographic payload checksum.
/// - Verifies double-entry ledger balance (sum debits == sum credits).
/// - Enforces zero-credential leakage rule (SEC-AUTH-02: no plaintext PINs, PIN hashes, passwords, or tokens).
/// - Enforces dealer multi-tenant isolation boundary.
/// - PURE READ-ONLY VERIFICATION: Performs zero mutations to database or ledgers.
class BackupValidationService {
  const BackupValidationService();

  static final List<RegExp> _credentialPatterns = [
    RegExp(r'pin_hash', caseSensitive: false),
    RegExp(r'pin_salt', caseSensitive: false),
    RegExp(r'local_pin', caseSensitive: false),
    RegExp(r'service_role', caseSensitive: false),
    RegExp(r'refresh_token', caseSensitive: false),
    RegExp(r'access_token', caseSensitive: false),
    RegExp(r'bearer\s+[a-zA-Z0-9\._\-]+', caseSensitive: false),
  ];

  /// Parses and validates a raw backup JSON string.
  BackupValidationResult validateJsonString(
    String jsonString, {
    String? expectedDealerId,
    int maxSupportedSchemaVersion = AppDatabase.currentSchemaVersion,
  }) {
    if (jsonString.trim().isEmpty) {
      return BackupValidationResult.malformed('Backup file is empty.');
    }

    try {
      final dynamic decoded = jsonDecode(jsonString);
      if (decoded is! Map) {
        return BackupValidationResult.malformed(
          'Root JSON must be a valid object.',
        );
      }
      final map = Map<String, dynamic>.from(decoded);
      if (!map.containsKey('manifest') || !map.containsKey('payload')) {
        return BackupValidationResult.malformed(
          'Missing required root properties: "manifest" and "payload" are mandatory.',
        );
      }

      final package = BackupPackage.fromJson(map);
      return validatePackage(
        package,
        expectedDealerId: expectedDealerId,
        maxSupportedSchemaVersion: maxSupportedSchemaVersion,
      );
    } on FormatException catch (e) {
      return BackupValidationResult.malformed(
        'JSON syntax error: ${e.message}',
      );
    } catch (e) {
      return BackupValidationResult.malformed(
        'Unexpected error parsing backup: $e',
      );
    }
  }

  /// Performs deep validation on an already parsed [BackupPackage].
  BackupValidationResult validatePackage(
    BackupPackage package, {
    String? expectedDealerId,
    int maxSupportedSchemaVersion = AppDatabase.currentSchemaVersion,
  }) {
    final issues = <BackupValidationIssue>[];
    final manifest = package.manifest;
    final payload = package.payload;

    // 1. Schema version check
    if (manifest.schemaVersion > maxSupportedSchemaVersion) {
      issues.add(
        BackupValidationIssue(
          severity: BackupValidationSeverity.error,
          code: 'UNSUPPORTED_SCHEMA_VERSION',
          message:
              'Backup schema version (${manifest.schemaVersion}) is higher than supported ($maxSupportedSchemaVersion). Please update the app.',
          field: 'manifest.schemaVersion',
        ),
      );
    } else if (manifest.schemaVersion < 1) {
      issues.add(
        BackupValidationIssue(
          severity: BackupValidationSeverity.error,
          code: 'INVALID_SCHEMA_VERSION',
          message: 'Invalid schema version: ${manifest.schemaVersion}.',
          field: 'manifest.schemaVersion',
        ),
      );
    }

    // 2. Owner UUID verification (multi-tenant boundary)
    if (expectedDealerId != null &&
        manifest.dealerId.isNotEmpty &&
        expectedDealerId.isNotEmpty &&
        manifest.dealerId != expectedDealerId) {
      issues.add(
        BackupValidationIssue(
          severity: BackupValidationSeverity.error,
          code: 'OWNER_MISMATCH',
          message:
              'Backup belongs to dealer "${manifest.dealerBusinessName}" (${manifest.dealerId}), which does not match active account ($expectedDealerId).',
          field: 'manifest.dealerId',
        ),
      );
    }

    // 3. Cryptographic SHA-256 payload checksum validation
    final computedPayloadChecksum = BackupPackage.calculatePayloadChecksum(
      payload,
    );
    if (manifest.payloadChecksumSha256.isEmpty ||
        manifest.payloadChecksumSha256.toLowerCase() !=
            computedPayloadChecksum.toLowerCase()) {
      issues.add(
        BackupValidationIssue(
          severity: BackupValidationSeverity.error,
          code: 'CHECKSUM_MISMATCH',
          message:
              'Cryptographic payload checksum mismatch! Expected ${manifest.payloadChecksumSha256}, calculated $computedPayloadChecksum. The export was altered or corrupted.',
          field: 'manifest.payloadChecksumSha256',
        ),
      );
    }

    // 4. Manifest metadata checksum check (if present)
    if (manifest.manifestChecksumSha256 != null &&
        manifest.manifestChecksumSha256!.isNotEmpty) {
      final expectedManifestChecksum = manifest.calculateManifestChecksum();
      if (manifest.manifestChecksumSha256 != expectedManifestChecksum) {
        issues.add(
          BackupValidationIssue(
            severity: BackupValidationSeverity.error,
            code: 'MANIFEST_CORRUPTED',
            message: 'Manifest metadata header checksum verification failed.',
            field: 'manifest.manifestChecksumSha256',
          ),
        );
      }
    }

    // 5. Entity counts completeness check
    final actualCounts = payload.getEntityCounts();
    final expectedCounts = manifest.entityCounts;

    for (final entry in expectedCounts.entries) {
      final table = entry.key;
      final expectedCount = entry.value;
      final actualCount = actualCounts[table] ?? 0;

      if (expectedCount != actualCount) {
        issues.add(
          BackupValidationIssue(
            severity: BackupValidationSeverity.error,
            code: 'COUNT_MISMATCH',
            message:
                'Incomplete export: table "$table" declared $expectedCount records in manifest, but payload contains $actualCount.',
            field: 'payload.$table',
          ),
        );
      }
    }

    // Check if payload contains tables not registered in manifest
    for (final entry in actualCounts.entries) {
      if (!expectedCounts.containsKey(entry.key) && entry.value > 0) {
        issues.add(
          BackupValidationIssue(
            severity: BackupValidationSeverity.warning,
            code: 'UNDECLARED_TABLE',
            message:
                'Payload contains ${entry.value} records for table "${entry.key}", which is omitted from manifest.',
            field: 'payload.${entry.key}',
          ),
        );
      }
    }

    // 6. Credential leakage detection (SEC-AUTH-02)
    final credentialViolations = _scanForCredentials(package.toJson());
    for (final violation in credentialViolations) {
      issues.add(
        BackupValidationIssue(
          severity: BackupValidationSeverity.error,
          code: 'CREDENTIAL_LEAK_DETECTED',
          message:
              'Security policy violation (SEC-AUTH-02): Backup package contains prohibited authentication material ($violation).',
        ),
      );
    }

    // 7. Double-entry financial balance invariant
    final journalTotals = payload.calculateJournalTotals();
    if (!journalTotals.isBalanced) {
      issues.add(
        BackupValidationIssue(
          severity: BackupValidationSeverity.error,
          code: 'UNBALANCED_JOURNAL',
          message:
              'Double-entry balance check failed: Total debits (${journalTotals.totalDebits} paisas) do not equal total credits (${journalTotals.totalCredits} paisas).',
          field: 'payload.journalLines',
        ),
      );
    }

    // Determine primary status code
    final status = _determineStatus(issues);
    final isValid = issues.every((i) => !i.isError);

    return BackupValidationResult(
      status: status,
      isValid: isValid,
      issues: issues,
      manifest: manifest,
      expectedCounts: expectedCounts,
      actualCounts: actualCounts,
      totalDebits: journalTotals.totalDebits,
      totalCredits: journalTotals.totalCredits,
      isJournalBalanced: journalTotals.isBalanced,
      computedPayloadChecksum: computedPayloadChecksum,
    );
  }

  BackupValidationStatus _determineStatus(List<BackupValidationIssue> issues) {
    if (issues.every((i) => !i.isError)) {
      return BackupValidationStatus.valid;
    }

    final errorCodes = issues
        .where((i) => i.isError)
        .map((i) => i.code)
        .toSet();
    if (errorCodes.contains('CREDENTIAL_LEAK_DETECTED')) {
      return BackupValidationStatus.credentialLeakDetected;
    }
    if (errorCodes.contains('UNSUPPORTED_SCHEMA_VERSION') ||
        errorCodes.contains('INVALID_SCHEMA_VERSION')) {
      return BackupValidationStatus.unsupportedSchema;
    }
    if (errorCodes.contains('CHECKSUM_MISMATCH') ||
        errorCodes.contains('MANIFEST_CORRUPTED')) {
      return BackupValidationStatus.tamperedChecksum;
    }
    if (errorCodes.contains('COUNT_MISMATCH')) {
      return BackupValidationStatus.incompleteExport;
    }
    if (errorCodes.contains('OWNER_MISMATCH')) {
      return BackupValidationStatus.ownerMismatch;
    }
    if (errorCodes.contains('UNBALANCED_JOURNAL')) {
      return BackupValidationStatus.unbalancedJournal;
    }

    return BackupValidationStatus.malformedPackage;
  }

  List<String> _scanForCredentials(dynamic data, [String path = 'root']) {
    final violations = <String>[];
    if (data is Map) {
      for (final entry in data.entries) {
        final key = entry.key.toString();
        final currentPath = '$path.$key';
        for (final pattern in _credentialPatterns) {
          if (pattern.hasMatch(key)) {
            violations.add('key at $currentPath');
          }
        }
        violations.addAll(_scanForCredentials(entry.value, currentPath));
      }
    } else if (data is List) {
      for (int i = 0; i < data.length; i++) {
        violations.addAll(_scanForCredentials(data[i], '$path[$i]'));
      }
    } else if (data is String) {
      for (final pattern in _credentialPatterns) {
        if (pattern.hasMatch(data)) {
          violations.add('string value at $path');
        }
      }
    }
    return violations;
  }
}
