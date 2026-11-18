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
    _tabController = TabController(length: 5, vsync: this);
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
    final parties = ref.watch(partiesStreamProvider).valueOrNull ?? [];
    final trucks = ref.watch(trucksStreamProvider).valueOrNull ?? [];
    final drivers = ref.watch(driversStreamProvider).valueOrNull ?? [];

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompactScreen = screenWidth < 600;

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: aggregateAsync.when(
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
                        tooltip: 'Finalize Sale',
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

              return ErpResponsiveRow(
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
                        label: const Text('Finalize Sale'),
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
                      label: const Text('Print / View Receipts'),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: ErpColors.navy,
          unselectedLabelColor: ErpColors.slate,
          indicatorColor: ErpColors.navy,
          indicatorWeight: 3,
          tabs: const [
            Tab(
              icon: Icon(LucideIcons.chartColumn, size: 16),
              text: 'Financial Breakdown',
            ),
            Tab(
              icon: Icon(LucideIcons.receipt, size: 16),
              text: 'Purchase & Sale',
            ),
            Tab(
              icon: Icon(LucideIcons.wallet, size: 16),
              text: 'Payments & Collections',
            ),
            Tab(
              icon: Icon(LucideIcons.truck, size: 16),
              text: 'Operations & Logistics',
            ),
            Tab(
              icon: Icon(LucideIcons.shieldCheck, size: 16),
              text: 'Audit & System',
            ),
          ],
        ),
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
              ),
              _PurchaseSaleTab(
                aggregate: aggregate,
                breakdown: breakdown,
                supplierName: supplier?.name,
                customerName: customer?.name,
              ),
              _PaymentsCollectionsTab(
                aggregate: aggregate,
                breakdown: breakdown,
                supplierName: supplier?.name,
                customerName: customer?.name,
              ),
              _OperationsTab(
                aggregate: aggregate,
                breakdown: breakdown,
                truckPlate: truck?.plateNumber,
                driverName: driver?.name,
              ),
              _AuditSystemTab(aggregate: aggregate),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error loading deal: $err',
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
  });

  final DealAggregate aggregate;
  final DealFinancialBreakdown breakdown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final directExpensesAsync = ref.watch(
      dealDirectExpensesStreamProvider(aggregate.deal.id),
    );
    final directExpenses = directExpensesAsync.value ?? const <ExpenseLine>[];
    var directTotalPaisa = 0;
    for (final line in directExpenses) {
      directTotalPaisa += line.amount.paisa;
    }
    final directTotal = PkrAmount.fromPaisa(directTotalPaisa);
    final totalCostBasis = breakdown.purchaseCost + directTotal;

    final adjustedGrossProfit = breakdown.saleRevenue != null
        ? breakdown.saleRevenue! - totalCostBasis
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
                directTotal.isPositive
                    ? 'Total Landed Cost'
                    : 'Purchase Cost Basis',
                totalCostBasis.format(),
                LucideIcons.shoppingBag,
                color: ErpColors.slate,
                subtitle: directTotal.isPositive
                    ? 'Purchase: ${breakdown.purchaseCost.format()} + Landed: ${directTotal.format()}'
                    : '${breakdown.purchasedWeight.format()} @ ${breakdown.purchaseRate.format()}',
              ),
              ErpMetric(
                'Sales Revenue',
                breakdown.saleRevenue != null
                    ? breakdown.saleRevenue!.format()
                    : 'Pending Finalization',
                LucideIcons.badgeDollarSign,
                color: ErpColors.navy,
                subtitle:
                    breakdown.soldWeight != null && breakdown.saleRate != null
                    ? '${breakdown.soldWeight!.format()} @ ${breakdown.saleRate!.format()}'
                    : 'Sale not completed',
              ),
              ErpMetric(
                'Gross Profit',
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
                    : 'Virtual inventory in stock',
              ),
            ],
          ),
          const SizedBox(height: 24),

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
                            'Itemized Direct Landed Costs',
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
                          label: const Text('Add Direct Expense'),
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
                        'No direct landed expenses recorded for this deal yet.',
                        style: TextStyle(fontSize: 13, color: ErpColors.muted),
                      ),
                    )
                  else
                    Column(
                      children: directExpenses.map((line) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: ErpResponsiveRow(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                                  const SizedBox(width: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ErpColors.surfaceLow,
                                      borderRadius: BorderRadius.circular(
                                        ErpRadii.small,
                                      ),
                                      border: Border.all(
                                        color: ErpColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      aggregate.deal.isCompleted
                                          ? 'COGS Adjusted'
                                          : 'Capitalized (Inventory)',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: ErpColors.slate,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Detailed Ledger Classification Card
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
                    'Financial Ledger Posting Summary',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  _DetailRow(
                    label: 'Virtual Coal Inventory (Asset)',
                    value: aggregate.deal.isCompleted
                        ? 'Released to COGS (Rs 0.00 in stock)'
                        : (aggregate.deal.isPendingSale
                              ? '${breakdown.purchaseCost.format()} (Active Virtual Inventory)'
                              : 'Unposted (Draft)'),
                  ),
                  const Divider(height: 24),
                  _DetailRow(
                    label: 'Supplier Payable Control (Liability)',
                    value:
                        aggregate.purchase != null &&
                            !aggregate.purchase!.isDraft
                        ? '${breakdown.purchaseCost.format()} (Dealer Obligation)'
                        : 'Unposted',
                  ),
                  const Divider(height: 24),
                  _DetailRow(
                    label: 'Customer Receivable (Asset)',
                    value: breakdown.saleRevenue != null
                        ? '${breakdown.saleRevenue!.format()} (Customer Asset)'
                        : 'Pending Sale Finalization',
                  ),
                  const Divider(height: 24),
                  _DetailRow(
                    label: 'Cost of Goods Sold (COGS - Expense)',
                    value: aggregate.deal.isCompleted
                        ? '${breakdown.purchaseCost.format()} (Recognized)'
                        : 'None (Unsold inventory remains asset)',
                  ),
                  if (breakdown.hasShortage) ...[
                    const Divider(height: 24),
                    _DetailRow(
                      label: 'Delivery Shortage (Transit Loss)',
                      value:
                          '-${breakdown.shortageMt.toStringAsFixed(3)} MT (-${breakdown.weightVarianceKg! < 0 ? -breakdown.weightVarianceKg! : 0} kg)',
                      valueColor: ErpColors.error,
                    ),
                  ],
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
                              'Purchase Record (Inbound)',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            _StatusBadge(
                              label: purchase?.isReversed == true
                                  ? 'Reversed'
                                  : purchase?.isDraft == false
                                  ? 'Committed'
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
                          label: 'Supplier Party',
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
                          label: 'Purchased Weight',
                          value: purchase != null
                              ? '${purchase.purchasedWeight.format()} (${purchase.purchasedWeight.inKg} kg)'
                              : '—',
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Purchase Rate',
                          value: purchase != null
                              ? breakdown.purchaseRate.format()
                              : '—',
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Total Purchase Cost',
                          value: purchase != null
                              ? purchase.totalAmount.format()
                              : '—',
                          isBold: true,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Mine Name / Source',
                          value: purchase?.mineName ?? '—',
                        ),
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
                              'Sale Record (Outbound)',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            _StatusBadge(
                              label: sale?.isReversed == true
                                  ? 'Reversed'
                                  : sale?.isFinalized == true
                                  ? 'Finalized'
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
                            label: 'Customer Party',
                            value: customerName ?? 'Not set',
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Sale Date',
                            value: sale.saleDate.toIsoDate(),
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Sold Weight (Billed)',
                            value:
                                '${sale.soldWeight.format()} (${sale.soldWeight.inKg} kg)',
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Sale Rate',
                            value: breakdown.saleRate!.format(),
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Total Billable Revenue',
                            value: sale.totalAmount.format(),
                            isBold: true,
                          ),
                          const Divider(height: 20),
                          _DetailRow(
                            label: 'Mine No.',
                            value: sale.mineNo ?? '—',
                          ),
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
                                      'Awaiting Customer Finalization',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: ErpColors.navy,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Purchased and sold quantities are recorded separately. '
                                  'Customer, Mine No., and sold weight must be manually entered and confirmed upon sale.',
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
          // Hard Acceptance Criterion Notice
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(ErpRadii.small),
              border: Border.all(color: Colors.blue.shade300),
            ),
            child: const ErpResponsiveRow(
              children: [
                Icon(LucideIcons.shieldCheck, color: ErpColors.navy, size: 20),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Independent Ledger Invariant: Customer collection status is determined exclusively from '
                    'linked customer receipts and is separate from supplier payments.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: ErpColors.navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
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
                          'Supplier Payable Position',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Obligation owed to: ${supplierName ?? "Supplier"}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: ErpColors.slate,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _DetailRow(
                          label: 'Total Purchase Payable',
                          value: breakdown.purchaseCost.format(),
                          isBold: true,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Linked Payments Made',
                          value: supplierPaid.format(),
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Outstanding Supplier Balance',
                          value: supplierRemaining.format(),
                          valueColor: isSupplierPaid
                              ? ErpColors.success
                              : ErpColors.error,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Supplier Payment Status',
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
                            label: const Text('Make Payment to Supplier'),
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
                          'Customer Collection Position',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Receivable owed by: ${customerName ?? "Customer"}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: ErpColors.slate,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _DetailRow(
                          label: 'Total Sale Receivable',
                          value: breakdown.saleRevenue != null
                              ? breakdown.saleRevenue!.format()
                              : 'Pending Sale',
                          isBold: true,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Linked Receipts Collected',
                          value: customerCollected.format(),
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          label: 'Outstanding Customer Receivable',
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
                          label: 'Customer Collection Status',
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
                            label: const Text('Receive Customer Payment'),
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
                    'Logistics, Transport & Mine References',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  _DetailRow(
                    label: 'Assigned Truck Plate',
                    value: truckPlate ?? 'Unassigned',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Assigned Driver',
                    value: driverName ?? 'Unassigned',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Purchase Mine Source',
                    value: purchase?.mineName ?? '—',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Customer Delivery Mine No.',
                    value: sale?.mineNo ?? '—',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Purchased Loading Weight',
                    value: purchase != null
                        ? '${purchase.purchasedWeight.format()} (${purchase.purchasedWeight.inKg} kg)'
                        : '—',
                  ),
                  const Divider(height: 20),
                  _DetailRow(
                    label: 'Delivered Weight',
                    value: delivery != null
                        ? '${delivery.deliveredWeight.format()} (${delivery.deliveredWeight.inKg} kg)'
                        : 'Awaiting delivery confirmation',
                  ),
                  if (breakdown.weightVarianceKg != null) ...[
                    const Divider(height: 20),
                    _DetailRow(
                      label: 'Weight Variance',
                      value: breakdown.hasShortage
                          ? 'Transit Shortage: -${breakdown.shortageMt.toStringAsFixed(3)} MT (-${breakdown.weightVarianceKg! < 0 ? -breakdown.weightVarianceKg! : 0} kg)'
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
                            'Destination Delivery Confirmation',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Dealer-confirmed physical arrival and destination weight',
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
                                'Awaiting Destination Delivery Confirmation',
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
                            'Confirm delivery here before the sale, or enter the delivered weight when finalizing the sale. Sale finalization records delivery and reviews any shortage.',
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
                            delivery.status.displayName,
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
                      label: 'Actual Delivery Date',
                      value: delivery.deliveryDate.formatIso(),
                    ),
                    const Divider(height: 20),
                    _DetailRow(
                      label: 'Confirmed Delivered Weight',
                      value:
                          '${delivery.deliveredWeight.format()} (${delivery.deliveredWeight.inKg} kg)',
                      isBold: true,
                    ),
                    if (purchase != null) ...[
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Loading vs Delivered Weight',
                        value:
                            '${purchase.purchasedWeight.format()}  →  ${delivery.deliveredWeight.format()}',
                      ),
                    ],
                    if (delivery.hasShortage) ...[
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Transit Shortage',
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
                                  'Shortage review approved. Accounting voucher posted at purchase cost basis.',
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
                                'Notice (OP-04): Shortage is logged as an operational variance borne by dealer. '
                                'Financial ledgers are unchanged pending commercial review.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: ErpColors.navy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                icon: const Icon(LucideIcons.scale, size: 14),
                                label: const Text(
                                  'Review & Approve Shortage',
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
                    const Divider(height: 20),
                    _DetailRow(
                      label: 'Destination Location / Mill',
                      value: delivery.destinationLocation ?? '—',
                    ),
                    const Divider(height: 20),
                    _DetailRow(
                      label: 'Receiving Officer / Gate Signee',
                      value: delivery.receiverName ?? '—',
                    ),
                    const Divider(height: 20),
                    _DetailRow(
                      label: 'Customer Receiving Slip / GRN #',
                      value: delivery.receivingSlipNumber ?? '—',
                    ),
                    if (delivery.notes != null &&
                        delivery.notes!.isNotEmpty) ...[
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Operational Notes',
                        value: delivery.notes!,
                      ),
                    ],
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
                            'Physical Weighbridge Slips',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Verified origin and destination scale tickets',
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
                                'No weighbridge scale slips recorded for this deal yet.',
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
                      'Error loading slips: $err',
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
                            'Transport Freight Payments',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Paid truck driver & transporter freight vouchers',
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
                        label: const Text('Pay Transport Freight'),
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
                                'No transport freight payments recorded for this deal yet.',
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
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: aggregate.deal.isCompleted
                                        ? ErpColors.success.withValues(
                                            alpha: 0.15,
                                          )
                                        : ErpColors.navy.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(
                                      ErpRadii.small,
                                    ),
                                  ),
                                  child: Text(
                                    aggregate.deal.isCompleted
                                        ? 'COGS Adjusted'
                                        : 'Capitalized (Virtual Inventory)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: aggregate.deal.isCompleted
                                          ? ErpColors.success
                                          : ErpColors.navy,
                                    ),
                                  ),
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
                      'Error loading freight payments: $err',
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
                'Audit References & System Metadata',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(height: 16),
              _DetailRow(
                label: 'Permanent Deal Display Number',
                value: deal.dealNumber,
                isBold: true,
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Internal deal reference',
                value: deal.id.value,
              ),
              const Divider(height: 20),
              _DetailRow(label: 'Device Prefix', value: deal.devicePrefix),
              const Divider(height: 20),
              _DetailRow(
                label: 'Monotonic Sequence Number',
                value: deal.localSequence.toString(),
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Record Created Timestamp',
                value: deal.createdAt.toIso8601String(),
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Last Updated Timestamp',
                value: deal.updatedAt.toIso8601String(),
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Closed / Finalized Timestamp',
                value: deal.closedAt != null
                    ? deal.closedAt!.toIso8601String()
                    : 'Active (Not Closed)',
              ),
              const Divider(height: 20),
              _DetailRow(
                label: 'Reversal State',
                value: deal.isReversed || deal.status == DealStatus.reversed
                    ? 'Reversed (Immutable Audit Record)'
                    : 'Normal Active Deal',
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
                'Reversed Deal: This is an immutable audit record. ${deal.reversalReason == null ? '' : 'Reason: ${deal.reversalReason}'}'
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
                'Draft State: Zero financial ledger postings. This deal is editable and discardable.',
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
                'Pending Sale: Purchase posted. Virtual coal inventory lot recognized. Awaiting customer sale finalization.',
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
                'Completed Deal: Customer sale finalized. Revenue, customer receivable, and inventory COGS recognized.',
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
    return ErpResponsiveRow(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: ErpColors.slate,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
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
