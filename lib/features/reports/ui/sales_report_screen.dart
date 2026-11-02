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
import '../providers/sales_report_providers.dart';

/// Screen 33: Sales Report (/reports/sales) (CT-069).
///
/// Invariants (PRD-REP-01, DT-02, CT-069 Acceptance, AGENTS.md):
/// - Scoped strictly by `sale_date` (never purchase date or voucher creation date).
/// - Includes completed deals with finalized sales only (strictly NO pending sales or drafts).
/// - Strictly NO fabricated sold weight (actual confirmed billable sold weight).
/// - Customer collection status is derived SOLELY from unreversed receipts explicitly
///   linked to this deal (CT-046 / FN-05).
/// - Landed COGS recognizes purchase cost + capitalized direct expenses (freight, weighment, etc.).
/// - Pure read-only: zero financial mutations or ledger writes.
class SalesReportScreen extends ConsumerStatefulWidget {
  const SalesReportScreen({super.key});

  /// Shows the sales report as a workspace page.
  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ErpWorkspaceRoute(child: const SalesReportScreen()),
      ),
    );
  }

  @override
  ConsumerState<SalesReportScreen> createState() => _SalesReportScreenState();
}

enum _DatePreset { allTime, thisMonth, last30Days, custom }

class _SalesReportScreenState extends ConsumerState<SalesReportScreen> {
  _DatePreset _preset = _DatePreset.allTime;
  BusinessDate? _fromDate;
  BusinessDate? _toDate;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  DealPaymentStatus? _collectionStatusFilter;
  bool _profitableOnly = false;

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

  void _exportCsv(List<SalesReportItem> items, SalesReportSummary summary) {
    final service = ref.read(salesReportServiceProvider);
    final csv = service.generateCsvReport(items: items, summary: summary);

    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported ${items.length} sales records to CSV (copied to clipboard). ',
        ),
        backgroundColor: ErpColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _exportPdf(
    List<SalesReportItem> items,
    SalesReportSummary summary,
    SalesReportFilter filter,
  ) async {
    final service = ref.read(salesReportServiceProvider);
    final profile = await ref.read(dealerProfileServiceProvider).getProfile();

    final pdfBytes = await service.generatePdfReport(
      items: items,
      summary: summary,
      profile: profile,
      filter: filter,
    );

    await Printing.layoutPdf(
      onLayout: (_) async => pdfBytes,
      name: 'Coal_Sales_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = SalesReportFilter(
      fromDate: _fromDate,
      toDate: _toDate,
      collectionStatus: _collectionStatusFilter,
      profitableOnly: _profitableOnly,
      searchQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
    );

    final reportAsync = ref.watch(salesReportStreamProvider(filter));

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        title: const Text('Coal Sales Report'),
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
                      'Sales totals use the finalized sale date. '
                      'Includes completed deals with finalized sales only (no pending sales or drafts). '
                      'Customer collection status is derived SOLELY from explicitly linked unreversed vouchers. '
                      'Landed COGS recognizes purchase cost + capitalized direct expenses.',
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
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Error loading sales report: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
              ),
              data: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryCards(data.summary),
                  const SizedBox(height: 24),
                  _buildItemsSection(data.items, data.summary),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsBar() {
    final hasActiveFilter =
        _preset != _DatePreset.allTime ||
        _collectionStatusFilter != null ||
        _profitableOnly ||
        _searchQuery.isNotEmpty;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Presets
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

                // Collection Status Dropdown
                DropdownButton<DealPaymentStatus?>(
                  value: _collectionStatusFilter,
                  hint: const Text(
                    'All Collections',
                    style: TextStyle(fontSize: 13, color: ErpColors.navy),
                  ),
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem<DealPaymentStatus?>(
                      value: null,
                      child: Text(
                        'All Collections',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                    ),
                    DropdownMenuItem<DealPaymentStatus?>(
                      value: DealPaymentStatus.paid,
                      child: Text(
                        'Paid Deals',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                    ),
                    DropdownMenuItem<DealPaymentStatus?>(
                      value: DealPaymentStatus.partial,
                      child: Text(
                        'Partial Deals',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                    ),
                    DropdownMenuItem<DealPaymentStatus?>(
                      value: DealPaymentStatus.unpaid,
                      child: Text(
                        'Unpaid Deals',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _collectionStatusFilter = val;
                    });
                  },
                ),

                // Profitable Only Filter Chip
                FilterChip(
                  label: const Text(
                    'Profitable Only',
                    style: TextStyle(fontSize: 13),
                  ),
                  selected: _profitableOnly,
                  onSelected: (val) {
                    setState(() {
                      _profitableOnly = val;
                    });
                  },
                ),

                if (hasActiveFilter)
                  TextButton.icon(
                    icon: const Icon(LucideIcons.rotateCcw, size: 14),
                    label: const Text(
                      'Reset Filters',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      setState(() {
                        _preset = _DatePreset.allTime;
                        _fromDate = null;
                        _toDate = null;
                        _collectionStatusFilter = null;
                        _profitableOnly = false;
                        _searchController.clear();
                        _searchQuery = '';
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Search Field
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                prefixIcon: const Icon(LucideIcons.search, size: 16),
                hintText: 'Search by Deal #, Customer, Supplier, Mine, Truck Plate, Driver...',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: ErpColors.border),
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards(SalesReportSummary summary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 36) / 4;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _KpiSummaryCard(
              title: 'TOTAL FINALIZED SALES',
              value: '${summary.totalSalesCount} Deals',
              subtitle:
                  '${summary.profitableDealsCount} Profitable | ${summary.lossDealsCount} Loss',
              icon: LucideIcons.badgeCheck,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _KpiSummaryCard(
              title: 'TOTAL SOLD WEIGHT',
              value: '${summary.totalSoldWeight.inMt.toStringAsFixed(2)} MT',
              subtitle: 'Avg Rate: ${summary.averageSellingRate.format()}',
              icon: LucideIcons.scale,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _KpiSummaryCard(
              title: 'TOTAL REVENUE & COGS',
              value: summary.totalRevenue.format(),
              subtitle: 'Landed COGS: ${summary.totalLandedCogs.format()}',
              icon: LucideIcons.receipt,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _KpiSummaryCard(
              title: 'GROSS PROFIT & MARGIN',
              value: summary.totalGrossProfit.format(),
              subtitle:
                  'Margin: ${summary.overallGrossMarginPercent.toStringAsFixed(1)}% | Recv: ${summary.totalCustomerReceivable.format()}',
              icon: LucideIcons.trendingUp,
              width: cardWidth.clamp(200.0, 320.0),
            ),
          ],
        );
      },
    );
  }

  Widget _buildItemsSection(
    List<SalesReportItem> items,
    SalesReportSummary summary,
  ) {
    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ErpColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ErpColors.border),
        ),
        child: Column(
          children: [
            const Icon(LucideIcons.searchX, size: 40, color: ErpColors.muted),
            const SizedBox(height: 12),
            const Text(
              'No finalized sales found matching current criteria.',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ErpColors.slate,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Try adjusting the date range, collection status, or search query.',
              style: TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.rotateCcw, size: 14),
              label: const Text('Reset All Filters'),
              onPressed: () {
                setState(() {
                  _preset = _DatePreset.allTime;
                  _fromDate = null;
                  _toDate = null;
                  _collectionStatusFilter = null;
                  _profitableOnly = false;
                  _searchController.clear();
                  _searchQuery = '';
                });
              },
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ErpResponsiveRow(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Finalized Sales (${items.length} records)',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: ErpColors.charcoal,
              ),
            ),
            Text(
              'Collections: ${summary.paidCount} Paid | ${summary.partialCount} Partial | ${summary.unpaidCount} Unpaid',
              style: const TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MediaQuery.sizeOf(context).width >= 900
            ? ErpDataGrid(
                columns: [
                  'Sale date',
                  'Deal ID',
                  'Customer',
                  'Truck',
                  'Sold weight',
                  'Sale amount',
                  'Collection status',
                  'Actions',
                ],
                numericColumns: {4, 5},
                rows: [
                  for (final item in items)
                    [
                      Text(item.saleDate.formatIso()),
                      Text(item.dealNumber),
                      Text(item.customerName),
                      Text(item.truckPlate ?? '—'),
                      Text(item.soldWeight.format()),
                      Text(item.revenue.formatPkr()),
                      Text(item.customerCollectionStatus.name),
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
              )
            : ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  return _SalesReportCard(item: items[index]);
                },
              ),
      ],
    );
  }
}

class _KpiSummaryCard extends StatelessWidget {
  const _KpiSummaryCard({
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
              fontSize: 18,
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

class _SalesReportCard extends StatelessWidget {
  const _SalesReportCard({required this.item});

  final SalesReportItem item;

  @override
  Widget build(BuildContext context) {
    Color statusColor;
    String statusLabel;
    switch (item.customerCollectionStatus) {
      case DealPaymentStatus.paid:
        statusColor = ErpColors.success;
        statusLabel = 'Paid';
        break;
      case DealPaymentStatus.partial:
        statusColor = ErpColors.amberDark;
        statusLabel = 'Partial';
        break;
      case DealPaymentStatus.unpaid:
        statusColor = ErpColors.error;
        statusLabel = 'Unpaid';
        break;
    }

    final isProfitable = item.isProfitable;
    final profitColor = isProfitable ? ErpColors.success : ErpColors.error;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return ExpandableDataCard(
            key: ValueKey('sales_report_card_${item.dealId.value}'),
            leadingIcon: LucideIcons.banknote,
            title: item.dealNumber,
            subtitle: item.saleDate.formatIso(),
            primaryAmount: item.revenue.format(),
            statusBadge: CardStatusBadge(
              label: statusLabel,
              color: statusColor,
              backgroundColor: statusColor.withValues(alpha: 0.1),
            ),
            summaryItems: [
              CardSummaryItem(label: 'Customer', value: item.customerName),
              CardSummaryItem(
                label: 'Profit',
                value: item.grossProfit.format(),
              ),
              CardSummaryItem(
                label: 'Margin',
                value:
                    '${item.grossMarginPercent >= 0 ? '+' : ''}${item.grossMarginPercent.toStringAsFixed(1)}%',
              ),
            ],
            detailFields: [
              CardDetailField(label: 'Deal Number', value: item.dealNumber),
              CardDetailField(
                label: 'Sale Date',
                value: item.saleDate.formatIso(),
              ),
              if (item.mineNo != null)
                CardDetailField(label: 'Mine No', value: item.mineNo!),
              CardDetailField(label: 'Customer', value: item.customerName),
              CardDetailField(label: 'Supplier', value: item.supplierName),
              CardDetailField(
                label: 'Purchase Date',
                value: item.purchaseDate.formatIso(),
              ),
              if (item.truckPlate != null)
                CardDetailField(label: 'Truck Plate', value: item.truckPlate!),
              if (item.driverName != null)
                CardDetailField(
                  label: 'Driver',
                  value:
                      '${item.driverName!}${item.driverPhone != null ? ' (${item.driverPhone})' : ''}',
                ),
              CardDetailField(
                label: 'Sold Weight',
                value: '${item.soldWeight.inMt.toStringAsFixed(3)} MT',
              ),
              CardDetailField(
                label: 'Sale Rate',
                value: item.saleRate.format(),
              ),
              CardDetailField(label: 'Revenue', value: item.revenue.format()),
              CardDetailField(
                label: 'Purchased Weight',
                value:
                    '${item.purchasedWeight.inMt.toStringAsFixed(3)} MT (${item.weightVarianceKg >= 0 ? '+' : ''}${item.weightVarianceKg} kg)',
              ),
              CardDetailField(
                label: 'Purchase Cost',
                value: item.purchaseCost.format(),
              ),
              CardDetailField(
                label: 'Direct Landed Expenses',
                value: item.directExpenses.format(),
              ),
              CardDetailField(
                label: 'Landed COGS',
                value: item.landedCogs.format(),
              ),
              CardDetailField(
                label: 'Gross Profit',
                value: item.grossProfit.format(),
                valueColor: profitColor,
                isEmphasized: true,
              ),
              CardDetailField(
                label: 'Gross Margin %',
                value:
                    '${item.grossMarginPercent >= 0 ? '+' : ''}${item.grossMarginPercent.toStringAsFixed(1)}%',
                valueColor: profitColor,
              ),
              CardDetailField(
                label: 'Collected Amount',
                value: item.customerCollectedAmount.format(),
              ),
              CardDetailField(
                label: 'Remaining Receivable',
                value: item.customerRemainingReceivable.format(),
                valueColor: item.customerRemainingReceivable.isZero
                    ? null
                    : ErpColors.error,
              ),
            ],
            actions: [
              OutlinedButton.icon(
                key: ValueKey('view_sale_deal_${item.dealId.value}'),
                icon: const Icon(LucideIcons.externalLink, size: 14),
                label: const Text('View Deal Details'),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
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
                // Top Row: Deal #, Sale Date, Margin Badge, Collection Badge
                ErpResponsiveRow(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ErpResponsiveRow(
                      children: [
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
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
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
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
                        const SizedBox(width: 8),
                        Text(
                          'Sale: ${item.saleDate.formatIso()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                        if (item.mineNo != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: ErpColors.surface,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: ErpColors.border),
                            ),
                            child: Text(
                              'Mine: ${item.mineNo}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: ErpColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    ErpResponsiveRow(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Gross Margin Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: profitColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: profitColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            '${item.grossMarginPercent >= 0 ? '+' : ''}${item.grossMarginPercent.toStringAsFixed(1)}% Margin',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: profitColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Collection Status Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 18),

                // Parties and Logistics
                ErpResponsiveRow(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ErpResponsiveRow(
                            children: [
                              const Icon(
                                LucideIcons.user,
                                size: 14,
                                color: ErpColors.navy,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Customer: ${item.customerName}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: ErpColors.charcoal,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Supplier: ${item.supplierName} • Purchased: ${item.purchaseDate.formatIso()}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: ErpColors.muted,
                            ),
                          ),
                          if (item.truckPlate != null ||
                              item.driverName != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Truck: ${item.truckPlate ?? '-'} • Driver: ${item.driverName ?? '-'}${item.driverPhone != null ? ' (${item.driverPhone})' : ''}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: ErpColors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sold Weight: ${item.soldWeight.inMt.toStringAsFixed(3)} MT',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          Text(
                            'Rate: ${item.saleRate.format()} (Revenue: ${item.revenue.format()})',
                            style: const TextStyle(
                              fontSize: 11,
                              color: ErpColors.muted,
                            ),
                          ),
                          Text(
                            'Purchased: ${item.purchasedWeight.inMt.toStringAsFixed(3)} MT (${item.weightVarianceKg >= 0 ? '+' : ''}${item.weightVarianceKg} kg)',
                            style: const TextStyle(
                              fontSize: 11,
                              color: ErpColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Gross Profit: ${item.grossProfit.format()}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isProfitable
                                  ? ErpColors.success
                                  : ErpColors.error,
                            ),
                          ),
                          Text(
                            'Landed COGS: ${item.landedCogs.format()} (Base: ${item.purchaseCost.format()} + Direct: ${item.directExpenses.format()})',
                            style: const TextStyle(
                              fontSize: 11,
                              color: ErpColors.muted,
                            ),
                            textAlign: TextAlign.end,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Collected: ${item.customerCollectedAmount.format()} | Receivable: ${item.customerRemainingReceivable.format()}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: item.customerRemainingReceivable.isZero
                                  ? ErpColors.muted
                                  : ErpColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
