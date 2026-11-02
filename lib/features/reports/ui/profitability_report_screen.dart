import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/shell/erp_workspace_route.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/types/business_date.dart';
import '../../deals/ui/deal_detail_screen.dart';
import '../../settings/providers/settings_providers.dart';
import '../providers/profitability_report_providers.dart';

/// Screen 25: Deal Profitability & Business Income Statement (/reports/profitability).
///
/// Invariants (CT-059 / DL-06 / FN-05 / Hard Business Rules):
/// - Net Operating Profit = Revenue - COGS - General Overhead - Recognized Shortage Loss.
/// - Unsold coal remains virtual inventory; COGS recognized only when sale is finalized (DL-06).
/// - Prior month purchase cost is recognized in COGS only with the later sale.
/// - General overhead expenses are recognized in the period incurred.
/// - Owner Drawings are direct equity distributions, strictly excluded from operating expenses and net profit.
/// - Pending sales strictly omit revenue and net profit (no fabricated numbers).
/// - Pure read-only presentation with zero financial side effects.
class ProfitabilityReportScreen extends ConsumerStatefulWidget {
  const ProfitabilityReportScreen({super.key});

  /// Shows the profitability report modally.
  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            ErpWorkspaceRoute(child: const ProfitabilityReportScreen()),
      ),
    );
  }

  @override
  ConsumerState<ProfitabilityReportScreen> createState() =>
      _ProfitabilityReportScreenState();
}

enum _DatePreset { allTime, thisMonth, last30Days, custom }

enum _ReportViewMode { incomeStatement, dealLedger }

class _ProfitabilityReportScreenState
    extends ConsumerState<ProfitabilityReportScreen> {
  _DatePreset _preset = _DatePreset.allTime;
  _ReportViewMode _viewMode = _ReportViewMode.incomeStatement;
  BusinessDate? _fromDate;
  BusinessDate? _toDate;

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
    BusinessProfitAndLossProjection pnl,
    List<DealProfitabilityProjection> deals,
  ) {
    final service = ref.read(profitabilityReportServiceProvider);
    final csv = service.generateCsvReport(pnl: pnl, deals: deals);

    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported Income Statement & ${deals.length} deals to CSV (copied to clipboard). ',
        ),
        backgroundColor: ErpColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _exportPdf(
    BusinessProfitAndLossProjection pnl,
    List<DealProfitabilityProjection> deals,
    PeriodDateFilter filter,
  ) async {
    final service = ref.read(profitabilityReportServiceProvider);
    final profile = await ref.read(dealerProfileServiceProvider).getProfile();

    final pdfBytes = await service.generatePdfReport(
      pnl: pnl,
      deals: deals,
      profile: profile,
      filter: filter,
    );

    await Printing.layoutPdf(
      onLayout: (_) async => pdfBytes,
      name:
          'Deal_Profitability_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = PeriodDateFilter(fromDate: _fromDate, toDate: _toDate);
    final pnlAsync = ref.watch(businessProfitAndLossStreamProvider(filter));
    final dealsAsync = ref.watch(dealsProfitabilityStreamProvider(filter));

    final pnlData = pnlAsync.asData?.value;
    final dealsData = dealsAsync.asData?.value;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        Widget buildMainContent(bool desktop) =>
            _viewMode == _ReportViewMode.incomeStatement
            ? pnlAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                  child: Text(
                    'Error: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
                data: (pnl) =>
                    _buildIncomeStatementView(pnl, isDesktop: desktop),
              )
            : dealsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                  child: Text(
                    'Error: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
                data: (deals) =>
                    _buildDealLedgerView(deals, isDesktop: desktop),
              );

        final footer = Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Profit reflects finalized sales and their recognized costs. Personal withdrawals are shown separately.',
                style: TextStyle(fontSize: 11, color: ErpColors.muted),
              ),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Close'),
            ),
          ],
        );

        if (isDesktop) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, pnlData, dealsData, filter),
                const SizedBox(height: 16),
                _buildControlToolbar(),
                const SizedBox(height: 16),
                pnlAsync.when(
                  loading: () => const Center(child: LinearProgressIndicator()),
                  error: (err, _) => Text(
                    'Error loading P&L: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                  data: (pnl) => _buildExecutiveSummaryCards(pnl),
                ),
                const SizedBox(height: 16),
                Expanded(child: buildMainContent(true)),
                const SizedBox(height: 16),
                footer,
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, pnlData, dealsData, filter),
              const SizedBox(height: 16),
              _buildControlToolbar(),
              const SizedBox(height: 16),
              pnlAsync.when(
                loading: () => const Center(child: LinearProgressIndicator()),
                error: (err, _) => Text(
                  'Error loading P&L: $err',
                  style: const TextStyle(color: ErpColors.error),
                ),
                data: (pnl) => _buildExecutiveSummaryCards(pnl),
              ),
              const SizedBox(height: 16),
              buildMainContent(false),
              const SizedBox(height: 16),
              footer,
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    BusinessProfitAndLossProjection? pnl,
    List<DealProfitabilityProjection>? deals,
    PeriodDateFilter filter,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(LucideIcons.chartColumn, size: 28, color: ErpColors.navy),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Deal Profitability & Period Income Statement',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.charcoal,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Realized coal revenue, landed COGS, operating overhead, and virtual inventory position.',
                style: TextStyle(fontSize: 13, color: ErpColors.slate),
              ),
            ],
          ),
        ),
        if (pnl != null) ...[
          IconButton(
            icon: const Icon(
              LucideIcons.fileSpreadsheet,
              size: 20,
              color: ErpColors.navy,
            ),
            tooltip: 'Export CSV (Pure Read)',
            onPressed: () => _exportCsv(pnl, deals ?? const []),
          ),
          IconButton(
            icon: const Icon(
              LucideIcons.printer,
              size: 20,
              color: ErpColors.navy,
            ),
            tooltip: 'Print / Export PDF (Pure Read)',
            onPressed: () => _exportPdf(pnl, deals ?? const [], filter),
          ),
          const SizedBox(width: 8),
        ],
        IconButton(
          icon: const Icon(LucideIcons.x, size: 20),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  Widget _buildControlToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: ErpColors.canvas,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: ErpColors.border),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        runSpacing: 8,
        children: [
          // Date Presets
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Period:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ErpColors.slate,
                ),
              ),
              _buildFilterChip('All Time', _DatePreset.allTime),
              _buildFilterChip('This Month', _DatePreset.thisMonth),
              _buildFilterChip('Last 30 Days', _DatePreset.last30Days),
              _buildFilterChip(
                'Custom Range',
                _DatePreset.custom,
                onTap: _pickCustomDateRange,
              ),
            ],
          ),

          // View Selector
          SegmentedButton<_ReportViewMode>(
            segments: const [
              ButtonSegment(
                value: _ReportViewMode.incomeStatement,
                label: Text('Income Statement', style: TextStyle(fontSize: 12)),
                icon: Icon(LucideIcons.receiptText, size: 14),
              ),
              ButtonSegment(
                value: _ReportViewMode.dealLedger,
                label: Text(
                  'Deal Profitability Ledger',
                  style: TextStyle(fontSize: 12),
                ),
                icon: Icon(LucideIcons.table, size: 14),
              ),
            ],
            selected: {_viewMode},
            onSelectionChanged: (selected) {
              setState(() => _viewMode = selected.first);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    String label,
    _DatePreset preset, {
    VoidCallback? onTap,
  }) {
    final isSelected = _preset == preset;
    return InkWell(
      onTap: onTap ?? () => _applyPreset(preset),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? ErpColors.navy : Colors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isSelected ? ErpColors.navy : ErpColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : ErpColors.charcoal,
          ),
        ),
      ),
    );
  }

  Widget _buildExecutiveSummaryCards(BusinessProfitAndLossProjection pnl) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return Row(
            children: [
              Expanded(
                child: _SummaryBox(
                  title: 'Realized Revenue',
                  value: pnl.totalRevenue.formatPkr(),
                  subtitle: '${pnl.finalizedDealsCount} Finalized Deals',
                  color: ErpColors.navy,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryBox(
                  title: 'Landed COGS',
                  value: pnl.totalCogs.formatPkr(),
                  subtitle: 'Coal Cost + Direct Expenses',
                  color: ErpColors.slate,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryBox(
                  title: 'Gross Profit',
                  value: pnl.grossProfit.formatPkr(),
                  subtitle:
                      'Gross Margin: ${pnl.grossMarginPercent.toStringAsFixed(1)}%',
                  color: pnl.grossProfit.isNegative
                      ? ErpColors.error
                      : ErpColors.success,
                  isHighlight: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryBox(
                  title: 'Operating Overhead',
                  value: pnl.generalOperatingExpenses.formatPkr(),
                  subtitle: 'Rent, Office & Utilities',
                  color: ErpColors.error,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryBox(
                  title: 'Net Operating Profit',
                  value: pnl.netOperatingProfit.formatPkr(),
                  subtitle:
                      'Net Margin: ${pnl.netMarginPercent.toStringAsFixed(1)}%',
                  color: pnl.netOperatingProfit.isNegative
                      ? ErpColors.error
                      : ErpColors.navy,
                  isHighlight: true,
                ),
              ),
            ],
          );
        }

        final cardWidth = constraints.maxWidth < 600
            ? (constraints.maxWidth - 8) / 2
            : (constraints.maxWidth - 16) / 3;

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SizedBox(
              width: cardWidth,
              child: _SummaryBox(
                title: 'Realized Revenue',
                value: pnl.totalRevenue.formatPkr(),
                subtitle: '${pnl.finalizedDealsCount} Finalized Deals',
                color: ErpColors.navy,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _SummaryBox(
                title: 'Landed COGS',
                value: pnl.totalCogs.formatPkr(),
                subtitle: 'Coal Cost + Direct Expenses',
                color: ErpColors.slate,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _SummaryBox(
                title: 'Gross Profit',
                value: pnl.grossProfit.formatPkr(),
                subtitle:
                    'Gross Margin: ${pnl.grossMarginPercent.toStringAsFixed(1)}%',
                color: pnl.grossProfit.isNegative
                    ? ErpColors.error
                    : ErpColors.success,
                isHighlight: true,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _SummaryBox(
                title: 'Operating Overhead',
                value: pnl.generalOperatingExpenses.formatPkr(),
                subtitle: 'Rent, Office & Utilities',
                color: ErpColors.error,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _SummaryBox(
                title: 'Net Operating Profit',
                value: pnl.netOperatingProfit.formatPkr(),
                subtitle:
                    'Net Margin: ${pnl.netMarginPercent.toStringAsFixed(1)}%',
                color: pnl.netOperatingProfit.isNegative
                    ? ErpColors.error
                    : ErpColors.navy,
                isHighlight: true,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildIncomeStatementView(
    BusinessProfitAndLossProjection pnl, {
    bool isDesktop = true,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: ErpColors.border),
      ),
      child: ListView(
        shrinkWrap: !isDesktop,
        physics: isDesktop ? null : const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          _buildScheduleSection(
            title: '1. Operating Sales Revenue',
            children: [
              _buildScheduleRow(
                'Coal Sales Revenue (Realized on finalized sales)',
                pnl.totalRevenue.formatPkr(),
                isBold: false,
              ),
              const Divider(height: 16),
              _buildScheduleRow(
                'Gross Operating Revenue',
                pnl.totalRevenue.formatPkr(),
                isBold: true,
                color: ErpColors.navy,
              ),
            ],
          ),
          const SizedBox(height: 20),

          _buildScheduleSection(
            title: '2. Cost of Goods Sold (Landed Attributable Basis)',
            children: [
              _buildScheduleRow(
                'Coal Purchase Cost (Released from virtual inventory upon sale)',
                pnl.coalPurchaseCogs.formatPkr(),
              ),
              _buildScheduleRow(
                'Capitalized Direct Landed Costs (Freight, Loading, Weighbridge)',
                pnl.directExpensesCogs.formatPkr(),
              ),
              const Divider(height: 16),
              _buildScheduleRow(
                'Total Cost of Goods Sold (COGS)',
                pnl.totalCogs.formatPkr(),
                isBold: true,
                color: ErpColors.slate,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Gross Profit Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: pnl.grossProfit.isNegative
                  ? ErpColors.error.withValues(alpha: 0.1)
                  : ErpColors.success.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: _buildScheduleRow(
              'GROSS PROFIT (${pnl.grossMarginPercent.toStringAsFixed(1)}% Gross Margin)',
              pnl.grossProfit.formatPkr(),
              isBold: true,
              color: pnl.grossProfit.isNegative
                  ? ErpColors.error
                  : ErpColors.success,
            ),
          ),
          const SizedBox(height: 20),

          _buildScheduleSection(
            title: '3. General Operating Overhead Expenses',
            children: [
              _buildScheduleRow(
                'Office Rent, Utilities, Staff Salaries & Refreshments',
                pnl.generalOperatingExpenses.formatPkr(),
              ),
              if (pnl.recognizedShortageLoss.isPositive)
                _buildScheduleRow(
                  'Recognized Physical Shortage Loss',
                  pnl.recognizedShortageLoss.formatPkr(),
                ),
              const Divider(height: 16),
              _buildScheduleRow(
                'Total Operating Expenses',
                pnl.generalOperatingExpenses.formatPkr(),
                isBold: true,
                color: ErpColors.charcoal,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Net Operating Profit Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: pnl.netOperatingProfit.isNegative
                  ? ErpColors.error.withValues(alpha: 0.12)
                  : ErpColors.navy.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: pnl.netOperatingProfit.isNegative
                    ? ErpColors.error
                    : ErpColors.navy,
                width: 1.5,
              ),
            ),
            child: _buildScheduleRow(
              'NET OPERATING PROFIT (${pnl.netMarginPercent.toStringAsFixed(1)}% Operating Margin)',
              pnl.netOperatingProfit.formatPkr(),
              isBold: true,
              fontSize: 16,
              color: pnl.netOperatingProfit.isNegative
                  ? ErpColors.error
                  : ErpColors.navy,
            ),
          ),
          const SizedBox(height: 24),

          _buildScheduleSection(
            title: '4. Balance Sheet & Equity Information (Strictly Excluded from Operating Profit)',
            children: [
              _buildScheduleRow(
                'Owner Personal Drawings (Direct Equity Distribution)',
                pnl.ownerDrawings.formatPkr(),
                subtitle: 'Reduces cash and equity; never treated as operating overhead (AGENTS.md rule)',
              ),
              _buildScheduleRow(
                'Active Unsold Virtual Inventory Cost Basis (${pnl.pendingDealsCount} Pending Deals)',
                pnl.unsoldInventoryCostBasis.formatPkr(),
                subtitle: 'Retained as virtual inventory asset; excluded from COGS until sale is finalized',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleSection({
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: ErpColors.charcoal,
          ),
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    );
  }

  Widget _buildScheduleRow(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 13,
    Color? color,
    String? subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
                    color: color ?? ErpColors.charcoal,
                  ),
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
                  color: color ?? ErpColors.charcoal,
                ),
              ),
            ],
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: ErpColors.muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDealLedgerView(
    List<DealProfitabilityProjection> deals, {
    bool isDesktop = true,
  }) {
    if (deals.isEmpty) {
      return const Center(
        child: Text('No deals found for the selected period.'),
      );
    }

    if (isDesktop) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(ErpRadii.control),
          border: Border.all(color: ErpColors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 960),
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                    ErpColors.surfaceLow,
                  ),
                  horizontalMargin: 16,
                  columnSpacing: 18,
                  columns: const [
                    DataColumn(
                      label: Text(
                        'Deal #',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Status',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Purchase Date',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Sale Date',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Purchased MT',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text(
                        'Sold MT',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text(
                        'Landed COGS',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text(
                        'Sales Revenue',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text(
                        'Gross Profit',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text(
                        'Margin %',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      numeric: true,
                    ),
                  ],
                  rows: deals.map((d) {
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            d.dealNumber,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: d.isFinalized
                                  ? ErpColors.success.withValues(alpha: 0.12)
                                  : ErpColors.amber.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              d.isFinalized ? 'Completed' : 'Pending Sale',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: d.isFinalized
                                    ? ErpColors.success
                                    : ErpColors.amberDark,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            d.purchaseDate?.formatIso() ?? '—',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        DataCell(
                          Text(
                            d.saleDate?.formatIso() ?? '—',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        DataCell(
                          Text(
                            d.purchasedWeight.formatMt(),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            d.soldWeight?.formatMt() ?? '—',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        DataCell(
                          Text(
                            d.totalLandedCogs.formatPkr(),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            d.revenue != null
                                ? d.revenue!.formatPkr()
                                : 'Pending',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: d.revenue != null
                                  ? ErpColors.navy
                                  : ErpColors.muted,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            d.grossProfit != null
                                ? d.grossProfit!.formatPkr()
                                : 'Pending',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: d.grossProfit != null
                                  ? (d.grossProfit!.isNegative
                                        ? ErpColors.error
                                        : ErpColors.success)
                                  : ErpColors.muted,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            d.grossMarginPercent != null
                                ? '${d.grossMarginPercent!.toStringAsFixed(1)}%'
                                : '—',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: deals.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final d = deals[index];
        final grossProfitStr = d.grossProfit != null
            ? d.grossProfit!.formatPkr()
            : 'Pending';
        final grossColor = d.grossProfit != null
            ? (d.grossProfit!.isNegative ? ErpColors.error : ErpColors.success)
            : ErpColors.muted;

        return ExpandableDataCard(
          key: ValueKey('profitability_card_${d.dealId.value}'),
          leadingIcon: LucideIcons.trendingUp,
          title: d.dealNumber,
          subtitle: d.purchaseDate?.formatIso() ?? '—',
          primaryAmount: grossProfitStr,
          primaryAmountColor: grossColor,
          statusBadge: CardStatusBadge(
            label: d.isFinalized ? 'Completed' : 'Pending Sale',
            color: d.isFinalized ? ErpColors.success : ErpColors.amberDark,
            backgroundColor: d.isFinalized
                ? ErpColors.success.withValues(alpha: 0.12)
                : ErpColors.amber.withValues(alpha: 0.15),
          ),
          summaryItems: [
            CardSummaryItem(
              label: 'Revenue',
              value: d.revenue != null ? d.revenue!.formatPkr() : 'Pending',
            ),
            CardSummaryItem(
              label: 'COGS',
              value: d.totalLandedCogs.formatPkr(),
            ),
            if (d.grossMarginPercent != null)
              CardSummaryItem(
                label: 'Margin',
                value: '${d.grossMarginPercent!.toStringAsFixed(1)}%',
              ),
          ],
          detailFields: [
            CardDetailField(label: 'Deal #', value: d.dealNumber),
            CardDetailField(
              label: 'Status',
              value: d.isFinalized ? 'Completed' : 'Pending Sale',
            ),
            CardDetailField(
              label: 'Purchase Date',
              value: d.purchaseDate?.formatIso() ?? '—',
            ),
            CardDetailField(
              label: 'Sale Date',
              value: d.saleDate?.formatIso() ?? '—',
            ),
            CardDetailField(
              label: 'Purchased MT',
              value: d.purchasedWeight.formatMt(),
            ),
            CardDetailField(
              label: 'Sold MT',
              value: d.soldWeight?.formatMt() ?? '—',
            ),
            CardDetailField(
              label: 'Direct Purchase Cost',
              value: d.purchaseCost.formatPkr(),
            ),
            CardDetailField(
              label: 'Direct Landed Expenses',
              value: d.directExpenses.formatPkr(),
            ),
            CardDetailField(
              label: 'Landed COGS',
              value: d.totalLandedCogs.formatPkr(),
            ),
            CardDetailField(
              label: 'Sales Revenue',
              value: d.revenue != null ? d.revenue!.formatPkr() : 'Pending',
            ),
            CardDetailField(
              label: 'Gross Profit',
              value: grossProfitStr,
              valueColor: grossColor,
              isEmphasized: true,
            ),
            CardDetailField(
              label: 'Margin %',
              value: d.grossMarginPercent != null
                  ? '${d.grossMarginPercent!.toStringAsFixed(1)}%'
                  : '—',
            ),
            if (d.hasShortage)
              CardDetailField(
                label: 'Delivery Shortage',
                value: '${d.shortageMt.toStringAsFixed(3)} MT',
                valueColor: ErpColors.error,
              ),
          ],
          actions: [
            OutlinedButton.icon(
              key: ValueKey('view_deal_profitability_${d.dealId.value}'),
              icon: const Icon(LucideIcons.externalLink, size: 14),
              label: const Text('View Deal Details'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ErpWorkspaceRoute(
                      child: DealDetailScreen(dealId: d.dealId),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    this.isHighlight = false,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color color;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isHighlight ? color.withValues(alpha: 0.08) : Colors.white,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(
          color: isHighlight ? color.withValues(alpha: 0.4) : ErpColors.border,
          width: isHighlight ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: ErpColors.slate,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 10, color: ErpColors.muted),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
