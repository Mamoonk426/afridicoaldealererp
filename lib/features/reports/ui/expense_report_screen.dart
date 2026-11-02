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
import '../providers/expense_report_providers.dart';

/// Screen 37: Expense Report (/reports/expenses) (CT-074).
///
/// Invariants (CT-051 / CT-052 / CT-074 Acceptance, AGENTS.md):
/// - Direct itemized landed costs vs general operating overheads are strictly separated.
/// - Itemized expense lines and derived voucher aggregates are never double counted.
/// - Recognition date (`expenseDate`) filtering is strictly respected.
/// - Owner drawings reduce equity and liquid funds; strictly excluded from operating expenses.
/// - Pure read-only presentation with zero financial mutations or side effects.
class ExpenseReportScreen extends ConsumerStatefulWidget {
  const ExpenseReportScreen({super.key});

  /// Shows the expense report as a workspace page.
  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ErpWorkspaceRoute(child: const ExpenseReportScreen()),
      ),
    );
  }

  @override
  ConsumerState<ExpenseReportScreen> createState() =>
      _ExpenseReportScreenState();
}

class _ExpenseReportScreenState extends ConsumerState<ExpenseReportScreen> {
  String _datePreset = 'all'; // 'all', 'thisMonth', 'last30Days', 'custom'
  BusinessDate? _fromDate;
  BusinessDate? _toDate;
  String _typeFilter = 'all'; // 'all', 'direct', 'general'
  ExpenseCategory? _selectedCategory;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applyDatePreset(String preset) {
    final now = DateTime.now();
    setState(() {
      _datePreset = preset;
      if (preset == 'all') {
        _fromDate = null;
        _toDate = null;
      } else if (preset == 'thisMonth') {
        _fromDate = BusinessDate(now.year, now.month, 1);
        _toDate = BusinessDate(now.year, now.month, now.day);
      } else if (preset == 'last30Days') {
        final start = now.subtract(const Duration(days: 30));
        _fromDate = BusinessDate(start.year, start.month, start.day);
        _toDate = BusinessDate(now.year, now.month, now.day);
      }
    });
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: _fromDate != null && _toDate != null
          ? DateTimeRange(
              start: DateTime(
                _fromDate!.year,
                _fromDate!.month,
                _fromDate!.day,
              ),
              end: DateTime(_toDate!.year, _toDate!.month, _toDate!.day),
            )
          : DateTimeRange(
              start: DateTime(now.year, now.month, 1),
              end: DateTime(now.year, now.month, now.day),
            ),
    );

    if (picked != null) {
      setState(() {
        _datePreset = 'custom';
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

  void _exportCsv(List<ExpenseReportItem> items, ExpenseReportSummary summary) {
    final service = ref.read(expenseReportServiceProvider);
    final csv = service.generateCsvReport(items: items, summary: summary);

    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported ${items.length} itemized expenses to CSV (copied to clipboard). ',
        ),
        backgroundColor: ErpColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _exportPdf(
    List<ExpenseReportItem> items,
    ExpenseReportSummary summary,
  ) async {
    final service = ref.read(expenseReportServiceProvider);
    final profile = await ref.read(dealerProfileServiceProvider).getProfile();

    final pdfBytes = await service.generatePdfReport(
      items: items,
      summary: summary,
      profile: profile,
      fromDate: _fromDate,
      toDate: _toDate,
    );

    await Printing.layoutPdf(
      onLayout: (_) async => pdfBytes,
      name: 'Expense_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ExpenseReportFilter(
      fromDate: _fromDate,
      toDate: _toDate,
      typeFilter: _typeFilter,
      category: _selectedCategory,
      searchQuery: _searchController.text.trim().isEmpty
          ? null
          : _searchController.text.trim(),
    );

    final reportAsync = ref.watch(expenseReportStreamProvider(filter));

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        title: const Text('Expense Report'),
        backgroundColor: ErpColors.surface,
        elevation: 0,
        actions: [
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
                      'Direct costs remain in inventory until sale and are included in the cost of sold coal. '
                      'General operating overheads appear in the period income statement without deal attribution. '
                      'Derived aggregates never double count itemized costs. Owner personal drawings are strictly excluded from operating expenses.',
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

            // Main Report Body
            reportAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, st) => Center(
                child: Text(
                  'Error loading expenses: $err',
                  style: const TextStyle(color: ErpColors.error),
                ),
              ),
              data: (data) {
                final summary = data.summary;
                final items = data.items;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top KPI Cards
                    _buildSummaryKpiCards(summary),
                    const SizedBox(height: 16),

                    // Top Categories Breakdown
                    if (summary.categoryBreakdowns.isNotEmpty) ...[
                      _buildCategoryBreakdowns(summary.categoryBreakdowns),
                      const SizedBox(height: 16),
                    ],

                    // Itemized Details Table
                    _buildItemizedExpensesTable(items, summary),
                  ],
                );
              },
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Date Presets
                _buildDateChip('All Time', 'all'),
                _buildDateChip('This Month', 'thisMonth'),
                _buildDateChip('Last 30 Days', 'last30Days'),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _datePreset == 'custom'
                        ? ErpColors.navy
                        : ErpColors.charcoal,
                    side: BorderSide(
                      color: _datePreset == 'custom'
                          ? ErpColors.navy
                          : ErpColors.border,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(LucideIcons.calendar, size: 14),
                  label: Text(
                    _datePreset == 'custom' &&
                            _fromDate != null &&
                            _toDate != null
                        ? '${_fromDate!.formatIso()} to ${_toDate!.formatIso()}'
                        : 'Custom Range',
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: _pickCustomDateRange,
                ),
                const SizedBox(width: 8),

                // Category Dropdown
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: DropdownButton<ExpenseCategory?>(
                    value: _selectedCategory,
                    isExpanded: true,
                    isDense: true,
                    hint: const Text(
                      'All Categories',
                      style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      overflow: TextOverflow.ellipsis,
                    ),
                    underline: const SizedBox.shrink(),
                    items: [
                      const DropdownMenuItem<ExpenseCategory?>(
                        value: null,
                        child: Text(
                          'All Categories',
                          style: TextStyle(fontSize: 13, color: ErpColors.navy),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...ExpenseCategory.values.map(
                        (cat) => DropdownMenuItem<ExpenseCategory?>(
                          value: cat,
                          child: Text(
                            cat.displayName,
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) => setState(() => _selectedCategory = val),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Secondary Row: Type Filter Chips and Search Box
            ErpResponsiveRow(
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    _buildTypeFilterChip('All Expenses', 'all'),
                    _buildTypeFilterChip('Direct Landed (Deals)', 'direct'),
                    _buildTypeFilterChip('General Overhead', 'general'),
                  ],
                ),
                const Spacer(),
                SizedBox(
                  width: 240,
                  height: 36,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search memo / deal / category...',
                      hintStyle: const TextStyle(fontSize: 12),
                      prefixIcon: const Icon(LucideIcons.search, size: 14),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(LucideIcons.x, size: 14),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: const BorderSide(color: ErpColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: const BorderSide(color: ErpColors.border),
                      ),
                    ),
                    onSubmitted: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateChip(String label, String preset) {
    final isSelected = _datePreset == preset;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: isSelected ? Colors.white : ErpColors.charcoal,
        ),
      ),
      selected: isSelected,
      selectedColor: ErpColors.navy,
      backgroundColor: ErpColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: isSelected ? ErpColors.navy : ErpColors.border),
      ),
      onSelected: (_) => _applyDatePreset(preset),
    );
  }

  Widget _buildTypeFilterChip(String label, String value) {
    final isSelected = _typeFilter == value;
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: isSelected ? Colors.white : ErpColors.charcoal,
        ),
      ),
      selected: isSelected,
      selectedColor: ErpColors.navy,
      backgroundColor: ErpColors.surface,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: isSelected ? ErpColors.navy : ErpColors.border),
      ),
      onSelected: (_) => setState(() => _typeFilter = value),
    );
  }

  Widget _buildSummaryKpiCards(ExpenseReportSummary summary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 36) / 4;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildKpiCard(
              title: 'TOTAL OPERATIONAL EXPENSES',
              value: summary.totalExpenses.format(),
              subtitle:
                  '${summary.totalLineCount} items across ${summary.totalVouchersCount} vouchers',
              icon: LucideIcons.receipt,
              accentColor: ErpColors.navy,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _buildKpiCard(
              title: 'DIRECT LANDED COSTS',
              value: summary.totalDirectExpenses.format(),
              subtitle:
                  '${summary.directExpensesRatio.toStringAsFixed(1)}% of total (Freight & Handling)',
              icon: LucideIcons.truck,
              accentColor: ErpColors.slate,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _buildKpiCard(
              title: 'GENERAL OVERHEAD',
              value: summary.totalGeneralExpenses.format(),
              subtitle:
                  '${summary.generalExpensesRatio.toStringAsFixed(1)}% of total (Rent, utilities, etc.)',
              icon: LucideIcons.building,
              accentColor: ErpColors.navy,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _buildKpiCard(
              title: 'EXCLUDED OWNER DRAWINGS',
              value: summary.ownerDrawingsExcludedTotal.format(),
              subtitle: 'Audit: Excluded from operating overhead',
              icon: LucideIcons.logOut,
              accentColor: Colors.orange.shade800,
              width: cardWidth.clamp(200.0, 320.0),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCategoryBreakdowns(List<ExpenseCategoryBreakdown> breakdowns) {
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
            const Text(
              'Category Distribution & Allocation',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: ErpColors.charcoal,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: breakdowns.map((b) {
                final isDirect = b.isDirect;
                return Container(
                  width: 220,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDirect
                        ? ErpColors.navy.withValues(alpha: 0.03)
                        : ErpColors.slate.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ErpColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ErpResponsiveRow(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              b.categoryDisplayName,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${b.percentageOfTotal.toStringAsFixed(1)}%',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: ErpColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        b.totalAmount.format(),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: isDirect ? ErpColors.navy : ErpColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${b.itemCount} items • ${isDirect ? "Direct Deal Cost" : "General Overhead"}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: ErpColors.muted,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemizedExpensesTable(
    List<ExpenseReportItem> items,
    ExpenseReportSummary summary,
  ) {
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
            ErpResponsiveRow(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Itemized Expenses (${items.length} records)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: ErpColors.charcoal,
                  ),
                ),
                ErpResponsiveRow(
                  children: [
                    IconButton(
                      icon: const Icon(LucideIcons.fileSpreadsheet),
                      tooltip: 'Export CSV (Pure Read)',
                      onPressed: () => _exportCsv(items, summary),
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.printer),
                      tooltip: 'Print / Export PDF (Pure Read)',
                      onPressed: () => _exportPdf(items, summary),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 900) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 920),
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(
                          ErpColors.surface,
                        ),
                        horizontalMargin: 12,
                        columnSpacing: 16,
                        columns: const [
                          DataColumn(
                            label: Text(
                              'Date',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Classification',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Category',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Deal #',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Description / Notes',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Paying Account',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Amount (PKR)',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            numeric: true,
                          ),
                        ],
                        rows: items.map((item) {
                          final descNotes = [
                            item.voucherDescription,
                            item.notes,
                          ].where((s) => s != null && s.isNotEmpty).join(' • ');

                          return DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  item.expenseDate.formatIso(),
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                              DataCell(
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.isDirect
                                        ? ErpColors.navy.withValues(alpha: 0.1)
                                        : ErpColors.slate.withValues(
                                            alpha: 0.1,
                                          ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    item.isDirect
                                        ? 'Direct (Deal)'
                                        : 'General (Overhead)',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: item.isDirect
                                          ? ErpColors.navy
                                          : ErpColors.slate,
                                    ),
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  item.categoryDisplayName,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  item.dealNumber ?? '—',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: item.dealNumber != null
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: item.dealNumber != null
                                        ? ErpColors.navy
                                        : ErpColors.muted,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  descNotes.isNotEmpty ? descNotes : '—',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  item.payingAccountLabel,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                              DataCell(
                                Text(
                                  item.amount.format(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: ErpColors.charcoal,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final descNotes = [
                      item.voucherDescription,
                      item.notes,
                    ].where((s) => s != null && s.isNotEmpty).join(' • ');

                    return ExpandableDataCard(
                      key: ValueKey('expense_card_${item.lineId}'),
                      leadingWidget: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: item.isDirect
                              ? ErpColors.navy.withValues(alpha: 0.1)
                              : ErpColors.slate.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          item.isDirect
                              ? LucideIcons.truck
                              : LucideIcons.building2,
                          size: 16,
                          color: item.isDirect
                              ? ErpColors.navy
                              : ErpColors.slate,
                        ),
                      ),
                      title: item.categoryDisplayName,
                      subtitle: item.expenseDate.formatIso(),
                      primaryAmount: item.amount.format(),
                      statusBadge: CardStatusBadge(
                        label: item.isDirect
                            ? 'Direct (Deal)'
                            : 'General (Overhead)',
                        color: item.isDirect ? ErpColors.navy : ErpColors.slate,
                        backgroundColor: item.isDirect
                            ? ErpColors.navy.withValues(alpha: 0.1)
                            : ErpColors.slate.withValues(alpha: 0.1),
                      ),
                      summaryItems: [
                        if (item.dealNumber != null)
                          CardSummaryItem(
                            label: 'Deal',
                            value: item.dealNumber!,
                          ),
                        CardSummaryItem(
                          label: 'Account',
                          value: item.payingAccountLabel,
                        ),
                      ],
                      detailFields: [
                        CardDetailField(
                          label: 'Expense Date',
                          value: item.expenseDate.formatIso(),
                        ),
                        CardDetailField(
                          label: 'Classification',
                          value: item.isDirect
                              ? 'Direct (Deal Landed Cost)'
                              : 'General (Operating Overhead)',
                        ),
                        CardDetailField(
                          label: 'Category',
                          value: item.categoryDisplayName,
                        ),
                        if (item.dealNumber != null)
                          CardDetailField(
                            label: 'Deal Number',
                            value: item.dealNumber!,
                          ),
                        CardDetailField(
                          label: 'Paying Account',
                          value: item.payingAccountLabel,
                        ),
                        CardDetailField(
                          label: 'Amount (PKR)',
                          value: item.amount.format(),
                        ),
                        if (descNotes.isNotEmpty)
                          CardDetailField(
                            label: 'Description / Notes',
                            value: descNotes,
                          ),
                        if (item.isCapitalizedInventory)
                          const CardDetailField(
                            label: 'Accounting Status',
                            value: 'Capitalized into Virtual Inventory',
                          )
                        else if (item.isRecognizedCogs)
                          const CardDetailField(
                            label: 'Accounting Status',
                            value: 'Recognized in COGS',
                          )
                        else if (item.isOperatingOverhead)
                          const CardDetailField(
                            label: 'Accounting Status',
                            value: 'Operating Overhead (Current Period)',
                          ),
                      ],
                      actions: [
                        if (item.dealId != null)
                          OutlinedButton.icon(
                            key: ValueKey('view_deal_${item.lineId}'),
                            icon: const Icon(
                              LucideIcons.externalLink,
                              size: 14,
                            ),
                            label: Text('View Deal (${item.dealNumber ?? ''})'),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ErpWorkspaceRoute(
                                    child: DealDetailScreen(
                                      dealId: item.dealId!,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    Color? accentColor,
    double? width,
  }) {
    final effectiveColor = accentColor ?? ErpColors.navy;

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
              Icon(icon, size: 16, color: effectiveColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: ErpColors.muted,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: effectiveColor,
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
