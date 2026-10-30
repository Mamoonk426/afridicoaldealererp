import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../parties/providers/party_providers.dart';
import '../providers/opening_balance_providers.dart';

/// Opening-Balance Adjustment Voucher Dialog (CT-055 / FN-03).
///
/// Invariants:
/// - Historical opening-balance entries are NEVER overwritten or mutated.
/// - Posts an auditable delta journal entry linked to owner equity.
/// - Enforces closed-period lock (adjustments must post in the current open period).
/// - Mandatory audit note / reason and actor tracking.
class OpeningBalanceAdjustmentDialog extends ConsumerStatefulWidget {
  const OpeningBalanceAdjustmentDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const OpeningBalanceAdjustmentDialog(),
    );
  }

  @override
  ConsumerState<OpeningBalanceAdjustmentDialog> createState() =>
      _OpeningBalanceAdjustmentDialogState();
}

class _OpeningBalanceAdjustmentDialogState
    extends ConsumerState<OpeningBalanceAdjustmentDialog> {
  final _formKey = GlobalKey<FormState>();

  OpeningAdjustmentTargetType _targetType = OpeningAdjustmentTargetType.party;

  // Selected targets
  Party? _selectedParty;
  OwnedAccount? _selectedAccount;

  // Party corrected values
  bool _partyIsReceivable = true; // true = Receivable (+), false = Payable (-)
  final TextEditingController _amountController = TextEditingController();

  // Audit and posting fields
  final TextEditingController _reasonController = TextEditingController();
  BusinessDate _adjustmentDate = BusinessDate.today();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  PkrAmount _getAdjustedBalance() {
    final parsed = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (_targetType == OpeningAdjustmentTargetType.party) {
      return _partyIsReceivable
          ? PkrAmount.fromRupees(parsed)
          : PkrAmount.fromRupees(-parsed);
    } else {
      return PkrAmount.fromRupees(parsed);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_targetType == OpeningAdjustmentTargetType.party &&
        _selectedParty == null) {
      setState(() => _errorMessage = 'Please select a customer or supplier.');
      return;
    }
    if (_targetType == OpeningAdjustmentTargetType.account &&
        _selectedAccount == null) {
      setState(() => _errorMessage = 'Please select a bank or cash account.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final service = ref.read(openingBalanceServiceProvider);

      final PkrAmount currentBalance;
      final String targetLabel;
      final PartyId? partyId;
      final AccountId? accountId;

      if (_targetType == OpeningAdjustmentTargetType.party) {
        final partyBal = await ref
            .read(projectionsServiceProvider)
            .getPartyBalance(_selectedParty!.id);
        currentBalance = partyBal.signedNetBalance;
        targetLabel = _selectedParty!.name;
        partyId = _selectedParty!.id;
        accountId = null;
      } else {
        final accBal = await ref
            .read(projectionsServiceProvider)
            .getAccountBalance(_selectedAccount!.id);
        currentBalance = accBal.currentBalance;
        targetLabel = _selectedAccount!.label;
        partyId = null;
        accountId = _selectedAccount!.id;
      }

      final adjustedBalance = _getAdjustedBalance();
      final diff = adjustedBalance - currentBalance;

      if (diff.isZero) {
        setState(() {
          _isSubmitting = false;
          _errorMessage =
              'Adjusted balance matches current balance. No adjustment needed.';
        });
        return;
      }

      final draft = OpeningBalanceAdjustmentDraft(
        targetType: _targetType,
        partyId: partyId,
        accountId: accountId,
        targetLabel: targetLabel,
        currentBalance: currentBalance,
        adjustedBalance: adjustedBalance,
        adjustmentDate: _adjustmentDate,
        reason: _reasonController.text.trim(),
        deviceId: 'DEVICE-01',
      );

      await service.postOpeningAdjustment(draft: draft);

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Opening-balance adjustment posted successfully for $targetLabel.',
            ),
            backgroundColor: ErpColors.success,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isSubmitting = false;
        if (e is AppFailure) {
          _errorMessage = e.message;
        } else if (e is ArgumentError) {
          _errorMessage = e.message.toString();
        } else {
          _errorMessage = 'Failed to post opening adjustment: $e';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.fileDiff,
                          color: ErpColors.navy,
                          size: 24,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Opening-Balance Adjustment',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 20),
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Post an auditable correction to opening balances without mutating original opening entries (CT-055 / FN-03).',
                  style: TextStyle(fontSize: 13, color: ErpColors.muted),
                ),
                const Divider(height: 24),

                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ErpColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: ErpColors.error.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.alertTriangle,
                          color: ErpColors.error,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: ErpColors.error,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // 1. Target Type Segmented Button
                const Text(
                  'Target Type',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 8),
                SegmentedButton<OpeningAdjustmentTargetType>(
                  segments: const [
                    ButtonSegment(
                      value: OpeningAdjustmentTargetType.party,
                      label: Text('Customer / Supplier'),
                      icon: Icon(LucideIcons.users, size: 16),
                    ),
                    ButtonSegment(
                      value: OpeningAdjustmentTargetType.account,
                      label: Text('Bank / Cash Account'),
                      icon: Icon(LucideIcons.wallet, size: 16),
                    ),
                  ],
                  selected: {_targetType},
                  onSelectionChanged: _isSubmitting
                      ? null
                      : (newSet) {
                          setState(() {
                            _targetType = newSet.first;
                            _selectedParty = null;
                            _selectedAccount = null;
                            _amountController.clear();
                            _errorMessage = null;
                          });
                        },
                ),
                const SizedBox(height: 16),

                // 2. Target Selector & Current Balance Display
                if (_targetType == OpeningAdjustmentTargetType.party) ...[
                  _buildPartySection(),
                ] else ...[
                  _buildAccountSection(),
                ],
                const SizedBox(height: 16),

                // 3. Difference & Impact preview
                _buildDifferencePreview(),
                const SizedBox(height: 16),

                // 4. Audit Note / Reason (Mandatory)
                TextFormField(
                  controller: _reasonController,
                  decoration: const InputDecoration(
                    labelText: 'Adjustment Reason / Audit Note *',
                    hintText: 'e.g. Audit reconciliation invoice #LC-99 confirmed higher balance',
                    prefixIcon: Icon(LucideIcons.messageSquare, size: 18),
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Adjustment reason is strictly mandatory for audit trails.';
                    }
                    if (val.trim().length < 5) {
                      return 'Please provide a clear reason (at least 5 characters).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 5. Adjustment Posting Date
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          LucideIcons.calendar,
                          color: ErpColors.navy,
                        ),
                        title: const Text(
                          'Adjustment Accounting Date',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          _adjustmentDate.formatHuman(),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _isSubmitting ? null : _selectDate,
                      icon: const Icon(LucideIcons.calendarDays, size: 16),
                      label: const Text('Change Date'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Actions Footer
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton.icon(
                      onPressed: _isSubmitting ? null : _submit,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(LucideIcons.checkCheck, size: 16),
                      label: Text(
                        _isSubmitting
                            ? 'Posting...'
                            : 'Post Adjustment Voucher',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.navy,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPartySection() {
    final partiesAsync = ref.watch(allPartiesStreamProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        partiesAsync.when(
          data: (parties) {
            return DropdownButtonFormField<Party>(
              initialValue: _selectedParty,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select Customer / Supplier *',
                prefixIcon: Icon(LucideIcons.user, size: 18),
                border: OutlineInputBorder(),
              ),
              items: parties.map((p) {
                final role = p.isCustomer && p.isSupplier
                    ? 'Both'
                    : p.isCustomer
                    ? 'Customer'
                    : 'Supplier';
                return DropdownMenuItem<Party>(
                  value: p,
                  child: Text('${p.name} ($role)'),
                );
              }).toList(),
              onChanged: _isSubmitting
                  ? null
                  : (val) {
                      setState(() {
                        _selectedParty = val;
                      });
                    },
              validator: (val) =>
                  val == null ? 'Please select a customer or supplier.' : null,
            );
          },
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error loading parties: $e'),
        ),
        const SizedBox(height: 12),

        if (_selectedParty != null) ...[
          Consumer(
            builder: (context, ref, _) {
              final balAsync = ref.watch(
                partyBalanceProvider(_selectedParty!.id),
              );
              return balAsync.when(
                data: (bal) {
                  final statusText = bal.isReceivable
                      ? 'Customer Receivable (+)'
                      : bal.isPayable
                      ? 'Supplier Payable (-)'
                      : 'Settled (0)';
                  final statusColor = bal.isReceivable
                      ? ErpColors.navy
                      : bal.isPayable
                      ? ErpColors.amberDark
                      : ErpColors.muted;

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: ErpColors.surfaceLow,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Text(
                          'Current Recorded Balance:',
                          style: TextStyle(
                            fontSize: 13,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        Text(
                          '${bal.signedNetBalance.formatPkr()} ($statusText)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Error loading balance: $e'),
              );
            },
          ),
          const SizedBox(height: 12),

          // Corrected balance inputs
          const Text(
            'Corrected Opening Balance Position',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Receivable (+)')),
              ButtonSegment(value: false, label: Text('Payable (-)')),
            ],
            selected: {_partyIsReceivable},
            onSelectionChanged: _isSubmitting
                ? null
                : (set) => setState(() => _partyIsReceivable = set.first),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _amountController,
            decoration: const InputDecoration(
              labelText: 'Corrected Opening Amount (PKR) *',
              hintText: 'e.g. 500000',
              prefixText: 'PKR ',
              prefixIcon: Icon(LucideIcons.banknote, size: 18),
              border: OutlineInputBorder(),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            onChanged: (_) => setState(() {}),
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'Please enter the corrected opening balance amount.';
              }
              final num = double.tryParse(val.trim());
              if (num == null || num < 0) {
                return 'Please enter a valid positive number.';
              }
              return null;
            },
          ),
        ],
      ],
    );
  }

  Widget _buildAccountSection() {
    final accountsAsync = ref.watch(ownedAccountsStreamProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        accountsAsync.when(
          data: (accounts) {
            return DropdownButtonFormField<OwnedAccount>(
              initialValue: _selectedAccount,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select Bank or Cash Account *',
                prefixIcon: Icon(LucideIcons.wallet, size: 18),
                border: OutlineInputBorder(),
              ),
              items: accounts.map((acc) {
                return DropdownMenuItem<OwnedAccount>(
                  value: acc,
                  child: Text('${acc.label} (${acc.type.name.toUpperCase()})'),
                );
              }).toList(),
              onChanged: _isSubmitting
                  ? null
                  : (val) {
                      setState(() {
                        _selectedAccount = val;
                      });
                    },
              validator: (val) =>
                  val == null ? 'Please select a bank or cash account.' : null,
            );
          },
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error loading accounts: $e'),
        ),
        const SizedBox(height: 12),

        if (_selectedAccount != null) ...[
          Consumer(
            builder: (context, ref, _) {
              final balAsync = ref.watch(
                accountBalanceProvider(_selectedAccount!.id),
              );
              return balAsync.when(
                data: (bal) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: ErpColors.surfaceLow,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Text(
                          'Current Recorded Balance:',
                          style: TextStyle(
                            fontSize: 13,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        Text(
                          bal.currentBalance.formatPkr(),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.navy,
                          ),
                        ),
                      ],
                    ),
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Error loading balance: $e'),
              );
            },
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _amountController,
            decoration: const InputDecoration(
              labelText: 'Corrected Opening Balance (PKR) *',
              hintText: 'e.g. 525000',
              prefixText: 'PKR ',
              prefixIcon: Icon(LucideIcons.banknote, size: 18),
              border: OutlineInputBorder(),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            onChanged: (_) => setState(() {}),
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'Please enter the corrected opening balance amount.';
              }
              final num = double.tryParse(val.trim());
              if (num == null || num < 0) {
                return 'Please enter a valid positive number.';
              }
              return null;
            },
          ),
        ],
      ],
    );
  }

  Widget _buildDifferencePreview() {
    if ((_targetType == OpeningAdjustmentTargetType.party &&
            _selectedParty == null) ||
        (_targetType == OpeningAdjustmentTargetType.account &&
            _selectedAccount == null)) {
      return const SizedBox.shrink();
    }

    final adjustedBalance = _getAdjustedBalance();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ErpColors.surfaceLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ErpColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.calculator, size: 16, color: ErpColors.navy),
              SizedBox(width: 6),
              Text(
                'Adjustment Impact',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ErpColors.charcoal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'New opening target: ${adjustedBalance.formatPkr()}',
            style: const TextStyle(fontSize: 12, color: ErpColors.muted),
          ),
          const SizedBox(height: 4),
          const Text(
            'The delta difference will be posted as an opening-balance correction voucher offset against Owner Opening Equity without altering the historical opening record (FN-03).',
            style: TextStyle(
              fontSize: 11,
              color: ErpColors.muted,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _adjustmentDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        _adjustmentDate = BusinessDate.fromDateTime(picked);
      });
    }
  }
}
