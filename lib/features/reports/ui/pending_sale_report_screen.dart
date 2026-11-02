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
import '../../sales/ui/finalize_sale_screen.dart';
import '../../settings/providers/settings_providers.dart';
import '../providers/pending_sale_report_providers.dart';

/// Screen 34: Pending Sales Report (/reports/pending) (CT-070).
///
/// Invariants (PRD-REP-01, DT-02, CT-070 Acceptance, AGENTS.md):
/// - Scoped strictly by `purchase_date` (never sale date or voucher creation date).
/// - Includes committed purchases lacking a finalized sale (`deals.status == 'pending_sale'`).
/// - Strictly NO customer, sale rate, revenue, or profit invention!
/// - Total inventory valuation reflects purchase cost plus capitalized direct landed costs.
/// - Supplier settlement status is derived SOLELY from explicitly linked unreversed vouchers (CT-046 / FN-04).
/// - Completion CTA routes directly to `FinalizeSaleScreen` for linked sale finalization.
/// - Pure read-only: zero financial mutations or ledger writes.
class PendingSalesReportScreen extends ConsumerStatefulWidget {
  const PendingSalesReportScreen({super.key});

  /// Shows the pending-sale report as a workspace page.
  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            ErpWorkspaceRoute(child: const PendingSalesReportScreen()),
      ),
    );
  }

  @override
  ConsumerState<PendingSalesReportScreen> createState() =>
      _PendingSalesReportScreenState();
}

enum _DatePreset { allTime, thisMonth, last30Days, custom }

class _PendingSalesReportScreenState
    extends ConsumerState<PendingSalesReportScreen> {
  _DatePreset _preset = _DatePreset.allTime;
  BusinessDate? _fromDate;
  BusinessDate? _toDate;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  DealPaymentStatus? _supplierPaymentStatusFilter;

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
    List<PendingSaleReportItem> items,
    PendingSaleReportSummary summary,
  ) {
    final service = ref.read(pendingSaleReportServiceProvider);
    final csv = service.generateCsvReport(items: items, summary: summary);

    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported ${items.length} pending sale records to CSV (copied to clipboard). ',
        ),
        backgroundColor: ErpColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _exportPdf(
    List<PendingSaleReportItem> items,
    PendingSaleReportSummary summary,
    PendingSaleReportFilter filter,
  ) async {
    final service = ref.read(pendingSaleReportServiceProvider);
    final profile = await ref.read(dealerProfileServiceProvider).getProfile();

    final pdfBytes = await service.generatePdfReport(
      items: items,
      summary: summary,
      profile: profile,
      filter: filter,
    );

    await Printing.layoutPdf(
      onLayout: (_) async => pdfBytes,
      name:
          'Coal_Pending_Sale_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = PendingSaleReportFilter(
      fromDate: _fromDate,
      toDate: _toDate,
      supplierPaymentStatus: _supplierPaymentStatusFilter,
      searchQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
    );

    final reportAsync = ref.watch(pendingSaleReportStreamProvider(filter));

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        title: const Text('Coal Pending-Sale Report'),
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
                      'Pending purchases are filtered by purchase date. '
                      'Represents unsold virtual inventory awaiting sale finalization. '
                      'Strictly NO customer, sale rate, revenue, or profit invention. '
                      'Total inventory valuation reflects purchase cost plus capitalized direct landed costs.',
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
                    'Error loading pending sales report: $err',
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
        _supplierPaymentStatusFilter != null ||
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

                // Supplier Payment Status Dropdown
                DropdownButton<DealPaymentStatus?>(
                  value: _supplierPaymentStatusFilter,
                  hint: const Text(
                    'All Settlements',
                    style: TextStyle(fontSize: 13, color: ErpColors.navy),
                  ),
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem<DealPaymentStatus?>(
                      value: null,
                      child: Text(
                        'All Settlements',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                    ),
                    DropdownMenuItem<DealPaymentStatus?>(
                      value: DealPaymentStatus.paid,
                      child: Text(
                        'Supplier Paid',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                    ),
                    DropdownMenuItem<DealPaymentStatus?>(
                      value: DealPaymentStatus.partial,
                      child: Text(
                        'Supplier Partial',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                    ),
                    DropdownMenuItem<DealPaymentStatus?>(
                      value: DealPaymentStatus.unpaid,
                      child: Text(
                        'Supplier Unpaid',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _supplierPaymentStatusFilter = val;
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
                        _supplierPaymentStatusFilter = null;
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
                hintText:
                    'Search by Deal #, Supplier, Mine, Truck Plate, Driver...',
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

  Widget _buildSummaryCards(PendingSaleReportSummary summary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 36) / 4;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _KpiSummaryCard(
              title: 'UNSOLD LOADS',
              value: '${summary.totalPendingDealsCount} Loads',
              subtitle: 'Virtual Inventory',
              icon: LucideIcons.layers,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _KpiSummaryCard(
              title: 'UNSOLD COAL WEIGHT',
              value: '${summary.totalUnsoldWeight.inMt.toStringAsFixed(2)} MT',
              subtitle: 'Avg Rate: ${summary.averagePurchaseRate.format()}',
              icon: LucideIcons.scale,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _KpiSummaryCard(
              title: 'TOTAL INVENTORY BASIS',
              value: summary.totalInventoryCostBasis.format(),
              subtitle:
                  'Purchase: ${summary.totalPurchaseCost.format()} + Direct: ${summary.totalDirectExpenses.format()}',
              icon: LucideIcons.receipt,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _KpiSummaryCard(
              title: 'SUPPLIER PAYABLES',
              value: summary.totalSupplierRemainingPayable.format(),
              subtitle:
                  'Paid: ${summary.totalSupplierPaid.format()} (${summary.paidCount}P / ${summary.unpaidCount}U)',
              icon: LucideIcons.wallet,
              width: cardWidth.clamp(200.0, 320.0),
            ),
          ],
        );
      },
    );
  }

  Widget _buildItemsSection(
    List<PendingSaleReportItem> items,
    PendingSaleReportSummary summary,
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
            const Icon(
              LucideIcons.packageCheck,
              size: 40,
              color: ErpColors.muted,
            ),
            const SizedBox(height: 12),
            const Text(
              'No pending sales found matching current criteria.',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ErpColors.slate,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'All committed coal purchases have been finalized into sales.',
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
                  _supplierPaymentStatusFilter = null;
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
              'Unsold Virtual Inventory (${items.length} loads)',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: ErpColors.charcoal,
              ),
            ),
            Text(
              'Supplier Settlement: ${summary.paidCount} Paid | ${summary.partialCount} Partial | ${summary.unpaidCount} Unpaid',
              style: const TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MediaQuery.sizeOf(context).width >= 900
            ? ErpDataGrid(
                columns: [
                  'Purchase date',
                  'Deal ID',
                  'Supplier',
                  'Truck',
                  'Purchased weight',
                  'Purchase amount',
                  'Supplier settlement',
                  'Actions',
                ],
                numericColumns: {4, 5},
                rows: [
                  for (final item in items)
                    [
                      Text(item.purchaseDate.formatIso()),
                      Text(item.dealNumber),
                      Text(item.supplierName),
                      Text(item.truckPlate ?? '—'),
                      Text(item.loadingWeight.format()),
                      Text(item.purchaseCost.formatPkr()),
                      Text(
                        'Supplier ${item.supplierPaymentStatus.name[0].toUpperCase()}${item.supplierPaymentStatus.name.substring(1)}',
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ErpWorkspaceRoute(
                              child: FinalizeSaleScreen(dealId: item.dealId),
                            ),
                          ),
                        ),
                        child: const Text('Complete Sale'),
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
                  return _PendingSaleReportCard(item: items[index]);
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

class _PendingSaleReportCard extends StatelessWidget {
  const _PendingSaleReportCard({required this.item});

  final PendingSaleReportItem item;

  @override
  Widget build(BuildContext context) {
    Color statusColor;
    String statusLabel;
    switch (item.supplierPaymentStatus) {
      case DealPaymentStatus.paid:
        statusColor = ErpColors.success;
        statusLabel = 'Supplier Paid';
        break;
      case DealPaymentStatus.partial:
        statusColor = ErpColors.amberDark;
        statusLabel = 'Supplier Partial';
        break;
      case DealPaymentStatus.unpaid:
        statusColor = ErpColors.muted;
        statusLabel = 'Supplier Unpaid';
        break;
    }

    final holdingDays = item.holdingDays;
    final holdingBadgeColor = holdingDays > 14
        ? ErpColors.error
        : holdingDays > 7
        ? ErpColors.amberDark
        : ErpColors.navy;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return ExpandableDataCard(
            key: ValueKey('pending_sale_report_card_${item.dealId.value}'),
            leadingIcon: LucideIcons.package,
            title: item.dealNumber,
            subtitle: item.purchaseDate.formatIso(),
            primaryAmount: item.totalInventoryCostBasis.format(),
            statusBadge: CardStatusBadge(
              label: '$holdingDays days in inventory',
              color: holdingBadgeColor,
              backgroundColor: holdingBadgeColor.withValues(alpha: 0.1),
            ),
            summaryItems: [
              CardSummaryItem(label: 'Supplier', value: item.supplierName),
              CardSummaryItem(
                label: 'Weight',
                value: '${item.loadingWeight.inMt.toStringAsFixed(3)} MT',
              ),
              CardSummaryItem(label: 'Payment', value: statusLabel),
            ],
            detailFields: [
              CardDetailField(label: 'Deal Number', value: item.dealNumber),
              CardDetailField(
                label: 'Purchase Date',
                value: item.purchaseDate.formatIso(),
              ),
              const CardDetailField(
                label: 'Inventory Status',
                value: 'Unsold Virtual Inventory (Pending Sale)',
              ),
              CardDetailField(
                label: 'Holding Time',
                value: '$holdingDays days in inventory',
                valueColor: holdingBadgeColor,
              ),
              CardDetailField(label: 'Supplier', value: item.supplierName),
              if (item.mineName != null)
                CardDetailField(label: 'Mine', value: item.mineName!),
              if (item.truckPlate != null)
                CardDetailField(label: 'Truck Plate', value: item.truckPlate!),
              if (item.driverName != null)
                CardDetailField(
                  label: 'Driver',
                  value:
                      '${item.driverName!}${item.driverPhone != null ? ' (${item.driverPhone})' : ''}',
                ),
              CardDetailField(
                label: 'Unsold Weight',
                value: '${item.loadingWeight.inMt.toStringAsFixed(3)} MT',
              ),
              CardDetailField(
                label: 'Purchase Rate',
                value: item.purchaseRate.format(),
              ),
              CardDetailField(
                label: 'Raw Purchase Cost',
                value: item.purchaseCost.format(),
              ),
              CardDetailField(
                label: 'Direct Landed Expenses',
                value: item.directExpenses.format(),
              ),
              CardDetailField(
                label: 'Total Inventory Valuation',
                value: item.totalInventoryCostBasis.format(),
                isEmphasized: true,
              ),
              CardDetailField(
                label: 'Supplier Payment Status',
                value: statusLabel,
                valueColor: statusColor,
              ),
              CardDetailField(
                label: 'Paid to Supplier',
                value: item.supplierPaidAmount.format(),
              ),
              CardDetailField(
                label: 'Remaining Payable',
                value: item.supplierRemainingPayable.format(),
                valueColor: item.supplierRemainingPayable.isZero
                    ? null
                    : ErpColors.error,
              ),
            ],
            actions: [
              OutlinedButton.icon(
                key: ValueKey('view_pending_sale_deal_${item.dealId.value}'),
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
              ElevatedButton.icon(
                key: ValueKey('complete_sale_${item.dealId.value}'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ErpColors.navy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                icon: const Icon(LucideIcons.arrowRight, size: 14),
                label: const Text('Complete Sale'),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ErpWorkspaceRoute(
                        child: FinalizeSaleScreen(dealId: item.dealId),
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
                // Top Header: Deal #, Purchase Date, Holding Days Badge, Supplier Status Badge, Complete Sale CTA
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ErpResponsiveRow(
                      mainAxisSize: MainAxisSize.min,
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
                          'Purchased: ${item.purchaseDate.formatIso()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                        if (item.mineName != null) ...[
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
                              'Mine: ${item.mineName}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: ErpColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Holding Days Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: holdingBadgeColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: holdingBadgeColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            '$holdingDays days in inventory',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: holdingBadgeColor,
                            ),
                          ),
                        ),

                        // Supplier Settlement Badge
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

                        // CT-070 Acceptance CTA: "completion CTA routes to linked sale"
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ErpColors.navy,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            elevation: 0,
                          ),
                          icon: const Icon(LucideIcons.arrowRight, size: 14),
                          label: const Text(
                            'Complete Sale',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ErpWorkspaceRoute(
                                  child: FinalizeSaleScreen(
                                    dealId: item.dealId,
                                  ),
                                ),
                              ),
                            );
                          },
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
                                LucideIcons.factory,
                                size: 14,
                                color: ErpColors.navy,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Supplier: ${item.supplierName}',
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
                            'Status: Unsold Virtual Inventory (Pending Sale)',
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
                            'Unsold Weight: ${item.loadingWeight.inMt.toStringAsFixed(3)} MT',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          Text(
                            'Purchase Rate: ${item.purchaseRate.format()}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: ErpColors.muted,
                            ),
                          ),
                          Text(
                            'Raw Purchase Cost: ${item.purchaseCost.format()}',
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
                            'Total Inventory Valuation: ${item.totalInventoryCostBasis.format()}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: ErpColors.navy,
                            ),
                          ),
                          Text(
                            'Direct Landed Costs: ${item.directExpenses.format()}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: ErpColors.muted,
                            ),
                            textAlign: TextAlign.end,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Paid: ${item.supplierPaidAmount.format()} | Payable: ${item.supplierRemainingPayable.format()}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: item.supplierRemainingPayable.isZero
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
