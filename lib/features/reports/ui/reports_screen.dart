import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reports & Business Intelligence',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Pure reads with zero financial side effects. Reconciled PDF & XLSX exports.',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              return GridView.count(
                crossAxisCount: isWide ? 4 : 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: isWide ? 1.4 : 1.1,
                children: const [
                  _ReportCard(
                    title: 'Purchase Report',
                    subtitle: 'Committed purchases by date',
                    icon: LucideIcons.shoppingBag,
                  ),
                  _ReportCard(
                    title: 'Sales Report',
                    subtitle: 'Finalized completed sales',
                    icon: LucideIcons.badgeCheck,
                  ),
                  _ReportCard(
                    title: 'Pending-Sale Report',
                    subtitle: 'Unsold Virtual Inventory MT',
                    icon: LucideIcons.clock,
                  ),
                  _ReportCard(
                    title: 'Party Ledgers',
                    subtitle: 'Unified balance statements',
                    icon: LucideIcons.fileSpreadsheet,
                  ),
                  _ReportCard(
                    title: 'Cash Book',
                    subtitle: 'Daily cash in/out register',
                    icon: LucideIcons.bookOpen,
                  ),
                  _ReportCard(
                    title: 'Bank Statement',
                    subtitle: 'Bank transactions & reconciliation',
                    icon: LucideIcons.landmark,
                  ),
                  _ReportCard(
                    title: 'Expense Summary',
                    subtitle: 'Operating overhead & drawings',
                    icon: LucideIcons.pieChart,
                  ),
                  _ReportCard(
                    title: 'Trial Balance',
                    subtitle: 'Double-entry audit verification',
                    icon: LucideIcons.scale,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: () {},
        borderRadius: BorderRadius.circular(ErpRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: ErpColors.surfaceLow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: ErpColors.amber, size: 20),
              ),
              Column(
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
                    style: const TextStyle(
                      fontSize: 12,
                      color: ErpColors.muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
