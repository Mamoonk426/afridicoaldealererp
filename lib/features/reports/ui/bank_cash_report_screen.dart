import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/shell/erp_workspace_route.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../settings/providers/settings_providers.dart';
import '../providers/bank_cash_report_providers.dart';

/// Screen 36: Bank & Cash Report (/reports/bank-cash) (CT-073).
///
/// Invariants (CT-058 / CT-073 Acceptance, AGENTS.md):
/// - Owned account statements calculated strictly from immutable double-entry journal movements.
/// - Sales revenue is never inferred or substituted as cash balance.
/// - Internal transfers move funds between owned accounts with net 0 impact across dealership;
///   strictly excluded from revenue and expense totals.
/// - Owner drawings reduce equity and liquid funds; strictly excluded from operating expenses.
/// - Pure read-only presentation with zero financial mutations or side effects.
class BankCashReportScreen extends ConsumerStatefulWidget {
  const BankCashReportScreen({super.key, this.initialAccountId});

  final AccountId? initialAccountId;

  /// Shows the bank and cash report as a workspace page.
  static Future<void> show(
    BuildContext context, {
    AccountId? initialAccountId,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ErpWorkspaceRoute(
          child: BankCashReportScreen(initialAccountId: initialAccountId),
        ),
      ),
    );
  }

  @override
  ConsumerState<BankCashReportScreen> createState() =>
      _BankCashReportScreenState();
}

class _BankCashReportScreenState extends ConsumerState<BankCashReportScreen> {
  AccountId? _selectedAccountId;
  String _datePreset = 'all'; // 'all', 'thisMonth', 'last30Days', 'custom'
  BusinessDate? _fromDate;
  BusinessDate? _toDate;
  String _movementTypeFilter =
      'all'; // 'all', 'receipt', 'payment', 'transfer', 'expense', 'drawing'
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.initialAccountId;
  }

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

  void _exportCsvDetailed(DetailedAccountStatementReport report) {
    final service = ref.read(bankCashReportServiceProvider);
    final csv = service.generateDetailedCsvReport(report);

    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported statement for "${report.account.accountLabel}" to CSV (copied to clipboard). ',
        ),
        backgroundColor: ErpColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _exportCsvConsolidated(
    List<AccountBalanceSummaryItem> accounts,
    DealershipLiquidFundsSummary summary,
  ) {
    final service = ref.read(bankCashReportServiceProvider);
    final csv = service.generateConsolidatedCsvReport(
      accounts: accounts,
      summary: summary,
    );

    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported consolidated liquid funds summary to CSV (copied to clipboard). ',
        ),
        backgroundColor: ErpColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _exportPdfDetailed(DetailedAccountStatementReport report) async {
    final service = ref.read(bankCashReportServiceProvider);
    final profile = await ref.read(dealerProfileServiceProvider).getProfile();

    final pdfBytes = await service.generateDetailedPdfReport(
      report: report,
      profile: profile,
    );

    await Printing.layoutPdf(
      onLayout: (_) async => pdfBytes,
      name:
          'Account_Statement_${report.account.accountLabel.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        title: Text(
          _selectedAccountId != null
              ? 'Account Statement'
              : 'Bank & Cash Report',
        ),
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
                      'Account statements reflect recorded money movements. '
                      'Internal transfers move balances between owned accounts and net to zero across the dealership (never sales revenue). '
                      'Owner drawings directly reduce equity and liquid funds; they are strictly excluded from operating expenses.',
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

            // Controls Bar (Account Picker, Date Presets, Movement Types, Search)
            _buildControlsBar(),
            const SizedBox(height: 20),

            // Main Content: Detailed Account Statement vs Consolidated View
            if (_selectedAccountId != null)
              _buildDetailedStatementView(_selectedAccountId!)
            else
              _buildConsolidatedView(),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsBar() {
    final filter = BankCashReportFilter(
      fromDate: _fromDate,
      toDate: _toDate,
      searchQuery: _searchController.text.trim().isEmpty
          ? null
          : _searchController.text.trim(),
    );
    final summaryAsync = ref.watch(dealershipLiquidFundsStreamProvider(filter));
    final accounts =
        summaryAsync.valueOrNull?.accounts ??
        const <AccountBalanceSummaryItem>[];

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
                // Account Selector Dropdown
                Builder(
                  builder: (context) {
                    final hasSelectedValue =
                        _selectedAccountId == null ||
                        accounts.any((a) => a.accountId == _selectedAccountId);
                    return DropdownButton<AccountId?>(
                      value: hasSelectedValue ? _selectedAccountId : null,
                      hint: const Text(
                        'All Accounts (Consolidated Summary)',
                        style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      ),
                      underline: const SizedBox.shrink(),
                      items: [
                        const DropdownMenuItem<AccountId?>(
                          value: null,
                          child: Text(
                            'All Accounts (Consolidated Summary)',
                            style: TextStyle(
                              fontSize: 13,
                              color: ErpColors.navy,
                            ),
                          ),
                        ),
                        ...accounts.map(
                          (acc) => DropdownMenuItem<AccountId?>(
                            value: acc.accountId,
                            child: Text(
                              '${acc.accountLabel} (${acc.accountType})',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _selectedAccountId = val;
                        });
                      },
                    );
                  },
                ),
                const SizedBox(width: 8),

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
              ],
            ),
            const SizedBox(height: 12),

            // Secondary row: Movement Type Filters and Search Box
            ErpResponsiveRow(
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    _buildMovementTypeFilterChip('All Movements', 'all'),
                    _buildMovementTypeFilterChip('Receipts', 'receipt'),
                    _buildMovementTypeFilterChip('Payments', 'payment'),
                    _buildMovementTypeFilterChip('Transfers', 'transfer'),
                    _buildMovementTypeFilterChip('Expenses', 'expense'),
                    _buildMovementTypeFilterChip('Drawings', 'drawing'),
                  ],
                ),
                const Spacer(),
                SizedBox(
                  width: 240,
                  height: 36,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search memo / party / deal...',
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

  Widget _buildMovementTypeFilterChip(String label, String value) {
    final isSelected = _movementTypeFilter == value;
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
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: isSelected ? ErpColors.navy : ErpColors.border),
      ),
      onSelected: (_) => setState(() => _movementTypeFilter = value),
    );
  }

  Widget _buildConsolidatedView() {
    final filter = BankCashReportFilter(
      fromDate: _fromDate,
      toDate: _toDate,
      searchQuery: _searchController.text.trim().isEmpty
          ? null
          : _searchController.text.trim(),
    );
    final summaryAsync = ref.watch(dealershipLiquidFundsStreamProvider(filter));

    return summaryAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (err, st) => Center(
        child: Text(
          'Error loading report: $err',
          style: const TextStyle(color: ErpColors.error),
        ),
      ),
      data: (data) {
        final summary = data.summary;
        final accounts = data.accounts;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // KPI Summary Cards
            _buildDealershipSummaryCards(summary, accounts),
            const SizedBox(height: 16),

            // Invariant Segregation Audit Card
            _buildAuditSegregationCard(summary),
            const SizedBox(height: 16),

            // Accounts Directory Table
            Card(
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
                          'Owned Accounts Directory (${accounts.length} active)',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(LucideIcons.fileSpreadsheet),
                          tooltip: 'Export Consolidated CSV (Pure Read)',
                          onPressed: () =>
                              _exportCsvConsolidated(accounts, summary),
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
                              constraints: const BoxConstraints(minWidth: 880),
                              child: DataTable(
                                headingRowColor: WidgetStateProperty.all(
                                  ErpColors.surface,
                                ),
                                horizontalMargin: 12,
                                columnSpacing: 16,
                                columns: const [
                                  DataColumn(
                                    label: Text(
                                      'Account Label',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Type',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Bank Details',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Opening Balance',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Money In (+) (PKR)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Money Out (-) (PKR)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Closing Balance',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Movements',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Action',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                                rows: accounts.map((acc) {
                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        Row(
                                          children: [
                                            Icon(
                                              acc.isCash
                                                  ? LucideIcons.wallet
                                                  : LucideIcons.landmark,
                                              size: 14,
                                              color: acc.isCash
                                                  ? ErpColors.slate
                                                  : ErpColors.navy,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              acc.accountLabel,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: acc.isCash
                                                ? ErpColors.slate.withValues(
                                                    alpha: 0.1,
                                                  )
                                                : ErpColors.navy.withValues(
                                                    alpha: 0.1,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            acc.accountType,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: acc.isCash
                                                  ? ErpColors.slate
                                                  : ErpColors.navy,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          acc.displaySubtitle,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: ErpColors.muted,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          acc.openingBalance.format(),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          acc.periodInflows.format(),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: ErpColors.success,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          acc.periodOutflows.format(),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: ErpColors.error,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          acc.closingBalance.format(),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: ErpColors.navy,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          '${acc.movementCount}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DataCell(
                                        TextButton.icon(
                                          icon: const Icon(
                                            LucideIcons.fileText,
                                            size: 12,
                                          ),
                                          label: const Text(
                                            'Statement',
                                            style: TextStyle(fontSize: 11),
                                          ),
                                          onPressed: () => setState(
                                            () => _selectedAccountId =
                                                acc.accountId,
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
                          itemCount: accounts.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final acc = accounts[index];
                            return ExpandableDataCard(
                              title: acc.accountLabel,
                              subtitle: acc.displaySubtitle,
                              leadingIcon: acc.isCash
                                  ? LucideIcons.wallet
                                  : LucideIcons.landmark,
                              primaryAmount: acc.closingBalance.format(),
                              statusBadge: CardStatusBadge(
                                label: acc.accountType,
                                color: acc.isCash
                                    ? ErpColors.slate
                                    : ErpColors.navy,
                              ),
                              summaryItems: [
                                CardSummaryItem(
                                  label: 'Movements',
                                  value: '${acc.movementCount}',
                                ),
                              ],
                              detailFields: [
                                CardDetailField(
                                  label: 'Account Type',
                                  value: acc.accountType,
                                ),
                                CardDetailField(
                                  label: 'Bank Details',
                                  value: acc.displaySubtitle,
                                ),
                                CardDetailField(
                                  label: 'Opening Balance',
                                  value: acc.openingBalance.format(),
                                ),
                                CardDetailField(
                                  label: 'Money In (+)',
                                  value: acc.periodInflows.format(),
                                  valueColor: ErpColors.success,
                                ),
                                CardDetailField(
                                  label: 'Money Out (-)',
                                  value: acc.periodOutflows.format(),
                                  valueColor: ErpColors.error,
                                ),
                                CardDetailField(
                                  label: 'Closing Balance',
                                  value: acc.closingBalance.format(),
                                  isEmphasized: true,
                                ),
                                CardDetailField(
                                  label: 'Total Movements',
                                  value: '${acc.movementCount}',
                                ),
                              ],
                              actions: [
                                OutlinedButton.icon(
                                  icon: const Icon(
                                    LucideIcons.fileText,
                                    size: 14,
                                  ),
                                  label: const Text('Statement'),
                                  onPressed: () => setState(
                                    () => _selectedAccountId = acc.accountId,
                                  ),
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
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailedStatementView(AccountId accountId) {
    final params = (
      accountId: accountId,
      fromDate: _fromDate,
      toDate: _toDate,
      movementTypeFilter: _movementTypeFilter,
      searchQuery: _searchController.text.trim().isEmpty
          ? null
          : _searchController.text.trim(),
    );
    final statementAsync = ref.watch(
      detailedAccountStatementStreamProvider(params),
    );

    return statementAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (err, st) => Center(
        child: Text(
          'Error loading statement: $err',
          style: const TextStyle(color: ErpColors.error),
        ),
      ),
      data: (report) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Action Bar
            ErpResponsiveRow(
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ErpColors.navy,
                    side: const BorderSide(color: ErpColors.navy),
                  ),
                  icon: const Icon(LucideIcons.arrowLeft, size: 14),
                  label: const Text('All Accounts Directory'),
                  onPressed: () => setState(() => _selectedAccountId = null),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.account.accountLabel,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      Text(
                        report.account.displaySubtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: ErpColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.fileSpreadsheet),
                  tooltip: 'Export CSV (Pure Read)',
                  onPressed: () => _exportCsvDetailed(report),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.printer),
                  tooltip: 'Print / Export PDF (Pure Read)',
                  onPressed: () => _exportPdfDetailed(report),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Account Period KPI Cards
            _buildAccountPeriodKpiCards(report),
            const SizedBox(height: 16),

            // Statement Movements Table
            _buildStatementMovementsTable(report),
          ],
        );
      },
    );
  }

  Widget _buildDealershipSummaryCards(
    DealershipLiquidFundsSummary summary,
    List<AccountBalanceSummaryItem> accounts,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        final cardWidth = isDesktop
            ? (constraints.maxWidth - 36) / 4
            : (constraints.maxWidth - 12) / 2;

        final cashAccount = accounts.where((a) => a.isCash).firstOrNull;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildKpiCard(
              title: 'TOTAL LIQUID FUNDS',
              value: summary.totalLiquidFunds.format(),
              subtitle:
                  'All ${summary.activeAccountsCount} active owned accounts',
              icon: LucideIcons.coins,
              accentColor: ErpColors.navy,
              width: cardWidth,
            ),
            InkWell(
              onTap: cashAccount == null
                  ? null
                  : () {
                      setState(() {
                        _selectedAccountId = cashAccount.accountId;
                      });
                    },
              borderRadius: BorderRadius.circular(10),
              child: _buildKpiCard(
                title: 'CASH IN HAND',
                value: summary.totalCashInHand.format(),
                subtitle: cashAccount != null
                    ? 'Physical cash in hand • Tap for statement'
                    : 'Physical cash available in hand',
                icon: LucideIcons.wallet,
                accentColor: ErpColors.slate,
                width: cardWidth,
              ),
            ),
            _buildKpiCard(
              title: 'BANK BALANCES',
              value: summary.totalBankBalances.format(),
              subtitle: 'Commercial bank account balances',
              icon: LucideIcons.landmark,
              accentColor: ErpColors.navy,
              width: cardWidth,
            ),
            _buildKpiCard(
              title: 'NET PERIOD CASH FLOW',
              value: summary.periodNetCashFlow.format(),
              subtitle: 'External Money In - Money Out',
              icon: LucideIcons.scale,
              accentColor: summary.periodNetCashFlow.isPositive
                  ? ErpColors.success
                  : summary.periodNetCashFlow.isNegative
                  ? ErpColors.error
                  : ErpColors.navy,
              width: cardWidth,
            ),
          ],
        );
      },
    );
  }

  Widget _buildAuditSegregationCard(DealershipLiquidFundsSummary summary) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ErpColors.border),
      ),
      child: ErpResponsiveRow(
        children: [
          Expanded(
            child: ErpResponsiveRow(
              children: [
                const Icon(
                  LucideIcons.arrowLeftRight,
                  size: 16,
                  color: ErpColors.slate,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'INTERNAL TRANSFERS (NET 0 DEPLOYMENT)',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: ErpColors.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary.periodInternalTransfersTotal.format(),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      const Text(
                        'Transfers between owned accounts. Excluded from revenue and expenses.',
                        style: TextStyle(fontSize: 11, color: ErpColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(height: 40, width: 1, color: ErpColors.border),
          const SizedBox(width: 16),
          Expanded(
            child: ErpResponsiveRow(
              children: [
                const Icon(
                  LucideIcons.logOut,
                  size: 16,
                  color: ErpColors.error,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'OWNER DRAWINGS (EQUITY REDUCTION)',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: ErpColors.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary.periodOwnerDrawingsTotal.format(),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: ErpColors.error,
                        ),
                      ),
                      const Text(
                        'Owner personal drawings. Strictly excluded from operating overhead.',
                        style: TextStyle(fontSize: 11, color: ErpColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountPeriodKpiCards(DetailedAccountStatementReport report) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        final cardWidth = isDesktop
            ? (constraints.maxWidth - 36) / 4
            : (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildKpiCard(
              title: 'OPENING BALANCE',
              value: report.openingBalance.format(),
              subtitle: 'Prior to statement period',
              icon: LucideIcons.history,
              width: cardWidth,
            ),
            _buildKpiCard(
              title: 'TOTAL MONEY IN (+)',
              value: report.periodInflows.format(),
              subtitle: 'Receipts & Transfers In',
              icon: LucideIcons.arrowDownLeft,
              accentColor: ErpColors.success,
              width: cardWidth,
            ),
            _buildKpiCard(
              title: 'TOTAL MONEY OUT (-)',
              value: report.periodOutflows.format(),
              subtitle: 'Payments, Expenses, Drawings',
              icon: LucideIcons.arrowUpRight,
              accentColor: ErpColors.error,
              width: cardWidth,
            ),
            _buildKpiCard(
              title: 'CLOSING RECONCILED',
              value: report.closingBalance.format(),
              subtitle: 'Reconciles to physical account',
              icon: LucideIcons.landmark,
              accentColor: ErpColors.navy,
              width: cardWidth,
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatementMovementsTable(DetailedAccountStatementReport report) {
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
                  'Chronological Account Movements (${report.movements.length} movements)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: ErpColors.charcoal,
                  ),
                ),
                Text(
                  report.fromDate != null || report.toDate != null
                      ? 'Period: ${report.fromDate?.formatIso() ?? "Earliest"} to ${report.toDate?.formatIso() ?? "Latest"}'
                      : 'All-Time Movement History',
                  style: const TextStyle(fontSize: 12, color: ErpColors.muted),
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
                      constraints: const BoxConstraints(minWidth: 880),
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
                              'Category',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Description / Reference',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Party / Counterpart',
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
                              'Money In (+) (PKR)',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            numeric: true,
                          ),
                          DataColumn(
                            label: Text(
                              'Money Out (-) (PKR)',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            numeric: true,
                          ),
                          DataColumn(
                            label: Text(
                              'Running Balance',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            numeric: true,
                          ),
                        ],
                        rows: [
                          // Opening Balance Row
                          DataRow(
                            color: WidgetStateProperty.all(
                              ErpColors.surface.withValues(alpha: 0.5),
                            ),
                            cells: [
                              DataCell(
                                Text(
                                  report.fromDate?.formatIso() ?? '—',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  'Opening Balance',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: ErpColors.navy,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  'Prior to statement period window',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  '—',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  '—',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  '—',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ),
                              const DataCell(
                                Text(
                                  '—',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  report.openingBalance.format(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: ErpColors.navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          ...report.movements.map((m) {
                            Color typeColor;
                            switch (m.movementType) {
                              case BankCashMovementType.receipt:
                                typeColor = ErpColors.success;
                                break;
                              case BankCashMovementType.payment:
                                typeColor = ErpColors.error;
                                break;
                              case BankCashMovementType.transferIn:
                              case BankCashMovementType.transferOut:
                                typeColor = ErpColors.slate;
                                break;
                              case BankCashMovementType.ownerDrawing:
                                typeColor = Colors.orange.shade800;
                                break;
                              case BankCashMovementType.directExpense:
                              case BankCashMovementType.generalExpense:
                                typeColor = ErpColors.error;
                                break;
                              default:
                                typeColor = ErpColors.navy;
                            }

                            return DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    m.accountingDate,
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
                                      color: typeColor.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      m.typeLabel,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: typeColor,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    m.description,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    m.partyName ?? m.counterAccountLabel ?? '—',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    m.dealNumber ?? '—',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: ErpColors.muted,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    m.moneyIn.isPositive
                                        ? m.moneyIn.format()
                                        : '—',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: m.moneyIn.isPositive
                                          ? ErpColors.success
                                          : ErpColors.muted,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    m.moneyOut.isPositive
                                        ? m.moneyOut.format()
                                        : '—',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: m.moneyOut.isPositive
                                          ? ErpColors.error
                                          : ErpColors.muted,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    m.runningBalance.format(),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: ErpColors.navy,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                    ),
                  );
                }

                if (report.movements.isEmpty && report.openingBalance.isZero) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32, horizontal: 16),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.fileSpreadsheet,
                            size: 40,
                            color: ErpColors.muted,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No posted money movements found for this account in the selected period.',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.slate,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Movements appear here automatically when cash receipts, payments, transfers, or expenses are recorded.',
                            style: TextStyle(
                              fontSize: 12,
                              color: ErpColors.muted,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    if (!report.openingBalance.isZero ||
                        report.fromDate != null) ...[
                      ExpandableDataCard(
                        title: 'Opening Balance',
                        subtitle: report.fromDate != null
                            ? 'Prior to ${report.fromDate!.formatIso()}'
                            : 'Starting funds',
                        leadingIcon: LucideIcons.history,
                        primaryAmount: report.openingBalance.format(),
                        statusBadge: const CardStatusBadge(
                          label: 'OPENING',
                          color: ErpColors.slate,
                        ),
                        detailFields: [
                          CardDetailField(
                            label: 'Period Window',
                            value: report.fromDate?.formatIso() ?? 'Start',
                          ),
                          CardDetailField(
                            label: 'Description',
                            value: 'Balance prior to selected period window',
                          ),
                          CardDetailField(
                            label: 'Opening Amount',
                            value: report.openingBalance.format(),
                            isEmphasized: true,
                          ),
                        ],
                      ),
                      if (report.movements.isNotEmpty)
                        const SizedBox(height: 10),
                    ],
                    if (report.movements.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: 20,
                          horizontal: 16,
                        ),
                        child: Center(
                          child: Text(
                            'No additional money movements recorded in this period.',
                            style: TextStyle(
                              fontSize: 13,
                              color: ErpColors.muted,
                            ),
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: report.movements.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final m = report.movements[index];
                          Color typeColor;
                          switch (m.movementType) {
                            case BankCashMovementType.receipt:
                              typeColor = ErpColors.success;
                              break;
                            case BankCashMovementType.payment:
                              typeColor = ErpColors.navy;
                              break;
                            case BankCashMovementType.transferIn:
                            case BankCashMovementType.transferOut:
                              typeColor = Colors.purple.shade700;
                              break;
                            case BankCashMovementType.ownerDrawing:
                              typeColor = Colors.orange.shade800;
                              break;
                            case BankCashMovementType.directExpense:
                            case BankCashMovementType.generalExpense:
                              typeColor = ErpColors.error;
                              break;
                            default:
                              typeColor = ErpColors.navy;
                          }

                          return ExpandableDataCard(
                            title: m.description,
                            subtitle: 'Date: ${m.accountingDate}',
                            leadingIcon: m.moneyIn.isPositive
                                ? LucideIcons.arrowDownLeft
                                : LucideIcons.arrowUpRight,
                            primaryAmount: m.runningBalance.format(),
                            primaryAmountColor: m.runningBalance.isNegative
                                ? ErpColors.error
                                : ErpColors.navy,
                            statusBadge: CardStatusBadge(
                              label: m.typeLabel,
                              color: typeColor,
                            ),
                            summaryItems: [
                              if (m.partyName != null)
                                CardSummaryItem(
                                  label: 'Party',
                                  value: m.partyName!,
                                ),
                              if (m.dealNumber != null)
                                CardSummaryItem(
                                  label: 'Deal #',
                                  value: m.dealNumber!,
                                ),
                            ],
                            detailFields: [
                              CardDetailField(
                                label: 'Posting Date',
                                value: m.accountingDate,
                              ),
                              CardDetailField(
                                label: 'Category',
                                value: m.typeLabel,
                                valueColor: typeColor,
                              ),
                              CardDetailField(
                                label: 'Description',
                                value: m.description,
                              ),
                              CardDetailField(
                                label: 'Party / Counterpart',
                                value: m.partyName ?? '—',
                              ),
                              CardDetailField(
                                label: 'Deal Reference',
                                value: m.dealNumber ?? '—',
                              ),
                              CardDetailField(
                                label: 'Money In (+)',
                                value: m.moneyIn.isPositive
                                    ? m.moneyIn.format()
                                    : '—',
                                valueColor: ErpColors.success,
                              ),
                              CardDetailField(
                                label: 'Money Out (-)',
                                value: m.moneyOut.isPositive
                                    ? m.moneyOut.format()
                                    : '—',
                                valueColor: ErpColors.charcoal,
                              ),
                              CardDetailField(
                                label: 'Running Balance',
                                value: m.runningBalance.format(),
                                valueColor: m.runningBalance.isNegative
                                    ? ErpColors.error
                                    : ErpColors.navy,
                                isEmphasized: true,
                              ),
                            ],
                          );
                        },
                      ),
                  ],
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
