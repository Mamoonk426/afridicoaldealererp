import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../payments/ui/owner_drawing_dialog.dart';
import '../providers/expense_providers.dart';
import 'add_general_expense_dialog.dart';

/// Screen for recording, viewing, and tracking itemized paid general operating expenses (CT-052)
/// and Owner Drawings (CT-053).
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  String _searchQuery = '';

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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Title and Action Buttons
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
                    'Operating overhead (CT-052) and Owner Drawings (equity reduction, CT-053).',
                    style: TextStyle(color: ErpColors.muted, fontSize: 14),
                  ),
                ],
              ),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openOwnerDrawingDialog(context),
                    icon: const Icon(LucideIcons.userMinus, size: 16),
                    label: const Text('Owner Drawing'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ErpColors.navy,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openAddExpenseDialog(context),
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
          const SizedBox(height: 20),

          // Body: Summary & List
          expensesAsync.when(
            data: (vouchers) {
              final filtered = vouchers.where((v) {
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
                (sum, v) => sum + v.totalAmount.paisa,
              );
              final totalExpense = PkrAmount.fromPaisa(totalPaisa);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Summary cards
                  _buildSummaryCards(
                    totalExpense: totalExpense,
                    voucherCount: vouchers.length,
                    accountsCount: accountsMap.length,
                  ),
                  const SizedBox(height: 20),

                  // Search & Filter Bar
                  if (vouchers.isNotEmpty) ...[
                    TextField(
                      decoration: InputDecoration(
                        hintText:
                            'Search by description, date, category or notes...',
                        prefixIcon: const Icon(LucideIcons.search, size: 18),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(LucideIcons.x, size: 16),
                                onPressed: () =>
                                    setState(() => _searchQuery = ''),
                              )
                            : null,
                        isDense: true,
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;
        final cardWidth = isWide
            ? (constraints.maxWidth - 32) / 3
            : constraints.maxWidth;

        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            SizedBox(
              width: cardWidth,
              child: _buildMetricCard(
                title: 'Total General Expenses',
                value: totalExpense.formatPkr(),
                icon: LucideIcons.receipt,
                iconColor: ErpColors.error,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildMetricCard(
                title: 'Overhead Vouchers',
                value: '$voucherCount',
                icon: LucideIcons.fileSpreadsheet,
                iconColor: ErpColors.navy,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildMetricCard(
                title: 'Available Accounts',
                value: '$accountsCount',
                icon: LucideIcons.wallet,
                iconColor: ErpColors.amberDark,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ErpColors.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.charcoal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
                onPressed: () => _openAddExpenseDialog(context),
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
        final account = accountsMap[voucher.accountId.value.toLowerCase()];
        final accountLabel = account != null
            ? '${account.label} (${account.type == OwnedAccountType.cash ? "Cash" : "Bank"})'
            : 'Account (${voucher.accountId.value.substring(0, 8)}...)';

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
                                  color: ErpColors.success.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'PAID',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: ErpColors.success,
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

  void _openAddExpenseDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddGeneralExpenseDialog(),
    );
  }

  void _openOwnerDrawingDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const OwnerDrawingDialog(),
    );
  }
}
