import '../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/shell/navigation_provider.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/widgets/erp_motion.dart';
import '../../reports/providers/purchase_report_providers.dart';
import '../../reports/providers/sales_report_providers.dart';
import '../../reports/providers/party_ledger_report_providers.dart';
import '../../reports/providers/bank_cash_report_providers.dart';
import '../../reports/providers/dispatch_report_providers.dart';
import '../../purchases/ui/purchase_draft_screen.dart';
import '../../payments/ui/receive_payment_screen.dart';
import '../../payments/ui/make_payment_screen.dart';
import '../../expenses/ui/add_general_expense_screen.dart';
import '../../deals/ui/deal_detail_screen.dart';
import 'dashboard_trading_charts.dart';
import 'mobile_dashboard_view.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile =
        MediaQuery.sizeOf(context).width < 600 ||
        MediaQuery.sizeOf(context).shortestSide < 600;

    if (isMobile) {
      return const MobileDashboardView();
    }
    final purchases = ref
        .watch(purchaseReportStreamProvider(const PurchaseReportFilter()))
        .valueOrNull;
    final sales = ref
        .watch(salesReportStreamProvider(const SalesReportFilter()))
        .valueOrNull;
    final parties = ref
        .watch(allPartiesSummaryStreamProvider(const PartyLedgerReportFilter()))
        .valueOrNull;
    final funds = ref
        .watch(
          dealershipLiquidFundsStreamProvider(const BankCashReportFilter()),
        )
        .valueOrNull;
    final pnl = ref
        .watch(businessProfitAndLossStreamProvider(const PeriodDateFilter()))
        .valueOrNull;
    final dispatch = ref
        .watch(dispatchReportStreamProvider(const DispatchReportFilter()))
        .valueOrNull;
    final inventory = ref.watch(virtualInventoryProvider).valueOrNull;
    final pendingCount = purchases?.items
        .where((item) => item.isPendingSale)
        .length;
    final compactKpis = MediaQuery.sizeOf(context).width < 600;
    void newDeal() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ErpWorkspaceRoute(child: const PurchaseDraftScreen()),
      ),
    );
    var tileIndex = 0;
    Widget tile(
      String label,
      String? value,
      IconData icon, {
      Color color = ErpColors.charcoal,
    }) => ErpEntrance(
      index: tileIndex++,
      child: ErpHoverCard(
        child: Container(
          decoration: BoxDecoration(
            color: ErpColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: ErpColors.borderStrong.withValues(alpha: 0.65),
              width: 1.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x060f172a),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(compactKpis ? 12 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: ErpColors.muted,
                          fontSize: compactKpis ? 10 : 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.all(compactKpis ? 7 : 10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: color.withValues(alpha: 0.14),
                          width: 1.0,
                        ),
                      ),
                      child: Icon(
                        icon,
                        color: color,
                        size: compactKpis ? 16 : 20,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compactKpis ? 10 : 20),
                ErpAnimatedValue(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: compactKpis ? 16 : 26,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return SingleChildScrollView(
      padding: EdgeInsets.all(compactKpis ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ErpPageHeader(
            title: 'Dashboard',
            subtitle: 'Overview of your coal trading business',
            breadcrumb: 'Dashboard / Overview',
            actions: [
              const Chip(
                avatar: Icon(LucideIcons.calendar, size: 16),
                label: Text('All time'),
              ),
              ErpPressable(
                child: ElevatedButton.icon(
                  onPressed: newDeal,
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('New Deal'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = compactKpis
                  ? 2
                  : constraints.maxWidth >= 900
                  ? 3
                  : constraints.maxWidth >= 540
                  ? 2
                  : 1;
              final width = (constraints.maxWidth - (count - 1) * 16) / count;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final item in [
                    tile(
                      'TOTAL SALES',
                      sales?.summary.totalRevenue.formatPkr(),
                      LucideIcons.receipt,
                    ),
                    tile(
                      'TOTAL PURCHASES',
                      purchases?.summary.totalPurchaseCost.formatPkr(),
                      LucideIcons.shoppingCart,
                    ),
                    tile(
                      'TRADING PROFIT',
                      pnl?.grossProfit.formatPkr(),
                      LucideIcons.trendingUp,
                      color: pnl?.grossProfit.isNegative == true
                          ? ErpColors.error
                          : ErpColors.success,
                    ),
                    tile(
                      'TOTAL RECEIVABLES',
                      parties?.summary.totalReceivables.formatPkr(),
                      LucideIcons.arrowDownLeft,
                      color: ErpColors.success,
                    ),
                    tile(
                      'TOTAL PAYABLES',
                      parties?.summary.totalPayables.formatPkr(),
                      LucideIcons.arrowUpRight,
                      color: ErpColors.error,
                    ),
                    tile(
                      'BANK & CASH BALANCE',
                      funds?.summary.totalLiquidFunds.formatPkr(),
                      LucideIcons.wallet,
                    ),
                  ])
                    SizedBox(width: width, child: item),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = compactKpis
                  ? 2
                  : constraints.maxWidth >= 760
                  ? 3
                  : 1;
              final width = (constraints.maxWidth - (count - 1) * 16) / count;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: width,
                    child: tile(
                      'Virtual Inventory',
                      inventory?.totalWeight.format(),
                      LucideIcons.package,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: tile(
                      'Pending Sales',
                      pendingCount?.toString(),
                      LucideIcons.clock,
                      color: ErpColors.amberDark,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: tile(
                      'Completed Deliveries',
                      dispatch?.summary.deliveredCount.toString(),
                      LucideIcons.truck,
                      color: ErpColors.success,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: EdgeInsets.all(compactKpis ? 14 : 20),
              child: compactKpis
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Quick Actions',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ErpPressable(
                              child: SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: newDeal,
                                  icon: const Icon(LucideIcons.plus, size: 16),
                                  label: const Text('New Deal'),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ErpPressable(
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      ReceivePaymentScreen.open(context),
                                  icon: const Icon(
                                    LucideIcons.arrowDownLeft,
                                    size: 16,
                                  ),
                                  label: const Text('Receive Payment'),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ErpPressable(
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      MakePaymentScreen.open(context),
                                  icon: const Icon(
                                    LucideIcons.arrowUpRight,
                                    size: 16,
                                  ),
                                  label: const Text('Make Payment'),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ErpPressable(
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      AddGeneralExpenseScreen.open(context),
                                  icon: const Icon(
                                    LucideIcons.receipt,
                                    size: 16,
                                  ),
                                  label: const Text('Add Expense'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : ErpResponsiveRow(
                      children: [
                        const Text(
                          'Quick Actions',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        ErpPressable(
                          child: ElevatedButton.icon(
                            onPressed: newDeal,
                            icon: const Icon(LucideIcons.plus, size: 16),
                            label: const Text('New Deal'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ErpPressable(
                          child: OutlinedButton.icon(
                            onPressed: () => ReceivePaymentScreen.open(context),
                            icon: const Icon(
                              LucideIcons.arrowDownLeft,
                              size: 16,
                            ),
                            label: const Text('Receive Payment'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ErpPressable(
                          child: OutlinedButton.icon(
                            onPressed: () => MakePaymentScreen.open(context),
                            icon: const Icon(
                              LucideIcons.arrowUpRight,
                              size: 16,
                            ),
                            label: const Text('Make Payment'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ErpPressable(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                AddGeneralExpenseScreen.open(context),
                            icon: const Icon(LucideIcons.receipt, size: 16),
                            label: const Text('Add Expense'),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 24),
          DashboardTradingCharts(
            purchases: purchases?.items,
            sales: sales?.items,
          ),
          const SizedBox(height: 24),
          Text(
            'Recent Coal Deals',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (purchases == null)
            const ErpInfoBanner('Purchase records are loading or unavailable.')
          else if (purchases.items.isEmpty)
            const ErpInfoBanner(
              'No recorded coal purchases yet. Create a new deal to get started.',
            )
          else
            ErpDataGrid(
              columns: const [
                'Deal ID',
                'Supplier',
                'Customer',
                'Truck',
                'Quantity (MT)',
                'Purchase Amount',
                'Sale Status',
                'Actions',
              ],
              numericColumns: const {4, 5},
              rows: [
                for (final item in purchases.items.take(5))
                  [
                    Text(
                      item.dealNumber,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(item.supplierName),
                    Text(item.customerName ?? 'Not assigned'),
                    Text(item.truckPlate ?? '—'),
                    Text(item.loadingWeight.format()),
                    Text(item.purchaseCost.formatPkr()),
                    Text(item.isPendingSale ? 'Sale Pending' : 'Completed'),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ErpWorkspaceRoute(
                            child: DealDetailScreen(dealId: item.dealId),
                          ),
                        ),
                      ),
                      child: const Text('View Deal'),
                    ),
                  ],
              ],
            ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => ref
                  .read(navigationProvider.notifier)
                  .select(AppNavDestination.coalDeals),
              label: const Text('View All Deals'),
              icon: const Icon(LucideIcons.arrowRight, size: 16),
            ),
          ),
          const ErpInfoBanner(
            'Amounts reflect recorded transactions. Purchase, sale, payment, and delivery statuses are tracked separately.',
          ),
        ],
      ),
    );
  }
}
