import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_theme.dart';
import '../../models/backup_package.dart';
import '../../models/restore_models.dart';
import '../../providers/restore_providers.dart';

/// Modal dialog for reviewing restore impact, data-loss boundaries, and obtaining deliberate confirmation (CT-087).
///
/// Invariants:
/// - Explicitly displays delta between current local state and incoming backup.
/// - Warns if unsynced outbox events will be lost.
/// - Requires deliberate user confirmation checkbox before enabling the restore action.
/// - No automatic restore on file select.
class RestoreImpactDialog extends ConsumerStatefulWidget {
  const RestoreImpactDialog({
    super.key,
    required this.package,
    required this.impact,
  });

  final BackupPackage package;
  final RestoreImpactPreview impact;

  @override
  ConsumerState<RestoreImpactDialog> createState() =>
      _RestoreImpactDialogState();
}

class _RestoreImpactDialogState extends ConsumerState<RestoreImpactDialog> {
  bool _userConfirmed = false;
  bool _isRestoring = false;

  @override
  Widget build(BuildContext context) {
    final impact = widget.impact;
    final manifest = widget.package.manifest;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(LucideIcons.databaseZap, color: ErpColors.error, size: 24),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Database Restore Impact & Confirmation',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Data-Loss Warning Banner
              if (impact.hasDataLossRisk ||
                  impact.warningMessages.isNotEmpty) ...[
                Container(
                  key: const ValueKey('data_loss_warning_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(ErpRadii.small),
                    border: Border.all(color: ErpColors.error),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.alertTriangle,
                            color: ErpColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Warning: Data-Loss Boundary Risk',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.red.shade900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...impact.warningMessages.map(
                        (w) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: ErpColors.error,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  w,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.red.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 2. Incoming Manifest Information
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ErpColors.surfaceLow,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: ErpColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'INCOMING BACKUP PACKAGE',
                          style: TextStyle(
                            fontSize: 11,
                            color: ErpColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          manifest.dealerBusinessName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        Text(
                          'Exported: ${manifest.exportedAt.toLocal().toString().split('.').first}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: ErpColors.muted,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                            border: Border.all(color: Colors.green.shade300),
                          ),
                          child: const Text(
                            'SHA-256 VERIFIED',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: ErpColors.success,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${impact.incomingTotalRecords} total records',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.charcoal,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Table Deltas Breakdown
              const Text(
                'Record Impact Breakdown',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.charcoal,
                ),
              ),
              const SizedBox(height: 8),

              Table(
                border: TableBorder.all(color: ErpColors.border),
                columnWidths: const {
                  0: FlexColumnWidth(2),
                  1: FlexColumnWidth(1),
                  2: FlexColumnWidth(1),
                  3: FlexColumnWidth(1),
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: Colors.grey.shade100),
                    children: const [
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Table',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Current',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Incoming',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Net Delta',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  ...impact.tableDeltas.map(
                    (td) => TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            td.tableName,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            '${td.currentCount}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            '${td.incomingCount}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            td.delta > 0 ? '+${td.delta}' : '${td.delta}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: td.delta >= 0
                                  ? ErpColors.success
                                  : ErpColors.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 4. Pre-restore Safety Snapshot Notice
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                ),
                child: const Row(
                  children: [
                    Icon(LucideIcons.shieldCheck, color: Colors.blue, size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'A safety backup copy of your current local database will be automatically created on disk before replacement begins.',
                        style: TextStyle(fontSize: 11, color: Colors.blueGrey),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 5. Deliberate User Confirmation Checkbox
              CheckboxListTile(
                key: const ValueKey('restore_confirmation_checkbox'),
                value: _userConfirmed,
                onChanged: _isRestoring
                    ? null
                    : (val) {
                        setState(() => _userConfirmed = val ?? false);
                      },
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'I understand that replacing the database will overwrite current local records and cannot be undone.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ErpColors.charcoal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isRestoring
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          key: const ValueKey('confirm_restore_database_button'),
          onPressed: (!_userConfirmed || _isRestoring)
              ? null
              : () async {
                  setState(() => _isRestoring = true);
                  try {
                    final result = await ref
                        .read(restoreExecutionStateProvider.notifier)
                        .executeRestore(
                          package: widget.package,
                          userConfirmed: _userConfirmed,
                        );

                    if (mounted) {
                      setState(() => _isRestoring = false);
                    }
                    if (context.mounted) {
                      Navigator.of(context).pop(true);
                      final recon = result.reconciliationReport;
                      final reconMsg = recon != null
                          ? ' (${recon.operationsRequeued} unpushed re-queued, ${recon.inboxDedupSeeded} ops deduplicated)'
                          : '';
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Database restored successfully: ${result.recordsRestored} records across ${result.restoredTableCounts.length} tables. General ledger balanced$reconMsg.',
                          ),
                          backgroundColor: ErpColors.success,
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() => _isRestoring = false);
                    }
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Database restoration failed: $e'),
                          backgroundColor: ErpColors.error,
                        ),
                      );
                    }
                  }
                },
          icon: _isRestoring
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(LucideIcons.databaseZap, size: 16),
          label: Text(
            _isRestoring
                ? 'Restoring Database...'
                : 'Confirm & Restore Database',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: ErpColors.error,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
