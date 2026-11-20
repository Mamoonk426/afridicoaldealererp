import '../../../core/widgets/erp_components.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../models/owner_drawing_draft.dart';
import '../providers/payment_providers.dart';

/// Workspace page for recording dealer personal drawings / equity withdrawals (CT-053 / FN-11).
///
/// Invariants:
/// - Dealer personal withdrawals reduce equity contra and owned funds.
/// - NEVER treated as General Business Expense, overhead, or COGS.
/// - Zero party ledger effect. Zero net profit reduction.
/// - Insufficient funds strictly enforced on paying account.
class OwnerDrawingScreen extends ConsumerStatefulWidget {
  const OwnerDrawingScreen({super.key, this.preselectedAccountId});

  final AccountId? preselectedAccountId;

  /// Opens the page and returns the created [PaymentVoucher] if successful.
  static Future<PaymentVoucher?> open(
    BuildContext context, {
    AccountId? preselectedAccountId,
  }) {
    return ErpWorkflowScreen.open<PaymentVoucher>(
      context,
      routeName: '/bank-cash/owner-drawing',

      builder: (ctx) =>
          OwnerDrawingScreen(preselectedAccountId: preselectedAccountId),
    );
  }

  @override
  ConsumerState<OwnerDrawingScreen> createState() => _OwnerDrawingScreenState();
}

class _OwnerDrawingScreenState extends ConsumerState<OwnerDrawingScreen> {
  final _formKey = GlobalKey<FormState>();

  AccountId? _selectedAccountId;
  late BusinessDate _drawingDate;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.preselectedAccountId;
    _drawingDate = BusinessDate.today();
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
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) return;

    if (_selectedAccountId == null) {
      setState(() => _errorMessage = 'Please select a paying account.');
      return;
    }

    final amount = _parsedAmount;
    if (amount == null || !amount.isPositive) {
      setState(
        () => _errorMessage =
            'Please enter a valid withdrawal amount greater than zero.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final draft = OwnerDrawingDraft(
        accountId: _selectedAccountId!,
        amount: amount,
        drawingDate: _drawingDate,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      final voucher = await ref
          .read(paymentServiceProvider)
          .postOwnerDrawingVoucher(draft: draft);

      if (mounted) {
        Navigator.of(context).pop(voucher);
        ErpToast.success(
          context,
          title: 'Drawing Recorded',
          message:
              'Owner drawing of ${amount.formatPkr()} recorded successfully.',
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
        _errorMessage = 'Withdrawal failed: $e';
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
                        : const Icon(LucideIcons.arrowUpRight, size: 16),
                    label: Text(
                      _isSubmitting ? 'Recording...' : 'Record Drawing',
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
                    : const Icon(LucideIcons.arrowUpRight, size: 16),
                label: Text(_isSubmitting ? 'Recording...' : 'Record Drawing'),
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
      title: 'Owner drawing',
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ErpColors.navy.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.userMinus,
                          color: ErpColors.navy,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Owner Personal Drawing',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: ErpColors.charcoal,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Dealer personal withdrawal. Reduces equity; never treated as operating expense.',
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
                  const SizedBox(height: 16),

                  // Rule reminder alert
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ErpColors.surfaceLow,
                      borderRadius: BorderRadius.circular(ErpRadii.control),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          LucideIcons.info,
                          size: 16,
                          color: ErpColors.slate,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Personal withdrawals reduce owned funds and equity. Business profit and party balances remain unchanged.',
                            style: TextStyle(
                              fontSize: 11,
                              color: ErpColors.slate,
                            ),
                          ),
                        ),
                      ],
                    ),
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
                          // Paying Account Dropdown
                          _buildAccountField(activeAccounts),
                          const SizedBox(height: 16),

                          // Amount Field
                          _buildAmountField(),
                          const SizedBox(height: 16),

                          // Drawing Date
                          _buildDateField(),
                          const SizedBox(height: 16),

                          // Notes Field
                          TextFormField(
                            controller: _notesController,
                            decoration: const InputDecoration(
                              labelText: 'Personal Remarks / Reason (Optional)',
                              hintText: 'e.g. Home expenses, family emergency, monthly personal draw',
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

  Widget _buildAccountField(List<OwnedAccount> accounts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ErpSelectFormField<AccountId>(
          initialValue: _selectedAccountId,
          label: 'Paying Bank or Cash Account',
          isRequired: true,
          showFloatingLabel: true,
          prefixIcon: LucideIcons.wallet,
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
            setState(() => _selectedAccountId = val);
          },
          validator: (val) =>
              val == null ? 'Please select a paying account' : null,
        ),
        if (_selectedAccountId != null) ...[
          const SizedBox(height: 6),
          Consumer(
            builder: (context, ref, _) {
              final balAsync = ref.watch(
                accountBalanceProvider(_selectedAccountId!),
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

  Widget _buildAmountField() {
    return TextFormField(
      controller: _amountController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText: 'Withdrawal Amount (PKR) *',
        hintText: 'e.g. 100,000',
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
          initialDate: _drawingDate.toDateTime(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() => _drawingDate = BusinessDate.fromDateTime(picked));
        }
      },
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Withdrawal Effective Date *',
          prefixIcon: Icon(LucideIcons.calendar, size: 18),
        ),
        child: Text(
          _drawingDate.toIsoDate(),
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }
}
