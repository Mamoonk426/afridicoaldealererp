import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../features/backup_restore/ui/backup_restore_screen.dart';
import '../../../features/reports/ui/profitability_report_screen.dart';
import '../../../features/reports/ui/purchase_report_screen.dart';
import '../../../features/reports/ui/reports_screen.dart';
import '../../../features/reports/ui/sales_report_screen.dart';
import '../../../features/settings/providers/settings_providers.dart';
import '../../../features/settings/ui/edit_business_profile_screen.dart';
import '../../../features/settings/ui/settings_screen.dart';
import '../../../features/sync/ui/data_synchronization_screen.dart';
import '../../theme/app_theme.dart';
import '../erp_workspace_route.dart';
import '../lock_terminal.dart';
import '../navigation_provider.dart';

class MobileMoreScreen extends ConsumerWidget {
  const MobileMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(dealerProfileProvider).valueOrNull;
    final tokens = context.erp;
    return SingleChildScrollView(
      padding: EdgeInsets.all(tokens.spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BusinessIdentity(
            name: profile?.businessName ?? 'Afridi Coal Traders',
            address: profile?.address ?? 'Wholesale Coal Yard & Operations',
          ),
          SizedBox(height: tokens.spacing.lg),
          _MoreSection(
            title: 'REPORTS & ANALYTICS',
            items: [
              _MoreItem(
                icon: LucideIcons.barChart3,
                iconColor: ErpColors.info,
                title: 'Reports Center',
                subtitle: 'Financial, audit, and trading reports',
                onTap: () {
                  ref
                      .read(navigationProvider.notifier)
                      .select(AppNavDestination.reports);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ErpWorkspaceRoute(child: const ReportsScreen()),
                    ),
                  );
                },
              ),
              _MoreItem(
                icon: LucideIcons.trendingUp,
                iconColor: ErpColors.success,
                title: 'Trading Profitability',
                subtitle: 'Realized profit, margins, and cost analysis',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ErpWorkspaceRoute(
                      child: const ProfitabilityReportScreen(),
                    ),
                  ),
                ),
              ),
              _MoreItem(
                icon: LucideIcons.shoppingCart,
                iconColor: ErpColors.charcoal,
                title: 'Purchase Reports',
                subtitle: 'Volume, rates, and supplier summaries',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ErpWorkspaceRoute(child: const PurchaseReportScreen()),
                  ),
                ),
              ),
              _MoreItem(
                icon: LucideIcons.receipt,
                iconColor: ErpColors.amberDark,
                title: 'Sales Reports',
                subtitle: 'Billing, dispatch weight, and revenue',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ErpWorkspaceRoute(child: const SalesReportScreen()),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.spacing.lg),
          _MoreSection(
            title: 'MANAGEMENT & SYSTEM',
            items: [
              _MoreItem(
                icon: LucideIcons.settings,
                iconColor: ErpColors.slate,
                title: 'Dealership Settings',
                subtitle: 'Configuration, security, and device identity',
                onTap: () {
                  ref
                      .read(navigationProvider.notifier)
                      .select(AppNavDestination.settings);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ErpWorkspaceRoute(child: const SettingsScreen()),
                    ),
                  );
                },
              ),
              if (profile != null)
                _MoreItem(
                  icon: LucideIcons.building,
                  iconColor: ErpColors.amberDark,
                  title: 'Business Profile',
                  subtitle: 'Dealership name, address, and contact',
                  onTap: () => EditBusinessProfileScreen.open(context, profile),
                ),
              _MoreItem(
                icon: LucideIcons.hardDriveDownload,
                iconColor: ErpColors.navy,
                title: 'Backup & Database Recovery',
                subtitle: 'Create and restore encrypted backups',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ErpWorkspaceRoute(child: const BackupRestoreScreen()),
                  ),
                ),
              ),
              _MoreItem(
                icon: LucideIcons.refreshCw,
                iconColor: ErpColors.info,
                title: 'Cloud Synchronization',
                subtitle: 'Outbox, connection, and pending changes',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ErpWorkspaceRoute(
                      child: const DataSynchronizationScreen(),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.spacing.lg),
          _MoreSection(
            title: 'TERMINAL SECURITY',
            items: [
              _MoreItem(
                icon: LucideIcons.lock,
                iconColor: ErpColors.error,
                title: 'Lock Terminal',
                subtitle: 'Lock immediately and switch to PIN unlock',
                trailing: const Icon(
                  LucideIcons.logOut,
                  color: ErpColors.error,
                ),
                onTap: () => lockTerminal(context),
              ),
            ],
          ),
          SizedBox(height: tokens.spacing.lg),
        ],
      ),
    );
  }
}

class _BusinessIdentity extends StatelessWidget {
  const _BusinessIdentity({required this.name, required this.address});

  final String name;
  final String address;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    return Material(
      color: ErpColors.navy,
      borderRadius: BorderRadius.circular(tokens.radii.card),
      child: Container(
        padding: EdgeInsets.all(tokens.spacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(tokens.radii.card),
          border: Border.all(color: ErpColors.amber.withValues(alpha: .3)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(tokens.radii.control),
              child: Image.asset(
                ErpAssets.companyLogo,
                width: tokens.sizes.mobileTapTarget,
                height: tokens.sizes.mobileTapTarget,
                fit: BoxFit.cover,
              ),
            ),
            SizedBox(width: tokens.spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(color: ErpColors.surface),
                  ),
                  SizedBox(height: tokens.spacing.xxs),
                  Text(
                    address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: ErpColors.borderStrong),
                  ),
                  SizedBox(height: tokens.spacing.xs),
                  const StatusChip.custom(
                    label: 'ACD ERP • v1.0',
                    color: ErpColors.amber,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreSection extends StatelessWidget {
  const _MoreSection({required this.title, required this.items});

  final String title;
  final List<_MoreItem> items;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: tokens.spacing.xxs),
          child: Text(title, style: Theme.of(context).textTheme.labelMedium),
        ),
        SizedBox(height: tokens.spacing.xs),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var index = 0; index < items.length; index++) ...[
                if (index > 0)
                  Divider(
                    height: tokens.spacing.xxs,
                    indent: tokens.sizes.iconChip + tokens.spacing.md * 2,
                  ),
                items[index],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MoreItem extends StatelessWidget {
  const _MoreItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    return ListTile(
      minTileHeight: tokens.sizes.mobileTapTarget,
      contentPadding: EdgeInsets.symmetric(horizontal: tokens.spacing.md),
      leading: Container(
        width: tokens.sizes.iconChip,
        height: tokens.sizes.iconChip,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(tokens.radii.control),
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: iconColor),
      ),
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing:
          trailing ??
          const Icon(LucideIcons.chevronRight, color: ErpColors.muted),
      onTap: onTap,
    );
  }
}
