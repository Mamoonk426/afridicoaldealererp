import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../bank_cash/ui/account_statement_dialog.dart';
import '../../payments/ui/owner_drawing_dialog.dart';
import '../../payments/ui/transfer_funds_dialog.dart';

class BankingScreen extends ConsumerWidget {
  const BankingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(ownedAccountsStreamProvider);
    final isCompact = MediaQuery.sizeOf(context).width < 1200;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCompact) ...[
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
                      onPressed: () => TransferFundsDialog.show(context),
                      icon: const Icon(LucideIcons.arrowLeftRight, size: 16),
                      label: const Text('Transfer Funds'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => OwnerDrawingDialog.show(context),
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
            Row(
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
                          onPressed: () => TransferFundsDialog.show(context),
                          icon: const Icon(
                            LucideIcons.arrowLeftRight,
                            size: 16,
                          ),
                          label: const Text('Transfer Funds'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => OwnerDrawingDialog.show(context),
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
          const SizedBox(height: 24),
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
    final values = await _bankDialog(context);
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
            content: Text('Account deleted successfully.'),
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

    return ListTile(
      onTap: () => AccountStatementDialog.show(context, account: account),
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
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: ErpColors.canvas,
              borderRadius: BorderRadius.circular(4),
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
                AccountStatementDialog.show(context, account: account),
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
  }
}

Future<List<String?>?> _bankDialog(BuildContext context) {
  return showDialog<List<String?>>(
    context: context,
    builder: (context) => const _BankEntryDialog(),
  );
}

class _BankEntryDialog extends StatefulWidget {
  const _BankEntryDialog();

  @override
  State<_BankEntryDialog> createState() => _BankEntryDialogState();
}

class _BankEntryDialogState extends State<_BankEntryDialog> {
  static const _labels = [
    'Account label',
    'Bank name',
    'Account number',
    'IBAN',
    'Branch (optional)',
  ];
  late final List<TextEditingController> _controllers;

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
    return AlertDialog(
      title: const Text('Add Bank Account'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < _labels.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _controllers[i],
                  decoration: InputDecoration(labelText: _labels[i]),
                  autofocus: i == 0,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_controllers.take(4).any((c) => c.text.trim().isEmpty)) return;
            Navigator.pop(context, _controllers.map((c) => c.text).toList());
          },
          child: const Text('Save'),
        ),
      ],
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
