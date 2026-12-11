import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_theme.dart';
import '../../models/backup_encryption_models.dart';
import '../../providers/backup_restore_providers.dart';
import '../../providers/desktop_folder_backup_providers.dart';
import '../../providers/restore_providers.dart';
import '../../services/backup_encryption_service.dart';
import '../../services/desktop_folder_backup_config_service.dart';
import '../../services/desktop_folder_backup_service.dart';
import '../../services/google_drive_backup_service.dart';
import 'desktop_backup_status_chip.dart';
import 'restore_impact_dialog.dart';

/// Desktop-only (Windows & macOS) folder backup, passphrase setup, and restore card.
/// Hidden on Android/iOS.
class DesktopFolderBackupCard extends ConsumerStatefulWidget {
  const DesktopFolderBackupCard({super.key});

  @override
  ConsumerState<DesktopFolderBackupCard> createState() =>
      _DesktopFolderBackupCardState();
}

class _DesktopFolderBackupCardState
    extends ConsumerState<DesktopFolderBackupCard> {
  bool _isBackingUp = false;
  bool _isRestoring = false;
  List<String> _suggestedDriveFolders = const [];
  List<DesktopBackupFileEntry> _folderBackups = const [];

  @override
  void initState() {
    super.initState();
    if (isDesktopBackupPlatform) {
      _loadSuggestionsAndFiles();
    }
  }

  Future<void> _loadSuggestionsAndFiles() async {
    try {
      final service = ref.read(desktopFolderBackupServiceProvider);
      final configService = ref.read(desktopFolderBackupConfigServiceProvider);
      final suggestions = await service.suggestGoogleDriveFolders();
      final folderPath = await configService.getFolderPath();
      final files = folderPath != null
          ? await service.listBackupsInFolder(folderPath)
          : const <DesktopBackupFileEntry>[];
      if (!mounted) return;
      setState(() {
        _suggestedDriveFolders = suggestions;
        _folderBackups = files;
      });
    } catch (_) {
      // Ignore initialization errors (e.g. uninitialized Supabase in widget tests).
    }
  }

  Future<void> _showPassphraseDialog() async {
    final controller = TextEditingController();
    final confirmController = TextEditingController();
    String? errorText;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Set Backup Passphrase'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Important: Write this passphrase down in a safe place. '
                  'Without it, your backups cannot be restored on another PC.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(ctx).colorScheme.error,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Passphrase (min 10 characters)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Confirm Passphrase',
                    border: const OutlineInputBorder(),
                    errorText: errorText,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final p1 = controller.text.trim();
                final p2 = confirmController.text.trim();
                if (p1.length <
                    DesktopFolderBackupConfigService.minPassphraseLength) {
                  setDialogState(() {
                    errorText = 'Must be at least 10 characters.';
                  });
                  return;
                }
                if (p1 != p2) {
                  setDialogState(() {
                    errorText = 'Passphrases do not match.';
                  });
                  return;
                }
                await ref
                    .read(desktopFolderBackupConfigServiceProvider)
                    .setPassphrase(p1);
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Save Passphrase'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      ref.invalidate(desktopBackupStatusProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup passphrase saved securely.')),
      );
    }
  }

  Future<void> _chooseFolder([String? preselectedPath]) async {
    final path = preselectedPath ?? await getDirectoryPath();
    if (path == null || path.trim().isEmpty) return;

    await ref
        .read(desktopFolderBackupConfigServiceProvider)
        .setFolderPath(path);
    ref.invalidate(desktopBackupStatusProvider);
    await _loadSuggestionsAndFiles();
  }

  Future<void> _runBackupNow() async {
    if (_isBackingUp) return;
    setState(() => _isBackingUp = true);
    try {
      final result = await ref
          .read(desktopFolderBackupServiceProvider)
          .runBackup();
      ref.invalidate(desktopBackupStatusProvider);
      await _loadSuggestionsAndFiles();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.success
                ? 'Backup saved and verified: ${result.filePath}'
                : (result.errorMessage ?? 'Backup failed.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _pickAndRestoreFile() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'CoalERP Encrypted Backup', extensions: ['enc']),
      ],
    );
    if (file == null) return;
    await _restoreFromFilePath(file.path);
  }

  Future<BackupPackage> _decryptBackupPackage(
    String rawString,
    String passphrase,
  ) async {
    if (!rawString.contains('cdeb-encrypted-v1')) {
      return BackupPackage.fromJsonString(rawString);
    }

    const enc = BackupEncryptionService();
    final envelope = EncryptedBackupEnvelope.deserialize(rawString);
    Uint8List decrypted;
    try {
      decrypted = await enc.decrypt(
        envelope: envelope,
        passphrase: passphrase,
      );
    } on BackupDecryptionException {
      // Legacy decrypt-only fallback for backups created before user
      // passphrases were required.
      decrypted = await enc.decrypt(
        envelope: envelope,
        passphrase: GoogleDriveBackupService.legacyDefaultPassphrase,
      );
    }
    return BackupPackage.fromJsonString(utf8.decode(decrypted));
  }

  Future<void> _restoreFromFilePath(String filePath) async {
    if (_isRestoring) return;
    final passController = TextEditingController();
    final passphrase = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter Backup Passphrase'),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: passController,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Passphrase',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(passController.text.trim()),
            child: const Text('Decrypt & Preview'),
          ),
        ],
      ),
    );

    if (passphrase == null || passphrase.isEmpty) return;

    setState(() => _isRestoring = true);
    try {
      final bytes = await File(filePath).readAsBytes();
      final rawString = utf8.decode(bytes);
      final package = await _decryptBackupPackage(rawString, passphrase);

      final validation = ref
          .read(backupValidationServiceProvider)
          .validatePackage(package);
      if (!validation.isValid) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup validation failed: ${validation.issues.map((e) => e.message).join(', ')}',
            ),
          ),
        );
        return;
      }

      final impact = await ref.read(restoreImpactProvider(package).future);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => RestoreImpactDialog(package: package, impact: impact),
      );
      if (confirmed != true) return;

      await ref
          .read(restoreExecutionStateProvider.notifier)
          .executeRestore(package: package, userConfirmed: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Database restored successfully (safety backup taken).',
          ),
        ),
      );
    } on BackupDecryptionException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Wrong passphrase or corrupted backup file. Database was not modified.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Restore failed: $e. Database was not modified.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!isDesktopBackupPlatform) {
      return const SizedBox.shrink();
    }

    final statusAsync = ref.watch(desktopBackupStatusProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: statusAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Text('Failed to load desktop backup status: $err'),
          data: (snapshot) {
            final config = snapshot.config;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    const Icon(LucideIcons.folderSync, color: ErpColors.navy),
                    const Text(
                      'Desktop Folder Backup',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                    ),
                    const DesktopBackupStatusChip(),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Install Google Drive for desktop and choose a folder inside '
                  'My Drive so backups upload automatically.',
                  style: TextStyle(fontSize: 13, color: ErpColors.slate),
                ),
                const SizedBox(height: 16),

                // Passphrase row
                _ResponsiveActionRow(
                  icon: Icon(
                    config.hasPassphrase
                        ? Icons.lock_outline
                        : Icons.lock_open_outlined,
                    color: config.hasPassphrase
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                  title: config.hasPassphrase
                      ? 'Backup Passphrase: Set'
                      : 'Backup Passphrase: Not Set',
                  subtitle:
                      'Stored securely on this PC. Write it down elsewhere for '
                      'restoring on another PC.',
                  action: OutlinedButton(
                    onPressed: _showPassphraseDialog,
                    child: Text(
                      config.hasPassphrase
                          ? 'Change Passphrase'
                          : 'Set Passphrase',
                    ),
                  ),
                ),
                const Divider(),

                // Folder row
                _ResponsiveActionRow(
                  icon: Icon(
                    snapshot.folderAvailable
                        ? Icons.folder_outlined
                        : Icons.folder_off_outlined,
                    color: snapshot.folderAvailable
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                  title: config.folderPath ?? 'No backup folder selected',
                  subtitle: snapshot.folderAvailable
                      ? 'Status: OK'
                      : 'Status: Folder not found or not writable',
                  action: OutlinedButton.icon(
                    onPressed: () => _chooseFolder(),
                    icon: const Icon(Icons.folder_open, size: 16),
                    label: const Text('Choose backup folder'),
                  ),
                ),

                if (_suggestedDriveFolders.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final path in _suggestedDriveFolders)
                        ActionChip(
                          label: Text('Use $path'),
                          onPressed: () => _chooseFolder(path),
                        ),
                    ],
                  ),
                ],
                const Divider(),

                // Auto backup + Back Up Now
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Automatic daily backup'),
                  subtitle: Text(
                    config.lastSuccessAt != null
                        ? 'Last success: ${config.lastSuccessAt!.toLocal()}'
                        : 'No successful backup yet',
                  ),
                  value: config.autoBackupEnabled,
                  onChanged: (val) async {
                    await ref
                        .read(desktopFolderBackupConfigServiceProvider)
                        .setAutoBackupEnabled(val);
                    ref.invalidate(desktopBackupStatusProvider);
                  },
                ),
                if (config.lastError != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Last error: ${config.lastError}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                if (config.lastWarning != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Warning: ${config.lastWarning}',
                    style: const TextStyle(
                      color: ErpColors.warning,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _isBackingUp ? null : _runBackupNow,
                      icon: _isBackingUp
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.backup_outlined, size: 18),
                      label: Text(
                        _isBackingUp ? 'Backing up...' : 'Back Up Now',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _isRestoring ? null : _pickAndRestoreFile,
                      icon: const Icon(Icons.restore_page_outlined, size: 18),
                      label: const Text('Restore from file'),
                    ),
                  ],
                ),

                if (_folderBackups.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(
                    'Backups in Folder (Newest First)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in _folderBackups.take(10))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.lock_outline, size: 18),
                      title: Text(entry.fileName),
                      subtitle: Text(
                        '${(entry.sizeBytes / 1024).toStringAsFixed(1)} KB • '
                        '${entry.modifiedAt.toLocal()}',
                      ),
                      trailing: TextButton(
                        onPressed: _isRestoring
                            ? null
                            : () => _restoreFromFilePath(entry.filePath),
                        child: const Text('Restore'),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ResponsiveActionRow extends StatelessWidget {
  const _ResponsiveActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.action,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 480;
        final textColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: textTheme.titleMedium),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: textTheme.bodyMedium?.copyWith(color: ErpColors.slate),
            ),
          ],
        );

        if (isCompact) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: icon,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: textColumn),
                  ],
                ),
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: action),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              icon,
              const SizedBox(width: 16),
              Expanded(child: textColumn),
              const SizedBox(width: 16),
              action,
            ],
          ),
        );
      },
    );
  }
}
