import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/shell/navigation_provider.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/widgets/erp_motion.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/types/business_date.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../bank_cash/services/pakistan_iban_validator.dart';
import '../../bank_cash/ui/account_statement_screen.dart';
import '../../parties/providers/party_providers.dart';
import '../../payments/ui/owner_drawing_screen.dart';
import '../../payments/ui/transfer_funds_screen.dart';
import '../../reports/export/report_export_dialog.dart';
import '../../reports/export/report_export_models.dart';
import '../../reports/providers/bank_cash_report_providers.dart';

class BankingScreen extends ConsumerStatefulWidget {
  const BankingScreen({super.key});

  @override
  ConsumerState<BankingScreen> createState() => _BankingScreenState();
}

class _BankingScreenState extends ConsumerState<BankingScreen> {
  DateTimeRange? _dateRange;

  void _openPayables() {
    ref.read(partyRoleFilterProvider.notifier).state = 'payables';
    ref.read(navigationProvider.notifier).select(AppNavDestination.parties);
  }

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

  Future<void> _exportAccounts(List<OwnedAccount> items) {
    final scope = formatDateRangeLabel(_dateRange);
    return showReportExportDialog(
      context: context,
      ref: ref,
      title: 'Bank & Cash Accounts Report',
      dateScopeLabel: scope,
      recordCount: items.length,
      suggestedFileName:
          'Bank_Cash_Accounts_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      buildDocument: (profile) {
        var totalPaisa = 0;
        final balances = <String, int>{};
        final formattedBalances = <String, String>{};
        for (final a in items) {
          final proj = ref.read(accountBalanceProvider(a.id)).valueOrNull;
          final paisa = proj?.currentBalance.paisa ?? 0;
          balances[a.id.value] = paisa;
          formattedBalances[a.id.value] =
              proj?.currentBalance.formatPkr() ?? 'Rs 0.00';
          totalPaisa += paisa;
        }
        return ReportExportDocument(
          metadata: ReportExportMetadata(
            title: 'Bank & Cash Accounts Report',
            subtitle: 'Owned accounts & projected balances',
            ticketCode: 'CT-026',
            profile: profile,
            dateScopeLabel: scope,
          ),
          columns: const [
            ReportTableColumn(header: 'Account'),
            ReportTableColumn(header: 'Type'),
            ReportTableColumn(header: 'Bank'),
            ReportTableColumn(header: 'Branch'),
            ReportTableColumn(header: 'Account #'),
            ReportTableColumn(header: 'IBAN'),
            ReportTableColumn(
              header: 'Projected Balance',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
          ],
          rows: [
            for (final a in items)
              ReportTableRow(
                cells: [
                  ReportCell.text(a.label),
                  ReportCell.text(
                    a.type == OwnedAccountType.cash ? 'Cash' : 'Bank',
                  ),
                  ReportCell.text(a.bankName ?? '—'),
                  ReportCell.text(a.branchName ?? '—'),
                  ReportCell.text(a.accountNumber ?? '—'),
                  ReportCell.text(a.iban ?? '—'),
                  ReportCell.numeric(
                    (balances[a.id.value] ?? 0) / 100.0,
                    formatted: formattedBalances[a.id.value] ?? 'Rs 0.00',
                  ),
                ],
              ),
          ],
          totalsRow: ReportTableRow(
            isTotal: true,
            cells: [
              ReportCell.text('TOTAL (${items.length})', isBold: true),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.numeric(
                totalPaisa / 100.0,
                formatted: totalPaisa.toString(),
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
    final accounts = ref.watch(ownedAccountsStreamProvider);
    final filter = BankCashReportFilter(
      fromDate: _dateRange != null
          ? BusinessDate.fromDateTime(_dateRange!.start)
          : null,
      toDate: _dateRange != null
          ? BusinessDate.fromDateTime(_dateRange!.end)
          : null,
    );
    final funds = ref
        .watch(dealershipLiquidFundsStreamProvider(filter))
        .valueOrNull
        ?.summary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 1200;
    final isMobile = screenWidth < 600;
    final showSetUpCash =
        accounts.valueOrNull != null &&
        !accounts.valueOrNull!.any((a) => a.isSystemCash);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                            'Bank & Cash',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Liquid balances & movements',
                            style: TextStyle(
                              color: ErpColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      key: const ValueKey('add_bank_account_button'),
                      onPressed: () => _addBank(context, ref),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: Text(
                        screenWidth < 360 ? 'Add Account' : 'Add Bank Account',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.amber,
                        foregroundColor: ErpColors.charcoal,
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth < 360 ? 10 : 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => TransferFundsScreen.open(context),
                        icon: const Icon(LucideIcons.arrowLeftRight, size: 14),
                        label: const Text('Transfer Funds'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => OwnerDrawingScreen.open(context),
                        icon: const Icon(LucideIcons.userMinus, size: 14),
                        label: const Text('Owner Drawing'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _openPayables,
                        icon: const Icon(LucideIcons.clock, size: 14),
                        label: const Text('Payables'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                      if (showSetUpCash) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _ensureCash(context, ref),
                          icon: const Icon(LucideIcons.wallet, size: 14),
                          label: const Text('Set Up Cash in Hand'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ] else if (isCompact) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bank & Cash Accounts',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Owned accounts used for real receipts and payments. Creating an account posts no opening balance.',
                  style: TextStyle(color: ErpColors.muted),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (showSetUpCash)
                      OutlinedButton.icon(
                        onPressed: () => _ensureCash(context, ref),
                        icon: const Icon(LucideIcons.wallet, size: 16),
                        label: const Text('Set Up Cash in Hand'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => TransferFundsScreen.open(context),
                      icon: const Icon(LucideIcons.arrowLeftRight, size: 16),
                      label: const Text('Transfer Funds'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => OwnerDrawingScreen.open(context),
                      icon: const Icon(LucideIcons.userMinus, size: 16),
                      label: const Text('Owner Drawing'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openPayables,
                      icon: const Icon(LucideIcons.clock, size: 16),
                      label: const Text('Payables'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _addBank(context, ref),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('Add Bank Account'),
                    ),
                  ],
                ),
              ],
            ),
          ] else ...[
            ErpResponsiveRow(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bank & Cash Accounts',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Owned accounts used for real receipts and payments. Creating an account posts no opening balance.',
                        style: TextStyle(color: ErpColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.end,
                      children: [
                        if (showSetUpCash)
                          OutlinedButton.icon(
                            onPressed: () => _ensureCash(context, ref),
                            icon: const Icon(LucideIcons.wallet, size: 16),
                            label: const Text('Set Up Cash in Hand'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => TransferFundsScreen.open(context),
                          icon: const Icon(
                            LucideIcons.arrowLeftRight,
                            size: 16,
                          ),
                          label: const Text('Transfer Funds'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => OwnerDrawingScreen.open(context),
                          icon: const Icon(LucideIcons.userMinus, size: 16),
                          label: const Text('Owner Drawing'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _openPayables,
                          icon: const Icon(LucideIcons.clock, size: 16),
                          label: const Text('Payables'),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _addBank(context, ref),
                          icon: const Icon(LucideIcons.plus, size: 16),
                          label: const Text('Add Bank Account'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          ErpMetricGrid(
            dense: true,
            metrics: [
              ErpMetric(
                'Total Bank & Cash',
                funds?.totalLiquidFunds.formatPkr(),
                LucideIcons.wallet,
              ),
              ErpMetric(
                'Total Bank Balance',
                funds?.totalBankBalances.formatPkr(),
                LucideIcons.landmark,
              ),
              ErpMetric(
                'Cash in Hand',
                funds?.totalCashInHand.formatPkr(),
                LucideIcons.banknote,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Wrap(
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
                      onPressed: accounts.valueOrNull == null
                          ? null
                          : () => _exportAccounts(accounts.valueOrNull!),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: accounts.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Unable to load accounts: $e'),
              ),
              data: (items) => items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(
                        child: Text(
                          'No owned bank or cash accounts configured.',
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth < 600) {
                          return Column(
                            children: items
                                .map(
                                  (account) => _AccountRow(
                                    account: account,
                                    onArchive: account.isSystemCash
                                        ? null
                                        : () => _archive(context, ref, account),
                                    onDelete: account.isSystemCash
                                        ? null
                                        : () => _delete(context, ref, account),
                                  ),
                                )
                                .toList(),
                          );
                        }
                        return _AccountsDataTable(
                          items: items,
                          minWidth: constraints.maxWidth,
                          onArchive: (account) =>
                              _archive(context, ref, account),
                          onDelete: (account) => _delete(context, ref, account),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _ensureCash(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(ownedAccountServiceProvider).ensureCashInHand();
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  Future<void> _addBank(BuildContext context, WidgetRef ref) async {
    final values = await _openBankEntry(context);
    if (values == null) return;
    try {
      await ref
          .read(ownedAccountServiceProvider)
          .createBankAccount(
            label: values[0]!,
            bankName: values[1]!,
            accountNumber: values[2]!,
            iban: values[3]!,
            branchName: values[4],
          );
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref,
    OwnedAccount account,
  ) async {
    try {
      await ref.read(ownedAccountServiceProvider).archiveAccount(account.id);
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    OwnedAccount account,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: ErpMotion.dialogStyle(context),
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Bank Account?'),
        content: Text(
          'Are you sure you want to delete account "${account.label}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ErpColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(ownedAccountServiceProvider).deleteAccount(account.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: ErpSuccessIndicator(
              message: 'Account deleted successfully.',
            ),
            backgroundColor: ErpColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }
}

class _AccountsDataTable extends ConsumerWidget {
  const _AccountsDataTable({
    required this.items,
    required this.minWidth,
    required this.onArchive,
    required this.onDelete,
  });

  final List<OwnedAccount> items;
  final double minWidth;
  final void Function(OwnedAccount) onArchive;
  final void Function(OwnedAccount) onDelete;

  static String _formatIban(String iban) {
    final clean = iban.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final buffer = StringBuffer();
    for (var i = 0; i < clean.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(clean[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(ErpRadii.control),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minWidth),
          child: DataTable(
            key: const ValueKey('banking_accounts_table'),
            showCheckboxColumn: false,
            headingRowColor: WidgetStateProperty.all(ErpColors.surfaceLow),
            headingRowHeight: 44,
            dataRowMinHeight: 56,
            dataRowMaxHeight: 68,
            horizontalMargin: 20,
            columnSpacing: 20,
            columns: const [
              DataColumn(
                label: Text(
                  'ACCOUNT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: ErpColors.slate,
                  ),
                ),
              ),
              DataColumn(
                label: Text(
                  'TYPE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: ErpColors.slate,
                  ),
                ),
              ),
              DataColumn(
                label: Text(
                  'BANK & BRANCH',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: ErpColors.slate,
                  ),
                ),
              ),
              DataColumn(
                label: Text(
                  'ACCOUNT # / IBAN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: ErpColors.slate,
                  ),
                ),
              ),
              DataColumn(
                numeric: true,
                label: Text(
                  'PROJECTED BALANCE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: ErpColors.slate,
                  ),
                ),
              ),
              DataColumn(
                label: Text(
                  'ACTIONS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: ErpColors.slate,
                  ),
                ),
              ),
            ],
            rows: [
              for (final account in items) _buildRow(context, ref, account),
            ],
          ),
        ),
      ),
    );
  }

  DataRow _buildRow(BuildContext context, WidgetRef ref, OwnedAccount account) {
    final isCash = account.type == OwnedAccountType.cash;
    final balanceAsync = ref.watch(accountBalanceProvider(account.id));
    final balanceText = balanceAsync.when(
      data: (proj) => proj.currentBalance.formatPkr(),
      loading: () => '...',
      error: (_, _) => 'PKR 0.00',
    );
    final isNegative =
        (balanceAsync.valueOrNull?.currentBalance.paisa ?? 0) < 0;
    final hasBank = account.bankName != null && account.bankName!.isNotEmpty;
    final hasBranch =
        account.branchName != null && account.branchName!.isNotEmpty;
    final hasAccountNo =
        account.accountNumber != null && account.accountNumber!.isNotEmpty;
    final hasIban = account.iban != null && account.iban!.isNotEmpty;

    return DataRow(
      onSelectChanged: (_) =>
          AccountStatementScreen.open(context, account: account),
      cells: [
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isCash
                      ? ErpColors.amberSurface
                      : ErpColors.infoSurface,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                ),
                child: Icon(
                  isCash ? LucideIcons.wallet : LucideIcons.landmark,
                  size: 16,
                  color: isCash ? ErpColors.amberDark : ErpColors.navy,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                account.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ErpColors.charcoal,
                ),
              ),
            ],
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isCash ? ErpColors.amberSurface : ErpColors.infoSurface,
              borderRadius: BorderRadius.circular(ErpRadii.pill),
            ),
            child: Text(
              isCash ? 'Cash' : 'Bank',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isCash ? ErpColors.amberDark : ErpColors.navy,
              ),
            ),
          ),
        ),
        DataCell(
          hasBank || hasBranch
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasBank)
                      Text(
                        account.bankName!,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: ErpColors.charcoal,
                        ),
                      ),
                    if (hasBranch)
                      Text(
                        account.branchName!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: ErpColors.muted,
                        ),
                      ),
                  ],
                )
              : const Text('—', style: TextStyle(color: ErpColors.muted)),
        ),
        DataCell(
          hasAccountNo || hasIban
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (hasAccountNo)
                          Text(
                            account.accountNumber!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        if (hasIban)
                          Text(
                            _formatIban(account.iban!),
                            style: const TextStyle(
                              fontSize: 11,
                              color: ErpColors.muted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                      ],
                    ),
                    if (hasIban) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Copy IBAN',
                        icon: const Icon(
                          LucideIcons.copy,
                          size: 13,
                          color: ErpColors.muted,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 24,
                          minHeight: 24,
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: account.iban!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('IBAN copied to clipboard'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                )
              : const Text('—', style: TextStyle(color: ErpColors.muted)),
        ),
        DataCell(
          Text(
            balanceText,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: isNegative ? ErpColors.error : ErpColors.charcoal,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                key: ValueKey('account_statement_btn_${account.id.value}'),
                icon: const Icon(LucideIcons.fileSpreadsheet, size: 14),
                label: const Text('Statement'),
                onPressed: () =>
                    AccountStatementScreen.open(context, account: account),
              ),
              if (!account.isSystemCash) ...[
                const SizedBox(width: 4),
                IconButton(
                  key: ValueKey('account_archive_btn_${account.id.value}'),
                  tooltip: 'Archive',
                  icon: const Icon(LucideIcons.archive, size: 17),
                  onPressed: () => onArchive(account),
                ),
                IconButton(
                  key: ValueKey('account_delete_btn_${account.id.value}'),
                  tooltip: 'Delete',
                  icon: const Icon(
                    LucideIcons.trash2,
                    size: 17,
                    color: ErpColors.error,
                  ),
                  onPressed: () => onDelete(account),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AccountRow extends ConsumerWidget {
  const _AccountRow({
    required this.account,
    required this.onArchive,
    required this.onDelete,
  });

  final OwnedAccount account;
  final VoidCallback? onArchive;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(accountBalanceProvider(account.id));
    final balanceText = balanceAsync.when(
      data: (proj) => proj.currentBalance.formatPkr(),
      loading: () => '...',
      error: (_, _) => 'PKR 0.00',
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return ExpandableDataCard(
            key: ValueKey('account_card_${account.id.value}'),
            leadingIcon: account.type == OwnedAccountType.cash
                ? LucideIcons.wallet
                : LucideIcons.landmark,
            title: account.label,
            subtitle: account.type == OwnedAccountType.cash
                ? 'Cash in Hand (System Account)'
                : (account.bankName != null && account.bankName!.isNotEmpty
                      ? account.bankName!
                      : 'Bank Account'),
            primaryAmount: balanceText,
            statusBadge: CardStatusBadge(
              label: account.type == OwnedAccountType.cash ? 'CASH' : 'BANK',
              color: ErpColors.navy,
              backgroundColor: ErpColors.navy.withValues(alpha: 0.1),
            ),
            summaryItems: [
              if (account.iban != null && account.iban!.isNotEmpty)
                CardSummaryItem(label: 'IBAN', value: account.iban!),
              if (account.accountNumber != null &&
                  account.accountNumber!.isNotEmpty)
                CardSummaryItem(
                  label: 'Account #',
                  value: account.accountNumber!,
                ),
            ],
            detailFields: [
              CardDetailField(label: 'Account Label', value: account.label),
              CardDetailField(
                label: 'Account Type',
                value: account.type == OwnedAccountType.cash
                    ? 'Cash Account'
                    : 'Bank Account',
              ),
              CardDetailField(
                label: 'Projected Balance',
                value: balanceText,
                isEmphasized: true,
              ),
              if (account.bankName != null && account.bankName!.isNotEmpty)
                CardDetailField(label: 'Bank Name', value: account.bankName!),
              if (account.accountNumber != null &&
                  account.accountNumber!.isNotEmpty)
                CardDetailField(
                  label: 'Account Number',
                  value: account.accountNumber!,
                ),
              if (account.iban != null && account.iban!.isNotEmpty)
                CardDetailField(label: 'IBAN', value: account.iban!),
              if (account.branchName != null && account.branchName!.isNotEmpty)
                CardDetailField(
                  label: 'Branch Name',
                  value: account.branchName!,
                ),
            ],
            actions: [
              OutlinedButton.icon(
                key: ValueKey('account_statement_btn_${account.id.value}'),
                icon: const Icon(LucideIcons.fileSpreadsheet, size: 14),
                label: const Text('Statement'),
                onPressed: () =>
                    AccountStatementScreen.open(context, account: account),
              ),
              if (!account.isSystemCash) ...[
                if (onArchive != null)
                  OutlinedButton.icon(
                    key: ValueKey('account_archive_btn_${account.id.value}'),
                    icon: const Icon(LucideIcons.archive, size: 14),
                    label: const Text('Archive'),
                    onPressed: onArchive,
                  ),
                if (onDelete != null)
                  OutlinedButton.icon(
                    key: ValueKey('account_delete_btn_${account.id.value}'),
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 14,
                      color: ErpColors.error,
                    ),
                    label: const Text(
                      'Delete',
                      style: TextStyle(color: ErpColors.error),
                    ),
                    onPressed: onDelete,
                  ),
              ],
            ],
          );
        }

        return ErpResponsiveTile(
          onTap: () => AccountStatementScreen.open(context, account: account),
          leading: Icon(
            account.type == OwnedAccountType.cash
                ? LucideIcons.wallet
                : LucideIcons.landmark,
            color: ErpColors.amberDark,
          ),
          title: Text(
            account.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            account.type == OwnedAccountType.cash
                ? 'Cash in Hand • System Account • Projected Balance: $balanceText'
                : '${account.bankName} • IBAN ${account.iban} • Projected Balance: $balanceText',
          ),
          trailing: ErpResponsiveRow(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: ErpColors.canvas,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: ErpColors.border),
                ),
                child: Text(
                  balanceText,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: ErpColors.charcoal,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.fileSpreadsheet, size: 14),
                label: const Text('Statement'),
                onPressed: () =>
                    AccountStatementScreen.open(context, account: account),
              ),
              const SizedBox(width: 8),
              if (!account.isSystemCash) ...[
                IconButton(
                  tooltip: 'Archive',
                  icon: const Icon(LucideIcons.archive, size: 18),
                  onPressed: onArchive,
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(
                    LucideIcons.trash2,
                    size: 18,
                    color: ErpColors.error,
                  ),
                  onPressed: onDelete,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

Future<List<String?>?> _openBankEntry(BuildContext context) {
  return ErpWorkflowScreen.open<List<String?>>(
    context,
    routeName: '/bank-cash/accounts/new',
    builder: (context) => const _BankEntryScreen(),
  );
}

class _BankEntryScreen extends StatefulWidget {
  const _BankEntryScreen();

  @override
  State<_BankEntryScreen> createState() => _BankEntryScreenState();
}

class _BankEntryScreenState extends State<_BankEntryScreen> {
  static const _labels = [
    'Account label',
    'Bank name',
    'Account number',
    'IBAN',
    'Branch (optional)',
  ];
  late final List<TextEditingController> _controllers;
  String? _ibanError;

  bool get _hasMissingFields =>
      _controllers.take(3).any((c) => c.text.trim().isEmpty);

  void _onIbanChanged(String value) {
    if (_ibanError == null) return;
    setState(() => _ibanError = PakistanIbanValidator.validate(value));
  }

  @override
  void initState() {
    super.initState();
    _controllers = _labels.map((_) => TextEditingController()).toList();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ErpWorkflowScreen(
      title: 'Add Bank Account',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ErpFormColumns(
              aside: ErpFormPreview(
                title: 'Bank Account Preview',
                fields: {
                  for (var i = 0; i < _labels.length; i++)
                    _labels[i]: _controllers[i],
                },
                note: 'Adding an account creates a record only. Set starting funds through Opening Balances.',
              ),
              children: [
                const Text(
                  'Register a bank account for your business transactions.',
                  style: TextStyle(color: ErpColors.muted),
                ),
                const SizedBox(height: 20),
                for (var i = 0; i < _labels.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: _controllers[i],
                      onChanged: i == 3 ? _onIbanChanged : null,
                      decoration: InputDecoration(
                        labelText: _labels[i],
                        hintText: i == 3 ? 'PK36SCBL0000001123456702' : null,
                        helperText: i == 3
                            ? 'Pakistani IBAN: 24 characters'
                            : null,
                        helperMaxLines: 2,
                        errorText: i == 3 ? _ibanError : null,
                        errorMaxLines: 2,
                      ),
                      autofocus: i == 0,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (_hasMissingFields) return;
                    final ibanError = PakistanIbanValidator.validate(
                      _controllers[3].text,
                    );
                    if (ibanError != null) {
                      setState(() => _ibanError = ibanError);
                      return;
                    }
                    Navigator.pop(
                      context,
                      _controllers.map((c) => c.text).toList(),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void _showError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.toString()),
        backgroundColor: ErpColors.error,
      ),
    );
