import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/types/business_date.dart';
import '../../deals/ui/deal_ledger_details_dialog.dart';
import '../../payments/ui/make_payment_screen.dart';
import '../../payments/ui/receive_payment_screen.dart';
import '../../reports/export/report_export_dialog.dart';
import '../../reports/export/report_export_models.dart';
import '../../reports/providers/party_ledger_report_providers.dart';
import '../../reports/ui/party_ledger_pdf_actions.dart';
import '../models/party.dart';
import '../../settings/ui/financial_reversal_screen.dart';

/// Workspace page displaying the authoritative unified signed ledger statement for a party (CT-043 / FN-01).
///
/// Invariants:
/// - Deterministic running balance:
///   - Positive (+) = Receivable (party owes dealer money).
///   - Negative (-) = Payable / Advance position (dealer owes party money).
///   - Zero (0) = Settled.
/// - Every transaction row displays date, description, debit (+), credit (-), signed effect, and running signed balance.
/// - Unreferenced vouchers and deal-referenced vouchers both contribute to the party's unified signed ledger (FN-04).
class PartyLedgerScreen extends ConsumerStatefulWidget {
  const PartyLedgerScreen({super.key, required this.party});

  final Party party;

  /// Opens the party ledger workspace page.
  static Future<void> open(BuildContext context, {required Party party}) {
    return ErpWorkflowScreen.open<void>(
      context,
      routeName: '/parties/${party.id.value}/ledger',
      builder: (ctx) => PartyLedgerScreen(party: party),
    );
  }

  @override
  ConsumerState<PartyLedgerScreen> createState() => _PartyLedgerScreenState();
}

class _PartyLedgerScreenState extends ConsumerState<PartyLedgerScreen> {
  static const _pageSize = 20;
  int _visibleRows = _pageSize;
  DateTimeRange? _dateRange;
  bool _exportingDetailedPdf = false;

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _dateRange,
    );
    if (picked != null) {
      setState(() {
        _dateRange = picked;
        _visibleRows = _pageSize;
      });
    }
  }

  List<PartyLedgerEntry> _filterEntries(List<PartyLedgerEntry> entries) {
    if (_dateRange == null) return entries;
    return entries.where((e) {
      final dt = DateTime.tryParse(e.accountingDate);
      if (dt == null) return true;
      return !dt.isBefore(_dateRange!.start) &&
          !dt.isAfter(_dateRange!.end.add(const Duration(days: 1)));
    }).toList();
  }

  Future<void> _exportPartyLedger(
    Party party,
    PartyLedgerStatement statement,
    List<PartyLedgerEntry> entries,
  ) {
    final scope = formatDateRangeLabel(_dateRange);
    return showReportExportDialog(
      context: context,
      ref: ref,
      title: 'Party Ledger — ${party.name}',
      dateScopeLabel: scope,
      recordCount: entries.length,
      suggestedFileName:
          'Party_Ledger_${party.name.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      buildDocument: (profile) => ReportExportDocument(
        metadata: ReportExportMetadata(
          title: 'Party Ledger — ${party.name}',
          subtitle: 'Unified signed party ledger statement',
          ticketCode: 'CT-043',
          profile: profile,
          dateScopeLabel: scope,
        ),
        columns: const [
          ReportTableColumn(header: 'Date'),
          ReportTableColumn(header: 'Description'),
          ReportTableColumn(
            header: 'Debit (+)',
            alignment: ReportColumnAlignment.right,
            isNumeric: true,
          ),
          ReportTableColumn(
            header: 'Credit (-)',
            alignment: ReportColumnAlignment.right,
            isNumeric: true,
          ),
          ReportTableColumn(
            header: 'Signed Effect',
            alignment: ReportColumnAlignment.right,
            isNumeric: true,
          ),
          ReportTableColumn(
            header: 'Running Balance',
            alignment: ReportColumnAlignment.right,
            isNumeric: true,
          ),
        ],
        rows: [
          for (final e in entries)
            ReportTableRow(
              cells: [
                ReportCell.text(e.accountingDate),
                ReportCell.text(e.entryMemo),
                ReportCell.numeric(
                  e.debit.paisa / 100.0,
                  formatted: e.debit.paisa > 0 ? e.debit.formatPkr() : '—',
                ),
                ReportCell.numeric(
                  e.credit.paisa / 100.0,
                  formatted: e.credit.paisa > 0 ? e.credit.formatPkr() : '—',
                ),
                ReportCell.numeric(
                  e.signedEffect.paisa / 100.0,
                  formatted: e.signedEffect.formatPkr(),
                ),
                ReportCell.numeric(
                  e.runningSignedBalance.paisa / 100.0,
                  formatted: e.runningSignedBalance.formatPkr(),
                ),
              ],
            ),
        ],
        totalsRow: ReportTableRow(
          isTotal: true,
          cells: [
            ReportCell.text('CLOSING (${entries.length})', isBold: true),
            ReportCell.text(''),
            ReportCell.numeric(
              statement.totalDebits.paisa / 100.0,
              formatted: statement.totalDebits.formatPkr(),
              isBold: true,
            ),
            ReportCell.numeric(
              statement.totalCredits.paisa / 100.0,
              formatted: statement.totalCredits.formatPkr(),
              isBold: true,
            ),
            ReportCell.text(''),
            ReportCell.numeric(
              statement.closingSignedBalance.paisa / 100.0,
              formatted: statement.closingSignedBalance.formatPkr(),
              isBold: true,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportDetailedStatementPdf() async {
    if (_exportingDetailedPdf) return;
    setState(() => _exportingDetailedPdf = true);
    try {
      final fromDate = _dateRange == null
          ? null
          : BusinessDate.fromDateTime(_dateRange!.start);
      final toDate = _dateRange == null
          ? null
          : BusinessDate.fromDateTime(_dateRange!.end);
      final statement = await ref.read(
        partyDetailedLedgerStreamProvider((
          partyId: widget.party.id,
          fromDate: fromDate,
          toDate: toDate,
        )).future,
      );
      await exportDetailedPartyLedgerPdf(ref, statement);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not export detailed statement: $error'),
          backgroundColor: ErpColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _exportingDetailedPdf = false);
    }
  }

  @override
  void didUpdateWidget(covariant PartyLedgerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.party.id != widget.party.id) _visibleRows = _pageSize;
  }

  @override
  Widget build(BuildContext context) {
    final party = widget.party;
    final statementAsync = ref.watch(
      partyLedgerStatementStreamProvider(party.id),
    );
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final pagePad = isMobile ? 12.0 : 24.0;

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Party ledger',
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(pagePad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              _buildHeader(context),
              const SizedBox(height: 20),

              // Summary KPI Cards
              statementAsync.when(
                loading: () => const Center(child: LinearProgressIndicator()),
                error: (err, _) => Text(
                  'Error loading ledger: $err',
                  style: const TextStyle(color: ErpColors.error),
                ),
                data: (statement) => _buildSummaryCards(statement),
              ),
              const SizedBox(height: 20),

              // Ledger Transactions Table
              statementAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                  child: Text(
                    'Failed to load ledger: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
                data: (statement) {
                  final filteredEntries = _filterEntries(statement.entries);
                  final filteredStatement = PartyLedgerStatement(
                    partyId: statement.partyId,
                    entries: filteredEntries,
                    totalDebits: statement.totalDebits,
                    totalCredits: statement.totalCredits,
                    closingSignedBalance: statement.closingSignedBalance,
                    totalPurchasedWeight: statement.totalPurchasedWeight,
                    totalSoldWeight: statement.totalSoldWeight,
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ReportDateRangeControl(
                            dateRange: _dateRange,
                            onPick: _pickDateRange,
                            onReset: () => setState(() => _dateRange = null),
                          ),
                          ReportExportButton(
                            onPressed: () => _exportPartyLedger(
                              party,
                              statement,
                              filteredEntries,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey(
                              'party_ledger_detailed_pdf_button',
                            ),
                            tooltip: 'Detailed statement (PDF)',
                            icon: _exportingDetailedPdf
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(LucideIcons.printer),
                            onPressed: _exportingDetailedPdf
                                ? null
                                : _exportDetailedStatementPdf,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildTransactionsView(filteredStatement),
                      if (filteredEntries.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _buildLoadMore(filteredEntries.length),
                      ],
                    ],
                  );
                },
              ),

              const SizedBox(height: 16),
              // Footer
              ErpResponsiveRow(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Sales and payments made increase the net balance; purchases and receipts reduce it.',
                      style: TextStyle(fontSize: 12, color: ErpColors.muted),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Back'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final party = widget.party;
    return ErpResponsiveRow(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ErpResponsiveRow(
                children: [
                  const Icon(
                    LucideIcons.bookOpen,
                    size: 22,
                    color: ErpColors.navy,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      party.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (party.phone != null && party.phone!.isNotEmpty)
                    ErpResponsiveRow(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.phone,
                          size: 13,
                          color: ErpColors.slate,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          party.phone!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: ErpColors.slate,
                          ),
                        ),
                      ],
                    ),
                  if (party.isSupplier) _buildTag('Supplier', ErpColors.info),
                  if (party.isCustomer)
                    _buildTag('Customer', ErpColors.success),
                  if (party.isTransporter)
                    _buildTag('Transporter', ErpColors.amber),
                  if (party.isServiceProvider)
                    _buildTag('Service provider', ErpColors.navy),
                  if (party.isMiner) _buildTag('Miner', ErpColors.slate),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),

        // Quick Action Buttons
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (party.isCustomer || !party.isSupplier)
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.arrowDownLeft, size: 14),
                label: const Text('Receive Payment'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ErpColors.success,
                  side: const BorderSide(color: ErpColors.success),
                ),
                onPressed: () {
                  ReceivePaymentScreen.open(
                    context,
                    preselectedPartyId: party.id,
                  );
                },
              ),
            if (widget.party.canReceivePayments)
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.arrowUpRight, size: 14),
                label: const Text('Pay'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ErpColors.error,
                  side: const BorderSide(color: ErpColors.error),
                ),
                onPressed: () {
                  MakePaymentScreen.open(
                    context,
                    preselectedPartyId: widget.party.id,
                    preselectedDealId: null,
                  );
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryCards(PartyLedgerStatement statement) {
    final balance = statement.closingSignedBalance;
    final isPositive = statement.isReceivable;
    final isNegative = statement.isPayable;

    final balanceColor = isPositive
        ? ErpColors.success
        : isNegative
        ? ErpColors.error
        : ErpColors.charcoal;

    final statusText = widget.party.isPayeeRole
        ? (isPositive
              ? 'Advance paid (Party owes us)'
              : isNegative
              ? 'Payable (We owe party)'
              : 'Settled (Zero balance)')
        : (isPositive
              ? 'Receivable (Party owes dealer)'
              : isNegative
              ? 'Payable / Advance (Dealer owes party)'
              : 'Settled (Zero balance)');

    final formattedBalance = formatPartyBalanceDisplay(
      balance,
      isPayeeStyle: widget.party.isPayeeRole,
      useShortPkr: true,
    );

    return ErpMetricGrid(
      columns: 2,
      metrics: [
        ErpMetric(
          'Total Debits (+)',
          statement.totalDebits.format(),
          LucideIcons.plusCircle,
          color: ErpColors.navy,
          subtitle: 'Sales & Payments Made',
        ),
        ErpMetric(
          'Total Credits (-)',
          statement.totalCredits.format(),
          LucideIcons.minusCircle,
          color: ErpColors.slate,
          subtitle: 'Purchases & Receipts Collected',
        ),
        ErpMetric(
          'Closing Net Balance',
          formattedBalance,
          LucideIcons.scale,
          color: balanceColor,
          subtitle: statusText,
        ),
        ErpMetric(
          'Total Transactions',
          '${statement.entryCount} Entries',
          LucideIcons.receipt,
          color: ErpColors.navy,
          subtitle: 'Authoritative ledger records',
        ),
        ErpMetric(
          'Total Ton Sold',
          statement.totalSoldWeight.format(),
          LucideIcons.trendingUp,
          color: ErpColors.success,
          subtitle: 'Finalized sales to this party',
        ),
        ErpMetric(
          'Total Ton Purchased',
          statement.totalPurchasedWeight.format(),
          LucideIcons.trendingDown,
          color: ErpColors.navy,
          subtitle: 'Posted purchases from this party',
        ),
      ],
    );
  }

  Widget _buildTransactionsView(PartyLedgerStatement statement) {
    if (statement.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.fileSpreadsheet,
              size: 48,
              color: ErpColors.slate.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            const Text(
              'No posted ledger transactions found for this party.',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: ErpColors.slate,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Transactions appear here automatically when purchases, sales, or payments are confirmed.',
              style: TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final visibleEntries = statement.entries.reversed
            .take(_visibleRows)
            .toList();

        if (constraints.maxWidth >= 900) {
          return Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(ErpRadii.control),
              border: Border.all(color: ErpColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(ErpRadii.control),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: constraints.maxWidth > 720
                        ? constraints.maxWidth
                        : 720,
                  ),
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(
                      ErpColors.surfaceLow,
                    ),
                    dataRowMinHeight: 56,
                    dataRowMaxHeight: 88,
                    horizontalMargin: 16,
                    columnSpacing: 20,
                    columns: const [
                      DataColumn(
                        label: Text(
                          'Date',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Description',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Debit (+)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        numeric: true,
                      ),
                      DataColumn(
                        label: Text(
                          'Credit (-)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        numeric: true,
                      ),
                      DataColumn(
                        label: Text(
                          'Net Effect',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        numeric: true,
                      ),
                      DataColumn(
                        label: Text(
                          'Running Balance',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        numeric: true,
                      ),
                      DataColumn(label: Text('Actions')),
                    ],
                    rows: visibleEntries.map((entry) {
                      final effect = entry.signedEffect;
                      final isPositiveEffect = entry.isPositiveEffect;
                      final isNegativeEffect = entry.isNegativeEffect;

                      final effectColor = isPositiveEffect
                          ? ErpColors.success
                          : isNegativeEffect
                          ? ErpColors.error
                          : ErpColors.slate;

                      final effectLabel = isPositiveEffect
                          ? '+${effect.format()}'
                          : effect.format();

                      final runningBal = entry.runningSignedBalance;
                      final runningColor = runningBal.isPositive
                          ? ErpColors.success
                          : runningBal.isNegative
                          ? ErpColors.error
                          : ErpColors.charcoal;

                      final runningLabel = formatPartyBalanceDisplay(
                        runningBal,
                        isPayeeStyle: widget.party.isPayeeRole,
                        useShortPkr: true,
                      );

                      return DataRow(
                        cells: [
                          DataCell(
                            Text(
                              entry.accountingDate,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          DataCell(
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.entryMemo,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (entry.lineMemo != null &&
                                    entry.lineMemo!.isNotEmpty)
                                  Text(
                                    entry.lineMemo!,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: ErpColors.muted,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                if (entry.linkedDealId != null)
                                  InkWell(
                                    key: ValueKey(
                                      entry.isPurchaseMovement
                                          ? 'view_purchase_deal_${entry.linkedDealId!.value}'
                                          : 'view_sale_deal_${entry.linkedDealId!.value}',
                                    ),
                                    onTap: () => DealLedgerDetailsDialog.open(
                                      context,
                                      entry.linkedDealId!,
                                    ),
                                    child: Text(
                                      entry.isPurchaseMovement
                                          ? 'View purchase ${entry.linkedDealNumber}'
                                          : 'View deal ${entry.linkedDealNumber}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: ErpColors.navy,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          DataCell(
                            Text(
                              entry.debit.isPositive
                                  ? entry.debit.format()
                                  : '—',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ErpColors.navy,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              entry.credit.isPositive
                                  ? entry.credit.format()
                                  : '—',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ErpColors.slate,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              effectLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: effectColor,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              runningLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: runningColor,
                              ),
                            ),
                          ),
                          DataCell(
                            ReverseTransactionAction(
                              entryId: entry.entryId,
                              compact: true,
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: visibleEntries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final entry = visibleEntries[index];
            final effect = entry.signedEffect;
            final isPositiveEffect = entry.isPositiveEffect;
            final isNegativeEffect = entry.isNegativeEffect;

            final effectColor = isPositiveEffect
                ? ErpColors.success
                : isNegativeEffect
                ? ErpColors.error
                : ErpColors.slate;

            final effectLabel = isPositiveEffect
                ? '+${effect.format()}'
                : effect.format();

            final runningBal = entry.runningSignedBalance;
            final runningColor = runningBal.isPositive
                ? ErpColors.success
                : runningBal.isNegative
                ? ErpColors.error
                : ErpColors.charcoal;

            final runningLabel = formatPartyBalanceDisplay(
              runningBal,
              isPayeeStyle: widget.party.isPayeeRole,
              useShortPkr: true,
            );

            return ExpandableDataCard(
              title: entry.entryMemo,
              subtitle: 'Date: ${entry.accountingDate}',
              leadingIcon: isPositiveEffect
                  ? LucideIcons.arrowDownLeft
                  : LucideIcons.arrowUpRight,
              primaryAmount: runningLabel,
              primaryAmountColor: runningColor,
              statusBadge: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: effectColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: effectColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  effectLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: effectColor,
                  ),
                ),
              ),
              summaryItems: [
                if (entry.lineMemo != null && entry.lineMemo!.isNotEmpty)
                  CardSummaryItem(label: 'Note', value: entry.lineMemo!),
              ],
              detailFields: [
                CardDetailField(label: 'Date', value: entry.accountingDate),
                CardDetailField(label: 'Description', value: entry.entryMemo),
                if (entry.lineMemo != null && entry.lineMemo!.isNotEmpty)
                  CardDetailField(label: 'Line Memo', value: entry.lineMemo!),
                CardDetailField(
                  label: 'Debit (+)',
                  value: entry.debit.isPositive ? entry.debit.format() : '—',
                  valueColor: ErpColors.navy,
                ),
                CardDetailField(
                  label: 'Credit (-)',
                  value: entry.credit.isPositive ? entry.credit.format() : '—',
                  valueColor: ErpColors.slate,
                ),
                CardDetailField(
                  label: 'Net Effect',
                  value: effectLabel,
                  valueColor: effectColor,
                  isEmphasized: true,
                ),
                CardDetailField(
                  label: 'Running Balance',
                  value: runningLabel,
                  valueColor: runningColor,
                  isEmphasized: true,
                ),
              ],
              actions: [
                ReverseTransactionAction(entryId: entry.entryId),
                if (entry.linkedDealId != null)
                  OutlinedButton.icon(
                    key: ValueKey(
                      entry.isPurchaseMovement
                          ? 'view_purchase_deal_${entry.linkedDealId!.value}'
                          : 'view_sale_deal_${entry.linkedDealId!.value}',
                    ),
                    onPressed: () => DealLedgerDetailsDialog.open(
                      context,
                      entry.linkedDealId!,
                    ),
                    icon: const Icon(LucideIcons.fileText, size: 14),
                    label: Text(
                      entry.isPurchaseMovement
                          ? 'View purchase ${entry.linkedDealNumber ?? ""}'
                          : 'View deal ${entry.linkedDealNumber ?? ""}',
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildLoadMore(int totalRows) {
    final shownRows = _visibleRows < totalRows ? _visibleRows : totalRows;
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
            key: const ValueKey('party_ledger_load_more'),
            onPressed: () => setState(() => _visibleRows += _pageSize),
            icon: const Icon(LucideIcons.chevronsDown, size: 16),
            label: const Text('Load 20 more'),
          ),
      ],
    );
  }

  Widget _buildTag(String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
