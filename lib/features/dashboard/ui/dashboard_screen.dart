import '../../../app/shell/erp_workspace_route.dart';
import '../../backup_restore/ui/widgets/desktop_backup_status_chip.dart';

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
import '../../parties/providers/party_providers.dart';
import '../../deals/ui/deal_detail_screen.dart';
import 'dashboard_trading_charts.dart';
import 'mobile_dashboard_view.dart';

class _DashboardMetricSection extends StatelessWidget {
  const _DashboardMetricSection({
    required this.title,
    required this.subtitle,
    required this.metrics,
    this.maxColumns = 3,
  });

  final String title;
  final String subtitle;
  final List<Widget> metrics;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title.toUpperCase(), style: ErpTypography.eyebrow),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: ErpColors.muted),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final count = width >= 1120
                ? maxColumns
                : width >= 700
                ? 3
                : width >= 440
                ? 2
                : 1;
            final columns = count > maxColumns ? maxColumns : count;
            final cardWidth = (width - (columns - 1) * 16) / columns;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final metric in metrics)
                  SizedBox(width: cardWidth, child: metric),
              ],
            );
          },
        ),
      ],
    );
  }
}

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
    final preset = ref.watch(dashboardDatePresetProvider);
    final dates = preset.dates;
    final purchases = ref
        .watch(
          purchaseReportStreamProvider(
            PurchaseReportFilter(
              fromDate: dates.fromDate,
              toDate: dates.toDate,
            ),
          ),
        )
        .valueOrNull;
    final sales = ref
        .watch(
          salesReportStreamProvider(
            SalesReportFilter(fromDate: dates.fromDate, toDate: dates.toDate),
          ),
        )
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
        .watch(
          businessProfitAndLossStreamProvider(
            PeriodDateFilter(fromDate: dates.fromDate, toDate: dates.toDate),
          ),
        )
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
      child: ErpMetricCard(
        label: label,
        value: value,
        icon: icon,
        color: color,
        compact: compactKpis,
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
              const DesktopBackupStatusChip(),
              PopupMenuButton<MobileDateFilterPreset>(
                key: const ValueKey('dashboard-period-filter'),
                tooltip: 'Select Reporting Period',
                initialValue: preset,
                onSelected: (value) {
                  ref.read(dashboardDatePresetProvider.notifier).state = value;
                },
                itemBuilder: (_) => [
                  for (final option in MobileDateFilterPreset.values)
                    PopupMenuItem(value: option, child: Text(option.label)),
                ],
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: ErpColors.surface,
                    border: Border.all(color: ErpColors.border),
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.calendar,
                        size: 16,
                        color: ErpColors.slate,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        preset.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        LucideIcons.chevronDown,
                        size: 16,
                        color: ErpColors.slate,
                      ),
                    ],
                  ),
                ),
              ),
              ErpPressable(
                child: ElevatedButton.icon(
                  onPressed: newDeal,
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('New Deal'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _DashboardMetricSection(
            title: 'Trading Performance',
            subtitle: 'Results for the selected reporting period',
            maxColumns: 4,
            metrics: [
              tile(
                'TOTAL SALES',
                pnl?.totalRevenue.formatPkr(),
                LucideIcons.receipt,
              ),
              tile(
                'TOTAL PURCHASES',
                purchases?.summary.totalPurchaseCost.formatPkr(),
                LucideIcons.shoppingCart,
              ),
              tile(
                'TRADING PROFIT',
                pnl?.tradingProfit.formatPkr(),
                LucideIcons.trendingUp,
                color: pnl?.tradingProfit.isNegative == true
                    ? ErpColors.error
                    : ErpColors.success,
              ),
              tile(
                'NET OPERATING PROFIT',
                pnl?.netOperatingProfit.formatPkr(),
                LucideIcons.trendingUp,
                color: pnl?.netOperatingProfit.isNegative == true
                    ? ErpColors.error
                    : ErpColors.success,
              ),
            ],
          ),
          const SizedBox(height: 24),
          _DashboardMetricSection(
            title: 'Cost Breakdown',
            subtitle: 'Costs and adjustments behind operating profit',
            maxColumns: 4,
            metrics: [
              tile(
                'SOLD COAL COST',
                pnl?.soldCoalCost.formatPkr(),
                LucideIcons.shoppingCart,
              ),
              tile(
                'DIRECT EXPENSES',
                pnl?.directExpensesCogs.formatPkr(),
                LucideIcons.receipt,
              ),
              tile(
                'GENERAL EXPENSES',
                pnl?.generalOperatingExpenses.formatPkr(),
                LucideIcons.receipt,
              ),
              tile(
                'OTHER LOSS ADJUSTMENT',
                pnl?.otherRecognizedLosses.formatPkr(),
                LucideIcons.scale,
              ),
            ],
          ),
          const SizedBox(height: 24),
          _DashboardMetricSection(
            title: 'Financial Position',
            subtitle: 'Current receivables, payables and available funds',
            maxColumns: 3,
            metrics: [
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
            ],
          ),
          const SizedBox(height: 24),
          _DashboardMetricSection(
            title: 'Operations Overview',
            subtitle: 'Inventory, pending sales and deliveries',
            maxColumns: 3,
            metrics: [
              tile(
                'Virtual Inventory',
                inventory?.totalWeight.format(),
                LucideIcons.package,
              ),
              tile(
                'Pending Sales',
                pendingCount?.toString(),
                LucideIcons.clock,
                color: ErpColors.amberDark,
              ),
              tile(
                'Completed Deliveries',
                dispatch?.summary.deliveredCount.toString(),
                LucideIcons.truck,
                color: ErpColors.success,
              ),
            ],
          ),
          const SizedBox(height: 24),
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
                            const SizedBox(height: 8),
                            ErpPressable(
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    ref
                                            .read(
                                              partyRoleFilterProvider.notifier,
                                            )
                                            .state =
                                        'payables';
                                    ref
                                        .read(navigationProvider.notifier)
                                        .select(AppNavDestination.parties);
                                  },
                                  icon: const Icon(
                                    LucideIcons.wallet,
                                    size: 16,
                                  ),
                                  label: const Text('Payables'),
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
                        const SizedBox(width: 12),
                        ErpPressable(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              ref.read(partyRoleFilterProvider.notifier).state =
                                  'payables';
                              ref
                                  .read(navigationProvider.notifier)
                                  .select(AppNavDestination.parties);
                            },
                            icon: const Icon(LucideIcons.wallet, size: 16),
                            label: const Text('Payables'),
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
