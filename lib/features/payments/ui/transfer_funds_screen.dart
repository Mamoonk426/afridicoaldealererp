import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import 'payment_impact_preview.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../models/internal_transfer_draft.dart';
import '../providers/payment_providers.dart';

/// Workspace page for internal funds transfer between owned bank and cash accounts (CT-050).
///
/// Invariants:
/// - Source and destination accounts must be distinct.
/// - Available balance in source account is verified prior to posting.
/// - Zero party, revenue, or expense impact; total owned funds preserved.
class TransferFundsScreen extends ConsumerStatefulWidget {
  const TransferFundsScreen({
    super.key,
    this.preselectedSourceAccountId,
    this.preselectedDestinationAccountId,
  });

  final AccountId? preselectedSourceAccountId;
  final AccountId? preselectedDestinationAccountId;

  /// Opens the page and returns the created [PaymentVoucher] if successful.
  static Future<PaymentVoucher?> open(
    BuildContext context, {
    AccountId? preselectedSourceAccountId,
    AccountId? preselectedDestinationAccountId,
  }) {
    return ErpWorkflowScreen.open<PaymentVoucher>(
      context,
      routeName: '/bank-cash/transfer',

      builder: (ctx) => TransferFundsScreen(
        preselectedSourceAccountId: preselectedSourceAccountId,
        preselectedDestinationAccountId: preselectedDestinationAccountId,
      ),
    );
  }

  @override
  ConsumerState<TransferFundsScreen> createState() =>
      _TransferFundsScreenState();
}

class _TransferFundsScreenState extends ConsumerState<TransferFundsScreen> {
  final _formKey = GlobalKey<FormState>();

  AccountId? _selectedSourceAccountId;
  AccountId? _selectedDestinationAccountId;
  late BusinessDate _transferDate;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedSourceAccountId = widget.preselectedSourceAccountId;
    _selectedDestinationAccountId = widget.preselectedDestinationAccountId;
    _transferDate = BusinessDate.today();
    _amountController = TextEditingController();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  PkrAmount? get _parsedAmount {
    final raw = _amountController.text.trim().replaceAll(',', '');
    final val = double.tryParse(raw);
    if (val == null || val <= 0) return null;
    return PkrAmount.fromRupees(val);
  }

  Future<void> _handleSubmit() async {
    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) return;

    if (_selectedSourceAccountId == null) {
      setState(() => _errorMessage = 'Please select a source account.');
      return;
    }
    if (_selectedDestinationAccountId == null) {
      setState(() => _errorMessage = 'Please select a destination account.');
      return;
    }
    if (_selectedSourceAccountId == _selectedDestinationAccountId) {
      setState(
        () =>
            _errorMessage = 'Source and destination accounts must be distinct.',
      );
      return;
    }

    final amount = _parsedAmount;
    if (amount == null || !amount.isPositive) {
      setState(
        () => _errorMessage =
            'Please enter a valid transfer amount greater than zero.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final draft = InternalTransferDraft(
        sourceAccountId: _selectedSourceAccountId!,
        destinationAccountId: _selectedDestinationAccountId!,
        amount: amount,
        transferDate: _transferDate,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      final voucher = await ref
          .read(paymentServiceProvider)
          .postInternalTransferVoucher(draft: draft);

      if (mounted) {
        Navigator.of(context).pop(voucher);
        ErpToast.success(
          context,
          title: 'Transfer Completed',
          message:
              'Successfully transferred ${amount.formatPkr()} between accounts.',
        );
      }
    } on InsufficientFundsFailure catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } on AppFailure catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Transfer failed: $e';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(ownedAccountsStreamProvider);

    final isMobile = MediaQuery.sizeOf(context).width < 600;

    final actionButtons = isMobile
        ? SizedBox(
            width: double.infinity,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _handleSubmit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(LucideIcons.arrowLeftRight, size: 16),
                    label: Text(
                      _isSubmitting ? 'Transferring...' : 'Confirm Transfer',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ErpColors.navy,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          )
        : ErpResponsiveRow(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _isSubmitting
                    ? null
                    : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _handleSubmit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(LucideIcons.arrowLeftRight, size: 16),
                label: Text(
                  _isSubmitting ? 'Transferring...' : 'Confirm Transfer',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ErpColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          );

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Transfer funds',
      bottomNavigationBar: isMobile
          ? SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  color: ErpColors.surface,
                  border: Border(top: BorderSide(color: ErpColors.border)),
                ),
                child: actionButtons,
              ),
            )
          : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 600;
          return SingleChildScrollView(
            padding: EdgeInsets.all(isCompact ? 16 : 24),
            child: Form(
              key: _formKey,
              child: ErpFormColumns(
                aside: TransferImpactPreview(
                  sourceId: _selectedSourceAccountId,
                  destinationId: _selectedDestinationAccountId,
                  amountController: _amountController,
                ),
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ErpColors.amber.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.arrowLeftRight,
                          color: ErpColors.amberDark,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Transfer Funds Between Accounts',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: ErpColors.charcoal,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Move owned money between cash safe and bank accounts. Zero party or profit impact.',
                              style: TextStyle(
                                fontSize: 12,
                                color: ErpColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ErpColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(ErpRadii.control),
                        border: Border.all(
                          color: ErpColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.alertCircle,
                            color: ErpColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: ErpColors.error,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  accountsAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, _) => Text(
                      'Error loading accounts: $err',
                      style: const TextStyle(color: ErpColors.error),
                    ),
                    data: (accounts) {
                      final activeAccounts = accounts
                          .where((a) => !a.isArchived)
                          .toList();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Source Account Dropdown
                          _buildSourceAccountField(activeAccounts),
                          const SizedBox(height: 16),

                          // Destination Account Dropdown
                          _buildDestinationAccountField(activeAccounts),
                          const SizedBox(height: 16),

                          // Amount Field
                          _buildAmountField(),
                          const SizedBox(height: 16),

                          // Transfer Date
                          _buildDateField(),
                          const SizedBox(height: 16),

                          // Notes Field
                          TextFormField(
                            controller: _notesController,
                            decoration: const InputDecoration(
                              labelText:
                                  'Reference Notes / Cheque / Slip (Optional)',
                              hintText:
                                  'e.g. Cheque #581290 cash withdrawal to safe',
                              prefixIcon: Icon(LucideIcons.fileText, size: 18),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  if (!isMobile) ...[const SizedBox(height: 24), actionButtons],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSourceAccountField(List<OwnedAccount> accounts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ErpSelectFormField<AccountId>(
          initialValue: _selectedSourceAccountId,
          label: 'Source Account (Transfer Out)',
          isRequired: true,
          showFloatingLabel: true,
          prefixIcon: LucideIcons.upload,
          items: accounts.map((account) {
            final typeLabel = account.type == OwnedAccountType.cash
                ? 'Cash'
                : 'Bank';
            return ErpSelectItem<AccountId>(
              value: account.id,
              label: '${account.label} ($typeLabel)',
              subtitle:
                  account.bankName ??
                  (account.type == OwnedAccountType.cash
                      ? 'Cash Account'
                      : 'Bank Account'),
              icon: account.type == OwnedAccountType.cash
                  ? LucideIcons.banknote
                  : LucideIcons.building,
            );
          }).toList(),
          onChanged: (val) {
            setState(() {
              _selectedSourceAccountId = val;
              if (_selectedDestinationAccountId == val) {
                _selectedDestinationAccountId = null;
              }
            });
          },
          validator: (val) =>
              val == null ? 'Please select a source account' : null,
        ),
        if (_selectedSourceAccountId != null) ...[
          const SizedBox(height: 6),
          Consumer(
            builder: (context, ref, _) {
              final balAsync = ref.watch(
                accountBalanceProvider(_selectedSourceAccountId!),
              );
              return balAsync.when(
                loading: () => const Text(
                  'Checking balance...',
                  style: TextStyle(fontSize: 12, color: ErpColors.muted),
                ),
                error: (e, _) => Text(
                  'Balance error: $e',
                  style: const TextStyle(fontSize: 12, color: ErpColors.error),
                ),
                data: (bal) => Row(
                  children: [
                    Text(
                      'Available balance: ${bal.currentBalance.formatPkr()}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ErpColors.navy,
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        _amountController.text = bal.currentBalance.inRupees
                            .toStringAsFixed(0);
                      },
                      child: const Text(
                        'Use Max',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: ErpColors.amberDark,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildDestinationAccountField(List<OwnedAccount> accounts) {
    return ErpSelectFormField<AccountId>(
      initialValue: _selectedDestinationAccountId,
      label: 'Destination Account (Transfer In)',
      isRequired: true,
      showFloatingLabel: true,
      prefixIcon: LucideIcons.download,
      items: accounts.where((a) => a.id != _selectedSourceAccountId).map((
        account,
      ) {
        final typeLabel = account.type == OwnedAccountType.cash
            ? 'Cash'
            : 'Bank';
        return ErpSelectItem<AccountId>(
          value: account.id,
          label: '${account.label} ($typeLabel)',
          subtitle:
              account.bankName ??
              (account.type == OwnedAccountType.cash
                  ? 'Cash Account'
                  : 'Bank Account'),
          icon: account.type == OwnedAccountType.cash
              ? LucideIcons.banknote
              : LucideIcons.building,
        );
      }).toList(),
      onChanged: (val) {
        setState(() => _selectedDestinationAccountId = val);
      },
      validator: (val) =>
          val == null ? 'Please select a destination account' : null,
    );
  }

  Widget _buildAmountField() {
    return TextFormField(
      controller: _amountController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText: 'Transfer Amount (PKR) *',
        hintText: 'e.g. 500,000',
        prefixIcon: Icon(LucideIcons.banknote, size: 18),
      ),
      validator: (val) {
        if (val == null || val.trim().isEmpty) return 'Please enter an amount';
        final parsed = double.tryParse(val.trim().replaceAll(',', ''));
        if (parsed == null || parsed <= 0) {
          return 'Please enter a valid amount greater than zero';
        }
        return null;
      },
    );
  }

  Widget _buildDateField() {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _transferDate.toDateTime(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() => _transferDate = BusinessDate.fromDateTime(picked));
        }
      },
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Transfer Effective Date *',
          prefixIcon: Icon(LucideIcons.calendar, size: 18),
        ),
        child: Text(
          _transferDate.toIsoDate(),
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }
}
