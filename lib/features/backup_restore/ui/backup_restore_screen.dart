import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/database/app_database.dart';
import '../../../core/types/pkr_amount.dart';
import '../providers/backup_restore_providers.dart';
import '../providers/google_drive_providers.dart';
import '../models/postgres_backup_models.dart';
import '../providers/postgres_backup_providers.dart';
import '../models/restore_models.dart';
import '../providers/restore_providers.dart';
import 'widgets/restore_impact_dialog.dart';
import '../../settings/providers/settings_providers.dart';
import '../../authentication/providers/auth_state_provider.dart';

/// Screen 29: Backup & Recovery Center (CT-084 / CT-087).
///
/// Invariants (Architecture §11, SEC-AUTH-02, AGENTS.md):
/// - Point-in-time consistent exports with schema version and SHA-256 manifest.
/// - Excludes plaintext PINs, PIN hashes, passwords, or tokens (SEC-AUTH-02).
/// - Pure read-only verification: file selection or validation NEVER triggers automatic restore.
/// - Validates balanced double-entry journals (debits == credits).
class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key, this.recoveryOnly = false});

  final bool recoveryOnly;

  @override
  ConsumerState<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  final TextEditingController _jsonInputController = TextEditingController();
  bool _enforceCurrentDealer = true;

  @override
  void dispose() {
    _jsonInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exportState = ref.watch(backupExportStateProvider);
    final validationResult = ref.watch(backupValidationStateProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Recovery')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(ErpSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ErpResponsiveRow(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Backup & Recovery Center',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Versioned local data exports, SHA-256 cryptographic manifests, and dry-run restore validation.',
                        style: TextStyle(color: ErpColors.muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            if (widget.recoveryOnly) ...[
              const Text(
                'Choose an existing validated backup. Creating a backup from this incomplete installation is disabled.',
              ),
              const SizedBox(height: 24),
            ] else ...[
              // Card 1: Create Consistent Backup Export (CT-084)
              _buildExportCard(context, exportState),
              const SizedBox(height: 24),
            ],

            // Card 2: Google Drive Cloud Backup (CT-085)
            _buildGoogleDriveCard(context),
            const SizedBox(height: 24),

            if (!widget.recoveryOnly) ...[
              // Card 3: Independent PostgreSQL Remote Snapshot (CT-086)
              _buildPostgresSnapshotCard(context),
              const SizedBox(height: 24),
            ],

            // Card 4: Dry-Run Validation & Inspection (CT-084 / CT-087)
            _buildValidationCard(context, validationResult),
          ],
        ),
      ),
    );
  }

  Widget _buildExportCard(
    BuildContext context,
    AsyncValue<BackupPackage?> exportState,
  ) {
    final package = exportState.valueOrNull;
    final isGenerating = exportState.isLoading;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ErpResponsiveRow(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const ErpResponsiveRow(
                  children: [
                    Icon(
                      LucideIcons.hardDriveDownload,
                      color: ErpColors.navy,
                      size: 22,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Local Data Export',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  key: const ValueKey('generate_backup_button'),
                  onPressed: isGenerating
                      ? null
                      : () async {
                          final pkg = await ref
                              .read(backupExportStateProvider.notifier)
                              .triggerExport();
                          _jsonInputController.text = pkg.toFormattedJson(
                            pretty: true,
                          );
                        },
                  icon: isGenerating
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(LucideIcons.save, size: 16),
                  label: Text(
                    isGenerating
                        ? 'Generating Snapshot...'
                        : 'Create Backup Snapshot',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ErpColors.navy,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Generates a consistent point-in-time snapshot with SHA-256 payload checksum and entity counts. '
              'Credentials, PIN hashes, and tokens are strictly excluded (SEC-AUTH-02).',
              style: TextStyle(color: ErpColors.muted, fontSize: 13),
            ),
            if (exportState.hasError) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ErpColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: ErpColors.error),
                ),
                child: ErpResponsiveRow(
                  children: [
                    const Icon(
                      LucideIcons.circleAlert,
                      color: ErpColors.error,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Failed to create backup: ${exportState.error}',
                        style: const TextStyle(
                          color: ErpColors.error,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (package != null) ...[
              const SizedBox(height: 20),
              _buildExportSummary(context, package),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildExportSummary(BuildContext context, BackupPackage package) {
    final manifest = package.manifest;
    final journalTotals = package.payload.calculateJournalTotals();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ErpColors.surfaceLow,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: ErpColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ErpResponsiveRow(
                children: [
                  const Icon(
                    LucideIcons.circleCheck,
                    color: ErpColors.success,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Export Complete: ${manifest.exportId.substring(0, 8)}...',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              ErpResponsiveRow(
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('copy_json_button'),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text: package.toFormattedJson(pretty: true),
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Backup JSON copied to clipboard.'),
                        ),
                      );
                    },
                    icon: const Icon(LucideIcons.copy, size: 14),
                    label: const Text('Copy JSON'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    key: const ValueKey('validate_current_export_button'),
                    onPressed: () {
                      ref
                          .read(backupValidationStateProvider.notifier)
                          .validatePackage(
                            package,
                            enforceCurrentDealer: _enforceCurrentDealer,
                          );
                    },
                    icon: const Icon(LucideIcons.shieldCheck, size: 14),
                    label: const Text('Validate Snapshot'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ErpColors.amberDark,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 10,
            children: [
              _buildInfoItem('Dealer', manifest.dealerBusinessName),
              _buildInfoItem('Dealer reference', manifest.dealerId),
              _buildInfoItem(
                'Device',
                '${manifest.devicePrefix} (${manifest.deviceId.substring(0, 8)}...)',
              ),
              _buildInfoItem('Schema Version', 'v${manifest.schemaVersion}'),
              _buildInfoItem(
                'Timestamp',
                manifest.exportedAt.toLocal().toString().split('.').first,
              ),
              _buildInfoItem(
                'Total Records',
                '${manifest.totalRecords} across ${manifest.entityCounts.length} tables',
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Checksum pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(ErpRadii.small),
              border: Border.all(color: ErpColors.border),
            ),
            child: ErpResponsiveRow(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.hash, size: 14, color: ErpColors.navy),
                const SizedBox(width: 6),
                Text(
                  'Payload SHA-256: ${manifest.payloadChecksumSha256}',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Journal balance invariant
          ErpResponsiveRow(
            children: [
              Icon(
                journalTotals.isBalanced
                    ? LucideIcons.badgeCheck
                    : LucideIcons.triangleAlert,
                size: 16,
                color: journalTotals.isBalanced
                    ? ErpColors.success
                    : ErpColors.error,
              ),
              const SizedBox(width: 6),
              Text(
                journalTotals.isBalanced
                    ? 'General Ledger Balanced: Debits (${PkrAmount.fromPaisa(journalTotals.totalDebits).format()}) = Credits (${PkrAmount.fromPaisa(journalTotals.totalCredits).format()})'
                    : 'GL UNBALANCED: Debits (${PkrAmount.fromPaisa(journalTotals.totalDebits).format()}) != Credits (${PkrAmount.fromPaisa(journalTotals.totalCredits).format()})',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: journalTotals.isBalanced
                      ? ErpColors.success
                      : ErpColors.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleDriveCard(BuildContext context) {
    final connectionAsync = ref.watch(googleDriveConnectionStateProvider);
    final uploadState = ref.watch(googleDriveUploadStateProvider);
    final isUploading = uploadState.isLoading;
    final uploadResult = uploadState.valueOrNull;

    final status =
        connectionAsync.valueOrNull ?? GoogleDriveConnectionStatus.disconnected;
    final isConnected = status == GoogleDriveConnectionStatus.connected;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ErpResponsiveRow(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const ErpResponsiveRow(
                  children: [
                    Icon(LucideIcons.cloud, color: ErpColors.navy, size: 22),
                    SizedBox(width: 10),
                    Text(
                      'Google Drive Cloud Backup',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                    ),
                  ],
                ),
                _buildGdriveStatusBadge(status),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              widget.recoveryOnly
                  ? 'Connect Google Drive to download an existing encrypted backup for validation and restore.'
                  : 'Uploads authenticated, encrypted business backups to user-authorized Google Drive. '
                        'Connect your Google Drive backup folder to begin. '
                        'Failures strictly preserve local backup intact.',
              style: TextStyle(color: ErpColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                if (!isConnected)
                  ElevatedButton.icon(
                    key: const ValueKey('connect_gdrive_button'),
                    onPressed: () => _openGoogleDriveConnection(context),
                    icon: const Icon(LucideIcons.link, size: 16),
                    label: const Text('Authorize Google Drive'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ErpColors.navy,
                      foregroundColor: Colors.white,
                    ),
                  ),
                if (isConnected) ...[
                  if (!widget.recoveryOnly)
                    ElevatedButton.icon(
                      key: const ValueKey('upload_to_gdrive_button'),
                      onPressed: isUploading
                          ? null
                          : () async {
                              await ref
                                  .read(googleDriveUploadStateProvider.notifier)
                                  .triggerUpload();
                            },
                      icon: isUploading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(LucideIcons.uploadCloud, size: 16),
                      label: Text(
                        isUploading
                            ? 'Encrypting & Uploading...'
                            : 'Upload Encrypted Backup',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.navy,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  OutlinedButton.icon(
                    key: const ValueKey('disconnect_gdrive_button'),
                    onPressed: isUploading
                        ? null
                        : () async {
                            await ref
                                .read(
                                  googleDriveConnectionStateProvider.notifier,
                                )
                                .disconnect();
                          },
                    icon: const Icon(LucideIcons.unlink, size: 14),
                    label: const Text('Disconnect'),
                  ),
                ],
              ],
            ),
            if (uploadResult != null) ...[
              const SizedBox(height: 16),
              _buildUploadResultBanner(context, uploadResult),
            ],
            if (isConnected) ...[
              const SizedBox(height: 20),
              _buildCloudBackupsSection(context),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGdriveStatusBadge(GoogleDriveConnectionStatus status) {
    Color bg;
    Color fg;
    IconData icon;
    String label;

    switch (status) {
      case GoogleDriveConnectionStatus.connected:
        bg = ErpColors.success.withValues(alpha: 0.12);
        fg = ErpColors.success;
        icon = LucideIcons.cloudCheck;
        label = 'CONNECTED';
        break;
      case GoogleDriveConnectionStatus.connecting:
        bg = ErpColors.amber.withValues(alpha: 0.12);
        fg = ErpColors.amberDark;
        icon = LucideIcons.loader;
        label = 'CONNECTING...';
        break;
      case GoogleDriveConnectionStatus.error:
        bg = ErpColors.error.withValues(alpha: 0.12);
        fg = ErpColors.error;
        icon = LucideIcons.cloudAlert;
        label = 'AUTH ERROR';
        break;
      case GoogleDriveConnectionStatus.disconnected:
        bg = ErpColors.slate.withValues(alpha: 0.12);
        fg = ErpColors.slate;
        icon = LucideIcons.cloudOff;
        label = 'DISCONNECTED';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(ErpRadii.small),
      ),
      child: ErpResponsiveRow(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadResultBanner(
    BuildContext context,
    GoogleDriveUploadResult result,
  ) {
    final isSuccess = result.isSuccess;
    final color = isSuccess ? ErpColors.success : const Color(0xFFD97706);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: color),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            children: [
              Icon(
                isSuccess ? LucideIcons.circleCheck : LucideIcons.triangleAlert,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isSuccess
                      ? 'Backup Encrypted & Uploaded Successfully'
                      : 'Cloud Upload Failed — Local Backup Safely Preserved',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: color,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (isSuccess && result.uploadedFile != null)
            Text(
              'Remote File: ${result.uploadedFile!.fileName} (${(result.uploadedFile!.sizeBytes / 1024).toStringAsFixed(1)} KB)',
              style: const TextStyle(fontSize: 12),
            ),
          if (!isSuccess && result.errorMessage != null)
            Text(
              result.errorMessage!,
              style: const TextStyle(fontSize: 12, color: ErpColors.charcoal),
            ),
          if (result.localBackupPreservedPath != null) ...[
            const SizedBox(height: 4),
            ErpResponsiveRow(
              children: [
                const Icon(
                  LucideIcons.hardDrive,
                  size: 13,
                  color: ErpColors.muted,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Local Preserved Copy: ${result.localBackupPreservedPath}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: ErpColors.muted,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCloudBackupsSection(BuildContext context) {
    final listAsync = ref.watch(googleDriveBackupsListProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        const SizedBox(height: 12),
        const ErpResponsiveRow(
          children: [
            Icon(LucideIcons.cloudDownload, size: 16, color: ErpColors.slate),
            SizedBox(width: 6),
            Text(
              'Cloud Backups in Google Drive',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: ErpColors.charcoal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        listAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (err, _) => Text(
            'Error loading cloud backups: $err',
            style: const TextStyle(color: ErpColors.error, fontSize: 12),
          ),
          data: (files) {
            if (files.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No backup files found in authorized Google Drive location.',
                  style: TextStyle(color: ErpColors.muted, fontSize: 12),
                ),
              );
            }

            return Column(
              children: files.map((file) {
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    file.isEncrypted ? LucideIcons.lock : LucideIcons.fileText,
                    color: file.isEncrypted ? ErpColors.navy : ErpColors.slate,
                    size: 18,
                  ),
                  title: Text(
                    file.fileName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    'Size: ${(file.sizeBytes / 1024).toStringAsFixed(1)} KB • Modified: ${file.modifiedAt.toLocal().toString().split('.').first}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final pkg = await ref
                            .read(googleDriveBackupServiceProvider)
                            .downloadAndDecryptBackup(file.fileId);
                        _jsonInputController.text = pkg.toFormattedJson(
                          pretty: true,
                        );
                        ref
                            .read(backupValidationStateProvider.notifier)
                            .validatePackage(pkg);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Loaded ${file.fileName} into validation inspector.',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to load backup: $e'),
                              backgroundColor: ErpColors.error,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(LucideIcons.fileSearch, size: 14),
                    label: const Text('Inspect'),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _openGoogleDriveConnection(BuildContext context) async {
    final path = await ErpWorkflowScreen.open<String>(
      context,
      routeName: '/settings/backup/google-drive',
      builder: (_) => const _GoogleDriveConnectionScreen(),
    );
    if (path != null && mounted) {
      await ref
          .read(googleDriveConnectionStateProvider.notifier)
          .connectDesktopFolder(path);
    }
  }

  Widget _buildValidationCard(
    BuildContext context,
    BackupValidationResult? result,
  ) {
    final restoreState = ref.watch(restoreExecutionStateProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ErpResponsiveRow(
              children: [
                const Icon(
                  LucideIcons.shieldAlert,
                  color: ErpColors.navy,
                  size: 22,
                ),
                const SizedBox(width: 10),
                const Text(
                  'Backup Validation & Inspection',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ErpColors.charcoal,
                  ),
                ),
                const Spacer(),
                ErpResponsiveRow(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Enforce Dealer Match:',
                      style: TextStyle(fontSize: 12, color: ErpColors.muted),
                    ),
                    Switch(
                      value: _enforceCurrentDealer,
                      onChanged: (val) {
                        setState(() => _enforceCurrentDealer = val);
                      },
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Check backup compatibility, file integrity, '
              'entity completeness, double-entry ledger balance, and verifies absence of plaintext credentials.',
              style: TextStyle(color: ErpColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('backup_json_input'),
              controller: _jsonInputController,
              maxLines: 5,
              style: const TextStyle(fontFamily: 'Inter', fontSize: 12),
              decoration: const InputDecoration(
                hintText:
                    'Paste backup JSON string here for dry-run inspection...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ErpResponsiveRow(
              children: [
                ElevatedButton.icon(
                  key: const ValueKey('validate_backup_button'),
                  onPressed: () {
                    final raw = _jsonInputController.text.trim();
                    ref
                        .read(backupValidationStateProvider.notifier)
                        .validateRawJson(
                          raw,
                          enforceCurrentDealer: _enforceCurrentDealer,
                        );
                  },
                  icon: const Icon(LucideIcons.shieldCheck, size: 16),
                  label: const Text('Run Validation'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ErpColors.navy,
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: () {
                    _jsonInputController.clear();
                    ref.read(backupValidationStateProvider.notifier).reset();
                  },
                  child: const Text('Clear'),
                ),
              ],
            ),
            if (restoreState.valueOrNull != null) ...[
              const SizedBox(height: 16),
              _buildRestoredSuccessBanner(context, restoreState.valueOrNull!),
            ],
            if (result != null) ...[
              const SizedBox(height: 20),
              _buildValidationResultSection(context, result),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildValidationResultSection(
    BuildContext context,
    BackupValidationResult result,
  ) {
    final isValid = result.isValid;
    final color = isValid ? ErpColors.success : ErpColors.error;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            children: [
              Icon(
                isValid ? LucideIcons.circleCheck : LucideIcons.octagonX,
                color: color,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isValid
                          ? 'VALID BACKUP PACKAGE'
                          : 'BACKUP VALIDATION REJECTED',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: color,
                      ),
                    ),
                    Text(
                      result.summaryDescription,
                      style: TextStyle(fontSize: 13, color: color),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),
          const Text(
            'Backup Verification Checklist:',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: ErpColors.charcoal,
            ),
          ),
          const SizedBox(height: 8),
          _buildChecklistItem(
            'Schema Version Supported (v${result.manifest?.schemaVersion ?? "?"})',
            result.status != BackupValidationStatus.unsupportedSchema &&
                result.errors.every((e) => e.code != 'INVALID_SCHEMA_VERSION'),
          ),
          _buildChecklistItem(
            'Cryptographic SHA-256 Checksum Match',
            result.status != BackupValidationStatus.tamperedChecksum,
          ),
          _buildChecklistItem(
            'Entity Completeness (All table row counts match manifest)',
            result.status != BackupValidationStatus.incompleteExport,
          ),
          _buildChecklistItem(
            'Credential Exclusion (SEC-AUTH-02: Zero PINs/passwords found)',
            result.status != BackupValidationStatus.credentialLeakDetected,
          ),
          _buildChecklistItem(
            'Double-Entry Ledger Invariant (Debits == Credits: ${PkrAmount.fromPaisa(result.totalDebits).format()})',
            result.isJournalBalanced,
          ),
          _buildChecklistItem(
            'Dealer Multi-Tenant Boundary Match',
            result.status != BackupValidationStatus.ownerMismatch,
          ),
          if (result.errors.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Detailed Validation Errors:',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: ErpColors.error,
              ),
            ),
            const SizedBox(height: 8),
            ...result.errors.map(
              (err) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ErpResponsiveRow(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(LucideIcons.x, color: ErpColors.error, size: 14),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        err.message,
                        style: const TextStyle(
                          fontSize: 12,
                          color: ErpColors.error,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (isValid && result.manifest != null) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            ErpResponsiveRow(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ready for Restoration Review',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      Text(
                        'Review record count delta and data-loss boundaries before deliberate confirmation.',
                        style: TextStyle(fontSize: 11, color: ErpColors.muted),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  key: const ValueKey('review_restore_impact_button'),
                  onPressed: () async {
                    try {
                      final raw = _jsonInputController.text.trim();
                      final package = BackupPackage.fromJsonString(raw);
                      final currentDealerId =
                          ref.read(appAuthStateProvider).user?.id ??
                          ref.read(dealerProfileProvider).valueOrNull?.id;
                      if (currentDealerId == null) {
                        throw StateError('Sign in before restoring a backup.');
                      }
                      final db = ref.read(appDatabaseProvider);
                      final profiles = await db.select(db.dealerProfiles).get();
                      final currentBusinessName = profiles.isEmpty
                          ? 'Dealer backup'
                          : profiles.first.businessName;

                      final impact = await ref
                          .read(databaseRestoreServiceProvider)
                          .calculateImpact(
                            package: package,
                            currentDealerId: currentDealerId,
                            currentDealerBusinessName: currentBusinessName,
                          );

                      if (context.mounted) {
                        await showDialog<bool>(
                          context: context,
                          barrierDismissible: false,
                          builder: (ctx) => RestoreImpactDialog(
                            package: package,
                            impact: impact,
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Failed to calculate restore impact: $e',
                            ),
                            backgroundColor: ErpColors.error,
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(LucideIcons.gitCompare, size: 16),
                  label: const Text('Review Impact & Restore Database'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ErpColors.navy,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRestoredSuccessBanner(
    BuildContext context,
    RestoreExecutionResult result,
  ) {
    return Container(
      key: const ValueKey('database_restored_success_banner'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: ErpColors.success),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            children: [
              const Icon(
                LucideIcons.checkCheck,
                color: ErpColors.success,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DATABASE RESTORED & VERIFIED',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: ErpColors.success,
                      ),
                    ),
                    Text(
                      'Successfully restored ${result.recordsRestored} records. Live double-entry general ledger is fully balanced.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: ErpColors.charcoal,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () {
                  ref.read(restoreExecutionStateProvider.notifier).reset();
                },
                child: const Text('Dismiss'),
              ),
            ],
          ),
          if (result.preRestoreSafetyBackupPath != null) ...[
            const SizedBox(height: 8),
            Text(
              'Safety rollback snapshot created at: ${result.preRestoreSafetyBackupPath}',
              style: const TextStyle(fontSize: 11, color: ErpColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChecklistItem(String title, bool isPassing) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: ErpResponsiveRow(
        children: [
          Icon(
            isPassing ? LucideIcons.check : LucideIcons.x,
            color: isPassing ? ErpColors.success : ErpColors.error,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isPassing ? ErpColors.charcoal : ErpColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: ErpColors.muted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: ErpColors.charcoal,
          ),
        ),
      ],
    );
  }

  Widget _buildPostgresSnapshotCard(BuildContext context) {
    final snapshotsAsync = ref.watch(postgresSnapshotsListProvider);
    final isolatedRestoreState = ref.watch(isolatedRestoreExecutionProvider);
    final isCreating = snapshotsAsync.isLoading;
    final isTestingRestore = isolatedRestoreState.isLoading;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ErpResponsiveRow(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ErpResponsiveRow(
                  children: [
                    const Icon(
                      LucideIcons.database,
                      color: ErpColors.navy,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Independent Remote Snapshot',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        ErpResponsiveRow(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: ErpColors.navy.withAlpha(25),
                                borderRadius: BorderRadius.circular(
                                  ErpRadii.small,
                                ),
                              ),
                              child: const Text(
                                'PostgreSQL Cloud Backup',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: ErpColors.navy,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'SY-09: Live DB is not a backup',
                              style: TextStyle(
                                fontSize: 11,
                                color: ErpColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  key: const ValueKey('create_postgres_snapshot_button'),
                  onPressed: isCreating || isTestingRestore
                      ? null
                      : () async {
                          try {
                            final pkg = await ref
                                .read(postgresSnapshotsListProvider.notifier)
                                .createSnapshot();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Independent remote snapshot created (${pkg.manifest.snapshotId.substring(0, 8)}). Total records: ${pkg.manifest.totalRecords}',
                                  ),
                                  backgroundColor: ErpColors.success,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Failed to create remote snapshot: $e',
                                  ),
                                  backgroundColor: ErpColors.error,
                                ),
                              );
                            }
                          }
                        },
                  icon: isCreating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(LucideIcons.databaseBackup, size: 16),
                  label: Text(
                    isCreating
                        ? 'Creating Snapshot...'
                        : 'Create Remote Snapshot',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ErpColors.navy,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Policy Notice Box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(ErpRadii.small),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: const ErpResponsiveRow(
                children: [
                  Icon(LucideIcons.info, color: Colors.blue, size: 18),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Independent PostgreSQL snapshots are separate from synchronized live tables. '
                      'Test restores execute inside an isolated SQLite memory sandbox with zero mutation of live business data.',
                      style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Isolated Restore Result Banner (if tested)
            if (isolatedRestoreState.valueOrNull != null) ...[
              _buildIsolatedRestoreResultBanner(
                isolatedRestoreState.valueOrNull!,
              ),
              const SizedBox(height: 16),
            ] else if (isolatedRestoreState.hasError) ...[
              Container(
                key: const ValueKey('isolated_restore_error_banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: ErpColors.error),
                ),
                child: ErpResponsiveRow(
                  children: [
                    const Icon(
                      LucideIcons.alertTriangle,
                      color: ErpColors.error,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Isolated restore test failed: ${isolatedRestoreState.error}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: ErpColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Snapshots Listing
            const Text(
              'Available Remote Snapshots',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: ErpColors.charcoal,
              ),
            ),
            const SizedBox(height: 8),

            snapshotsAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  'Error loading snapshots: $err',
                  style: const TextStyle(color: ErpColors.error, fontSize: 12),
                ),
              ),
              data: (snapshots) {
                if (snapshots.isEmpty) {
                  return Container(
                    key: const ValueKey('empty_remote_snapshots_banner'),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: ErpColors.surfaceLow,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: const ErpResponsiveRow(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.archive,
                          size: 18,
                          color: ErpColors.muted,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'No remote snapshots created yet. Tap "Create Remote Snapshot" above.',
                          style: TextStyle(
                            fontSize: 13,
                            color: ErpColors.muted,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Column(
                  children: snapshots
                      .map(
                        (s) => _buildSnapshotTile(context, s, isTestingRestore),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSnapshotTile(
    BuildContext context,
    PostgresBackupSnapshot snapshot,
    bool isTestingRestore,
  ) {
    return Container(
      key: ValueKey('snapshot_tile_${snapshot.snapshotId}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: ErpColors.border),
      ),
      child: ErpResponsiveRow(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          ErpResponsiveRow(
            children: [
              const Icon(
                LucideIcons.fileArchive,
                color: ErpColors.navy,
                size: 20,
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ErpResponsiveRow(
                    children: [
                      Text(
                        'Snapshot ${snapshot.snapshotId.substring(0, 8)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(ErpRadii.small),
                          border: Border.all(color: Colors.purple.shade200),
                        ),
                        child: Text(
                          snapshot.retentionTier.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.purple.shade700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: snapshot.glIsBalanced
                              ? Colors.green.shade50
                              : Colors.red.shade50,
                          borderRadius: BorderRadius.circular(ErpRadii.small),
                          border: Border.all(
                            color: snapshot.glIsBalanced
                                ? Colors.green.shade300
                                : Colors.red.shade300,
                          ),
                        ),
                        child: Text(
                          snapshot.glIsBalanced
                              ? 'GL Balanced'
                              : 'GL Unbalanced',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: snapshot.glIsBalanced
                                ? Colors.green.shade800
                                : Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Created: ${snapshot.createdAt.toLocal().toString().split('.').first} • Total Records: ${snapshot.totalRecords}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: ErpColors.muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          OutlinedButton.icon(
            key: ValueKey(
              'test_isolated_restore_button_${snapshot.snapshotId}',
            ),
            onPressed: isTestingRestore
                ? null
                : () async {
                    try {
                      final result = await ref
                          .read(isolatedRestoreExecutionProvider.notifier)
                          .testRestoreSnapshot(snapshot);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              result.isSuccess
                                  ? 'Isolated restore verified: ${result.recordsRestored} records verified in isolated sandbox. GL balanced.'
                                  : 'Isolated restore failed: ${result.errorMessage}',
                            ),
                            backgroundColor: result.isSuccess
                                ? ErpColors.success
                                : ErpColors.error,
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error testing isolated restore: $e'),
                            backgroundColor: ErpColors.error,
                          ),
                        );
                      }
                    }
                  },
            icon: const Icon(LucideIcons.flaskConical, size: 14),
            label: const Text('Test Isolated Restore'),
            style: OutlinedButton.styleFrom(
              foregroundColor: ErpColors.navy,
              side: const BorderSide(color: ErpColors.navy),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIsolatedRestoreResultBanner(
    IsolatedRestoreVerificationResult result,
  ) {
    final isSuccess = result.isSuccess;

    return Container(
      key: const ValueKey('isolated_restore_result_banner'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isSuccess ? Colors.green.shade50 : Colors.red.shade50,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(
          color: isSuccess ? ErpColors.success : ErpColors.error,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            children: [
              Icon(
                isSuccess ? LucideIcons.shieldCheck : LucideIcons.alertTriangle,
                color: isSuccess ? ErpColors.success : ErpColors.error,
                size: 20,
              ),
              const SizedBox(width: 10),
              Text(
                isSuccess
                    ? 'Isolated Sandbox Restore: VERIFIED'
                    : 'Isolated Sandbox Restore: FAILED',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isSuccess
                      ? Colors.green.shade900
                      : Colors.red.shade900,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(ErpRadii.control),
                  border: Border.all(
                    color: isSuccess ? ErpColors.success : ErpColors.error,
                  ),
                ),
                child: const Text(
                  'Live DB Untouched',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: ErpColors.charcoal,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 24,
            runSpacing: 8,
            children: [
              _buildInfoItem('Target Sandbox', result.targetEnvironment),
              _buildInfoItem(
                'Records Restored',
                '${result.recordsRestored} across ${result.restoredEntityCounts.length} tables',
              ),
              _buildInfoItem(
                'Sandbox GL Ledger',
                'Debits: ${PkrAmount.fromPaisa(result.glTotalDebitsPaisa).format()} | Credits: ${PkrAmount.fromPaisa(result.glTotalCreditsPaisa).format()}',
              ),
              _buildInfoItem(
                'GL Balance Status',
                result.glIsBalanced ? '100% Balanced' : 'Unbalanced',
              ),
            ],
          ),
          if (result.diagnostics.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 6),
            const Text(
              'Isolation & Integrity Audit Log:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: ErpColors.charcoal,
              ),
            ),
            const SizedBox(height: 4),
            ...result.diagnostics.map(
              (d) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: ErpResponsiveRow(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.checkCheck,
                      size: 14,
                      color: ErpColors.success,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        d,
                        style: const TextStyle(
                          fontSize: 11,
                          color: ErpColors.charcoal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (result.errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              'Reason: ${result.errorMessage}',
              style: const TextStyle(
                fontSize: 12,
                color: ErpColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GoogleDriveConnectionScreen extends StatefulWidget {
  const _GoogleDriveConnectionScreen();
  @override
  State<_GoogleDriveConnectionScreen> createState() =>
      _GoogleDriveConnectionScreenState();
}

class _GoogleDriveConnectionScreenState
    extends State<_GoogleDriveConnectionScreen> {
  final _folderController = TextEditingController(
    text: '/GoogleDrive/AfridiCoalBackups',
  );
  @override
  void dispose() {
    _folderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ErpWorkflowScreen(
    title: 'Connect Google Drive',
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Specify your Google Drive for Desktop synchronized directory or cloud backup folder:',
                style: TextStyle(fontSize: 13, color: ErpColors.muted),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('gdrive_folder_input'),
                controller: _folderController,
                decoration: const InputDecoration(
                  labelText: 'Google Drive Desktop Path',
                  hintText: 'e.g. G:\\My Drive\\Afridi Coal Backups',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                key: const ValueKey('confirm_connect_gdrive_button'),
                onPressed: () =>
                    Navigator.of(context).pop(_folderController.text.trim()),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ErpColors.navy,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Authorize & Connect'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
