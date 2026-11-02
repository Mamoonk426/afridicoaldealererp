import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/shell/erp_workspace_route.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/projections_models.dart';
import '../../../core/types/business_date.dart';
import '../../deals/ui/deal_detail_screen.dart';
import '../../settings/providers/settings_providers.dart';
import '../providers/purchase_report_providers.dart';

/// Screen 32: Purchase Report (/reports/purchases) (CT-068).
///
/// Invariants (PRD-REP-01, DT-02, CT-068 Acceptance, AGENTS.md):
/// - Scoped strictly by `purchase_date` (never sale date or voucher creation date).
/// - Includes all committed purchases (both completed deals and unsold pending sales).
/// - Strictly excludes uncommitted draft deals.
/// - NO supplier payment inferred: payment settlement is derived SOLELY from unreversed
///   vouchers explicitly linked to this deal (CT-046 / FN-04).
/// - Pure read-only: zero financial mutations or ledger writes.
class PurchaseReportScreen extends ConsumerStatefulWidget {
  const PurchaseReportScreen({super.key});

  /// Shows the purchase report as a workspace page.
  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ErpWorkspaceRoute(child: const PurchaseReportScreen()),
      ),
    );
  }

  @override
  ConsumerState<PurchaseReportScreen> createState() =>
      _PurchaseReportScreenState();
}

enum _DatePreset { allTime, thisMonth, last30Days, custom }

class _PurchaseReportScreenState extends ConsumerState<PurchaseReportScreen> {
  _DatePreset _preset = _DatePreset.allTime;
  BusinessDate? _fromDate;
  BusinessDate? _toDate;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _dealStatusFilter = 'all'; // 'all', 'pending_sale', 'completed'
  DealPaymentStatus? _paymentStatusFilter;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applyPreset(_DatePreset preset) {
    final today = BusinessDate.today();
    setState(() {
      _preset = preset;
      switch (preset) {
        case _DatePreset.allTime:
          _fromDate = null;
          _toDate = null;
          break;
        case _DatePreset.thisMonth:
          final lastDay = DateTime(today.year, today.month + 1, 0).day;
          _fromDate = BusinessDate(today.year, today.month, 1);
          _toDate = BusinessDate(today.year, today.month, lastDay);
          break;
        case _DatePreset.last30Days:
          final start = DateTime(
            today.year,
            today.month,
            today.day,
          ).subtract(const Duration(days: 30));
          _fromDate = BusinessDate(start.year, start.month, start.day);
          _toDate = today;
          break;
        case _DatePreset.custom:
          break;
      }
    });
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _fromDate != null && _toDate != null
          ? DateTimeRange(
              start: DateTime(
                _fromDate!.year,
                _fromDate!.month,
                _fromDate!.day,
              ),
              end: DateTime(_toDate!.year, _toDate!.month, _toDate!.day),
            )
          : null,
    );

    if (picked != null) {
      setState(() {
        _preset = _DatePreset.custom;
        _fromDate = BusinessDate(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        _toDate = BusinessDate(
          picked.end.year,
          picked.end.month,
          picked.end.day,
        );
      });
    }
  }

  void _exportCsv(
    List<PurchaseReportItem> items,
    PurchaseReportSummary summary,
  ) {
    final service = ref.read(purchaseReportServiceProvider);
    final csv = service.generateCsvReport(items: items, summary: summary);

    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported ${items.length} purchase records to CSV (copied to clipboard). ',
        ),
        backgroundColor: ErpColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _exportPdf(
    List<PurchaseReportItem> items,
    PurchaseReportSummary summary,
    PurchaseReportFilter filter,
  ) async {
    final service = ref.read(purchaseReportServiceProvider);
    final profile = await ref.read(dealerProfileServiceProvider).getProfile();

    final pdfBytes = await service.generatePdfReport(
      items: items,
      summary: summary,
      profile: profile,
      filter: filter,
    );

    await Printing.layoutPdf(
      onLayout: (_) async => pdfBytes,
      name: 'Coal_Purchase_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = PurchaseReportFilter(
      fromDate: _fromDate,
      toDate: _toDate,
      dealStatus: _dealStatusFilter != 'all' ? _dealStatusFilter : null,
      paymentStatus: _paymentStatusFilter,
      searchQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
    );

    final reportAsync = ref.watch(purchaseReportStreamProvider(filter));

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        title: const Text('Coal Purchase Report'),
        backgroundColor: ErpColors.surface,
        elevation: 0,
        actions: [
          reportAsync.maybeWhen(
            data: (data) => ErpResponsiveRow(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(LucideIcons.fileSpreadsheet),
                  tooltip: 'Export CSV (Pure Read)',
                  onPressed: () => _exportCsv(data.items, data.summary),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.printer),
                  tooltip: 'Print / Export PDF (Pure Read)',
                  onPressed: () => _exportPdf(data.items, data.summary, filter),
                ),
              ],
            ),
            orElse: () => const SizedBox.shrink(),
          ),
          IconButton(
            icon: const Icon(LucideIcons.x),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(ErpSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Guidance Banner
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ErpColors.navy.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: ErpColors.navy.withValues(alpha: 0.15),
                ),
              ),
              child: const ErpResponsiveRow(
                children: [
                  Icon(LucideIcons.info, size: 16, color: ErpColors.navy),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Purchase totals use the recorded purchase date. '
                      'Includes both pending sales (unsold virtual inventory) and completed deals. '
                      'Supplier settlement status is derived SOLELY from explicitly linked payment vouchers; '
                      'unreferenced vouchers never alter deal status.',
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
            const SizedBox(height: 16),

            // Controls Bar
            _buildControlsBar(),
            const SizedBox(height: 20),

            // Async Report Content
            reportAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Text(
                    'Error loading purchase report: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
              ),
              data: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // KPI Summary Cards
                  _buildKpiSummary(data.summary),
                  const SizedBox(height: 24),

                  // Results header
                  ErpResponsiveRow(
                    children: [
                      Text(
                        'Committed Purchases (${data.items.length})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _preset == _DatePreset.allTime
                            ? 'All-Time Purchases Scoped by purchase_date'
                            : '${_fromDate?.formatIso() ?? ''} — ${_toDate?.formatIso() ?? ''} (by purchase_date)',
                        style: const TextStyle(
                          fontSize: 12,
                          color: ErpColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Item Cards List
                  if (data.items.isEmpty)
                    _buildEmptyState()
                  else
                    MediaQuery.sizeOf(context).width >= 900
                        ? ErpDataGrid(
                            columns: [
                              'Purchase date',
                              'Deal ID',
                              'Supplier',
                              'Truck',
                              'Weight (MT)',
                              'Purchase amount',
                              'Sale status',
                              'Actions',
                            ],
                            numericColumns: {4, 5},
                            rows: [
                              for (final item in data.items)
                                [
                                  Text(item.purchaseDate.formatIso()),
                                  Text(item.dealNumber),
                                  Text(item.supplierName),
                                  Text(item.truckPlate ?? '—'),
                                  Text(item.loadingWeight.format()),
                                  Text(item.purchaseCost.formatPkr()),
                                  Text(
                                    item.isPendingSale
                                        ? 'Sale Pending'
                                        : 'Completed',
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ErpWorkspaceRoute(
                                          child: DealDetailScreen(
                                            dealId: item.dealId,
                                          ),
                                        ),
                                      ),
                                    ),
                                    child: const Text('View Deal'),
                                  ),
                                ],
                            ],
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: data.items.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              return _PurchaseReportCard(
                                item: data.items[index],
                              );
                            },
                          ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsBar() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            // Row 1: Presets & Custom Range
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('All Time'),
                  selected: _preset == _DatePreset.allTime,
                  onSelected: (_) => _applyPreset(_DatePreset.allTime),
                ),
                ChoiceChip(
                  label: const Text('This Month'),
                  selected: _preset == _DatePreset.thisMonth,
                  onSelected: (_) => _applyPreset(_DatePreset.thisMonth),
                ),
                ChoiceChip(
                  label: const Text('Last 30 Days'),
                  selected: _preset == _DatePreset.last30Days,
                  onSelected: (_) => _applyPreset(_DatePreset.last30Days),
                ),
                ActionChip(
                  avatar: const Icon(LucideIcons.calendar, size: 14),
                  label: Text(
                    _preset == _DatePreset.custom &&
                            _fromDate != null &&
                            _toDate != null
                        ? '${_fromDate!.formatIso()} - ${_toDate!.formatIso()}'
                        : 'Custom Range',
                  ),
                  onPressed: _pickCustomDateRange,
                ),
                const SizedBox(width: 8),

                // Deal status filter dropdown
                SizedBox(
                  width: 230,
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _dealStatusFilter,
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: ErpColors.navy,
                      fontWeight: FontWeight.w600,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text('All Deals (Pending & Completed)'),
                      ),
                      DropdownMenuItem(
                        value: 'pending_sale',
                        child: Text('Pending Sale (Unsold Inventory)'),
                      ),
                      DropdownMenuItem(
                        value: 'completed',
                        child: Text('Completed (Finalized)'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _dealStatusFilter = val);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),

                // Settlement filter dropdown
                SizedBox(
                  width: 230,
                  child: DropdownButton<DealPaymentStatus?>(
                    isExpanded: true,
                    value: _paymentStatusFilter,
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: ErpColors.navy,
                      fontWeight: FontWeight.w600,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: null,
                        child: Text('All Settlement Statuses'),
                      ),
                      DropdownMenuItem(
                        value: DealPaymentStatus.paid,
                        child: Text('Supplier Paid'),
                      ),
                      DropdownMenuItem(
                        value: DealPaymentStatus.partial,
                        child: Text('Supplier Partial'),
                      ),
                      DropdownMenuItem(
                        value: DealPaymentStatus.unpaid,
                        child: Text('Supplier Unpaid'),
                      ),
                    ],
                    onChanged: (val) {
                      setState(() => _paymentStatusFilter = val);
                    },
                  ),
                ),
              ],
            ),
            const Divider(height: 20),

            // Row 2: Search field
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by Deal #, Supplier Name, Mine, Truck Plate, or Driver...',
                prefixIcon: const Icon(LucideIcons.search, size: 16),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: ErpColors.border),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiSummary(PurchaseReportSummary summary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final cardWidth = isWide
            ? (constraints.maxWidth - 48) / 4
            : (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _KpiCard(
              title: 'TOTAL PURCHASES',
              value: '${summary.totalPurchasesCount}',
              subtitle:
                  '${summary.pendingSaleCount} Pending Sale • ${summary.completedCount} Completed',
              icon: LucideIcons.shoppingBag,
              width: cardWidth,
            ),
            _KpiCard(
              title: 'PURCHASED WEIGHT',
              value: summary.totalPurchasedWeight.format(),
              subtitle: 'Avg Rate: ${summary.averagePurchaseRate.format()}',
              icon: LucideIcons.package,
              width: cardWidth,
            ),
            _KpiCard(
              title: 'PURCHASE COST',
              value: summary.totalPurchaseCost.format(),
              subtitle: 'Initial supplier cost',
              icon: LucideIcons.coins,
              width: cardWidth,
            ),
            _KpiCard(
              title: 'TOTAL LANDED COST',
              value: summary.totalLandedCost.format(),
              subtitle:
                  '+${summary.totalDirectExpenses.format()} direct landed costs',
              icon: LucideIcons.truck,
              width: cardWidth,
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(
              LucideIcons.shoppingBag,
              size: 48,
              color: ErpColors.muted.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            const Text(
              'No coal purchase records match the selected criteria.',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: ErpColors.slate,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Try adjusting the purchase_date range, clearing search terms, or resetting filters.',
              style: TextStyle(fontSize: 13, color: ErpColors.muted),
            ),
          ],
        ),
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
    required this.width,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ErpColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            children: [
              Icon(icon, size: 16, color: ErpColors.navy),
              const Spacer(),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.muted,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: ErpColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11, color: ErpColors.muted),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _PurchaseReportCard extends StatelessWidget {
  const _PurchaseReportCard({required this.item});

  final PurchaseReportItem item;

  @override
  Widget build(BuildContext context) {
    final statusColor = item.isPendingSale
        ? ErpColors.amberDark
        : ErpColors.success;
    final statusBg = item.isPendingSale
        ? ErpColors.amber.withValues(alpha: 0.1)
        : ErpColors.success.withValues(alpha: 0.1);

    Color settlementColor;
    Color settlementBg;
    switch (item.supplierPaymentStatus) {
      case DealPaymentStatus.paid:
        settlementColor = ErpColors.success;
        settlementBg = ErpColors.success.withValues(alpha: 0.1);
        break;
      case DealPaymentStatus.partial:
        settlementColor = ErpColors.amberDark;
        settlementBg = ErpColors.amber.withValues(alpha: 0.1);
        break;
      case DealPaymentStatus.unpaid:
        settlementColor = ErpColors.muted;
        settlementBg = ErpColors.border.withValues(alpha: 0.5);
        break;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return ExpandableDataCard(
            key: ValueKey('purchase_report_card_${item.dealId.value}'),
            leadingIcon: LucideIcons.package,
            title: item.dealNumber,
            subtitle: item.purchaseDate.formatIso(),
            primaryAmount: item.totalLandedCost.format(),
            statusBadge: CardStatusBadge(
              label: item.isPendingSale ? 'Pending Sale' : 'Completed',
              color: statusColor,
              backgroundColor: statusBg,
            ),
            summaryItems: [
              CardSummaryItem(label: 'Supplier', value: item.supplierName),
              CardSummaryItem(
                label: 'Weight',
                value: item.loadingWeight.format(),
              ),
              CardSummaryItem(
                label: 'Payment',
                value: item.supplierPaymentStatus.displayName.toUpperCase(),
              ),
            ],
            detailFields: [
              CardDetailField(label: 'Deal Number', value: item.dealNumber),
              CardDetailField(
                label: 'Purchase Date',
                value: item.purchaseDate.formatIso(),
              ),
              CardDetailField(
                label: 'Status',
                value: item.isPendingSale
                    ? 'Pending Sale (Virtual Inventory)'
                    : 'Completed Deal',
                valueColor: statusColor,
              ),
              CardDetailField(label: 'Supplier', value: item.supplierName),
              CardDetailField(
                label: 'Mine / Origin',
                value: item.mineName ?? 'Standard Mine',
              ),
              if (item.customerName != null)
                CardDetailField(label: 'Sold to', value: item.customerName!),
              CardDetailField(
                label: 'Loading Weight',
                value: item.loadingWeight.format(),
              ),
              CardDetailField(
                label: 'Truck Plate',
                value: item.truckPlate ?? 'Unassigned',
              ),
              CardDetailField(
                label: 'Driver',
                value: item.driverName ?? 'Unassigned',
              ),
              CardDetailField(
                label: 'Purchase Rate',
                value: item.purchaseRate.format(),
              ),
              CardDetailField(
                label: 'Purchase Cost',
                value: item.purchaseCost.format(),
              ),
              if (item.directExpenses.paisa > 0)
                CardDetailField(
                  label: 'Direct Landed Expenses',
                  value:
                      '+${item.directExpenses.format()} landed freight/handling',
                ),
              CardDetailField(
                label: 'Total Landed Cost',
                value: item.totalLandedCost.format(),
                isEmphasized: true,
              ),
              CardDetailField(
                label: 'Supplier Payment Status',
                value: item.supplierPaymentStatus.displayName.toUpperCase(),
                valueColor: settlementColor,
              ),
              CardDetailField(
                label: 'Supplier Paid Amount',
                value: item.supplierPaidAmount.format(),
              ),
              CardDetailField(
                label: 'Remaining Payable',
                value: item.supplierRemainingPayable.format(),
                valueColor: item.supplierRemainingPayable.paisa > 0
                    ? ErpColors.error
                    : null,
              ),
            ],
            actions: [
              OutlinedButton.icon(
                key: ValueKey('view_purchase_deal_${item.dealId.value}'),
                icon: const Icon(LucideIcons.externalLink, size: 14),
                label: const Text('View Deal Details'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ErpWorkspaceRoute(
                        child: DealDetailScreen(dealId: item.dealId),
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        }

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: ErpColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Deal ID, Status Badge, Purchase Date
                ErpResponsiveRow(
                  children: [
                    InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ErpWorkspaceRoute(
                              child: DealDetailScreen(dealId: item.dealId),
                            ),
                          ),
                        );
                      },
                      child: ErpResponsiveRow(
                        children: [
                          Text(
                            item.dealNumber,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: ErpColors.navy,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            LucideIcons.externalLink,
                            size: 12,
                            color: ErpColors.navy,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.isPendingSale
                            ? 'PENDING SALE (VIRTUAL INVENTORY)'
                            : 'COMPLETED DEAL',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    ErpResponsiveRow(
                      children: [
                        const Icon(
                          LucideIcons.calendar,
                          size: 13,
                          color: ErpColors.muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Purchase Date: ${item.purchaseDate.formatIso()}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.slate,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 18),

                // 4 Columns: Supplier & Mine, Truck & Weight, Cost & Landed, Settlement
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 800;
                    return Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        // Col 1: Supplier & Origin
                        SizedBox(
                          width: isWide
                              ? (constraints.maxWidth - 48) / 4
                              : (constraints.maxWidth - 16) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'SUPPLIER & ORIGIN',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.supplierName,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              Text(
                                'Mine: ${item.mineName ?? 'Standard Mine'}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: ErpColors.muted,
                                ),
                              ),
                              if (item.customerName != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Sold to: ${item.customerName}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.slate,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // Col 2: Truck & Weight
                        SizedBox(
                          width: isWide
                              ? (constraints.maxWidth - 48) / 4
                              : (constraints.maxWidth - 16) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'TRUCK & LOADING WEIGHT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Weight: ${item.loadingWeight.format()}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.navy,
                                ),
                              ),
                              Text(
                                'Truck: ${item.truckPlate ?? 'Unassigned'}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              Text(
                                'Driver: ${item.driverName ?? 'Unassigned'}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: ErpColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Col 3: Cost & Landed Total
                        SizedBox(
                          width: isWide
                              ? (constraints.maxWidth - 48) / 4
                              : (constraints.maxWidth - 16) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'PURCHASE & LANDED COSTS',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Rate: ${item.purchaseRate.format()}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              Text(
                                'Cost: ${item.purchaseCost.format()}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.navy,
                                ),
                              ),
                              if (item.directExpenses.paisa > 0)
                                Text(
                                  '+${item.directExpenses.format()} landed freight/handling',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              Text(
                                'Total Landed: ${item.totalLandedCost.format()}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Col 4: Supplier Settlement (CT-046 / FN-04)
                        SizedBox(
                          width: isWide
                              ? (constraints.maxWidth - 48) / 4
                              : (constraints.maxWidth - 16) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'SUPPLIER SETTLEMENT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: settlementBg,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  item.supplierPaymentStatus.displayName
                                      .toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: settlementColor,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Paid: ${item.supplierPaidAmount.format()}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              Text(
                                'Payable: ${item.supplierRemainingPayable.format()}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight:
                                      item.supplierRemainingPayable.paisa > 0
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                  color: item.supplierRemainingPayable.paisa > 0
                                      ? ErpColors.error
                                      : ErpColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
