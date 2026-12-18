import '../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/identity/identity_providers.dart';
import '../../authentication/ui/pin_setup_screen.dart';
import '../../backup_restore/ui/widgets/desktop_backup_status_chip.dart';
import '../../backup_restore/ui/backup_restore_screen.dart';
import '../../opening_balances/providers/opening_balance_providers.dart';
import '../../opening_balances/ui/go_live_wizard_screen.dart';
import '../../opening_balances/ui/opening_balance_adjustment_screen.dart';
import '../../sync/providers/sync_dashboard_providers.dart';
import '../../sync/ui/data_synchronization_screen.dart';
import '../../corrections/ui/correction_history_screen.dart';
import 'financial_reversal_screen.dart';
import '../providers/settings_providers.dart';
import 'edit_business_profile_screen.dart';

/// Settings, Dealer Business Profile & Local Device Configuration Screen (CT-021).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(dealerProfileProvider);
    final deviceAsync = ref.watch(currentDeviceProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ErpPageHeader(
            title: 'Settings & Data Management',
            subtitle: 'Manage your account, business preferences, and application data.',
            breadcrumb: 'Dashboard / Settings',
            actions: [DesktopBackupStatusChip()],
          ),
          const SizedBox(height: 24),
          _SettingsLayout(
            children: [
              // 4. Local Security PIN Card (CT-014 / CT-015)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Security & Access',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ErpResponsiveTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          LucideIcons.keyRound,
                          color: ErpColors.slate,
                          size: 24,
                        ),
                        title: const Text(
                          'Local Security PIN',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          '6-digit PIN to protect this device. Repeated failed attempts lock it for 10 minutes.',
                        ),
                        trailing: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PinSetupScreen(),
                              ),
                            );
                          },
                          child: const Text('Change PIN'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // 1. Business Profile Card (CT-021)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: profileAsync.when(
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Failed to load profile: $err',
                        style: const TextStyle(color: ErpColors.error),
                      ),
                    ),
                    data: (profile) =>
                        _buildBusinessProfileSection(context, profile),
                  ),
                ),
              ),
              // Backup & Recovery Card (CT-084 / CT-087 / Screen 29)
              Card(
                child: ErpResponsiveTile(
                  leading: const Icon(
                    LucideIcons.hardDriveDownload,
                    color: ErpColors.navy,
                  ),
                  title: const Text(
                    'Backup & Recovery',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Versioned database export, SHA-256 manifests, and dry-run restore validation.',
                  ),
                  trailing: OutlinedButton.icon(
                    key: const ValueKey('open_backup_restore_button'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ErpWorkspaceRoute(
                          child: const BackupRestoreScreen(),
                        ),
                      ),
                    ),
                    icon: const Icon(LucideIcons.arrowUpRight, size: 16),
                    label: const Text('Backup & Restore'),
                  ),
                ),
              ),
              // 3. Data Synchronization Card (CT-082 / Screen 30)
              Consumer(
                builder: (context, ref, _) {
                  final syncStats = ref.watch(syncSummaryStatsProvider);
                  final syncState = ref.watch(manualSyncControllerProvider);
                  final isSyncing = syncState.isLoading;

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ErpResponsiveRow(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: ErpResponsiveRow(
                                  children: [
                                    Icon(
                                      LucideIcons.refreshCw,
                                      color: ErpColors.navy,
                                      size: 22,
                                    ),
                                    SizedBox(width: 10),
                                    Flexible(
                                      child: Text(
                                        'Data Synchronization',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: ErpColors.charcoal,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                key: const ValueKey('open_sync_center_button'),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ErpWorkspaceRoute(
                                      child: const DataSynchronizationScreen(),
                                    ),
                                  ),
                                ),
                                icon: const Icon(
                                  LucideIcons.arrowUpRight,
                                  size: 16,
                                ),
                                label: const Text('Open Sync Center'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Review pending changes, sync history, and conflicts.',
                            style: TextStyle(
                              color: ErpColors.muted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              _buildBadge(
                                'Queued: ${syncStats.pendingCount}',
                                LucideIcons.clock,
                              ),
                              _buildBadge(
                                'Synced: ${syncStats.syncedCount}',
                                LucideIcons.cloudCheck,
                              ),
                              _buildBadge(
                                'Conflicts: ${syncStats.openConflictsCount}',
                                LucideIcons.triangleAlert,
                                color: syncStats.hasConflicts
                                    ? const Color(0xFFD97706)
                                    : null,
                              ),
                              _buildBadge(
                                'Errors: ${syncStats.failedCount}',
                                LucideIcons.circleAlert,
                                color: syncStats.hasErrors
                                    ? ErpColors.error
                                    : null,
                              ),
                              _buildBadge(
                                syncStats.isOnline
                                    ? 'Online (Connected)'
                                    : 'Offline',
                                syncStats.isOnline
                                    ? LucideIcons.wifi
                                    : LucideIcons.wifiOff,
                                color: syncStats.isOnline
                                    ? ErpColors.success
                                    : ErpColors.slate,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ErpResponsiveRow(
                            children: [
                              ElevatedButton.icon(
                                key: const ValueKey('settings_sync_now_button'),
                                onPressed: isSyncing
                                    ? null
                                    : () async {
                                        await ref
                                            .read(
                                              manualSyncControllerProvider
                                                  .notifier,
                                            )
                                            .triggerSync(forceRetry: true);
                                      },
                                icon: isSyncing
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        LucideIcons.refreshCw,
                                        size: 14,
                                      ),
                                label: Text(
                                  isSyncing ? 'Syncing...' : 'Sync Now',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ErpColors.navy,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                              if (syncState.hasValue &&
                                  syncState.value != null) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    syncState.value!.isOnline
                                        ? 'Last sync: ${syncState.value!.pushedCount} sent, ${syncState.value!.pulledCount} received'
                                        : 'Offline: changes are saved on this device.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: syncState.value!.isOnline
                                          ? ErpColors.success
                                          : const Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              // 2. Device & Terminal Installation Card (CT-020)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'This Device',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 16),
                      deviceAsync.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (err, _) => Text(
                          'Device error: $err',
                          style: const TextStyle(color: ErpColors.error),
                        ),
                        data: (device) => ErpResponsiveTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            LucideIcons.shieldCheck,
                            color: ErpColors.amber,
                            size: 24,
                          ),
                          title: Text(
                            'Device: ${device.devicePrefix}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Deal numbers start with D-${device.devicePrefix}-',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Card(
                child: ErpResponsiveTile(
                  leading: const Icon(
                    LucideIcons.fileWarning,
                    color: ErpColors.amberDark,
                  ),
                  title: const Text(
                    'Financial Corrections',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Correct a posted transaction while keeping its original record.',
                  ),
                  trailing: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => CorrectionHistoryScreen.open(context),
                        icon: const Icon(LucideIcons.rotateCcw, size: 16),
                        label: const Text('View History'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => FinancialReversalScreen.open(context),
                        icon: const Icon(LucideIcons.rotateCcw, size: 16),
                        label: const Text('Create Correction'),
                      ),
                    ],
                  ),
                ),
              ),
              // 5. Go-Live & Opening Balances Card (CT-054)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Go-Live & Opening Balances',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Consumer(
                        builder: (context, ref, _) {
                          final goLiveAsync = ref.watch(goLiveDateProvider);

                          return goLiveAsync.when(
                            data: (date) {
                              if (date != null) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ErpResponsiveTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        LucideIcons.calendarCheck,
                                        color: ErpColors.success,
                                        size: 24,
                                      ),
                                      title: Text(
                                        'Go-Live Cutoff Established (${date.formatHuman()})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: ErpColors.charcoal,
                                        ),
                                      ),
                                      subtitle: const Text(
                                        'The accounting start date is active. Record routine transactions on or after this date.',
                                      ),
                                      trailing: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: ErpColors.success.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            ErpRadii.small,
                                          ),
                                        ),
                                        child: const ErpResponsiveRow(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              LucideIcons.lock,
                                              size: 12,
                                              color: ErpColors.success,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'LOCKED',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: ErpColors.success,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          OpeningBalanceAdjustmentScreen.open(
                                            context,
                                          ),
                                      icon: const Icon(
                                        LucideIcons.fileDiff,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Adjust Opening Balance',
                                      ),
                                    ),
                                  ],
                                );
                              }

                              return ErpResponsiveTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  LucideIcons.flag,
                                  color: ErpColors.amberDark,
                                  size: 24,
                                ),
                                title: const Text(
                                  'Opening Balances Not Configured',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: ErpColors.charcoal,
                                  ),
                                ),
                                subtitle: const Text(
                                  'Establish cutoff date, opening bank/cash funds, signed customer/supplier balances, and virtual inventory.',
                                ),
                                trailing: ElevatedButton.icon(
                                  onPressed: () =>
                                      GoLiveWizardScreen.open(context),
                                  icon: const Icon(
                                    LucideIcons.sparkles,
                                    size: 16,
                                  ),
                                  label: const Text('Setup Opening Balances'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: ErpColors.navy,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              );
                            },
                            loading: () => const LinearProgressIndicator(),
                            error: (err, _) =>
                                Text('Error loading go-live status: $err'),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessProfileSection(
    BuildContext context,
    DealerProfile profile,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ErpResponsiveRow(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Business Information',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ErpColors.charcoal,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => EditBusinessProfileScreen.open(context, profile),
              icon: const Icon(LucideIcons.pencil, size: 16),
              label: const Text('Edit Profile'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ErpResponsiveTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ErpRadii.control),
              border: Border.all(color: ErpColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(ErpRadii.control),
              child: Image.asset(ErpAssets.companyLogo, fit: BoxFit.cover),
            ),
          ),
          title: Text(
            profile.businessName,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          subtitle: Text(
            '${profile.address ?? "No address specified"}\nContact: ${profile.contactPhone ?? "No contact phone"}',
          ),
        ),
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 12),
        ErpResponsiveRow(
          children: [
            _buildBadge(
              'Currency: ${profile.currency}',
              LucideIcons.badgeDollarSign,
            ),
            const SizedBox(width: 12),
            _buildBadge(
              'Weight Unit: ${profile.weightUnit}',
              LucideIcons.scale,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBadge(String label, IconData icon, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: ErpColors.surfaceLow,
        borderRadius: BorderRadius.circular(ErpRadii.pill),
        border: Border.all(
          color: color?.withValues(alpha: 0.3) ?? ErpColors.border,
        ),
      ),
      child: ErpResponsiveRow(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color ?? ErpColors.slate),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color ?? ErpColors.slate,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsLayout extends StatelessWidget {
  const _SettingsLayout({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final businessCards = [children[1], children[0], children[4]];
    final operationsCards = [
      children[3],
      children[2],
      children[6],
      children[5],
    ];

    Widget column(String title, String subtitle, List<Widget> cards) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ErpColors.charcoal,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: ErpColors.muted),
                ),
              ],
            ),
          ),
          for (final card in cards)
            Padding(padding: const EdgeInsets.only(bottom: 16), child: card),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final business = column(
          'Business & Access',
          'Profile, device identity, and PIN security',
          businessCards,
        );
        final operations = column(
          'Operations & Data',
          'Synchronization, backup, and financial setup',
          operationsCards,
        );
        if (constraints.maxWidth < 1000) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [business, const SizedBox(height: 16), operations],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: business),
            const SizedBox(width: 24),
            Expanded(child: operations),
          ],
        );
      },
    );
  }
}
