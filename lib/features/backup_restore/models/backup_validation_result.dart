import 'backup_manifest.dart';

enum BackupValidationSeverity { error, warning }

enum BackupValidationStatus {
  valid,
  tamperedChecksum,
  incompleteExport,
  unsupportedSchema,
  ownerMismatch,
  unbalancedJournal,
  credentialLeakDetected,
  malformedPackage,
}

class BackupValidationIssue {
  const BackupValidationIssue({
    required this.severity,
    required this.code,
    required this.message,
    this.field,
  });

  final BackupValidationSeverity severity;
  final String code;
  final String message;
  final String? field;

  bool get isError => severity == BackupValidationSeverity.error;
  bool get isWarning => severity == BackupValidationSeverity.warning;

  @override
  String toString() =>
      '[$code] $message${field != null ? " (field: $field)" : ""}';
}

/// Comprehensive dry-run validation result for an export package (CT-084 / CT-087).
class BackupValidationResult {
  const BackupValidationResult({
    required this.status,
    required this.isValid,
    required this.issues,
    this.manifest,
    this.expectedCounts = const {},
    this.actualCounts = const {},
    this.totalDebits = 0,
    this.totalCredits = 0,
    this.isJournalBalanced = true,
    this.computedPayloadChecksum,
  });

  final BackupValidationStatus status;
  final bool isValid;
  final List<BackupValidationIssue> issues;
  final BackupManifest? manifest;
  final Map<String, int> expectedCounts;
  final Map<String, int> actualCounts;
  final int totalDebits;
  final int totalCredits;
  final bool isJournalBalanced;
  final String? computedPayloadChecksum;

  List<BackupValidationIssue> get errors =>
      issues.where((i) => i.isError).toList();

  List<BackupValidationIssue> get warnings =>
      issues.where((i) => i.isWarning).toList();

  String get summaryDescription {
    switch (status) {
      case BackupValidationStatus.valid:
        return 'Backup package verified. Schema, cryptographic checksum, and ledger invariants are valid.';
      case BackupValidationStatus.tamperedChecksum:
        return 'REJECTED: Checksum mismatch. The backup payload was altered or corrupted.';
      case BackupValidationStatus.incompleteExport:
        return 'REJECTED: Incomplete export. Entity record counts do not match the manifest.';
      case BackupValidationStatus.unsupportedSchema:
        return 'REJECTED: Unsupported schema version. The backup requires a newer app version.';
      case BackupValidationStatus.ownerMismatch:
        return 'REJECTED: Dealer owner mismatch. This backup belongs to another dealer.';
      case BackupValidationStatus.unbalancedJournal:
        return 'REJECTED: Unbalanced journal ledger. Total debits do not equal total credits.';
      case BackupValidationStatus.credentialLeakDetected:
        return 'REJECTED: Security violation. Export contains sensitive PIN or credential data.';
      case BackupValidationStatus.malformedPackage:
        return 'REJECTED: Malformed package. Root JSON structure is invalid.';
    }
  }

  factory BackupValidationResult.malformed(String errorMessage) {
    return BackupValidationResult(
      status: BackupValidationStatus.malformedPackage,
      isValid: false,
      issues: [
        BackupValidationIssue(
          severity: BackupValidationSeverity.error,
          code: 'MALFORMED_PACKAGE',
          message: errorMessage,
        ),
      ],
    );
  }
}
