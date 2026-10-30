import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 768;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCompact) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Operational Dashboard',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Real-time inventory, working capital, and active trade positions.',
                  style: TextStyle(color: ErpColors.muted, fontSize: 14),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ErpColors.amberSurface,
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    border: Border.all(
                      color: ErpColors.amber.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.calendar,
                        size: 14,
                        color: ErpColors.amberDark,
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'PKR Baseline • Metric Ton (MT)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.amberDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Operational Dashboard',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Real-time inventory, working capital, and active trade positions.',
                        style: TextStyle(color: ErpColors.muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ErpColors.amberSurface,
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    border: Border.all(
                      color: ErpColors.amber.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.calendar,
                        size: 14,
                        color: ErpColors.amberDark,
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'PKR Baseline • Metric Ton (MT)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.amberDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          // 4 Core KPI Summary Cards
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              final isCompact = constraints.maxWidth < 600;
              return GridView.count(
                crossAxisCount: isWide ? 4 : (isCompact ? 1 : 2),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: isWide ? 1.7 : (isCompact ? 2.5 : 1.3),
                children: const [
                  _KpiCard(
                    title: 'Virtual Inventory',
                    value: '0.000 MT',
                    subtitle: 'Unsold committed coal',
                    icon: LucideIcons.package,
                    accentColor: ErpColors.info,
                  ),
                  _KpiCard(
                    title: 'Party Receivables',
                    value: 'Rs 0.00',
                    subtitle: 'From finalized sales',
                    icon: LucideIcons.trendingUp,
                    accentColor: ErpColors.success,
                  ),
                  _KpiCard(
                    title: 'Party Payables',
                    value: 'Rs 0.00',
                    subtitle: 'To coal suppliers',
                    icon: LucideIcons.trendingDown,
                    accentColor: ErpColors.error,
                  ),
                  _KpiCard(
                    title: 'Owned Funds',
                    value: 'Rs 0.00',
                    subtitle: 'Total Bank & Cash',
                    icon: LucideIcons.wallet,
                    accentColor: ErpColors.amber,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          // Quick actions and recent activity
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: ErpColors.surfaceLow,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          LucideIcons.activity,
                          color: ErpColors.amber,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Recent Trade Position',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ErpColors.canvas,
                      borderRadius: BorderRadius.circular(ErpRadii.control),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          LucideIcons.folderOpen,
                          size: 40,
                          color: ErpColors.muted,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No coal transactions recorded yet',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Create a new coal deal to record your first purchase position.',
                          style: TextStyle(
                            fontSize: 13,
                            color: ErpColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ErpColors.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(icon, size: 16, color: accentColor),
                ),
              ],
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: ErpColors.charcoal,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
