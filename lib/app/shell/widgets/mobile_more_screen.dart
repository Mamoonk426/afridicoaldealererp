import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../features/authentication/ui/pin_unlock_screen.dart';
import '../../../features/backup_restore/ui/backup_restore_screen.dart';
import '../../../features/reports/ui/profitability_report_screen.dart';
import '../../../features/reports/ui/purchase_report_screen.dart';
import '../../../features/reports/ui/reports_screen.dart';
import '../../../features/reports/ui/sales_report_screen.dart';
import '../../../features/settings/providers/settings_providers.dart';
import '../../../features/settings/ui/edit_business_profile_screen.dart';
import '../../../features/settings/ui/settings_screen.dart';
import '../../../features/sync/ui/data_synchronization_screen.dart';
import '../../../features/sync/ui/widgets/sync_indicator.dart';
import '../../theme/app_theme.dart';
import '../erp_workspace_route.dart';
import '../navigation_provider.dart';

/// Dedicated mobile hub screen for the "More" navigation tab.
class MobileMoreScreen extends ConsumerWidget {
  const MobileMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(dealerProfileProvider).valueOrNull;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Dealership identity banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff1e293b), Color(0xff111827)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(ErpRadii.card),
              border: Border.all(
                color: ErpColors.amber.withValues(alpha: 0.3),
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1a0f172a),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    child: Image.asset(
                      ErpAssets.companyLogo,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile?.businessName ?? 'Afridi Coal Traders',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        profile?.address ?? 'Wholesale Coal Yard & Operations',
                        style: const TextStyle(
                          color: Color(0xff94a3b8),
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: ErpColors.amber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(ErpRadii.pill),
                        ),
                        child: const Text(
                          'ACD ERP • v1.0',
                          style: TextStyle(
                            color: ErpColors.amber,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Section 1: Reports & Business Intelligence
          _sectionHeader('REPORTS & ANALYTICS'),
          const SizedBox(height: 8),
          _menuCard([
            _menuTile(
              icon: LucideIcons.barChart3,
              iconColor: ErpColors.info,
              title: 'Reports Center',
              subtitle: 'Comprehensive financial, audit, and trading reports',
              onTap: () {
                ref
                    .read(navigationProvider.notifier)
                    .select(AppNavDestination.reports);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ErpWorkspaceRoute(
                      showBackButton: true,
                      child: const ReportsScreen(),
                    ),
                  ),
                );
              },
            ),
            const Divider(height: 1, indent: 56),
            _menuTile(
              icon: LucideIcons.trendingUp,
              iconColor: ErpColors.success,
              title: 'Trading Profitability',
              subtitle: 'Realized gross profit, margins, and cost analysis',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ErpWorkspaceRoute(
                    showBackButton: true,
                    child: const ProfitabilityReportScreen(),
                  ),
                ),
              ),
            ),
            const Divider(height: 1, indent: 56),
            _menuTile(
              icon: LucideIcons.shoppingCart,
              iconColor: ErpColors.charcoal,
              title: 'Purchase Reports',
              subtitle: 'Inward coal volume, rates, and supplier summary',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ErpWorkspaceRoute(child: const PurchaseReportScreen()),
                ),
              ),
            ),
            const Divider(height: 1, indent: 56),
            _menuTile(
              icon: LucideIcons.receipt,
              iconColor: ErpColors.amberDark,
              title: 'Sales Reports',
              subtitle: 'Customer billing, dispatch weight, and revenue',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ErpWorkspaceRoute(child: const SalesReportScreen()),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 20),

          // Section 2: Settings & Data Management
          _sectionHeader('MANAGEMENT & SYSTEM'),
          const SizedBox(height: 8),
          _menuCard([
            _menuTile(
              icon: LucideIcons.settings,
              iconColor: ErpColors.slate,
              title: 'Dealership Settings',
              subtitle: 'Configuration, security PIN, and device prefix',
              onTap: () {
                ref
                    .read(navigationProvider.notifier)
                    .select(AppNavDestination.settings);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ErpWorkspaceRoute(
                      showBackButton: true,
                      child: const SettingsScreen(),
                    ),
                  ),
                );
              },
            ),
            if (profile != null) ...[
              const Divider(height: 1, indent: 56),
              _menuTile(
                icon: LucideIcons.building,
                iconColor: ErpColors.amberDark,
                title: 'Business Profile',
                subtitle: 'Dealership name, yard address, and contact phone',
                onTap: () => EditBusinessProfileScreen.open(context, profile),
              ),
            ],
            const Divider(height: 1, indent: 56),
            _menuTile(
              icon: LucideIcons.hardDriveDownload,
              iconColor: ErpColors.navy,
              title: 'Backup & Database Recovery',
              subtitle: 'Create snapshots and restore encrypted backups',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ErpWorkspaceRoute(child: const BackupRestoreScreen()),
                ),
              ),
            ),
            const Divider(height: 1, indent: 56),
            _menuTile(
              icon: LucideIcons.refreshCw,
              iconColor: ErpColors.info,
              title: 'Cloud Synchronization',
              subtitle: 'Outbox events, online status, and pending syncs',
              trailing: const SyncIndicator(compact: true),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ErpWorkspaceRoute(
                    child: const DataSynchronizationScreen(),
                  ),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 20),

          // Section 3: Security & Session
          _sectionHeader('TERMINAL SECURITY'),
          const SizedBox(height: 8),
          _menuCard([
            _menuTile(
              icon: LucideIcons.lock,
              iconColor: ErpColors.error,
              title: 'Lock Terminal',
              subtitle: 'Lock session immediately and switch to PIN unlock',
              trailing: const Icon(
                LucideIcons.logOut,
                size: 18,
                color: ErpColors.error,
              ),
              onTap: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => const PinUnlockScreen(),
                  ),
                );
              },
            ),
          ]),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  static Widget _sectionHeader(String title) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Text(
      title,
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: ErpColors.muted,
        letterSpacing: 1.0,
      ),
    ),
  );

  static Widget _menuCard(List<Widget> children) => Material(
    color: ErpColors.surface,
    borderRadius: BorderRadius.circular(ErpRadii.card),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        border: Border.all(color: ErpColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060f172a),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        child: Column(children: children),
      ),
    ),
  );

  static Widget _menuTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    leading: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(ErpRadii.control),
      ),
      child: Icon(icon, color: iconColor, size: 20),
    ),
    title: Text(
      title,
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: ErpColors.charcoal,
      ),
    ),
    subtitle: Text(
      subtitle,
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        color: ErpColors.muted,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing:
        trailing ??
        const Icon(LucideIcons.chevronRight, size: 18, color: ErpColors.muted),
    onTap: onTap,
  );
}
