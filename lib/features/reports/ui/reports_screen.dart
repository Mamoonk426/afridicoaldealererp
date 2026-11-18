import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/widgets/erp_motion.dart';
import 'bank_cash_report_screen.dart';
import 'dispatch_report_screen.dart';
import 'expense_report_screen.dart';
import 'party_ledger_report_screen.dart';
import 'pending_sale_report_screen.dart';
import 'profitability_report_screen.dart';
import 'purchase_report_screen.dart';
import 'sales_report_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final groups = <({String title, String subtitle, List<_ReportLink> links})>[
      (
        title: 'Trading Reports',
        subtitle: 'Purchases, sales, pending deals, and trading profitability.',
        links: [
          _ReportLink(
            'Purchase Report',
            'Review recorded coal purchases and purchased quantities.',
            LucideIcons.shoppingBag,
            () => PurchaseReportScreen.show(context),
          ),
          _ReportLink(
            'Sales Report',
            'Review finalized coal sales and sales amounts.',
            LucideIcons.receipt,
            () => SalesReportScreen.show(context),
          ),
          _ReportLink(
            'Pending-Sale Report',
            'Review purchased loads awaiting sale completion.',
            LucideIcons.clipboardList,
            () => PendingSalesReportScreen.show(context),
          ),
          _ReportLink(
            'Deal Profitability',
            'Analyze finalized deal revenue, costs, and trading profit.',
            LucideIcons.chartColumn,
            () => ProfitabilityReportScreen.show(context),
          ),
        ],
      ),
      (
        title: 'Financial Reports',
        subtitle: 'Party balances, financial accounts, and business expenses.',
        links: [
          _ReportLink(
            'Unified Party Ledger',
            'Review unified party transactions and net balances.',
            LucideIcons.bookOpen,
            () => PartyLedgerReportScreen.show(context),
          ),
          _ReportLink(
            'Bank & Cash Report',
            'Review account statements, receipts, payments, and transfers.',
            LucideIcons.landmark,
            () => BankCashReportScreen.show(context),
          ),
          _ReportLink(
            'Expense Report',
            'Analyze direct deal costs and general operating expenses.',
            LucideIcons.wallet,
            () => ExpenseReportScreen.show(context),
          ),
        ],
      ),
      (
        title: 'Operations Reports',
        subtitle: 'Truck movement, recorded weights, and delivery information.',
        links: [
          _ReportLink(
            'Dispatch & Delivery',
            'Review truck dispatches, weighbridge records, and deliveries.',
            LucideIcons.truck,
            () => DispatchReportScreen.show(context),
          ),
        ],
      ),
    ];
    final compact = MediaQuery.sizeOf(context).width < 600;
    return SingleChildScrollView(
      padding: EdgeInsets.all(compact ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ErpPageHeader(
            title: 'Reports Center',
            breadcrumb: 'Dashboard / Reports',
            subtitle: 'Access trading, financial, and operational reports.',
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: EdgeInsets.all(compact ? 12 : 20),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(LucideIcons.search, size: 18),
                  hintText: 'Search reports...',
                ),
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
              ),
            ),
          ),
          for (final group in groups) ...[
            if (group.links.any((link) => link.matches(_query))) ...[
              const SizedBox(height: 28),
              Text(group.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                group.subtitle,
                style: const TextStyle(color: ErpColors.muted),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 600;
                  final count = constraints.maxWidth < 420
                      ? 1
                      : isCompact
                      ? 2
                      : constraints.maxWidth >= 1000
                      ? 3
                      : 2;
                  final spacing = isCompact ? 12.0 : 16.0;
                  final width =
                      (constraints.maxWidth - (count - 1) * spacing) / count;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      for (final link in group.links.where(
                        (link) => link.matches(_query),
                      ))
                        SizedBox(
                          width: width,
                          child: _ReportCard(link: link, compact: isCompact),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
          if (!groups.any(
            (group) => group.links.any((link) => link.matches(_query)),
          ))
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('No reports match your search.'),
            ),
          const SizedBox(height: 24),
          const ErpInfoBanner(
            'Reports use recorded transactions. Pending sales and unverified deliveries remain separate from finalized results.',
          ),
        ],
      ),
    );
  }
}

class _ReportLink {
  const _ReportLink(this.title, this.description, this.icon, this.open);
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback open;
  bool matches(String query) =>
      '$title $description'.toLowerCase().contains(query);
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.link, this.compact = false});

  final _ReportLink link;
  final bool compact;

  @override
  Widget build(BuildContext context) => ErpHoverCard(
    child: Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        onTap: link.open,
        child: Padding(
          padding: EdgeInsets.all(compact ? 12 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      link.title.toUpperCase(),
                      style: TextStyle(
                        color: ErpColors.muted,
                        fontSize: compact ? 10 : 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: EdgeInsets.all(compact ? 7 : 10),
                    decoration: BoxDecoration(
                      color: ErpColors.navy.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(ErpRadii.control),
                    ),
                    child: Icon(
                      link.icon,
                      color: ErpColors.navy,
                      size: compact ? 16 : 20,
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 8 : 12),
              Text(
                link.title,
                style: TextStyle(
                  fontSize: compact ? 14 : 16,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.charcoal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: compact ? 32 : 44),
                child: Text(
                  link.description,
                  style: TextStyle(
                    color: ErpColors.muted,
                    fontSize: compact ? 11 : 12,
                    height: 1.35,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(height: compact ? 10 : 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Open Report',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: compact ? 11 : 12,
                        color: ErpColors.navy,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      LucideIcons.arrowUpRight,
                      size: compact ? 14 : 16,
                      color: ErpColors.navy,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
