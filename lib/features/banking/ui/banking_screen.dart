import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/widgets/erp_motion.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../bank_cash/services/pakistan_iban_validator.dart';
import '../../bank_cash/ui/account_statement_screen.dart';
import '../../payments/ui/owner_drawing_screen.dart';
import '../../payments/ui/transfer_funds_screen.dart';
import '../../reports/providers/bank_cash_report_providers.dart';

class BankingScreen extends ConsumerWidget {
  const BankingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(ownedAccountsStreamProvider);
    final funds = ref
        .watch(
          dealershipLiquidFundsStreamProvider(const BankCashReportFilter()),
        )
        .valueOrNull
        ?.summary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 1200;
    final isMobile = screenWidth < 600;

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
                  : Column(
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
              if (account.isSystemCash)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Required System Account',
                    style: TextStyle(fontSize: 12, color: ErpColors.muted),
                  ),
                )
              else ...[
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
                      onChanged: i == 3
                          ? (value) {
                              if (_ibanError != null) {
                                setState(() {
                                  _ibanError =
                                      PakistanIbanValidator.validate(value);
                                });
                              }
                            }
                          : null,
                      decoration: InputDecoration(
                        labelText: _labels[i],
                        hintText: i == 3 ? 'PK36SCBL0000001123456702' : null,
                        helperText: i == 3
                            ? 'Pakistan: 24 characters (PK + check digits + bank code + account)'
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
                    if (_controllers
                        .take(3)
                        .any((c) => c.text.trim().isEmpty)) {
                      return;
                    }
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
