import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/shell/erp_workspace_route.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../deals/ui/deal_ledger_details_dialog.dart';
import '../../parties/providers/party_providers.dart';
import '../../payments/ui/make_payment_screen.dart';
import '../../payments/ui/receive_payment_screen.dart';
import '../../settings/providers/settings_providers.dart';
import '../export/export_providers.dart';
import '../export/party_ledger_workbook.dart';
import '../export/report_file_saver.dart';
import '../providers/party_ledger_report_providers.dart';

/// Screen 35: Unified Party Ledger Report (/reports/parties) (CT-072).
///
/// Invariants (CT-043 / CT-072 Acceptance, FN-01, AGENTS.md):
/// - Unified signed party balance: Sale (+), Purchase (-), Receipt (-), Payment made (+).
/// - Positive (+) = Receivable, Negative (-) = Payable, Zero (0) = Settled.
/// - No balances guessed from incomplete payment history: deterministic journal calculation.
/// - Pure read-only presentation with zero financial mutations or side effects.
class PartyLedgerReportScreen extends ConsumerStatefulWidget {
  const PartyLedgerReportScreen({super.key, this.initialPartyId});

  final PartyId? initialPartyId;

  /// Shows the party ledger report as a workspace page.
  static Future<void> show(BuildContext context, {PartyId? initialPartyId}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ErpWorkspaceRoute(
          child: PartyLedgerReportScreen(initialPartyId: initialPartyId),
        ),
      ),
    );
  }

  @override
  ConsumerState<PartyLedgerReportScreen> createState() =>
      _PartyLedgerReportScreenState();
}

enum _DatePreset { allTime, thisMonth, last30Days, custom }

class _PartyLedgerReportScreenState
    extends ConsumerState<PartyLedgerReportScreen> {
  static const _ledgerPageSize = 20;
  int _visibleLedgerRows = _ledgerPageSize;
  _DatePreset _preset = _DatePreset.allTime;
  BusinessDate? _fromDate;
  BusinessDate? _toDate;

  PartyId? _selectedPartyId;
  String _roleFilter = 'all'; // 'all', 'customer', 'supplier'
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _exportingWorkbook = false;

  @override
  void initState() {
    super.initState();
    _selectedPartyId = widget.initialPartyId;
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
      _visibleLedgerRows = _ledgerPageSize;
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
        _visibleLedgerRows = _ledgerPageSize;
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

  Future<void> _saveWorkbook(
    ReportExportDocument Function(DealerProfile profile) buildDocument,
    String fileName,
  ) async {
    if (_exportingWorkbook) return;
    setState(() => _exportingWorkbook = true);
    try {
      final profile = await ref.read(dealerProfileServiceProvider).getProfile();
      final document = buildDocument(profile);
      final bytes = await ref
          .read(genericReportExportEngineProvider)
          .generateXlsx(document);
      final location = await ref
          .read(reportFileSaverProvider)
          .saveWorkbook(bytes: bytes, suggestedName: fileName);
      if (!mounted || location == null) return;
      final shownLocation = location.startsWith('content://')
          ? 'the selected location'
          : location;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Excel workbook saved to $shownLocation.'),
          backgroundColor: ErpColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save Excel workbook: $error'),
            backgroundColor: ErpColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingWorkbook = false);
    }
  }

  Future<void> _exportXlsxDetailed(
    PartyDetailedLedgerStatement statement,
  ) => _saveWorkbook(
    (profile) =>
        PartyLedgerWorkbook.detailed(statement: statement, profile: profile),
    'Party_Ledger_${statement.partyName}_${DateTime.now().millisecondsSinceEpoch}.xlsx',
  );

  Future<void> _exportXlsxDirectory(
    List<PartyBalanceSummaryItem> items,
    DealershipPartyLedgerSummary summary,
  ) => _saveWorkbook(
    (profile) => PartyLedgerWorkbook.directory(
      items: items,
      summary: summary,
      profile: profile,
      fromDate: _fromDate,
      toDate: _toDate,
      roleFilter: _roleFilter,
      searchQuery: _searchQuery,
    ),
    'Party_Balances_${DateTime.now().millisecondsSinceEpoch}.xlsx',
  );

  Future<void> _exportPdfDetailed(
    PartyDetailedLedgerStatement statement,
  ) async {
    final service = ref.read(partyLedgerReportServiceProvider);
    final profile = await ref.read(dealerProfileServiceProvider).getProfile();

    // macOS Save as PDF uses the print job's orientation. Keep it aligned with
    // the landscape ledger pages so Quartz does not clip both sides.
    await Printing.layoutPdf(
      format: PdfPageFormat.a4.landscape,
      dynamicLayout: false,
      onLayout: (format) => service.generateDetailedPdfReport(
        statement: statement,
        profile: profile,
        pageFormat: format,
      ),
      name:
          'Party_Ledger_${statement.partyName.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final allPartiesAsync = ref.watch(partiesStreamProvider);

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        title: Text(
          _selectedPartyId != null ? 'Party Statement' : 'Unified Party Ledger',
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
                      'Positive party balances are receivable; negative balances are payable or advances. '
                      'Positive (+) = Receivable from Party, Negative (-) = Payable to Party, Zero (0) = Settled. '
                      'Deterministic running balance with zero guessed balances from incomplete history.',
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

            // Controls Bar (Party Picker & Date Range Presets)
            _buildControlsBar(allPartiesAsync.value ?? const []),
            const SizedBox(height: 20),

            // Main Content: Detailed Statement view vs All Parties Directory view
            if (_selectedPartyId != null)
              _buildDetailedStatementView(_selectedPartyId!)
            else
              _buildAllPartiesDirectoryView(),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsBar(List<Party> parties) {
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
                // Party Selector Dropdown
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: DropdownButton<PartyId?>(
                    value: parties.any((party) => party.id == _selectedPartyId)
                        ? _selectedPartyId
                        : null,
                    isExpanded: true,
                    isDense: true,
                    hint: const Text(
                      'All Parties (Directory)',
                      style: TextStyle(fontSize: 13, color: ErpColors.navy),
                      overflow: TextOverflow.ellipsis,
                    ),
                    underline: const SizedBox.shrink(),
                    items: [
                      const DropdownMenuItem<PartyId?>(
                        value: null,
                        child: Text(
                          'All Parties (Directory)',
                          style: TextStyle(fontSize: 13, color: ErpColors.navy),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...parties.map(
                        (p) => DropdownMenuItem<PartyId?>(
                          value: p.id,
                          child: Text(
                            '${p.name} (${p.isCustomer ? "Cust" : ""}${p.isCustomer && p.isSupplier ? "/" : ""}${p.isSupplier ? "Supp" : ""})',
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _selectedPartyId = val;
                        _visibleLedgerRows = _ledgerPageSize;
                      });
                    },
                  ),
                ),

                const SizedBox(width: 8),

                // Date Presets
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

                if (_selectedPartyId == null) ...[
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: _roleFilter,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text(
                          'All Roles',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'customer',
                        child: Text(
                          'Customers Only',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'supplier',
                        child: Text(
                          'Suppliers Only',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _roleFilter = val);
                    },
                  ),
                ],

                if (_preset != _DatePreset.allTime ||
                    _selectedPartyId != null ||
                    _searchQuery.isNotEmpty)
                  TextButton.icon(
                    icon: const Icon(LucideIcons.rotateCcw, size: 14),
                    label: const Text('Reset', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      setState(() {
                        _selectedPartyId = null;
                        _visibleLedgerRows = _ledgerPageSize;
                        _preset = _DatePreset.allTime;
                        _fromDate = null;
                        _toDate = null;
                        _roleFilter = 'all';
                        _searchController.clear();
                        _searchQuery = '';
                      });
                    },
                  ),
              ],
            ),

            if (_selectedPartyId == null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(LucideIcons.search, size: 16),
                  hintText: 'Search party directory by name or phone...',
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
          ],
        ),
      ),
    );
  }

  Widget _buildDetailedStatementView(PartyId partyId) {
    final statementAsync = ref.watch(
      partyDetailedLedgerStreamProvider((
        partyId: partyId,
        fromDate: _fromDate,
        toDate: _toDate,
      )),
    );

    return statementAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Error loading party statement: $err',
            style: const TextStyle(color: ErpColors.error),
          ),
        ),
      ),
      data: (statement) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row with Actions
          ErpResponsiveRow(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ErpResponsiveRow(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(LucideIcons.arrowLeft, size: 14),
                    label: const Text(
                      'All Parties Directory',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () => setState(() {
                      _selectedPartyId = null;
                      _visibleLedgerRows = _ledgerPageSize;
                    }),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    statement.partyName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: ErpColors.surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: Text(
                      statement.roleLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: ErpColors.slate,
                      ),
                    ),
                  ),
                ],
              ),
              ErpResponsiveRow(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (statement.isCustomer)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.success,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      icon: const Icon(LucideIcons.arrowDownLeft, size: 14),
                      label: const Text(
                        'Receive Payment',
                        style: TextStyle(fontSize: 11),
                      ),
                      onPressed: () {
                        ReceivePaymentScreen.open(
                          context,
                          preselectedPartyId: partyId,
                        );
                      },
                    ),
                  if (statement.isCustomer && statement.isSupplier)
                    const SizedBox(width: 8),
                  if (statement.isSupplier)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      icon: const Icon(LucideIcons.arrowUpRight, size: 14),
                      label: const Text(
                        'Make Payment',
                        style: TextStyle(fontSize: 11),
                      ),
                      onPressed: () {
                        MakePaymentScreen.open(
                          context,
                          preselectedPartyId: partyId,
                        );
                      },
                    ),
                  const SizedBox(width: 10),
                  IconButton(
                    icon: const Icon(LucideIcons.fileSpreadsheet),
                    tooltip: 'Export Excel (.xlsx) (Pure Read)',
                    onPressed: _exportingWorkbook
                        ? null
                        : () => _exportXlsxDetailed(statement),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.printer),
                    tooltip: 'Print / Export PDF (Pure Read)',
                    onPressed: () => _exportPdfDetailed(statement),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Statement KPI Summary Cards
          _buildStatementSummaryCards(statement),
          const SizedBox(height: 20),

          // Detailed Running Transactions Table
          _buildStatementTransactionsTable(statement),
        ],
      ),
    );
  }

  Widget _buildStatementSummaryCards(PartyDetailedLedgerStatement statement) {
    Color balanceColor;
    String balanceSubtitle;
    if (statement.isReceivable) {
      balanceColor = ErpColors.success;
      balanceSubtitle = 'Receivable from Party';
    } else if (statement.isPayable) {
      balanceColor = ErpColors.error;
      balanceSubtitle = 'Payable to Party';
    } else {
      balanceColor = ErpColors.muted;
      balanceSubtitle = 'Fully Settled';
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                title: 'OPENING POSITION',
                value: statement.openingSignedBalance.format(),
                subtitle: 'Prior to statement period',
                icon: LucideIcons.history,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKpiCard(
                title: 'TOTAL DEBITS (+)',
                value: statement.periodDebits.format(),
                subtitle: 'Sales & Supplier Payments',
                icon: LucideIcons.plusCircle,
                accentColor: ErpColors.navy,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                title: 'TOTAL CREDITS (-)',
                value: statement.periodCredits.format(),
                subtitle: 'Purchases & Customer Receipts',
                icon: LucideIcons.minusCircle,
                accentColor: ErpColors.slate,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKpiCard(
                title: 'NET CLOSING POSITION',
                value: statement.closingSignedBalance.format(),
                subtitle: balanceSubtitle,
                icon: LucideIcons.scale,
                accentColor: balanceColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                title: 'TOTAL TON SOLD',
                value: statement.totalSoldWeight.format(),
                subtitle: 'Sale dates in selected range',
                icon: LucideIcons.trendingUp,
                accentColor: ErpColors.success,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKpiCard(
                title: 'TOTAL TON PURCHASED',
                value: statement.totalPurchasedWeight.format(),
                subtitle: 'Purchase dates in selected range',
                icon: LucideIcons.trendingDown,
                accentColor: ErpColors.navy,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatementTransactionsTable(
    PartyDetailedLedgerStatement statement,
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
                  'Latest First (${statement.entries.length} movements)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: ErpColors.charcoal,
                  ),
                ),
                Text(
                  statement.fromDate != null || statement.toDate != null
                      ? 'Period: ${statement.fromDate?.formatIso() ?? "Earliest"} to ${statement.toDate?.formatIso() ?? "Latest"}'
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
                              'Description / Reference',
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
                              'Debit (+) (PKR)',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            numeric: true,
                          ),
                          DataColumn(
                            label: Text(
                              'Credit (-) (PKR)',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            numeric: true,
                          ),
                          DataColumn(
                            label: Text(
                              'Signed Effect',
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
                          ...statement.entries.reversed
                              .take(_visibleLedgerRows)
                              .map((e) {
                                final effectColor = e.signedEffect.isPositive
                                    ? ErpColors.success
                                    : e.signedEffect.isNegative
                                    ? ErpColors.error
                                    : ErpColors.charcoal;

                                return DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        e.accountingDate,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        e.description,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DataCell(
                                      e.saleDealId == null
                                          ? Text(
                                              e.dealNumber ?? '—',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: ErpColors.muted,
                                              ),
                                            )
                                          : TextButton(
                                              key: ValueKey(
                                                'report_view_sale_deal_${e.saleDealId!.value}',
                                              ),
                                              onPressed: () =>
                                                  DealLedgerDetailsDialog.open(
                                                    context,
                                                    e.saleDealId!,
                                                  ),
                                              child: Text(
                                                'View ${e.dealNumber}',
                                              ),
                                            ),
                                    ),
                                    DataCell(
                                      Text(
                                        e.debit.isZero ? '—' : e.debit.format(),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        e.credit.isZero
                                            ? '—'
                                            : e.credit.format(),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        e.signedEffect.format(),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: effectColor,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        e.runningSignedBalance.format(),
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
                          if (_visibleLedgerRows >= statement.entries.length)
                            DataRow(
                              color: WidgetStateProperty.all(
                                ErpColors.surface.withValues(alpha: 0.5),
                              ),
                              cells: [
                                DataCell(
                                  Text(
                                    statement.fromDate?.formatIso() ?? '—',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: ErpColors.muted,
                                    ),
                                  ),
                                ),
                                const DataCell(
                                  Text(
                                    'Opening Balance (Prior to period window)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                                const DataCell(Text('—')),
                                const DataCell(Text('—')),
                                const DataCell(Text('—')),
                                const DataCell(Text('—')),
                                DataCell(
                                  Text(
                                    statement.openingSignedBalance.format(),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: ErpColors.navy,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                }

                final entries = statement.entries.reversed
                    .take(_visibleLedgerRows)
                    .toList();
                final showOpening =
                    _visibleLedgerRows >= statement.entries.length;

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: entries.length + (showOpening ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (index == entries.length && showOpening) {
                      return ExpandableDataCard(
                        key: const ValueKey('ledger_opening_balance_card'),
                        leadingIcon: LucideIcons.history,
                        title: 'Opening Balance (Prior period)',
                        subtitle: statement.fromDate?.formatIso() ?? '—',
                        primaryAmount: statement.openingSignedBalance.format(),
                        detailFields: [
                          CardDetailField(
                            label: 'Date',
                            value: statement.fromDate?.formatIso() ?? '—',
                          ),
                          const CardDetailField(
                            label: 'Description',
                            value: 'Opening Balance (Prior to period window)',
                          ),
                          CardDetailField(
                            label: 'Opening Signed Balance',
                            value: statement.openingSignedBalance.format(),
                            isEmphasized: true,
                          ),
                        ],
                      );
                    }

                    final e = entries[index];
                    final effectColor = e.signedEffect.isPositive
                        ? ErpColors.success
                        : e.signedEffect.isNegative
                        ? ErpColors.error
                        : ErpColors.charcoal;

                    return ExpandableDataCard(
                      key: ValueKey('ledger_entry_${e.lineId}'),
                      leadingIcon: e.signedEffect.isPositive
                          ? LucideIcons.arrowDownLeft
                          : LucideIcons.arrowUpRight,
                      title: e.description,
                      subtitle: e.accountingDate,
                      primaryAmount: e.runningSignedBalance.format(),
                      statusBadge: CardStatusBadge(
                        label: e.signedEffect.isPositive
                            ? 'Debit (+)'
                            : e.signedEffect.isNegative
                            ? 'Credit (-)'
                            : 'Settled',
                        color: effectColor,
                        backgroundColor: effectColor.withValues(alpha: 0.1),
                      ),
                      summaryItems: [
                        if (e.dealNumber != null)
                          CardSummaryItem(label: 'Deal', value: e.dealNumber!),
                        CardSummaryItem(
                          label: 'Effect',
                          value: e.signedEffect.format(),
                        ),
                      ],
                      detailFields: [
                        CardDetailField(
                          label: 'Accounting Date',
                          value: e.accountingDate,
                        ),
                        CardDetailField(
                          label: 'Description / Reference',
                          value: e.description,
                        ),
                        if (e.dealNumber != null)
                          CardDetailField(
                            label: 'Deal #',
                            value: e.dealNumber!,
                          ),
                        CardDetailField(
                          label: 'Debit (+) (PKR)',
                          value: e.debit.isZero ? '—' : e.debit.format(),
                        ),
                        CardDetailField(
                          label: 'Credit (-) (PKR)',
                          value: e.credit.isZero ? '—' : e.credit.format(),
                        ),
                        CardDetailField(
                          label: 'Signed Effect',
                          value: e.signedEffect.format(),
                          valueColor: effectColor,
                        ),
                        CardDetailField(
                          label: 'Running Balance',
                          value: e.runningSignedBalance.format(),
                          isEmphasized: true,
                        ),
                      ],
                      actions: [
                        if (e.saleDealId != null)
                          OutlinedButton.icon(
                            key: ValueKey(
                              'report_view_sale_deal_${e.saleDealId!.value}',
                            ),
                            icon: const Icon(LucideIcons.fileText, size: 14),
                            label: Text('View Deal (${e.dealNumber ?? ''})'),
                            onPressed: () => DealLedgerDetailsDialog.open(
                              context,
                              e.saleDealId!,
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            _buildLedgerLoadMore(statement.entries.length),
          ],
        ),
      ),
    );
  }

  Widget _buildLedgerLoadMore(int totalRows) {
    final shownRows = _visibleLedgerRows < totalRows
        ? _visibleLedgerRows
        : totalRows;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Text(
          'Showing $shownRows of $totalRows transactions',
          style: const TextStyle(fontSize: 12, color: ErpColors.slate),
        ),
        if (shownRows < totalRows)
          OutlinedButton.icon(
            key: const ValueKey('party_ledger_report_load_more'),
            onPressed: () =>
                setState(() => _visibleLedgerRows += _ledgerPageSize),
            icon: const Icon(LucideIcons.chevronsDown, size: 16),
            label: const Text('Load 20 more'),
          ),
      ],
    );
  }

  Widget _buildAllPartiesDirectoryView() {
    final filter = PartyLedgerReportFilter(
      fromDate: _fromDate,
      toDate: _toDate,
      roleFilter: _roleFilter,
      searchQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
    );

    final directoryAsync = ref.watch(allPartiesSummaryStreamProvider(filter));

    return directoryAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Error loading party balances: $err',
            style: const TextStyle(color: ErpColors.error),
          ),
        ),
      ),
      data: (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Dealership-wide KPI Cards
          _buildDealershipSummaryCards(data.summary),
          const SizedBox(height: 20),

          // Parties Directory Table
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
                        'Party Balances Directory (${data.items.length} parties)',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(LucideIcons.fileSpreadsheet),
                        tooltip: 'Export Directory Excel (.xlsx) (Pure Read)',
                        onPressed: _exportingWorkbook
                            ? null
                            : () => _exportXlsxDirectory(
                                data.items,
                                data.summary,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (data.items.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(32),
                      alignment: Alignment.center,
                      child: const Text(
                        'No parties found matching criteria.',
                        style: TextStyle(color: ErpColors.muted),
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth >= 900) {
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 800),
                              child: DataTable(
                                headingRowColor: WidgetStateProperty.all(
                                  ErpColors.surface,
                                ),
                                horizontalMargin: 12,
                                columnSpacing: 16,
                                columns: const [
                                  DataColumn(
                                    label: Text(
                                      'Party Name',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Role',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Phone',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Total Debits (+)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Total Credits (-)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Net Signed Balance',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(
                                      'Position',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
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
                                rows: data.items.map((item) {
                                  Color badgeColor;
                                  String badgeLabel;
                                  if (item.isReceivable) {
                                    badgeColor = ErpColors.success;
                                    badgeLabel = 'Receivable';
                                  } else if (item.isPayable) {
                                    badgeColor = ErpColors.error;
                                    badgeLabel = 'Payable';
                                  } else {
                                    badgeColor = ErpColors.muted;
                                    badgeLabel = 'Settled';
                                  }

                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        Text(
                                          item.partyName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                        onTap: () => setState(() {
                                          _selectedPartyId = item.partyId;
                                          _visibleLedgerRows = _ledgerPageSize;
                                        }),
                                      ),
                                      DataCell(
                                        Text(
                                          item.roleLabel,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: ErpColors.slate,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          item.phone ?? '—',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: ErpColors.muted,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          item.totalDebits.format(),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          item.totalCredits.format(),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          item.signedBalance.format(),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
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
                                            color: badgeColor.withValues(
                                              alpha: 0.1,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            badgeLabel,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: badgeColor,
                                            ),
                                          ),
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
                                          onPressed: () => setState(() {
                                            _selectedPartyId = item.partyId;
                                            _visibleLedgerRows =
                                                _ledgerPageSize;
                                          }),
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
                          itemCount: data.items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = data.items[index];
                            Color badgeColor;
                            String badgeLabel;
                            if (item.isReceivable) {
                              badgeColor = ErpColors.success;
                              badgeLabel = 'Receivable';
                            } else if (item.isPayable) {
                              badgeColor = ErpColors.error;
                              badgeLabel = 'Payable';
                            } else {
                              badgeColor = ErpColors.muted;
                              badgeLabel = 'Settled';
                            }

                            return ExpandableDataCard(
                              key: ValueKey(
                                'party_summary_${item.partyId.value}',
                              ),
                              leadingIcon: LucideIcons.users,
                              title: item.partyName,
                              subtitle: item.roleLabel,
                              primaryAmount: item.signedBalance.format(),
                              statusBadge: CardStatusBadge(
                                label: badgeLabel,
                                color: badgeColor,
                                backgroundColor: badgeColor.withValues(
                                  alpha: 0.1,
                                ),
                              ),
                              summaryItems: [
                                if (item.phone != null &&
                                    item.phone!.isNotEmpty)
                                  CardSummaryItem(
                                    label: 'Phone',
                                    value: item.phone!,
                                  ),
                                CardSummaryItem(
                                  label: 'Debits',
                                  value: item.totalDebits.format(),
                                ),
                                CardSummaryItem(
                                  label: 'Credits',
                                  value: item.totalCredits.format(),
                                ),
                              ],
                              detailFields: [
                                CardDetailField(
                                  label: 'Party Name',
                                  value: item.partyName,
                                ),
                                CardDetailField(
                                  label: 'Business Role',
                                  value: item.roleLabel,
                                ),
                                CardDetailField(
                                  label: 'Phone Number',
                                  value: item.phone ?? '—',
                                ),
                                CardDetailField(
                                  label: 'Total Debits (+) (PKR)',
                                  value: item.totalDebits.format(),
                                ),
                                CardDetailField(
                                  label: 'Total Credits (-) (PKR)',
                                  value: item.totalCredits.format(),
                                ),
                                CardDetailField(
                                  label: 'Net Signed Balance',
                                  value: item.signedBalance.format(),
                                  valueColor: badgeColor,
                                  isEmphasized: true,
                                ),
                                CardDetailField(
                                  label: 'Balance Position',
                                  value: badgeLabel,
                                  valueColor: badgeColor,
                                ),
                              ],
                              actions: [
                                OutlinedButton.icon(
                                  key: ValueKey(
                                    'open_statement_${item.partyId.value}',
                                  ),
                                  icon: const Icon(
                                    LucideIcons.fileText,
                                    size: 14,
                                  ),
                                  label: const Text('View Statement'),
                                  onPressed: () => setState(() {
                                    _selectedPartyId = item.partyId;
                                    _visibleLedgerRows = _ledgerPageSize;
                                  }),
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
      ),
    );
  }

  Widget _buildDealershipSummaryCards(DealershipPartyLedgerSummary summary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 36) / 4;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildKpiCard(
              title: 'TOTAL PARTIES',
              value: '${summary.totalPartiesCount}',
              subtitle:
                  '${summary.receivablePartiesCount} Recv | ${summary.payablePartiesCount} Pay | ${summary.settledPartiesCount} Settled',
              icon: LucideIcons.users,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _buildKpiCard(
              title: 'TOTAL RECEIVABLES',
              value: summary.totalReceivables.format(),
              subtitle: 'Owed by customers (+ balances)',
              icon: LucideIcons.arrowDownLeft,
              accentColor: ErpColors.success,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _buildKpiCard(
              title: 'TOTAL PAYABLES',
              value: summary.totalPayables.format(),
              subtitle: 'Owed to suppliers (- balances)',
              icon: LucideIcons.arrowUpRight,
              accentColor: ErpColors.error,
              width: cardWidth.clamp(200.0, 320.0),
            ),
            _buildKpiCard(
              title: 'NET DEALERSHIP POSITION',
              value: summary.netDealershipPosition.format(),
              subtitle: summary.netDealershipPosition.isPositive
                  ? 'Net Receivable (+)'
                  : summary.netDealershipPosition.isNegative
                  ? 'Net Payable (-)'
                  : 'Balanced position',
              icon: LucideIcons.scale,
              accentColor: summary.netDealershipPosition.isPositive
                  ? ErpColors.success
                  : summary.netDealershipPosition.isNegative
                  ? ErpColors.error
                  : ErpColors.navy,
              width: cardWidth.clamp(200.0, 320.0),
            ),
          ],
        );
      },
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
