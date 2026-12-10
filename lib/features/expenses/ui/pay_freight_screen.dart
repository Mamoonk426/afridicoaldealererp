import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../parties/providers/party_providers.dart';
import '../../parties/ui/party_form_screen.dart';
import '../providers/expense_providers.dart';

/// Workspace page for recording transport freight for a coal deal (CT-065).
///
/// Invariants (FN-10 / FN-12 / CT-065 Acceptance):
/// - Linked to a specific committed coal deal and truck trip.
/// - Supports "Pay now" (owned bank/cash account with insufficient-funds check)
///   or "Pay later" (on-account payable to a transporter or service provider).
/// - Unsold cost is capitalized to Virtual Coal Inventory (Asset Debit).
/// - Post-sale additional freight adjusts Cost of Goods Sold directly (COGS Expense Debit).
class PayFreightScreen extends ConsumerStatefulWidget {
  const PayFreightScreen({
    super.key,
    required this.dealId,
    required this.dealNumber,
    this.truckPlate,
    this.driverName,
    this.driverPhone,
    this.loadingWeight,
    this.deliveredWeight,
    this.preselectedAccountId,
  });

  final DealId dealId;
  final String dealNumber;
  final String? truckPlate;
  final String? driverName;
  final String? driverPhone;
  final WeightMt? loadingWeight;
  final WeightMt? deliveredWeight;
  final AccountId? preselectedAccountId;

  /// Shows the modal dialog and returns the created [ExpenseVoucher] if successful.
  static Future<ExpenseVoucher?> open(
    BuildContext context, {
    required DealId dealId,
    required String dealNumber,
    String? truckPlate,
    String? driverName,
    String? driverPhone,
    WeightMt? loadingWeight,
    WeightMt? deliveredWeight,
    AccountId? preselectedAccountId,
  }) {
    return ErpWorkflowScreen.open<ExpenseVoucher>(
      context,
      routeName: '/deals/${dealId.value}/freight',

      builder: (ctx) => PayFreightScreen(
        dealId: dealId,
        dealNumber: dealNumber,
        truckPlate: truckPlate,
        driverName: driverName,
        driverPhone: driverPhone,
        loadingWeight: loadingWeight,
        deliveredWeight: deliveredWeight,
        preselectedAccountId: preselectedAccountId,
      ),
    );
  }

  @override
  ConsumerState<PayFreightScreen> createState() => _PayFreightScreenState();
}

enum _FreightCalcMode { ratePerMt, lumpsum }

class _PayFreightScreenState extends ConsumerState<PayFreightScreen> {
  final _formKey = GlobalKey<FormState>();

  _FreightCalcMode _calcMode = _FreightCalcMode.ratePerMt;
  bool _isPayLater = false;
  AccountId? _selectedAccountId;
  PartyId? _selectedPayeeId;
  late BusinessDate _paymentDate;

  final _rateController = TextEditingController();
  final _lumpsumAmountController = TextEditingController();
  final _transporterController = TextEditingController();
  final _biltyController = TextEditingController();
  final _notesController = TextEditingController();

  // Selected weight basis for rate calculation
  WeightMt? _selectedWeight;
  bool _useCustomWeight = false;
  final _customWeightController = TextEditingController();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.preselectedAccountId;
    _paymentDate = BusinessDate.today();

    // Default weight basis: prefer delivered weight if available, else loading weight
    if (widget.deliveredWeight != null && widget.deliveredWeight!.isPositive) {
      _selectedWeight = widget.deliveredWeight;
    } else if (widget.loadingWeight != null &&
        widget.loadingWeight!.isPositive) {
      _selectedWeight = widget.loadingWeight;
    } else {
      _calcMode = _FreightCalcMode.lumpsum;
    }

    _rateController.addListener(_onRateOrWeightChanged);
    _customWeightController.addListener(_onRateOrWeightChanged);
  }

  @override
  void dispose() {
    _rateController.dispose();
    _lumpsumAmountController.dispose();
    _transporterController.dispose();
    _biltyController.dispose();
    _notesController.dispose();
    _customWeightController.dispose();
    super.dispose();
  }

  void _onRateOrWeightChanged() {
    if (_calcMode == _FreightCalcMode.ratePerMt) {
      setState(() {});
    }
  }

  WeightMt? get _effectiveWeight {
    if (_useCustomWeight) {
      final raw = double.tryParse(_customWeightController.text.trim());
      if (raw == null || raw <= 0) return null;
      return WeightMt.fromMt(raw);
    }
    return _selectedWeight;
  }

  PkrAmount? get _computedAmount {
    if (_calcMode == _FreightCalcMode.lumpsum) {
      final raw = _lumpsumAmountController.text.trim().replaceAll(',', '');
      final val = double.tryParse(raw);
      if (val == null || val <= 0) return null;
      return PkrAmount.fromRupees(val);
    } else {
      final rateRaw = _rateController.text.trim().replaceAll(',', '');
      final rate = double.tryParse(rateRaw);
      final weight = _effectiveWeight;
      if (rate == null || rate <= 0 || weight == null || !weight.isPositive) {
        return null;
      }
      final totalRupees = rate * weight.inMt;
      return PkrAmount.fromRupees(totalRupees);
    }
  }

  Future<void> _handleSubmit() async {
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_isPayLater) {
      if (_selectedPayeeId == null) {
        setState(
          () => _errorMessage =
              'Please select a payee (transporter or service provider).',
        );
        return;
      }
    } else if (_selectedAccountId == null) {
      setState(
        () => _errorMessage = 'Please select a paying bank or cash account.',
      );
      return;
    }

    final amount = _computedAmount;
    if (amount == null || !amount.isPositive) {
      setState(
        () => _errorMessage = 'Please enter a valid freight payment amount.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final rateRaw = double.tryParse(
        _rateController.text.trim().replaceAll(',', ''),
      );
      final selectedPayee = _selectedPayeeId == null
          ? null
          : ref
                .read(eligibleExpensePayeesProvider)
                .valueOrNull
                ?.where((p) => p.id == _selectedPayeeId)
                .firstOrNull;
      final transporterText = _transporterController.text.trim().isNotEmpty
          ? _transporterController.text.trim()
          : (_isPayLater ? selectedPayee?.name : null);

      final draft = FreightPaymentDraft(
        dealId: widget.dealId,
        accountId: _isPayLater ? null : _selectedAccountId,
        payeeId: _isPayLater ? _selectedPayeeId : null,
        amount: amount,
        paymentDate: _paymentDate,
        truckPlate: widget.truckPlate,
        driverName: widget.driverName,
        driverPhone: widget.driverPhone,
        transporterName: transporterText,
        biltyNumber: _biltyController.text.trim().isEmpty
            ? null
            : _biltyController.text.trim(),
        ratePerMt: (_calcMode == _FreightCalcMode.ratePerMt && rateRaw != null)
            ? PkrAmount.fromRupees(rateRaw)
            : null,
        weightMt: _calcMode == _FreightCalcMode.ratePerMt
            ? _effectiveWeight
            : null,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      final voucher = await ref
          .read(expenseServiceProvider)
          .postTransportFreightPayment(draft: draft);

      if (mounted) {
        Navigator.of(context).pop(voucher);
        ErpToast.success(
          context,
          title: _isPayLater ? 'Freight Payable Recorded' : 'Freight Paid',
          message: _isPayLater
              ? 'On-account freight of ${amount.formatPkr()} recorded for ${widget.dealNumber}.'
              : 'Transport freight of ${amount.formatPkr()} paid for ${widget.dealNumber}.',
        );
      }
    } on InsufficientFundsFailure catch (e) {
      if (mounted) {
        ErpToast.error(
          context,
          title: 'Insufficient Funds',
          message: e.message,
        );
      }
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } on AppFailure catch (e) {
      if (mounted) {
        ErpToast.error(context, title: 'Payment Failed', message: e.message);
      }
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } catch (e) {
      if (mounted) {
        ErpToast.error(context, title: 'Error', message: e.toString());
      }
      setState(() {
        _errorMessage = 'Failed to post freight payment: $e';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = _isPayLater
        ? null
        : ref.watch(ownedAccountsStreamProvider);
    final payeesAsync = _isPayLater
        ? ref.watch(eligibleExpensePayeesProvider)
        : null;
    final selectedPayee = _selectedPayeeId == null
        ? null
        : payeesAsync?.valueOrNull
              ?.where((p) => p.id == _selectedPayeeId)
              .firstOrNull;
    final computed = _computedAmount;

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Record freight payment',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          return Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: ErpColors.navy.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(
                                  ErpRadii.small,
                                ),
                              ),
                              child: const Icon(
                                LucideIcons.truck,
                                size: 22,
                                color: ErpColors.navy,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Pay Transport Freight',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Deal ${widget.dealNumber} • Direct Landed Cost',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: ErpColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Truck & Driver Context Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: ErpColors.surfaceLow,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.idCard,
                          size: 16,
                          color: ErpColors.slate,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Truck: ${widget.truckPlate ?? "Unassigned"}  •  Driver: ${widget.driverName ?? "Unassigned"}'
                            '${widget.driverPhone != null ? " (${widget.driverPhone})" : ""}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Error Banner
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
                    const SizedBox(height: 12),
                  ],

                  // Body (Scrollable)
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Calculation Mode Toggle
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Freight Pricing Mode:',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SegmentedButton<_FreightCalcMode>(
                                segments: const [
                                  ButtonSegment(
                                    value: _FreightCalcMode.ratePerMt,
                                    label: Text('Rate / MT × Weight'),
                                    icon: Icon(LucideIcons.scale, size: 14),
                                  ),
                                  ButtonSegment(
                                    value: _FreightCalcMode.lumpsum,
                                    label: Text('Lumpsum Amount'),
                                    icon: Icon(LucideIcons.banknote, size: 14),
                                  ),
                                ],
                                selected: {_calcMode},
                                onSelectionChanged: (set) {
                                  setState(() => _calcMode = set.first);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Mode 1: Rate per MT x Weight MT
                          if (_calcMode == _FreightCalcMode.ratePerMt) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: _rateController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Freight Rate (Rs / MT) *',
                                      hintText: 'e.g. 2500',
                                      prefixText: 'Rs ',
                                      prefixIcon: Icon(
                                        LucideIcons.circleDollarSign,
                                        size: 18,
                                      ),
                                    ),
                                    validator: (v) {
                                      if (_calcMode ==
                                          _FreightCalcMode.ratePerMt) {
                                        final raw = double.tryParse(
                                          v?.replaceAll(',', '') ?? '',
                                        );
                                        if (raw == null || raw <= 0) {
                                          return 'Enter rate/MT';
                                        }
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Weight Basis:',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: ErpColors.slate,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          if (widget.deliveredWeight != null)
                                            ChoiceChip(
                                              label: Text(
                                                'Delivered (${widget.deliveredWeight!.format()})',
                                              ),
                                              selected:
                                                  !_useCustomWeight &&
                                                  _selectedWeight ==
                                                      widget.deliveredWeight,
                                              onSelected: (_) {
                                                setState(() {
                                                  _useCustomWeight = false;
                                                  _selectedWeight =
                                                      widget.deliveredWeight;
                                                });
                                              },
                                            ),
                                          if (widget.loadingWeight != null)
                                            ChoiceChip(
                                              label: Text(
                                                'Loading (${widget.loadingWeight!.format()})',
                                              ),
                                              selected:
                                                  !_useCustomWeight &&
                                                  _selectedWeight ==
                                                      widget.loadingWeight,
                                              onSelected: (_) {
                                                setState(() {
                                                  _useCustomWeight = false;
                                                  _selectedWeight =
                                                      widget.loadingWeight;
                                                });
                                              },
                                            ),
                                          ChoiceChip(
                                            label: const Text('Custom MT'),
                                            selected: _useCustomWeight,
                                            onSelected: (_) {
                                              setState(
                                                () => _useCustomWeight = true,
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                      if (_useCustomWeight) ...[
                                        const SizedBox(height: 8),
                                        TextFormField(
                                          controller: _customWeightController,
                                          keyboardType:
                                              const TextInputType.numberWithOptions(
                                                decimal: true,
                                              ),
                                          decoration: const InputDecoration(
                                            labelText: 'Custom Weight (MT) *',
                                            suffixText: 'MT',
                                            isDense: true,
                                          ),
                                          validator: (v) {
                                            if (_useCustomWeight) {
                                              final raw = double.tryParse(
                                                v ?? '',
                                              );
                                              if (raw == null || raw <= 0) {
                                                return 'Enter custom weight';
                                              }
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Mode 2: Lumpsum Amount
                          if (_calcMode == _FreightCalcMode.lumpsum) ...[
                            TextFormField(
                              controller: _lumpsumAmountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Total Freight Amount (Rs) *',
                                hintText: 'e.g. 65000',
                                prefixText: 'Rs ',
                                prefixIcon: Icon(
                                  LucideIcons.banknote,
                                  size: 18,
                                ),
                              ),
                              onChanged: (_) => setState(() {}),
                              validator: (v) {
                                if (_calcMode == _FreightCalcMode.lumpsum) {
                                  final raw = double.tryParse(
                                    v?.replaceAll(',', '') ?? '',
                                  );
                                  if (raw == null || raw <= 0) {
                                    return 'Enter freight amount';
                                  }
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Payment Timing Toggle: Pay now vs Pay later
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Payment Timing:',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SegmentedButton<bool>(
                                segments: const [
                                  ButtonSegment<bool>(
                                    value: false,
                                    label: Text('Pay now'),
                                    icon: Icon(LucideIcons.wallet, size: 14),
                                  ),
                                  ButtonSegment<bool>(
                                    value: true,
                                    label: Text('Pay later'),
                                    icon: Icon(LucideIcons.clock, size: 14),
                                  ),
                                ],
                                selected: {_isPayLater},
                                onSelectionChanged: (selection) {
                                  setState(() {
                                    _isPayLater = selection.first;
                                    _errorMessage = null;
                                  });
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Paying Account Selection (Pay now) OR Payee (Pay later)
                          if (!_isPayLater)
                            accountsAsync!.when(
                              loading: () => const LinearProgressIndicator(),
                              error: (e, _) => Text(
                                'Error loading accounts: $e',
                                style: const TextStyle(color: ErpColors.error),
                              ),
                              data: (accounts) {
                                final active = accounts
                                    .where((a) => !a.isArchived)
                                    .toList();
                                return _buildAccountDropdown(active);
                              },
                            )
                          else
                            payeesAsync!.when(
                              loading: () => const LinearProgressIndicator(),
                              error: (e, _) => Text(
                                'Error loading payees: $e',
                                style: const TextStyle(color: ErpColors.error),
                              ),
                              data: (payees) => _buildPayeeDropdown(payees),
                            ),
                          const SizedBox(height: 16),

                          // Payment Date & Bilty Number
                          LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 360) {
                                return Column(
                                  children: [
                                    _buildDateField(),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _biltyController,
                                      decoration: const InputDecoration(
                                        labelText: 'Bilty / LR # (Optional)',
                                        hintText: 'e.g. BL-5542',
                                        prefixIcon: Icon(
                                          LucideIcons.fileCheck2,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _buildDateField()),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _biltyController,
                                      decoration: const InputDecoration(
                                        labelText: 'Bilty / LR # (Optional)',
                                        hintText: 'e.g. BL-5542',
                                        prefixIcon: Icon(
                                          LucideIcons.fileCheck2,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Transporter Name & Operational Notes
                          LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 360) {
                                return Column(
                                  children: [
                                    TextFormField(
                                      controller: _transporterController,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Transporter / Company (Optional)',
                                        hintText: 'e.g. Bolan Goods Transport',
                                        prefixIcon: Icon(
                                          LucideIcons.building,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _notesController,
                                      decoration: const InputDecoration(
                                        labelText: 'Payment Notes (Optional)',
                                        hintText:
                                            'e.g. Advance diesel paid at pit',
                                        prefixIcon: Icon(
                                          LucideIcons.stickyNote,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _transporterController,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Transporter / Company (Optional)',
                                        hintText: 'e.g. Bolan Goods Transport',
                                        prefixIcon: Icon(
                                          LucideIcons.building,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _notesController,
                                      decoration: const InputDecoration(
                                        labelText: 'Payment Notes (Optional)',
                                        hintText:
                                            'e.g. Advance diesel paid at pit',
                                        prefixIcon: Icon(
                                          LucideIcons.stickyNote,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Invariant / Review Notice Banner
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _isPayLater
                                  ? Colors.amber.shade50
                                  : Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(
                                ErpRadii.small,
                              ),
                              border: Border.all(
                                color: _isPayLater
                                    ? Colors.amber.shade300
                                    : Colors.blue.shade200,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  _isPayLater
                                      ? LucideIcons.clock
                                      : LucideIcons.shieldCheck,
                                  color: _isPayLater
                                      ? Colors.amber.shade900
                                      : ErpColors.navy,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _isPayLater
                                        ? 'Added to payable: ${selectedPayee?.name ?? 'Select payee'}. No cash moves now.'
                                        : 'Paid freight reduces the selected bank/cash account. '
                                              'Cost is capitalized into virtual coal inventory if the deal is unsold, or adjusts COGS directly if sold.',
                                    style: TextStyle(
                                      fontSize: _isPayLater ? 12 : 11,
                                      color: _isPayLater
                                          ? Colors.amber.shade900
                                          : ErpColors.navy,
                                      fontWeight: _isPayLater
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),

                  // Footer
                  LayoutBuilder(
                    builder: (context, footerConstraints) {
                      final isCompact = footerConstraints.maxWidth < 400;
                      if (isCompact) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              runSpacing: 4,
                              children: [
                                const Text(
                                  'Total Freight to Pay:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: ErpColors.muted,
                                  ),
                                ),
                                Text(
                                  computed != null
                                      ? computed.formatPkr()
                                      : 'Rs 0.00',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: ErpColors.navy,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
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
                                  : const Icon(LucideIcons.check, size: 16),
                              label: Text(
                                _isSubmitting
                                    ? 'Posting...'
                                    : 'Post Freight Payment',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: ErpColors.navy,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              child: const Text('Cancel'),
                            ),
                          ],
                        );
                      }
                      return Wrap(
                        spacing: 16,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Freight to Pay:',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: ErpColors.muted,
                                ),
                              ),
                              Text(
                                computed != null
                                    ? computed.formatPkr()
                                    : 'Rs 0.00',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: ErpColors.navy,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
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
                                    : const Icon(LucideIcons.check, size: 16),
                                label: Text(
                                  _isSubmitting
                                      ? 'Posting...'
                                      : 'Post Freight Payment',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ErpColors.navy,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _addNewPayee() async {
    final created = await PartyFormScreen.open(
      context,
      defaultSupplier: false,
      defaultCustomer: false,
      defaultTransporter: true,
    );
    if (!mounted || created == null) return;
    if (created.isTransporter || created.isServiceProvider) {
      setState(() => _selectedPayeeId = created.id);
    }
  }

  Widget _buildPayeeDropdown(List<Party> payees) {
    final effectiveValue = payees.any((p) => p.id == _selectedPayeeId)
        ? _selectedPayeeId
        : null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ErpSelectFormField<PartyId>(
            key: ValueKey('freight_payee_${payees.length}'),
            initialValue: effectiveValue,
            label: 'Payee (Transporter / Service Provider)',
            isRequired: true,
            showFloatingLabel: true,
            searchable: true,
            prefixIcon: LucideIcons.userCheck,
            items: payees.map((party) {
              final roles = [
                if (party.isTransporter) 'Transporter',
                if (party.isServiceProvider) 'Service provider',
              ].join(' • ');
              return ErpSelectItem<PartyId>(
                value: party.id,
                label: party.name,
                subtitle: roles.isNotEmpty ? roles : 'Eligible Payee',
                icon: LucideIcons.user,
              );
            }).toList(),
            onChanged: (val) => setState(() => _selectedPayeeId = val),
            validator: (val) => _isPayLater && val == null
                ? 'Please select a payee (transporter or service provider)'
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: OutlinedButton.icon(
            onPressed: _addNewPayee,
            icon: const Icon(LucideIcons.userPlus, size: 15),
            label: const Text('Add new'),
          ),
        ),
      ],
    );
  }

  Widget _buildAccountDropdown(List<OwnedAccount> accounts) {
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
                data: (bal) {
                  final computed = _computedAmount;
                  final hasShortage =
                      computed != null &&
                      bal.currentBalance.paisa < computed.paisa;
                  return Row(
                    children: [
                      Text(
                        'Available: ${bal.currentBalance.formatPkr()}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: hasShortage ? ErpColors.error : ErpColors.navy,
                        ),
                      ),
                      if (hasShortage) ...[
                        const SizedBox(width: 8),
                        const Text(
                          '• Insufficient Funds!',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.error,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildDateField() {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _paymentDate.toDateTime(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() => _paymentDate = BusinessDate.fromDateTime(picked));
        }
      },
      borderRadius: BorderRadius.circular(ErpRadii.control),
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Payment Date *',
          prefixIcon: Icon(LucideIcons.calendar, size: 18),
        ),
        child: Text(
          _paymentDate.toIsoDate(),
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }
}
