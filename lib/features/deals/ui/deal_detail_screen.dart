import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/pkr_amount.dart';
import '../../deliveries/providers/delivery_providers.dart';
import '../../deliveries/ui/confirm_delivery_screen.dart';
import '../../deliveries/ui/shortage_review_screen.dart';
import '../../expenses/providers/expense_providers.dart';
import '../../expenses/ui/add_direct_expense_screen.dart';
import '../../expenses/ui/pay_freight_screen.dart';
import '../../parties/providers/party_providers.dart';
import '../../payments/ui/make_payment_screen.dart';
import '../../payments/ui/receive_payment_screen.dart';
import '../../purchases/ui/purchase_draft_screen.dart';
import '../../receipts/ui/receipt_selector_dialog.dart';
import '../../sales/ui/finalize_sale_screen.dart';
import '../../trucks_drivers/providers/truck_driver_providers.dart';
import '../../weighbridge/providers/weighbridge_providers.dart';
import '../../weighbridge/ui/record_weighment_screen.dart';
import '../providers/deal_providers.dart';
import '../../settings/ui/financial_reversal_screen.dart';
import '../../corrections/ui/correction_history_screen.dart';
import '../../corrections/ui/transaction_correction_action.dart';
import '../../corrections/ui/transaction_correction_wizard.dart';

/// Screen displaying complete read-only deal details, financial breakdown,
/// purchase, sale, operational logistics, payment status, and audit references (CT-039).
///
/// Invariants:
/// - strictly NO customer collection status inferred from supplier payment vouchers (CT-039 Acceptance).
/// - strictly NO fabricated revenue or profit for unsold/pending deals (DL-06 / CT-035).
/// - Unsold coal remains virtual inventory; COGS recognized only upon finalized sale.
/// - Clear distinction between supplier payable control and customer receivable control.
class DealDetailScreen extends ConsumerStatefulWidget {
  const DealDetailScreen({super.key, required this.dealId});

  final DealId dealId;

  @override
  ConsumerState<DealDetailScreen> createState() => _DealDetailScreenState();
}

class _DealDetailScreenState extends ConsumerState<DealDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aggregateAsync = ref.watch(
      dealAggregateStreamProvider(widget.dealId),
    );
    final parties = ref.watch(allPartiesStreamProvider).valueOrNull ?? [];
    final trucks = ref.watch(allTrucksStreamProvider).valueOrNull ?? [];
    final drivers = ref.watch(allDriversStreamProvider).valueOrNull ?? [];

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompactScreen = screenWidth < 600;

    return ErpContentScaffold(
      backgroundColor: ErpColors.canvas,
      maxWidth: isCompactScreen ? double.infinity : 1400,
      heading: aggregateAsync.when(
        data: (agg) => agg != null
            ? Text(
                'Deal: ${agg.deal.dealNumber}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: isCompactScreen ? 15 : 18,
                ),
                overflow: TextOverflow.ellipsis,
              )
            : const Text('Deal Details'),
        loading: () => const Text('Loading Deal...'),
        error: (_, _) => const Text('Deal Details'),
      ),
      actions: [
        aggregateAsync.maybeWhen(
          data: (agg) {
            if (agg == null) return const SizedBox.shrink();
            if (isCompactScreen) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (agg.deal.isDraft)
                    IconButton(
                      tooltip: 'Edit Draft',
                      icon: const Icon(
                        LucideIcons.pencil,
                        size: 19,
                        color: ErpColors.navy,
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ErpWorkspaceRoute(
                            child: PurchaseDraftScreen(dealId: agg.deal.id),
                          ),
                        ),
                      ),
                    ),
                  if (agg.deal.isPendingSale)
                    IconButton(
                      tooltip: 'Record Sale',
                      icon: const Icon(
                        LucideIcons.checkCheck,
                        size: 19,
                        color: ErpColors.navy,
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ErpWorkspaceRoute(
                            child: FinalizeSaleScreen(dealId: agg.deal.id),
                          ),
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Print Receipts',
                    icon: const Icon(
                      LucideIcons.printer,
                      size: 19,
                      color: ErpColors.navy,
                    ),
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) => ReceiptSelectorDialog(aggregate: agg),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              );
            }

            return Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (agg.deal.isDraft)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ErpColors.navy,
                        side: const BorderSide(color: ErpColors.navy),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ErpWorkspaceRoute(
                            child: PurchaseDraftScreen(dealId: agg.deal.id),
                          ),
                        ),
                      ),
                      icon: const Icon(LucideIcons.pencil, size: 16),
                      label: const Text('Edit Draft'),
                    ),
                  ),
                if (agg.deal.isPendingSale)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.navy,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ErpWorkspaceRoute(
                            child: FinalizeSaleScreen(dealId: agg.deal.id),
                          ),
                        ),
                      ),
                      icon: const Icon(LucideIcons.checkCheck, size: 16),
                      label: const Text('Record Sale'),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ErpColors.navy,
                      side: const BorderSide(color: ErpColors.border),
                    ),
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) => ReceiptSelectorDialog(aggregate: agg),
                    ),
                    icon: const Icon(LucideIcons.printer, size: 16),
                    label: const Text('Receipts'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
        aggregateAsync.maybeWhen(
          data: (agg) => agg == null
              ? const SizedBox.shrink()
              : PopupMenuButton<String>(
                  tooltip: 'More options',
                  icon: const Icon(Icons.more_vert),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'history',
                      child: Text('Deal History'),
                    ),
                    const PopupMenuItem(
                      value: 'corrections',
                      child: Text('Correction History'),
                    ),
                    if (agg.purchase?.status == 'posted' &&
                        !agg.deal.isReversed &&
                        agg.deal.status != DealStatus.reversed)
                      const PopupMenuItem(
                        value: 'reverse',
                        child: Text(
                          'Reverse Complete Deal',
                          style: TextStyle(color: ErpColors.error),
                        ),
                      ),
                  ],
                  onSelected: (value) async {
                    if (value == 'reverse') {
                      await ReverseDealAction.open(context, agg.deal.id);
                      return;
                    }
                    if (value == 'corrections') {
                      await CorrectionHistoryScreen.open(
                        context,
                        dealId: agg.deal.id,
                      );
                      return;
                    }
                    if (!context.mounted) return;
                    await showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                        child: SizedBox(
                          width: 680,
                          height: 440,
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  12,
                                  8,
                                  0,
                                ),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Deal History',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    CloseButton(
                                      onPressed: () => Navigator.of(
                                        context,
                                        rootNavigator: true,
                                      ).pop(),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(child: _AuditSystemTab(aggregate: agg)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      tabs: TabBar(
        controller: _tabController,
        isScrollable: true,
        labelColor: ErpColors.navy,
        unselectedLabelColor: ErpColors.slate,
        indicatorColor: ErpColors.navy,
        indicatorWeight: 3,
        tabs: const [
          Tab(icon: Icon(LucideIcons.chartColumn, size: 16), text: 'Overview'),
          Tab(icon: Icon(LucideIcons.receipt, size: 16), text: 'Buy & Sell'),
          Tab(icon: Icon(LucideIcons.wallet, size: 16), text: 'Payments'),
          Tab(icon: Icon(LucideIcons.truck, size: 16), text: 'Transport'),
        ],
      ),
      body: aggregateAsync.when(
        data: (aggregate) {
          if (aggregate == null) {
            return const Center(child: Text('Deal not found.'));
          }

          final breakdown = DealFinancialBreakdown.fromAggregate(aggregate);
          final supplier = parties.cast<Party?>().firstWhere(
            (p) => p?.id.value == aggregate.purchase?.supplierPartyId.value,
            orElse: () => null,
          );
          final customer = parties.cast<Party?>().firstWhere(
            (p) => p?.id.value == aggregate.sale?.customerPartyId.value,
            orElse: () => null,
          );
          final truck = trucks.cast<Truck?>().firstWhere(
            (t) => t?.id.value == aggregate.purchase?.truckId?.value,
            orElse: () => null,
          );
          final driver = drivers.cast<Driver?>().firstWhere(
            (d) => d?.id.value == aggregate.purchase?.driverId?.value,
            orElse: () => null,
          );

          return TabBarView(
            controller: _tabController,
            children: [
              _FinancialBreakdownTab(
                aggregate: aggregate,
                breakdown: breakdown,
                supplierName: supplier == null
                    ? null
                    : (supplier.archivedAt != null
                          ? '${supplier.name} (archived)'
                          : supplier.name),
                customerName: customer == null
                    ? null
                    : (customer.archivedAt != null
                          ? '${customer.name} (archived)'
                          : customer.name),
              ),
              _PurchaseSaleTab(
                aggregate: aggregate,
                breakdown: breakdown,
                supplierName: supplier == null
                    ? null
                    : (supplier.archivedAt != null
                          ? '${supplier.name} (archived)'
                          : supplier.name),
                customerName: customer == null
                    ? null
                    : (customer.archivedAt != null
                          ? '${customer.name} (archived)'
                          : customer.name),
              ),
              _PaymentsCollectionsTab(
                aggregate: aggregate,
                breakdown: breakdown,
                supplierName: supplier == null
                    ? null
                    : (supplier.archivedAt != null
                          ? '${supplier.name} (archived)'
                          : supplier.name),
                customerName: customer == null
                    ? null
                    : (customer.archivedAt != null
                          ? '${customer.name} (archived)'
                          : customer.name),
              ),
              _OperationsTab(
                aggregate: aggregate,
                breakdown: breakdown,
                truckPlate: truck == null
                    ? null
                    : (truck.isArchived
                          ? '${truck.plateNumber} (archived)'
                          : truck.plateNumber),
                driverName: driver == null
                    ? null
                    : (driver.isArchived
                          ? '${driver.name} (archived)'
                          : driver.name),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Unable to load deal. Try again.',
              style: const TextStyle(color: ErpColors.error),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// TAB 1: FINANCIAL BREAKDOWN
// =============================================================================
class _FinancialBreakdownTab extends ConsumerWidget {
  const _FinancialBreakdownTab({
    required this.aggregate,
    required this.breakdown,
    this.supplierName,
    this.customerName,
  });

  final DealAggregate aggregate;
  final DealFinancialBreakdown breakdown;
  final String? supplierName;
  final String? customerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final directExpensesAsync = ref.watch(
      dealDirectExpensesStreamProvider(aggregate.deal.id),
    );
    final directExpenseDisplayAsync = ref.watch(
      dealDirectExpenseDisplayProvider(aggregate.deal.id),
    );
    final directExpenses = directExpensesAsync.value ?? const <ExpenseLine>[];
    final displayByLineId = <String, DealDirectExpenseLineView>{
      for (final view
          in directExpenseDisplayAsync.value ??
              const <DealDirectExpenseLineView>[])
        view.line.id: view,
    };
    var directTotalPaisa = 0;
    for (final line in directExpenses) {
      directTotalPaisa += line.amount.paisa;
    }
    final directTotal = PkrAmount.fromPaisa(directTotalPaisa);
    final totalCostBasis = breakdown.purchaseCost + directTotal;
    final settlement = ref
        .watch(dealSettlementStreamProvider(aggregate.deal.id))
        .valueOrNull;
    final showBalances =
        !aggregate.deal.isDraft &&
        !aggregate.deal.isReversed &&
        aggregate.deal.status != DealStatus.reversed;

    final adjustedGrossProfit =
        aggregate.deal.isCompleted &&
            !aggregate.deal.isReversed &&
            aggregate.purchase?.status == 'posted' &&
            breakdown.saleRevenue != null &&
            directExpensesAsync.hasValue
        ? DealProfitabilityProjection.calculateTradingProfit(
            revenue: breakdown.saleRevenue!,
            purchaseCost: breakdown.purchaseCost,
            directExpenses: directTotal,
          )
        : null;

    final adjustedMarginPercent =
        (breakdown.saleRevenue != null &&
            breakdown.saleRevenue!.paisa > 0 &&
            adjustedGrossProfit != null)
        ? (adjustedGrossProfit.paisa / breakdown.saleRevenue!.paisa) * 100.0
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StateContextBanner(deal: aggregate.deal),
          const SizedBox(height: 16),
          // KPI Metric Summary Cards
          ErpMetricGrid(
            metrics: [
              ErpMetric(
                'Total Cost',
                totalCostBasis.format(),
                LucideIcons.shoppingBag,
                color: ErpColors.slate,
                subtitle: directTotal.isPositive
                    ? 'Purchase: ${breakdown.purchaseCost.format()} + Expenses: ${directTotal.format()}'
                    : '${breakdown.purchasedWeight.format()} @ ${breakdown.purchaseRate.format()}',
              ),
              ErpMetric(
                'Total Sale',
                breakdown.saleRevenue != null
                    ? breakdown.saleRevenue!.format()
                    : 'Not sold yet',
                LucideIcons.badgeDollarSign,
                color: ErpColors.navy,
                subtitle:
                    breakdown.soldWeight != null && breakdown.saleRate != null
                    ? '${breakdown.soldWeight!.format()} @ ${breakdown.saleRate!.format()}'
                    : 'Sale not completed',
              ),
              ErpMetric(
                'Profit / Loss',
                adjustedGrossProfit != null
                    ? adjustedGrossProfit.format()
                    : 'Pending Sale',
                LucideIcons.trendingUp,
                color:
                    adjustedGrossProfit != null &&
                        adjustedGrossProfit.isNegative
                    ? ErpColors.error
                    : ErpColors.success,
                subtitle: adjustedMarginPercent != null
                    ? 'Margin: ${adjustedMarginPercent.toStringAsFixed(1)}%'
                    : 'Not sold yet',
              ),
            ],
          ),
          const SizedBox(height: 24),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Deal Summary',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  ErpResponsiveRow(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            _DetailRow(
                              label: 'Bought From',
                              value: supplierName ?? 'Not set',
                            ),
                            const Divider(height: 20),
                            _DetailRow(
                              label: 'Weight Bought',
                              value:
                                  aggregate.purchase?.purchasedWeight
                                      .format() ??
                                  '—',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          children: [
                            _DetailRow(
                              label: 'Sold To',
                              value: customerName ?? 'Not sold yet',
                            ),
                            const Divider(height: 20),
                            _DetailRow(
                              label: 'Weight Sold',
                              value: breakdown.soldWeight?.format() ?? '—',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (breakdown.hasShortage) ...[
                    const Divider(height: 24),
                    _DetailRow(
                      label: 'Coal Shortage',
                      value: '${breakdown.shortageMt.toStringAsFixed(3)} MT',
                      valueColor: ErpColors.error,
                      isBold: true,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (showBalances) ...[
            const SizedBox(height: 16),
            ErpMetricGrid(
              metrics: [
                ErpMetric(
                  'Remaining to Pay',
                  settlement?.supplierRemainingBalance.format() ?? '—',
                  LucideIcons.arrowUpRight,
                  subtitle: supplierName,
                ),
                ErpMetric(
                  'Remaining to Receive',
                  breakdown.saleRevenue == null
                      ? 'Not sold yet'
                      : (settlement?.customerRemainingBalance.format() ?? '—'),
                  LucideIcons.arrowDownLeft,
                  subtitle: customerName,
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          // Direct Landed Costs Card (CT-051)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ErpRadii.card),
              side: const BorderSide(color: ErpColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ErpResponsiveRow(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ErpResponsiveRow(
                        children: [
                          const Icon(
                            LucideIcons.truck,
                            size: 20,
                            color: ErpColors.navy,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Expenses',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ErpColors.amber.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(
                                ErpRadii.small,
                              ),
                            ),
                            child: Text(
                              directTotal.format(),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ErpColors.amberDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!aggregate.deal.isDraft &&
                          aggregate.deal.status != DealStatus.reversed &&
                          !aggregate.deal.isReversed)
                        OutlinedButton.icon(
                          icon: const Icon(LucideIcons.plus, size: 14),
                          label: const Text('Add Expense'),
                          onPressed: () {
                            AddDirectExpenseScreen.open(
                              context,
                              dealId: aggregate.deal.id,
                              dealNumber: aggregate.deal.dealNumber,
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _DetailRow(
                    label: 'Coal Purchase',
                    value: breakdown.purchaseCost.format(),
                  ),
                  const Divider(height: 20),
                  if (directExpenses.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: 20,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        color: ErpColors.surfaceLow,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                      ),
                      child: const Text(
                        'No expenses added yet.',
                        style: TextStyle(fontSize: 13, color: ErpColors.muted),
                      ),
                    )
                  else
                    Column(
                      children: directExpenses.map((line) {
                        final lineView = displayByLineId[line.id];
                        final isOnAccount = lineView?.isOnAccount ?? false;
                        final payeeName = lineView?.payeeName;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: ErpResponsiveRow(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        line.category.displayName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                      if (isOnAccount)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ErpColors.warning.withValues(
                                              alpha: 0.14,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              ErpRadii.small,
                                            ),
                                          ),
                                          child: Text(
                                            payeeName != null &&
                                                    payeeName.isNotEmpty
                                                ? 'On account ($payeeName)'
                                                : 'On account',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: ErpColors.warning,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (line.notes != null &&
                                      line.notes!.isNotEmpty)
                                    Text(
                                      line.notes!,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: ErpColors.muted,
                                      ),
                                    ),
                                ],
                              ),
                              ErpResponsiveRow(
                                children: [
                                  Text(
                                    line.amount.format(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (line.operationId != null)
                                    TransactionCorrectionAction(
                                      key: ValueKey(
                                        'correct_direct_expense_${line.id}',
                                      ),
                                      operationId: line.operationId!,
                                      compact: true,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  const Divider(height: 24),
                  _DetailRow(
                    label: 'Total Cost',
                    value: totalCostBasis.format(),
                    isBold: true,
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

// =============================================================================
// TAB 2: PURCHASE & SALE DETAILS
// =============================================================================
class _PurchaseSaleTab extends StatelessWidget {
  const _PurchaseSaleTab({
    required this.aggregate,
    required this.breakdown,
    this.supplierName,
    this.customerName,
  });

  final DealAggregate aggregate;
  final DealFinancialBreakdown breakdown;
  final String? supplierName;
  final String? customerName;

  @override
  Widget build(BuildContext context) {
    final purchase = aggregate.purchase;
    final sale = aggregate.sale;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Purchase Information Card
              Expanded(
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ErpRadii.card),
                    side: const BorderSide(color: ErpColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ErpResponsiveRow(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Purchase Details',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            _StatusBadge(
                              label: purchase?.isReversed == true
                                  ? 'Reversed'
                                  : purchase?.isDraft == false
                                  ? 'Recorded'
                                  : 'Draft',
                              color: purchase?.isReversed == true
                                  ? ErpColors.error
                                  : purchase?.isDraft == false
                                  ? ErpColors.success
                                  : ErpColors.slate,
                              bgColor: purchase?.isReversed == true
                                  ? ErpColors.errorSurface
                                  : purchase?.isDraft == false
                                  ? ErpColors.successSurface
                                  : ErpColors.surfaceLow,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _DetailRow(
                          label: 'Bought From',
                          value: supplierName ?? 'Not set',
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Purchase Date',
                          value:
                              purchase?.purchaseDate.toIsoDate() ?? 'Not set',
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Weight Bought',
                          value: purchase != null
                              ? '${purchase.purchasedWeight.format()} (${purchase.purchasedWeight.inKg} kg)'
                              : '—',
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Price per Ton',
                          value: purchase != null
                              ? breakdown.purchaseRate.format()
                              : '—',
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Total Purchase',
                          value: purchase != null
                              ? purchase.totalAmount.format()
                              : '—',
                          isBold: true,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Mine / Source',
                          value: purchase?.mineName ?? '—',
                        ),
                        if (purchase != null &&
                            !purchase.isReversed &&
                            !aggregate.deal.isReversed &&
                            purchase.operationId != null) ...[
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              key: const ValueKey('correct_purchase_action'),
                              onPressed: () => TransactionCorrectionWizard.open(
                                context,
                                originalOperationId: purchase.operationId!,
                              ),
                              icon: const Icon(LucideIcons.rotateCcw, size: 16),
                              label: const Text('Correct Purchase'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              // Sale Information Card
              Expanded(
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ErpRadii.card),
                    side: const BorderSide(color: ErpColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ErpResponsiveRow(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Sale Details',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            _StatusBadge(
                              label: sale?.isReversed == true
                                  ? 'Reversed'
                                  : sale?.isFinalized == true
                                  ? 'Sold'
                                  : 'Pending Sale',
                              color: sale?.isReversed == true
                                  ? ErpColors.error
                                  : sale?.isFinalized == true
                                  ? ErpColors.success
                                  : ErpColors.amber,
                              bgColor: sale?.isReversed == true
                                  ? ErpColors.errorSurface
                                  : sale?.isFinalized == true
                                  ? ErpColors.successSurface
                                  : ErpColors.amberSurface,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (sale != null &&
                            (sale.isFinalized || sale.isReversed)) ...[
                          _DetailRow(
                            label: 'Sold To',
                            value: customerName ?? 'Not set',
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Sale Date',
                            value: sale.saleDate.toIsoDate(),
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Weight Sold',
                            value:
                                '${sale.soldWeight.format()} (${sale.soldWeight.inKg} kg)',
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Price per Ton',
                            value: PkrAmount.fromPaisa(sale.ratePaisaPerMt)
                                .format(),
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Total Sale',
                            value: sale.totalAmount.format(),
                            isBold: true,
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Mine No.',
                            value: sale.mineNo ?? '—',
                          ),
                          if (sale.isFinalized) ...[
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerRight,
                              child:
                                  sale.isReversed ||
                                      aggregate.deal.isReversed ||
                                      aggregate.deal.status ==
                                          DealStatus.reversed
                                  ? const SizedBox.shrink()
                                  : sale.operationId != null
                                  ? OutlinedButton.icon(
                                      key: const ValueKey(
                                        'correct_sale_action',
                                      ),
                                      onPressed: () =>
                                          TransactionCorrectionWizard.open(
                                            context,
                                            originalOperationId:
                                                sale.operationId!,
                                          ),
                                      icon: const Icon(
                                        LucideIcons.rotateCcw,
                                        size: 16,
                                      ),
                                      label: const Text('Correct Sale'),
                                    )
                                  : CancelSaleAction(saleId: sale.id),
                            ),
                          ],
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: ErpColors.amberSurface,
                              borderRadius: BorderRadius.circular(
                                ErpRadii.small,
                              ),
                              border: Border.all(color: ErpColors.amber),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ErpResponsiveRow(
                                  children: [
                                    Icon(
                                      LucideIcons.info,
                                      size: 18,
                                      color: ErpColors.amber,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Not sold yet',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: ErpColors.navy,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Record the customer and sold weight when the coal is sold.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: ErpColors.slate,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// TAB 3: PAYMENTS & COLLECTIONS
// =============================================================================
class _PaymentsCollectionsTab extends ConsumerWidget {
  const _PaymentsCollectionsTab({
    required this.aggregate,
    required this.breakdown,
    this.supplierName,
    this.customerName,
  });

  final DealAggregate aggregate;
  final DealFinancialBreakdown breakdown;
  final String? supplierName;
  final String? customerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settlementAsync = ref.watch(
      dealSettlementStreamProvider(aggregate.deal.id),
    );
    final settlement = settlementAsync.valueOrNull;

    // Supplier settlement projection
    final supplierPaid =
        settlement?.supplierPaidAmount ?? const PkrAmount.zero();
    final supplierRemaining = settlement != null
        ? settlement.supplierRemainingBalance
        : breakdown.purchaseCost;
    final supplierStatus =
        settlement?.supplierPaymentStatus ?? DealPaymentStatus.unpaid;

    // Customer settlement projection
    final customerCollected =
        settlement?.customerCollectedAmount ?? const PkrAmount.zero();
    final customerRemaining = settlement != null
        ? settlement.customerRemainingBalance
        : (breakdown.saleRevenue ?? const PkrAmount.zero());
    final customerStatus =
        settlement?.customerCollectionStatus ??
        (aggregate.sale?.paymentStatus == 'paid'
            ? DealPaymentStatus.paid
            : (aggregate.sale?.paymentStatus == 'partial'
                  ? DealPaymentStatus.partial
                  : DealPaymentStatus.unpaid));

    final isCustomerPaid = customerStatus == DealPaymentStatus.paid;
    final isCustomerPartial = customerStatus == DealPaymentStatus.partial;

    final isSupplierPaid = supplierStatus == DealPaymentStatus.paid;
    final isSupplierPartial = supplierStatus == DealPaymentStatus.partial;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Supplier Payment Control Card
              Expanded(
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ErpRadii.card),
                    side: const BorderSide(color: ErpColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Money to Pay',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Supplier: ${supplierName ?? "Not set"}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: ErpColors.slate,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _DetailRow(
                          label: 'Total Purchase',
                          value: breakdown.purchaseCost.format(),
                          isBold: true,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Already Paid',
                          value: supplierPaid.format(),
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Remaining to Pay',
                          value: supplierRemaining.format(),
                          valueColor: isSupplierPaid
                              ? ErpColors.success
                              : ErpColors.error,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Payment Status',
                          value: supplierStatus.displayName,
                          valueColor: isSupplierPaid
                              ? ErpColors.success
                              : (isSupplierPartial
                                    ? ErpColors.amber
                                    : ErpColors.error),
                          isBold: true,
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: const Icon(
                              LucideIcons.arrowUpRight,
                              size: 16,
                            ),
                            label: const Text('Pay Supplier'),
                            onPressed:
                                aggregate.deal.status == DealStatus.reversed ||
                                    aggregate.deal.isReversed
                                ? null
                                : () {
                                    MakePaymentScreen.open(
                                      context,
                                      preselectedPartyId:
                                          aggregate.purchase?.supplierPartyId,
                                      preselectedDealId: aggregate.deal.id,
                                    );
                                  },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              // Customer Collection Control Card
              Expanded(
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ErpRadii.card),
                    side: const BorderSide(color: ErpColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Money to Receive',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Customer: ${customerName ?? "Not set"}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: ErpColors.slate,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _DetailRow(
                          label: 'Total Sale',
                          value: breakdown.saleRevenue != null
                              ? breakdown.saleRevenue!.format()
                              : 'Pending Sale',
                          isBold: true,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Already Received',
                          value: customerCollected.format(),
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Remaining to Receive',
                          value: breakdown.saleRevenue != null
                              ? customerRemaining.format()
                              : '—',
                          valueColor: isCustomerPaid
                              ? ErpColors.success
                              : (breakdown.saleRevenue != null
                                    ? ErpColors.navy
                                    : ErpColors.slate),
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Payment Status',
                          value: customerStatus.displayName,
                          valueColor: isCustomerPaid
                              ? ErpColors.success
                              : (isCustomerPartial
                                    ? ErpColors.amber
                                    : ErpColors.error),
                          isBold: true,
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: const Icon(
                              LucideIcons.arrowDownLeft,
                              size: 16,
                            ),
                            label: const Text('Receive Payment'),
                            onPressed:
                                aggregate.sale?.isFinalized != true ||
                                    aggregate.deal.status ==
                                        DealStatus.reversed ||
                                    aggregate.deal.isReversed
                                ? null
                                : () {
                                    ReceivePaymentScreen.open(
                                      context,
                                      preselectedPartyId:
                                          aggregate.sale?.customerPartyId,
                                      preselectedDealId: aggregate.deal.id,
                                    );
                                  },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// TAB 4: OPERATIONS & LOGISTICS
// =============================================================================
class _OperationsTab extends ConsumerWidget {
  const _OperationsTab({
    required this.aggregate,
    required this.breakdown,
    this.truckPlate,
    this.driverName,
  });

  final DealAggregate aggregate;
  final DealFinancialBreakdown breakdown;
  final String? truckPlate;
  final String? driverName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchase = aggregate.purchase;
    final sale = aggregate.sale;
    final weighmentsAsync = ref.watch(
      weighmentsForDealProvider(aggregate.deal.id),
    );
    final deliveryAsync = ref.watch(
      deliveryForDealStreamProvider(aggregate.deal.id),
    );
    final delivery = deliveryAsync.valueOrNull;
    final freightLinesAsync = ref.watch(
      dealFreightExpensesStreamProvider(aggregate.deal.id),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Logistics, Transport & Mine References
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ErpRadii.card),
              side: const BorderSide(color: ErpColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Truck & Driver',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  _DetailRow(
                    label: 'Truck Number',
                    value: truckPlate ?? 'Unassigned',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Driver',
                    value: driverName ?? 'Unassigned',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Purchase Mine',
                    value: purchase?.mineName ?? '—',
                  ),
                  const Divider(height: 20),
                  _DetailRow(label: 'Sale Mine', value: sale?.mineNo ?? '—'),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Loaded Weight',
                    value: purchase != null
                        ? '${purchase.purchasedWeight.format()} (${purchase.purchasedWeight.inKg} kg)'
                        : '—',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Delivered Weight',
                    value: delivery != null
                        ? '${delivery.deliveredWeight.format()} (${delivery.deliveredWeight.inKg} kg)'
                        : 'Not confirmed yet',
                  ),
                  if (breakdown.weightVarianceKg != null) ...[
                    const Divider(height: 20),
                    _DetailRow(
                      label: 'Weight Difference',
                      value: breakdown.hasShortage
                          ? 'Coal Shortage: -${breakdown.shortageMt.toStringAsFixed(3)} MT (-${breakdown.weightVarianceKg! < 0 ? -breakdown.weightVarianceKg! : 0} kg)'
                          : '+${(breakdown.weightVarianceKg! / 1000.0).toStringAsFixed(3)} MT',
                      valueColor: breakdown.hasShortage
                          ? ErpColors.error
                          : ErpColors.success,
                      isBold: true,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 2. Destination Delivery Confirmation (CT-062)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ErpRadii.card),
              side: const BorderSide(color: ErpColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ErpResponsiveRow(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Delivery Details',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Delivery date and weight',
                            style: TextStyle(
                              fontSize: 12,
                              color: ErpColors.muted,
                            ),
                          ),
                        ],
                      ),
                      if (delivery == null)
                        ElevatedButton.icon(
                          onPressed:
                              aggregate.deal.status == DealStatus.reversed ||
                                  aggregate.deal.isReversed
                              ? null
                              : () {
                                  ConfirmDeliveryScreen.open(
                                    context,
                                    dealId: aggregate.deal.id,
                                  );
                                },
                          icon: const Icon(LucideIcons.packageCheck, size: 16),
                          label: const Text('Confirm Delivery'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (delivery == null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: ErpColors.canvas,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(color: ErpColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ErpResponsiveRow(
                            children: [
                              Icon(
                                LucideIcons.clockAlert,
                                size: 18,
                                color: Colors.amber.shade800,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Delivery not confirmed',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: Colors.amber.shade900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Confirm the delivered weight here or when recording the sale.',
                            style: TextStyle(
                              fontSize: 12,
                              color: ErpColors.slate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    ErpResponsiveRow(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: delivery.hasShortage
                                ? ErpColors.amber.withValues(alpha: 0.15)
                                : ErpColors.success.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                            border: Border.all(
                              color: delivery.hasShortage
                                  ? ErpColors.amber
                                  : ErpColors.success,
                            ),
                          ),
                          child: Text(
                            delivery.isShortageApproved
                                ? 'Shortage Approved'
                                : delivery.status.displayName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: delivery.hasShortage
                                  ? Colors.amber.shade900
                                  : ErpColors.success,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Confirmed on ${delivery.deliveryDate.formatIso()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _DetailRow(
                      label: 'Delivery Date',
                      value: delivery.deliveryDate.formatIso(),
                    ),
                    const Divider(height: 20),
                    _DetailRow(
                      label: 'Delivered Weight',
                      value:
                          '${delivery.deliveredWeight.format()} (${delivery.deliveredWeight.inKg} kg)',
                      isBold: true,
                    ),
                    if (delivery.hasShortage) ...[
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Coal Shortage',
                        value:
                            '-${delivery.shortage.format()} (-${delivery.shortage.inKg} kg)',
                        valueColor: ErpColors.error,
                        isBold: true,
                      ),
                      const SizedBox(height: 8),
                      if (delivery.isShortageApproved)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: ErpColors.success.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                            border: Border.all(color: ErpColors.success),
                          ),
                          child: const ErpResponsiveRow(
                            children: [
                              Icon(
                                LucideIcons.checkCheck,
                                size: 16,
                                color: ErpColors.success,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Shortage approved.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: ErpColors.navy,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                            border: Border.all(color: Colors.amber.shade300),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Check the missing weight before approving the shortage. Accounts have not changed yet.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: ErpColors.navy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                icon: const Icon(LucideIcons.scale, size: 14),
                                label: const Text(
                                  'Review Shortage',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.amber.shade800,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed:
                                    aggregate.deal.status ==
                                            DealStatus.reversed ||
                                        aggregate.deal.isReversed
                                    ? null
                                    : () {
                                        ShortageReviewScreen.open(
                                          context,
                                          dealId: aggregate.deal.id,
                                          delivery: delivery,
                                        );
                                      },
                              ),
                            ],
                          ),
                        ),
                    ],
                    if (delivery.destinationLocation?.isNotEmpty == true ||
                        delivery.receiverName?.isNotEmpty == true ||
                        delivery.receivingSlipNumber?.isNotEmpty == true ||
                        delivery.notes?.isNotEmpty == true)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('More Delivery Details'),
                        children: [
                          if (delivery.destinationLocation?.isNotEmpty == true)
                            _DetailRow(
                              label: 'Delivery Location',
                              value: delivery.destinationLocation!,
                            ),
                          if (delivery.receiverName?.isNotEmpty == true)
                            _DetailRow(
                              label: 'Received By',
                              value: delivery.receiverName!,
                            ),
                          if (delivery.receivingSlipNumber?.isNotEmpty == true)
                            _DetailRow(
                              label: 'Receiving Slip No.',
                              value: delivery.receivingSlipNumber!,
                            ),
                          if (delivery.notes?.isNotEmpty == true)
                            _DetailRow(label: 'Notes', value: delivery.notes!),
                        ],
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 3. Physical Weighbridge Scale Slips (CT-061)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ErpRadii.card),
              side: const BorderSide(color: ErpColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ErpResponsiveRow(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Weighbridge Slips',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Weight slips',
                            style: TextStyle(
                              fontSize: 12,
                              color: ErpColors.muted,
                            ),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        onPressed:
                            aggregate.deal.status == DealStatus.reversed ||
                                aggregate.deal.isReversed
                            ? null
                            : () {
                                RecordWeighmentScreen.open(
                                  context,
                                  preselectedDealId: aggregate.deal.id,
                                );
                              },
                        icon: const Icon(LucideIcons.scale, size: 16),
                        label: const Text('Add Scale Slip'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  weighmentsAsync.when(
                    data: (slips) {
                      if (slips.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ErpColors.canvas,
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                            border: Border.all(color: ErpColors.border),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                LucideIcons.scale,
                                size: 28,
                                color: ErpColors.muted,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'No weight slips added yet.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ErpColors.slate,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: slips.length,
                        separatorBuilder: (_, _) => const Divider(height: 20),
                        itemBuilder: (context, idx) {
                          final slip = slips[idx];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: ErpColors.canvas,
                              borderRadius: BorderRadius.circular(
                                ErpRadii.small,
                              ),
                              border: Border.all(color: ErpColors.border),
                            ),
                            child: ErpResponsiveRow(
                              children: [
                                const Icon(
                                  LucideIcons.fileCheck,
                                  size: 20,
                                  color: ErpColors.navy,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ErpResponsiveRow(
                                        children: [
                                          Text(
                                            slip.weighmentDate.formatIso(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                          if (slip.slipNumber != null) ...[
                                            const SizedBox(width: 8),
                                            Text(
                                              '#${slip.slipNumber}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12,
                                                color: ErpColors.muted,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        slip.scaleName ??
                                            'Standard Weighbridge Station',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: ErpColors.slate,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Net: ${slip.netWeight.format()} (${slip.netWeight.inKg} kg)',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: ErpColors.navy,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    if (slip.hasGrossAndTare) ...[
                                      Text(
                                        'Gross: ${slip.grossWeight!.format()} | Tare: ${slip.tareWeight!.format()}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: ErpColors.slate,
                                        ),
                                      ),
                                    ],
                                    if (slip.hasShortage) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Shortage: -${slip.shortage.format()}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: ErpColors.error,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: Text(
                          'Loading weighbridge slips...',
                          style: TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                      ),
                    ),
                    error: (err, _) => Text(
                      'Unable to load weight slips.',
                      style: const TextStyle(color: ErpColors.error),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 4. Transport Freight & Logistics Payments (CT-065)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ErpRadii.card),
              side: const BorderSide(color: ErpColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ErpResponsiveRow(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Transport Payments',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Payments for this truck',
                            style: TextStyle(
                              fontSize: 12,
                              color: ErpColors.muted,
                            ),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        onPressed:
                            aggregate.deal.isDraft ||
                                aggregate.deal.status == DealStatus.reversed ||
                                aggregate.deal.isReversed
                            ? null
                            : () {
                                PayFreightScreen.open(
                                  context,
                                  dealId: aggregate.deal.id,
                                  dealNumber: aggregate.deal.dealNumber,
                                  truckPlate: truckPlate,
                                  driverName: driverName,
                                  loadingWeight: purchase?.purchasedWeight,
                                  deliveredWeight: delivery?.deliveredWeight,
                                );
                              },
                        icon: const Icon(LucideIcons.banknote, size: 16),
                        label: const Text('Pay Transport'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  freightLinesAsync.when(
                    data: (freightLines) {
                      var totalFreightPaisa = 0;
                      for (final line in freightLines) {
                        totalFreightPaisa += line.amount.paisa;
                      }
                      final totalFreight = PkrAmount.fromPaisa(
                        totalFreightPaisa,
                      );

                      if (freightLines.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ErpColors.canvas,
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                            border: Border.all(color: ErpColors.border),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                LucideIcons.truck,
                                size: 28,
                                color: ErpColors.muted,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'No transport payments yet.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ErpColors.slate,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Total Freight KPI Bar
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: ErpColors.navy.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(
                                ErpRadii.small,
                              ),
                              border: Border.all(
                                color: ErpColors.navy.withValues(alpha: 0.15),
                              ),
                            ),
                            child: ErpResponsiveRow(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                ErpResponsiveRow(
                                  children: [
                                    const Icon(
                                      LucideIcons.wallet,
                                      size: 18,
                                      color: ErpColors.navy,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      'Total Freight Paid: ${totalFreight.format()}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: ErpColors.navy,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Itemized list of freight vouchers
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: freightLines.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 16),
                            itemBuilder: (context, idx) {
                              final line = freightLines[idx];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: ErpResponsiveRow(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            line.category.displayName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          if (line.notes != null &&
                                              line.notes!.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 2,
                                              ),
                                              child: Text(
                                                line.notes!,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: ErpColors.slate,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Text(
                                      line.amount.format(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: ErpColors.navy,
                                      ),
                                    ),
                                    if (line.operationId != null)
                                      TransactionCorrectionAction(
                                        key: ValueKey(
                                          'correct_freight_expense_${line.id}',
                                        ),
                                        operationId: line.operationId!,
                                        compact: true,
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: Text(
                          'Loading freight payments...',
                          style: TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                      ),
                    ),
                    error: (err, _) => Text(
                      'Unable to load transport payments.',
                      style: const TextStyle(color: ErpColors.error),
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

// =============================================================================
// TAB 5: AUDIT & SYSTEM METADATA
// =============================================================================
class _AuditSystemTab extends StatelessWidget {
  const _AuditSystemTab({required this.aggregate});

  final DealAggregate aggregate;

  @override
  Widget build(BuildContext context) {
    final deal = aggregate.deal;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ErpRadii.card),
          side: const BorderSide(color: ErpColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Record Details',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(height: 16),
              _DetailRow(
                label: 'Deal Number',
                value: deal.dealNumber,
                isBold: true,
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Created',
                value: deal.createdAt.toLocal().toString().split('.').first,
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Last Updated',
                value: deal.updatedAt.toLocal().toString().split('.').first,
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Completed',
                value: deal.closedAt != null
                    ? deal.closedAt!.toLocal().toString().split('.').first
                    : 'Not completed',
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Reversal Status',
                value: deal.isReversed || deal.status == DealStatus.reversed
                    ? 'Reversed'
                    : 'Not reversed',
                valueColor:
                    deal.isReversed || deal.status == DealStatus.reversed
                    ? ErpColors.error
                    : ErpColors.success,
              ),
              if ((deal.isReversed || deal.status == DealStatus.reversed) &&
                  deal.reversalReason != null) ...[
                const Divider(height: 20),
                _DetailRow(
                  label: 'Reversal Reason',
                  value: deal.reversalReason!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// REUSABLE HELPER WIDGETS
// =============================================================================
class _StateContextBanner extends StatelessWidget {
  const _StateContextBanner({required this.deal});

  final dynamic deal;

  @override
  Widget build(BuildContext context) {
    if (deal.isReversed || deal.status == DealStatus.reversed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: ErpColors.errorSurface,
          borderRadius: BorderRadius.circular(ErpRadii.small),
          border: Border.all(color: ErpColors.error),
        ),
        child: ErpResponsiveRow(
          children: [
            const Icon(LucideIcons.rotateCcw, size: 18, color: ErpColors.error),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Reversed deal: The original record is kept for your history. ${deal.reversalReason == null ? '' : 'Reason: ${deal.reversalReason}'}'
                    .trim(),
                style: const TextStyle(
                  fontSize: 13,
                  color: ErpColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (deal.isDraft) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: ErpColors.surfaceLow,
          borderRadius: BorderRadius.circular(ErpRadii.small),
          border: Border.all(color: ErpColors.border),
        ),
        child: const ErpResponsiveRow(
          children: [
            Icon(LucideIcons.fileClock, size: 18, color: ErpColors.slate),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Draft — not recorded yet.',
                style: TextStyle(fontSize: 13, color: ErpColors.slate),
              ),
            ),
          ],
        ),
      );
    }
    if (deal.isPendingSale) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: ErpColors.amberSurface,
          borderRadius: BorderRadius.circular(ErpRadii.small),
          border: Border.all(color: ErpColors.amber),
        ),
        child: const ErpResponsiveRow(
          children: [
            Icon(LucideIcons.clock, size: 18, color: ErpColors.amber),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Purchase recorded. Sale pending.',
                style: TextStyle(fontSize: 13, color: ErpColors.navy),
              ),
            ),
          ],
        ),
      );
    }
    if (deal.isCompleted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: ErpColors.successSurface,
          borderRadius: BorderRadius.circular(ErpRadii.small),
          border: Border.all(color: ErpColors.success),
        ),
        child: const ErpResponsiveRow(
          children: [
            Icon(LucideIcons.circleCheck, size: 18, color: ErpColors.success),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Deal Completed',
                style: TextStyle(fontSize: 13, color: ErpColors.navy),
              ),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: ErpColors.slate,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 14,
              color: valueColor ?? ErpColors.navy,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
