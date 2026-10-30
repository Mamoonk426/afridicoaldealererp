import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import 'bank_cash_report_screen.dart';
import 'dispatch_report_screen.dart';
import 'expense_report_screen.dart';
import 'party_ledger_report_screen.dart';
import 'pending_sale_report_screen.dart';
import 'profitability_report_screen.dart';
import 'purchase_report_screen.dart';
import 'sales_report_screen.dart';

/// Screen 24: Reports Center (/reports) (CT-067).
///
/// Invariants (CT-067 Acceptance, AGENTS.md, PRD-RPT-01):
/// - Eight report card families with correct routing to implemented report screens.
/// - No fictional statistics: cards show zero placeholder data until live reporting.
/// - Pure read-only navigation hub with zero financial side effects.
/// - Unimplemented reports clearly marked as "Coming Soon" without any fake numbers.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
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
                      'Screen 24 (CT-067) — Pure reads with zero financial side effects. Reconciled PDF & XLSX exports.',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Guidance banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ErpColors.navy.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ErpColors.navy.withValues(alpha: 0.15)),
            ),
            child: const Row(
              children: [
                Icon(LucideIcons.info, size: 16, color: ErpColors.navy),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'All reports are pure query/render pipelines with zero financial write side effects. '
                    'Document download/print uses current saved data only. '
                    'No fictional statistics or fabricated weights are shown.',
                    style: TextStyle(
                      fontSize: 12,
                      color: ErpColors.navy,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 1: Financial Performance Reports
          _buildSectionHeader(
            context,
            title: 'Financial Performance',
            subtitle: 'Revenue, COGS, profitability, and expense analysis',
            icon: LucideIcons.chartColumn,
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              return GridView.count(
                crossAxisCount: isWide ? 4 : 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: isWide ? 1.35 : 1.05,
                children: [
                  _ReportCard(
                    title: 'Deal Profitability',
                    subtitle: 'Revenue - COGS - Overhead = Net Operating Profit. Cross-period purchase/sale matching.',
                    icon: LucideIcons.chartColumn,
                    route: '/reports/profitability',
                    ticket: 'CT-071',
                    isImplemented: true,
                    onTap: () => ProfitabilityReportScreen.show(context),
                  ),
                  _ReportCard(
                    title: 'Purchase Report',
                    subtitle: 'All committed purchases including pending sales. Date scoped by purchase_date.',
                    icon: LucideIcons.shoppingBag,
                    route: '/reports/purchases',
                    ticket: 'CT-068',
                    isImplemented: true,
                    onTap: () => PurchaseReportScreen.show(context),
                  ),
                  _ReportCard(
                    title: 'Sales Report',
                    subtitle: 'Finalized completed sales only. No pending sale amounts or fabricated sold weight.',
                    icon: LucideIcons.badgeCheck,
                    route: '/reports/sales',
                    ticket: 'CT-069',
                    isImplemented: true,
                    onTap: () => SalesReportScreen.show(context),
                  ),
                  _ReportCard(
                    title: 'Expense Report',
                    subtitle: 'Direct itemized vs general overhead costs. Owner drawings excluded. Not double-counted.',
                    icon: LucideIcons.pieChart,
                    route: '/reports/expenses',
                    ticket: 'CT-074',
                    isImplemented: true,
                    onTap: () => ExpenseReportScreen.show(context),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 32),

          // Section 2: Party & Account Reports
          _buildSectionHeader(
            context,
            title: 'Party & Account Statements',
            subtitle:
                'Unified party ledgers and owned bank/cash account movements',
            icon: LucideIcons.fileSpreadsheet,
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              return GridView.count(
                crossAxisCount: isWide ? 4 : 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: isWide ? 1.35 : 1.05,
                children: [
                  _ReportCard(
                    title: 'Unified Party Ledger',
                    subtitle: 'Purchase/sale/payment effects by party. Single signed net balance.',
                    icon: LucideIcons.fileSpreadsheet,
                    route: '/reports/parties',
                    ticket: 'CT-072',
                    isImplemented: true,
                    onTap: () => PartyLedgerReportScreen.show(context),
                  ),
                  _ReportCard(
                    title: 'Bank & Cash Report',
                    subtitle: 'Account statements, receipts, payments, internal transfers, owner drawings.',
                    icon: LucideIcons.landmark,
                    route: '/reports/bank-cash',
                    ticket: 'CT-073',
                    isImplemented: true,
                    onTap: () => BankCashReportScreen.show(context),
                  ),
                  _ReportCard(
                    title: 'Pending-Sale Report',
                    subtitle: 'Committed purchases lacking a finalized sale. Unsold Virtual Inventory MT.',
                    icon: LucideIcons.clock,
                    route: '/reports/pending',
                    ticket: 'CT-070',
                    isImplemented: true,
                    onTap: () => PendingSalesReportScreen.show(context),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 32),

          // Section 3: Operations Reports
          _buildSectionHeader(
            context,
            title: 'Operations & Logistics',
            subtitle: 'Dispatches, weighments, destination deliveries, and transit shortages',
            icon: LucideIcons.truck,
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              return GridView.count(
                crossAxisCount: isWide ? 4 : 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: isWide ? 1.35 : 1.05,
                children: [
                  _ReportCard(
                    title: 'Dispatch & Delivery',
                    subtitle: 'Actual operational events and weighbridge readings. Weights distinct.',
                    icon: LucideIcons.truck,
                    route: '/reports/dispatch',
                    ticket: 'CT-075',
                    isImplemented: true,
                    onTap: () => DispatchReportScreen.show(context),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: ErpColors.amber.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 16, color: ErpColors.amberDark),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: ErpColors.charcoal,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
          ],
        ),
      ],
    );
  }
}

/// A single report navigation card in the Reports Center grid (CT-067).
///
/// Shows title, subtitle, route, ticket reference, and implemented/coming-soon status.
/// Implemented reports have an active `onTap` handler; unimplemented reports show
/// a "Coming Soon" badge and a disabled tap with a snackbar notification.
class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    required this.ticket,
    this.isImplemented = false,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final String ticket;
  final bool isImplemented;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: BorderSide(
          color: isImplemented
              ? ErpColors.amber.withValues(alpha: 0.3)
              : ErpColors.border,
        ),
      ),
      child: InkWell(
        onTap: isImplemented
            ? onTap
            : () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '$title ($ticket) is scheduled for implementation. No fictional statistics.',
                    ),
                    backgroundColor: ErpColors.slate,
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
        borderRadius: BorderRadius.circular(ErpRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Icon row with status badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isImplemented
                          ? ErpColors.amber.withValues(alpha: 0.12)
                          : ErpColors.surfaceLow,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      icon,
                      color: isImplemented ? ErpColors.amber : ErpColors.muted,
                      size: 20,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isImplemented
                          ? ErpColors.success.withValues(alpha: 0.1)
                          : ErpColors.border.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isImplemented ? 'Live' : 'Coming Soon',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: isImplemented
                            ? ErpColors.success
                            : ErpColors.muted,
                      ),
                    ),
                  ),
                ],
              ),

              // Title, subtitle, route
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isImplemented
                          ? ErpColors.charcoal
                          : ErpColors.slate,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: ErpColors.muted,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        isImplemented
                            ? LucideIcons.arrowRight
                            : LucideIcons.lock,
                        size: 12,
                        color: isImplemented
                            ? ErpColors.amber
                            : ErpColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '$route ($ticket)',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: isImplemented
                                ? ErpColors.amberDark
                                : ErpColors.muted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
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
