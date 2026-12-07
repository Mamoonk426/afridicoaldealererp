import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/types/business_date.dart';
import '../../payments/ui/owner_drawing_screen.dart';
import '../../payments/ui/transfer_funds_screen.dart';
import '../../reports/export/report_export_dialog.dart';
import '../../reports/export/report_export_models.dart';
import '../models/owned_account.dart';
import '../../settings/ui/financial_reversal_screen.dart';

/// Workspace page displaying the authoritative running statement for an owned bank or cash account (CT-058 / Screen 18).
///
/// Invariants:
/// - Actual posted money movements only (opening balance, receipts, payments, transfers, expenses, drawings).
/// - Balance = Opening Balance + Debits (Money In) - Credits (Money Out).
/// - Source and destination transfers are clearly linked.
/// - Does not use sales revenue as cash balance.
/// - Pure read-only presentation with real-time reactive updates.
class AccountStatementScreen extends ConsumerStatefulWidget {
  const AccountStatementScreen({super.key, required this.account});

  final OwnedAccount account;

  /// Opens the account statement workspace page.
  static Future<void> open(
    BuildContext context, {
    required OwnedAccount account,
  }) {
    return ErpWorkflowScreen.open<void>(
      context,
      routeName: '/bank-cash/${account.id.value}/statement',
      builder: (ctx) => AccountStatementScreen(account: account),
    );
  }

  @override
  ConsumerState<AccountStatementScreen> createState() =>
      _AccountStatementScreenState();
}

enum _DateFilterPreset { allTime, thisMonth, last30Days, custom }

class _AccountStatementScreenState
    extends ConsumerState<AccountStatementScreen> {
  _DateFilterPreset _preset = _DateFilterPreset.allTime;
  BusinessDate? _fromDate;
  BusinessDate? _toDate;

  void _applyPreset(_DateFilterPreset preset) {
    final today = BusinessDate.today();
    setState(() {
      _preset = preset;
      switch (preset) {
        case _DateFilterPreset.allTime:
          _fromDate = null;
          _toDate = null;
          break;
        case _DateFilterPreset.thisMonth:
          final lastDay = DateTime(today.year, today.month + 1, 0).day;
          _fromDate = BusinessDate(today.year, today.month, 1);
          _toDate = BusinessDate(today.year, today.month, lastDay);
          break;
        case _DateFilterPreset.last30Days:
          final start = DateTime(
            today.year,
            today.month,
            today.day,
          ).subtract(const Duration(days: 30));
          _fromDate = BusinessDate(start.year, start.month, start.day);
          _toDate = today;
          break;
        case _DateFilterPreset.custom:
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
        _preset = _DateFilterPreset.custom;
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

  @override
  Widget build(BuildContext context) {
    final filter = AccountStatementFilter(
      accountId: widget.account.id,
      fromDate: _fromDate,
      toDate: _toDate,
    );
    final statementAsync = ref.watch(accountStatementStreamProvider(filter));

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Account statement',
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context),
                  const SizedBox(height: 16),
                  _buildFilterBar(statementAsync.valueOrNull),
                  const SizedBox(height: 16),
                  statementAsync.when(
                    loading: () =>
                        const Center(child: LinearProgressIndicator()),
                    error: (err, _) => Text(
                      'Error loading statement: $err',
                      style: const TextStyle(color: ErpColors.error),
                    ),
                    data: _buildSummaryCards,
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: statementAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                  child: Text(
                    'Failed to load statement: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
                data: _buildTransactionsView,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final account = widget.account;
    final isCash = account.type == OwnedAccountType.cash;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isCash ? LucideIcons.wallet : LucideIcons.landmark,
              size: 26,
              color: ErpColors.navy,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          account.label,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isCash
                              ? ErpColors.amber.withValues(alpha: 0.15)
                              : ErpColors.navy.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(ErpRadii.small),
                        ),
                        child: Text(
                          isCash ? 'Cash in Hand' : 'Bank Account',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isCash
                                ? ErpColors.amberDark
                                : ErpColors.navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isCash
                        ? 'Owned primary physical cash repository'
                        : '${account.bankName ?? 'Bank'} • Acc #${account.accountNumber ?? '—'}${account.iban != null ? ' • IBAN: ${account.iban}' : ''}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: ErpColors.slate,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(LucideIcons.arrowLeftRight, size: 14),
                label: const Text('Transfer'),
                onPressed: () => TransferFundsScreen.open(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(LucideIcons.userMinus, size: 14),
                label: const Text('Owner Drawing'),
                onPressed: () => OwnerDrawingScreen.open(context),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _exportStatement(AccountStatement statement) {
    final scope = (_fromDate != null || _toDate != null)
        ? '${_fromDate?.formatIso() ?? 'Start'} to ${_toDate?.formatIso() ?? 'Current'}'
        : 'All Time';
    return showReportExportDialog(
      context: context,
      ref: ref,
      title: 'Account Statement — ${widget.account.label}',
      dateScopeLabel: scope,
      recordCount: statement.entries.length,
      suggestedFileName:
          'Statement_${widget.account.label.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      buildDocument: (profile) => ReportExportDocument(
        metadata: ReportExportMetadata(
          title: 'Account Statement — ${widget.account.label}',
          subtitle: widget.account.bankName ?? 'Cash in Hand',
          ticketCode: 'CT-058',
          profile: profile,
          dateScopeLabel: scope,
        ),
        columns: const [
          ReportTableColumn(header: 'Date'),
          ReportTableColumn(header: 'Description'),
          ReportTableColumn(header: 'Counterparty / Ref'),
          ReportTableColumn(
            header: 'Money In (+)',
            alignment: ReportColumnAlignment.right,
            isNumeric: true,
          ),
          ReportTableColumn(
            header: 'Money Out (-)',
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
          for (final e in statement.entries)
            ReportTableRow(
              cells: [
                ReportCell.text(e.accountingDate),
                ReportCell.text(e.entryMemo),
                ReportCell.text(
                  e.partyName ?? e.counterAccountLabel ?? e.lineMemo ?? '—',
                ),
                ReportCell.numeric(
                  e.debit.paisa / 100.0,
                  formatted: e.debit.paisa > 0 ? e.debit.formatPkr() : '—',
                ),
                ReportCell.numeric(
                  e.credit.paisa / 100.0,
                  formatted: e.credit.paisa > 0 ? e.credit.formatPkr() : '—',
                ),
                ReportCell.numeric(
                  e.runningBalance.paisa / 100.0,
                  formatted: e.runningBalance.formatPkr(),
                ),
              ],
            ),
        ],
        totalsRow: ReportTableRow(
          isTotal: true,
          cells: [
            ReportCell.text(
              'CLOSING (${statement.entries.length})',
              isBold: true,
            ),
            ReportCell.text(''),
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
            ReportCell.numeric(
              statement.closingBalance.paisa / 100.0,
              formatted: statement.closingBalance.formatPkr(),
              isBold: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar(AccountStatement? statement) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
              _buildFilterChip('All Time', _DateFilterPreset.allTime),
              _buildFilterChip('This Month', _DateFilterPreset.thisMonth),
              _buildFilterChip('Last 30 Days', _DateFilterPreset.last30Days),
              _buildFilterChip(
                'Custom Range',
                _DateFilterPreset.custom,
                onTap: _pickCustomDateRange,
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_fromDate != null || _toDate != null)
                ErpResponsiveRow(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.calendar,
                      size: 14,
                      color: ErpColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Range: ${_fromDate?.formatIso() ?? 'Start'} to ${_toDate?.formatIso() ?? 'Current'}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ErpColors.charcoal,
                      ),
                    ),
                  ],
                ),
              ReportExportButton(
                onPressed: statement == null
                    ? null
                    : () => _exportStatement(statement),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    String label,
    _DateFilterPreset preset, {
    VoidCallback? onTap,
  }) {
    final isSelected = _preset == preset;
    return InkWell(
      onTap: onTap ?? () => _applyPreset(preset),
      borderRadius: BorderRadius.circular(ErpRadii.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? ErpColors.navy : Colors.white,
          borderRadius: BorderRadius.circular(ErpRadii.pill),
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

  Widget _buildSummaryCards(AccountStatement statement) {
    return ErpMetricGrid(
      metrics: [
        ErpMetric(
          'Opening Balance',
          statement.openingBalance.formatPkr(),
          LucideIcons.history,
          color: ErpColors.slate,
          subtitle: _fromDate != null
              ? 'Prior to ${_fromDate!.formatIso()}'
              : 'At account creation',
        ),
        ErpMetric(
          'Money In (+)',
          statement.totalDebits.formatPkr(),
          LucideIcons.arrowDownLeft,
          color: ErpColors.success,
          subtitle: 'Receipts & Transfers In',
        ),
        ErpMetric(
          'Money Out (-)',
          statement.totalCredits.formatPkr(),
          LucideIcons.arrowUpRight,
          color: ErpColors.error,
          subtitle: 'Payments, Drawings & Expenses',
        ),
        ErpMetric(
          'Closing Balance',
          statement.closingBalance.formatPkr(),
          LucideIcons.landmark,
          color: statement.closingBalance.isNegative
              ? ErpColors.error
              : ErpColors.navy,
          subtitle: 'Reconciled Ledger Total',
        ),
      ],
    );
  }

  Widget _buildTransactionsView(AccountStatement statement) {
    if (statement.entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.fileSpreadsheet,
                size: 48,
                color: ErpColors.slate.withValues(alpha: 0.3),
              ),
              const SizedBox(height: 12),
              const Text(
                'No posted money movements found for this account in the selected period.',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ErpColors.slate,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              const Text(
                'Movements appear here automatically when customer receipts, supplier payments, transfers, or expenses are recorded.',
                style: TextStyle(fontSize: 12, color: ErpColors.muted),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = viewportWidth >= 900;

    if (!isDesktop) {
      return Container(
        key: const ValueKey('account_statement_ledger'),
        child: Column(
          children: [
            for (var index = 0; index < statement.entries.length; index++) ...[
              if (index > 0) const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  final entry = statement.entries.reversed.elementAt(index);
                  final hasCounterparty =
                      entry.partyName != null ||
                      entry.counterAccountLabel != null;
                  final counterpartyDisplay = entry.partyName != null
                      ? entry.partyName!
                      : (entry.counterAccountLabel != null
                            ? 'Account: ${entry.counterAccountLabel!}'
                            : '—');

                  final inOutLabel = entry.isMoneyIn
                      ? '+${entry.debit.formatPkr()}'
                      : '-${entry.credit.formatPkr()}';
                  final inOutColor = entry.isMoneyIn
                      ? ErpColors.success
                      : ErpColors.charcoal;

                  return ExpandableDataCard(
                    title: entry.entryMemo,
                    subtitle: 'Date: ${entry.accountingDate}',
                    leadingIcon: entry.isMoneyIn
                        ? LucideIcons.arrowDownLeft
                        : LucideIcons.arrowUpRight,
                    primaryAmount: entry.runningBalance.formatPkr(),
                    primaryAmountColor: entry.runningBalance.isNegative
                        ? ErpColors.error
                        : ErpColors.navy,
                    statusBadge: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: inOutColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(
                          color: inOutColor.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        inOutLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: inOutColor,
                        ),
                      ),
                    ),
                    summaryItems: [
                      if (hasCounterparty)
                        CardSummaryItem(
                          label: 'Party',
                          value: counterpartyDisplay,
                        ),
                    ],
                    actions: [ReverseTransactionAction(entryId: entry.entryId)],
                    detailFields: [
                      CardDetailField(
                        label: 'Posting Date',
                        value: entry.accountingDate,
                      ),
                      CardDetailField(
                        label: 'Description',
                        value: entry.entryMemo,
                      ),
                      if (entry.lineMemo != null && entry.lineMemo!.isNotEmpty)
                        CardDetailField(
                          label: 'Line Memo',
                          value: entry.lineMemo!,
                        ),
                      CardDetailField(
                        label: 'Counterparty',
                        value: counterpartyDisplay,
                      ),
                      CardDetailField(
                        label: 'Money In (+)',
                        value: entry.isMoneyIn ? entry.debit.formatPkr() : '—',
                        valueColor: ErpColors.success,
                      ),
                      CardDetailField(
                        label: 'Money Out (-)',
                        value: entry.isMoneyOut
                            ? entry.credit.formatPkr()
                            : '—',
                        valueColor: ErpColors.charcoal,
                      ),
                      CardDetailField(
                        label: 'Running Balance',
                        value: entry.runningBalance.formatPkr(),
                        valueColor: entry.runningBalance.isNegative
                            ? ErpColors.error
                            : ErpColors.navy,
                        isEmphasized: true,
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      );
    }

    final pageWidth = viewportWidth > 1400 ? 1400.0 : viewportWidth;
    final tableWidth = pageWidth - 48 > 860 ? pageWidth - 48 : 860.0;
    return Container(
      key: const ValueKey('account_statement_ledger'),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 520),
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
            constraints: BoxConstraints(minWidth: tableWidth),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(ErpColors.surfaceLow),
              horizontalMargin: 16,
              columnSpacing: 20,
              columns: const [
                DataColumn(
                  label: Text(
                    'Date',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Description',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Counterparty / Reference',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Money In (+)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  numeric: true,
                ),
                DataColumn(
                  label: Text(
                    'Money Out (-)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  numeric: true,
                ),
                DataColumn(
                  label: Text(
                    'Running Balance',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  numeric: true,
                ),
                DataColumn(label: Text('Actions')),
              ],
              // The projection calculates each running balance oldest first.
              // Display the completed rows newest first without recalculating them.
              rows: statement.entries.reversed.map((entry) {
                final hasCounterparty =
                    entry.partyName != null ||
                    entry.counterAccountLabel != null;
                final counterpartyDisplay = entry.partyName != null
                    ? entry.partyName!
                    : (entry.counterAccountLabel != null
                          ? 'Account: ${entry.counterAccountLabel!}'
                          : '—');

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
                        ],
                      ),
                    ),
                    DataCell(
                      Text(
                        counterpartyDisplay,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: hasCounterparty
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: hasCounterparty
                              ? ErpColors.charcoal
                              : ErpColors.muted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DataCell(
                      Text(
                        entry.isMoneyIn ? entry.debit.formatPkr() : '—',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ErpColors.success,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        entry.isMoneyOut ? entry.credit.formatPkr() : '—',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ErpColors.charcoal,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        entry.runningBalance.formatPkr(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: entry.runningBalance.isNegative
                              ? ErpColors.error
                              : ErpColors.navy,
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
}
