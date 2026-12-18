import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/widgets/erp_components.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../payments/ui/owner_drawing_screen.dart';
import '../../reports/export/report_export_dialog.dart';
import '../../reports/export/report_export_models.dart';
import '../providers/expense_providers.dart';
import 'add_general_expense_screen.dart';
import '../../corrections/ui/transaction_correction_action.dart';
import '../../settings/ui/financial_reversal_screen.dart';

/// Screen for recording, viewing, and tracking itemized paid general operating expenses (CT-052)
/// and Owner Drawings (CT-053).
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  String _searchQuery = '';
  DateTimeRange? _dateRange;

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _dateRange,
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  Future<void> _exportExpenses(
    List<ExpenseVoucher> vouchers,
    Map<String, OwnedAccount> accountsMap,
  ) {
    final scope = formatDateRangeLabel(_dateRange);
    return showReportExportDialog(
      context: context,
      ref: ref,
      title: 'General Expenses Report',
      dateScopeLabel: scope,
      recordCount: vouchers.length,
      suggestedFileName:
          'General_Expenses_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      buildDocument: (profile) {
        var totalPaisa = 0;
        for (final v in vouchers) {
          if (!v.isReversed) totalPaisa += v.totalAmount.paisa;
        }
        return ReportExportDocument(
          metadata: ReportExportMetadata(
            title: 'General Expenses Report',
            subtitle: 'Itemized paid general operating expenses',
            ticketCode: 'CT-052',
            profile: profile,
            dateScopeLabel: scope,
          ),
          columns: const [
            ReportTableColumn(header: 'Date'),
            ReportTableColumn(header: 'Account'),
            ReportTableColumn(header: 'Categories'),
            ReportTableColumn(header: 'Description'),
            ReportTableColumn(header: 'Status'),
            ReportTableColumn(
              header: 'Amount',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
          ],
          rows: [
            for (final v in vouchers)
              ReportTableRow(
                cells: [
                  ReportCell.text(v.expenseDate.formatIso()),
                  ReportCell.text(
                    v.isOnAccount
                        ? 'On Account'
                        : (accountsMap[v.accountId?.value.toLowerCase()]
                                  ?.label ??
                              v.accountId?.value ??
                              '—'),
                  ),
                  ReportCell.text(
                    v.lines.map((l) => l.category.displayName).join(', '),
                  ),
                  ReportCell.text(v.description ?? '—'),
                  ReportCell.text(v.isReversed ? 'Reversed' : 'Posted'),
                  ReportCell.numeric(
                    v.totalAmount.paisa / 100.0,
                    formatted: v.totalAmount.formatPkr(),
                  ),
                ],
              ),
          ],
          totalsRow: ReportTableRow(
            isTotal: true,
            cells: [
              ReportCell.text('TOTAL (${vouchers.length})', isBold: true),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.numeric(
                totalPaisa / 100.0,
                formatted: PkrAmount.fromPaisa(totalPaisa).formatPkr(),
                isBold: true,
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(generalExpensesStreamProvider);
    final accountsAsync = ref.watch(ownedAccountsStreamProvider);

    final accountsMap = accountsAsync.maybeWhen(
      data: (accounts) => {
        for (final a in accounts) a.id.value.toLowerCase(): a,
      },
      orElse: () => <String, OwnedAccount>{},
    );

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 12.0 : ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Title and Action Buttons
          if (isMobile) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Expenses',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'General & operational costs',
                            style: TextStyle(
                              color: ErpColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openAddExpense(context),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('Add Expense'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _openOwnerDrawingScreen(context),
                  icon: const Icon(LucideIcons.userMinus, size: 14),
                  label: const Text('Record Owner Drawing'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ErpColors.navy,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Wrap(
              spacing: 16,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Expenses & Drawings',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Record itemized business expenses. Manage personal withdrawals under Bank & Cash.',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openOwnerDrawingScreen(context),
                      icon: const Icon(LucideIcons.userMinus, size: 16),
                      label: const Text('Owner Drawing'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ErpColors.navy,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openAddExpense(context),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('Record Expense'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.navy,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),

          // Body: Summary & List
          expensesAsync.when(
            data: (vouchers) {
              final filtered = vouchers.where((v) {
                if (_dateRange != null) {
                  final dt = v.expenseDate.toDateTime();
                  if (dt.isBefore(_dateRange!.start) ||
                      dt.isAfter(
                        _dateRange!.end.add(const Duration(days: 1)),
                      )) {
                    return false;
                  }
                }
                if (_searchQuery.trim().isEmpty) return true;
                final query = _searchQuery.toLowerCase();
                final descMatch =
                    v.description?.toLowerCase().contains(query) ?? false;
                final dateMatch = v.expenseDate
                    .formatHuman()
                    .toLowerCase()
                    .contains(query);
                final lineMatch = v.lines.any(
                  (l) =>
                      l.category.displayName.toLowerCase().contains(query) ||
                      (l.notes?.toLowerCase().contains(query) ?? false),
                );
                return descMatch || dateMatch || lineMatch;
              }).toList();

              final totalPaisa = vouchers.fold<int>(
                0,
                (sum, v) => sum + (v.isReversed ? 0 : v.totalAmount.paisa),
              );
              final totalExpense = PkrAmount.fromPaisa(totalPaisa);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Summary cards
                  _buildSummaryCards(
                    totalExpense: totalExpense,
                    voucherCount: vouchers.where((v) => !v.isReversed).length,
                    accountsCount: accountsMap.length,
                  ),
                  const SizedBox(height: 20),

                  // Search & Date Range & Export Bar
                  if (vouchers.isNotEmpty) ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 680;
                        final searchField = TextField(
                          decoration: InputDecoration(
                            hintText: 'Search by description, date, category or notes...',
                            prefixIcon: const Icon(
                              LucideIcons.search,
                              size: 18,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(LucideIcons.x, size: 16),
                                    onPressed: () =>
                                        setState(() => _searchQuery = ''),
                                  )
                                : null,
                            isDense: true,
                          ),
                          onChanged: (val) =>
                              setState(() => _searchQuery = val),
                        );
                        final controls = Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ReportDateRangeControl(
                              dateRange: _dateRange,
                              onPick: _pickDateRange,
                              onReset: () => setState(() => _dateRange = null),
                            ),
                            ReportExportButton(
                              onPressed: () =>
                                  _exportExpenses(filtered, accountsMap),
                            ),
                          ],
                        );
                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              searchField,
                              const SizedBox(height: 10),
                              controls,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: searchField),
                            const SizedBox(width: 12),
                            controls,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Vouchers Content
                  if (vouchers.isEmpty)
                    _buildEmptyState(context)
                  else if (filtered.isEmpty)
                    _buildNoResultsState()
                  else
                    _buildVouchersList(filtered, accountsMap),
                ],
              );
            },
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, _) => Card(
              color: ErpColors.error.withValues(alpha: 0.1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Error loading expenses: $err',
                  style: const TextStyle(color: ErpColors.error),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCards({
    required PkrAmount totalExpense,
    required int voucherCount,
    required int accountsCount,
  }) {
    return ErpMetricGrid(
      metrics: [
        ErpMetric(
          'Total General Expenses',
          totalExpense.formatPkr(),
          LucideIcons.receipt,
          color: ErpColors.error,
        ),
        ErpMetric(
          'Overhead Vouchers',
          '$voucherCount',
          LucideIcons.fileSpreadsheet,
          color: ErpColors.navy,
        ),
        ErpMetric(
          'Available Accounts',
          '$accountsCount',
          LucideIcons.wallet,
          color: ErpColors.amberDark,
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 48),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: ErpColors.canvas,
            borderRadius: BorderRadius.circular(ErpRadii.control),
            border: Border.all(color: ErpColors.border),
          ),
          child: Column(
            children: [
              const Icon(LucideIcons.receipt, size: 40, color: ErpColors.muted),
              const SizedBox(height: 12),
              const Text(
                'No expense vouchers recorded',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ErpColors.charcoal,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Record general office expenses or owner capital withdrawals.',
                style: TextStyle(fontSize: 13, color: ErpColors.muted),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _openAddExpense(context),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Record First Expense'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ErpColors.navy,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoResultsState() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              const Icon(LucideIcons.searchX, size: 36, color: ErpColors.muted),
              const SizedBox(height: 10),
              Text(
                'No matching expenses for "$_searchQuery"',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: ErpColors.charcoal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVouchersList(
    List<ExpenseVoucher> vouchers,
    Map<String, OwnedAccount> accountsMap,
  ) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: vouchers.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final voucher = vouchers[index];
        final account = voucher.accountId != null
            ? accountsMap[voucher.accountId!.value.toLowerCase()]
            : null;
        final accountLabel = voucher.isOnAccount
            ? 'On Account'
            : (account != null
                  ? '${account.label} (${account.type == OwnedAccountType.cash ? "Cash" : "Bank"})'
                  : 'Account (${voucher.accountId?.value.substring(0, 8) ?? "N/A"}...)');

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: Date, Account, Amount
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: ErpColors.navy.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(ErpRadii.control),
                      ),
                      child: const Icon(
                        LucideIcons.receipt,
                        color: ErpColors.navy,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                voucher.expenseDate.formatHuman(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      (voucher.isOnAccount
                                              ? ErpColors.warning
                                              : ErpColors.success)
                                          .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(
                                    ErpRadii.small,
                                  ),
                                ),
                                child: Text(
                                  voucher.isOnAccount ? 'On account' : 'PAID',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: voucher.isOnAccount
                                        ? ErpColors.warning
                                        : ErpColors.success,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                LucideIcons.wallet,
                                size: 12,
                                color: ErpColors.muted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                accountLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: ErpColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Text(
                      voucher.totalAmount.formatPkr(),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: ErpColors.navy,
                      ),
                    ),
                  ],
                ),

                if (voucher.isReversed)
                  const Text(
                    'Reversed',
                    style: TextStyle(color: ErpColors.error),
                  )
                else
                  Align(
                    alignment: Alignment.centerRight,
                    child: TransactionCorrectionAction(
                      operationId: voucher.operationId.value,
                    ),
                  ),

                if (voucher.description != null &&
                    voucher.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    voucher.description!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: ErpColors.charcoal,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 8),

                // Itemized Lines
                Text(
                  'Itemized Lines (${voucher.lines.length})',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: ErpColors.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: voucher.lines.map((line) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: ErpColors.canvas,
                        borderRadius: BorderRadius.circular(ErpRadii.control),
                        border: Border.all(color: ErpColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            line.category.displayName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            line.amount.formatPkr(),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: ErpColors.navy,
                            ),
                          ),
                          if (line.notes != null && line.notes!.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text(
                              '(${line.notes})',
                              style: const TextStyle(
                                fontSize: 11,
                                color: ErpColors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openAddExpense(BuildContext context) {
    AddGeneralExpenseScreen.open(context);
  }

  void _openOwnerDrawingScreen(BuildContext context) {
    OwnerDrawingScreen.open(context);
  }
}
