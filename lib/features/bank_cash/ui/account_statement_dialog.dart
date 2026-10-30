import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/types/business_date.dart';
import '../../payments/ui/owner_drawing_dialog.dart';
import '../../payments/ui/transfer_funds_dialog.dart';
import '../models/owned_account.dart';

/// Modal dialog displaying the authoritative running statement for an owned bank or cash account (CT-058 / Screen 18).
///
/// Invariants:
/// - Actual posted money movements only (opening balance, receipts, payments, transfers, expenses, drawings).
/// - Balance = Opening Balance + Debits (Money In) - Credits (Money Out).
/// - Source and destination transfers are clearly linked.
/// - Does not use sales revenue as cash balance.
/// - Pure read-only presentation with real-time reactive updates.
class AccountStatementDialog extends ConsumerStatefulWidget {
  const AccountStatementDialog({super.key, required this.account});

  final OwnedAccount account;

  /// Shows the account statement dialog modally.
  static Future<void> show(
    BuildContext context, {
    required OwnedAccount account,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AccountStatementDialog(account: account),
    );
  }

  @override
  ConsumerState<AccountStatementDialog> createState() =>
      _AccountStatementDialogState();
}

enum _DateFilterPreset { allTime, thisMonth, last30Days, custom }

class _AccountStatementDialogState
    extends ConsumerState<AccountStatementDialog> {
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

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 1040,
          maxHeight: 800,
          minWidth: 640,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              _buildHeader(context),
              const SizedBox(height: 16),

              // Filter Bar
              _buildFilterBar(),
              const SizedBox(height: 16),

              // Summary KPI Cards
              statementAsync.when(
                loading: () => const Center(child: LinearProgressIndicator()),
                error: (err, _) => Text(
                  'Error loading statement: $err',
                  style: const TextStyle(color: ErpColors.error),
                ),
                data: (statement) => _buildSummaryCards(statement),
              ),
              const SizedBox(height: 16),

              // Transactions Table
              Expanded(
                child: statementAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(
                    child: Text(
                      'Failed to load statement: $err',
                      style: const TextStyle(color: ErpColors.error),
                    ),
                  ),
                  data: (statement) => _buildTransactionsView(statement),
                ),
              ),

              const SizedBox(height: 16),

              // Footer
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'CT-058 Invariant: Owned account statement from immutable movements. Sales revenue is not inferred as cash balance.',
                      style: TextStyle(fontSize: 12, color: ErpColors.muted),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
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
    final account = widget.account;
    final isCash = account.type == OwnedAccountType.cash;

    return Row(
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
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isCash ? 'Cash in Hand' : 'Bank Account',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isCash ? ErpColors.amberDark : ErpColors.navy,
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
                style: const TextStyle(fontSize: 13, color: ErpColors.slate),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.arrowLeftRight, size: 14),
              label: const Text('Transfer'),
              onPressed: () => TransferFundsDialog.show(context),
            ),
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.userMinus, size: 14),
              label: const Text('Drawing'),
              onPressed: () => OwnerDrawingDialog.show(context),
            ),
            IconButton(
              icon: const Icon(LucideIcons.x, size: 20),
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFilterBar() {
    return Container(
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
          if (_fromDate != null || _toDate != null)
            Row(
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

  Widget _buildSummaryCards(AccountStatement statement) {
    return Row(
      children: [
        // Opening Balance
        Expanded(
          child: _SummaryBox(
            title: 'Opening Balance',
            value: statement.openingBalance.formatPkr(),
            subtitle: _fromDate != null
                ? 'Prior to ${_fromDate!.formatIso()}'
                : 'At account creation',
            color: ErpColors.slate,
          ),
        ),
        const SizedBox(width: 10),

        // Total Debits (Money In)
        Expanded(
          child: _SummaryBox(
            title: 'Money In (+)',
            value: statement.totalDebits.formatPkr(),
            subtitle: 'Receipts & Transfers In',
            color: ErpColors.success,
          ),
        ),
        const SizedBox(width: 10),

        // Total Credits (Money Out)
        Expanded(
          child: _SummaryBox(
            title: 'Money Out (-)',
            value: statement.totalCredits.formatPkr(),
            subtitle: 'Payments, Drawings & Expenses',
            color: ErpColors.error,
          ),
        ),
        const SizedBox(width: 10),

        // Closing Balance
        Expanded(
          child: _SummaryBox(
            title: 'Closing Balance',
            value: statement.closingBalance.formatPkr(),
            subtitle: 'Reconciled Ledger Total',
            color: statement.closingBalance.isNegative
                ? ErpColors.error
                : ErpColors.navy,
            isHighlight: true,
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionsView(AccountStatement statement) {
    if (statement.entries.isEmpty) {
      return Center(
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
            ),
            const SizedBox(height: 4),
            const Text(
              'Movements appear here automatically when customer receipts, supplier payments, transfers, or expenses are recorded.',
              style: TextStyle(fontSize: 12, color: ErpColors.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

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
              constraints: const BoxConstraints(minWidth: 860),
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(ErpColors.surfaceLow),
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
                      'Counterparty / Reference',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Money In (+)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    numeric: true,
                  ),
                  DataColumn(
                    label: Text(
                      'Money Out (-)',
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
                ],
                rows: statement.entries.map((entry) {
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
              fontSize: 16,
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
