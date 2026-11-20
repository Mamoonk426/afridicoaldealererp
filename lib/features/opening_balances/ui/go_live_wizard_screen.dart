import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../parties/providers/party_providers.dart';
import '../providers/opening_balance_providers.dart';

/// One-time Go-Live Opening-Balance Migration Wizard (CT-054).
///
/// Invariants (FN-02, DT-04, AC-18):
/// - Sets the official `go_live_date` cut-off.
/// - Posts balanced opening journals (Total Assets = Liabilities + Opening Equity).
/// - Prohibits routine pre-cutoff transactions.
class GoLiveWizardScreen extends ConsumerStatefulWidget {
  const GoLiveWizardScreen({super.key});

  static Future<bool?> open(BuildContext context) {
    return ErpWorkflowScreen.open<bool>(
      context,
      routeName: '/settings/opening-balances',

      builder: (_) => const GoLiveWizardScreen(),
    );
  }

  @override
  ConsumerState<GoLiveWizardScreen> createState() => _GoLiveWizardScreenState();
}

class _InventoryLotForm {
  final TextEditingController dealNumberController = TextEditingController();
  final TextEditingController mineNameController = TextEditingController();
  final TextEditingController weightController = TextEditingController();
  final TextEditingController rateController = TextEditingController();

  void dispose() {
    dealNumberController.dispose();
    mineNameController.dispose();
    weightController.dispose();
    rateController.dispose();
  }

  WeightMt get weight =>
      WeightMt.fromMt(double.tryParse(weightController.text.trim()) ?? 0.0);
  RatePerMt get rate =>
      RatePerMt.fromRupees(double.tryParse(rateController.text.trim()) ?? 0.0);
  PkrAmount get costBasis => PkrAmount.fromRupees(weight.inMt * rate.inRupees);
}

class _GoLiveWizardScreenState extends ConsumerState<GoLiveWizardScreen> {
  int _currentStep = 0;
  BusinessDate _goLiveDate = BusinessDate.today();

  // Step 2: Account balances
  final Map<String, TextEditingController> _accountControllers = {};

  // Step 3: Party balances
  final Map<String, TextEditingController> _partyControllers = {};
  final Map<String, bool> _partyIsReceivable =
      {}; // true = Receivable (+), false = Payable (-)

  // Step 4: Inventory lots
  final List<_InventoryLotForm> _inventoryLots = [];

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    for (final c in _accountControllers.values) {
      c.dispose();
    }
    for (final c in _partyControllers.values) {
      c.dispose();
    }
    for (final lot in _inventoryLots) {
      lot.dispose();
    }
    super.dispose();
  }

  Future<void> _selectGoLiveDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _goLiveDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() {
        _goLiveDate = BusinessDate.fromDateTime(picked);
      });
    }
  }

  void _addInventoryLot() {
    final lot = _InventoryLotForm();
    lot.dealNumberController.text =
        'D-OPEN-${(_inventoryLots.length + 1).toString().padLeft(3, '0')}';
    lot.weightController.addListener(() => setState(() {}));
    lot.rateController.addListener(() => setState(() {}));
    setState(() {
      _inventoryLots.add(lot);
    });
  }

  void _removeInventoryLot(int index) {
    final removed = _inventoryLots.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  PkrAmount _computeTotalAccountFunds() {
    var sum = 0.0;
    for (final c in _accountControllers.values) {
      final val = double.tryParse(c.text.trim()) ?? 0.0;
      if (val > 0) sum += val;
    }
    return PkrAmount.fromRupees(sum);
  }

  PkrAmount _computeTotalReceivables(List<Party> parties) {
    var sum = 0.0;
    for (final p in parties) {
      final c = _partyControllers[p.id.value];
      final isRec = _partyIsReceivable[p.id.value] ?? true;
      if (c != null && isRec) {
        final val = double.tryParse(c.text.trim()) ?? 0.0;
        if (val > 0) sum += val;
      }
    }
    return PkrAmount.fromRupees(sum);
  }

  PkrAmount _computeTotalPayables(List<Party> parties) {
    var sum = 0.0;
    for (final p in parties) {
      final c = _partyControllers[p.id.value];
      final isRec = _partyIsReceivable[p.id.value] ?? true;
      if (c != null && !isRec) {
        final val = double.tryParse(c.text.trim()) ?? 0.0;
        if (val > 0) sum += val;
      }
    }
    return PkrAmount.fromRupees(sum);
  }

  PkrAmount _computeTotalInventoryValuation() {
    var sum = 0.0;
    for (final lot in _inventoryLots) {
      sum += lot.costBasis.inRupees;
    }
    return PkrAmount.fromRupees(sum);
  }

  Future<void> _handleSubmit(
    List<OwnedAccount> accounts,
    List<Party> parties,
  ) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final accountDrafts = <AccountOpeningBalanceDraft>[];
      for (final acc in accounts) {
        final c = _accountControllers[acc.id.value];
        final val = double.tryParse(c?.text.trim() ?? '') ?? 0.0;
        if (val > 0) {
          accountDrafts.add(
            AccountOpeningBalanceDraft(
              accountId: acc.id,
              accountLabel: acc.label,
              type: acc.type,
              balance: PkrAmount.fromRupees(val),
            ),
          );
        }
      }

      final partyDrafts = <PartyOpeningBalanceDraft>[];
      for (final p in parties) {
        final c = _partyControllers[p.id.value];
        final isRec = _partyIsReceivable[p.id.value] ?? true;
        final val = double.tryParse(c?.text.trim() ?? '') ?? 0.0;
        if (val > 0) {
          final signedAmount = isRec
              ? PkrAmount.fromRupees(val)
              : PkrAmount.fromRupees(-val);
          partyDrafts.add(
            PartyOpeningBalanceDraft(
              partyId: p.id,
              partyName: p.name,
              isSupplier: p.isSupplier,
              isCustomer: p.isCustomer,
              signedNetBalance: signedAmount,
            ),
          );
        }
      }

      final lotDrafts = <InventoryOpeningLotDraft>[];
      for (final lot in _inventoryLots) {
        if (lot.weight.isPositive && lot.rate.paisaPerMt > 0) {
          lotDrafts.add(
            InventoryOpeningLotDraft.create(
              dealNumber: lot.dealNumberController.text.trim(),
              mineName: lot.mineNameController.text.trim().isEmpty
                  ? null
                  : lot.mineNameController.text.trim(),
              weightMt: lot.weight,
              ratePerMt: lot.rate,
            ),
          );
        }
      }

      final setup = OpeningBalanceSetup(
        goLiveDate: _goLiveDate,
        accountBalances: accountDrafts,
        partyBalances: partyDrafts,
        inventoryLots: lotDrafts,
      );

      final service = ref.read(openingBalanceServiceProvider);
      await service.postOpeningBalances(setup);

      // Refresh providers
      ref.invalidate(isGoLiveConfiguredProvider);
      ref.invalidate(goLiveDateProvider);

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Go-Live Opening Balances established for ${_goLiveDate.formatHuman()}!',
            ),
            backgroundColor: ErpColors.navy,
          ),
        );
      }
    } on ValidationFailure catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to establish opening balances: $e';
        _isSubmitting = false;
      });
    }
  }

  Widget _wrapStepContent(Widget content, {required bool isScrollableParent}) {
    if (isScrollableParent) {
      return content;
    }
    return SingleChildScrollView(child: content);
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(ownedAccountsStreamProvider);
    final partiesAsync = ref.watch(partiesStreamProvider);

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Opening balances',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxHeight < 480;
          final hPadding = constraints.maxWidth < 360
              ? 12.0
              : (isCompact ? 16.0 : 24.0);
          final vPadding = constraints.maxHeight < 500
              ? 10.0
              : (isCompact ? 14.0 : 24.0);

          Widget contentForStep(bool isScrollableParent) => accountsAsync.when(
            data: (accounts) => partiesAsync.when(
              data: (parties) => _buildCurrentStep(
                accounts,
                parties,
                isScrollableParent: isScrollableParent,
              ),
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (e, _) => Text('Error loading parties: $e'),
            ),
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (e, _) => Text('Error loading accounts: $e'),
          );

          final footerWidget = accountsAsync.maybeWhen(
            data: (accounts) => partiesAsync.maybeWhen(
              data: (parties) => _buildFooterActions(accounts, parties),
              orElse: () => const SizedBox.shrink(),
            ),
            orElse: () => const SizedBox.shrink(),
          );

          final headerWidget = Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: ErpColors.navy.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.flag,
                  color: ErpColors.navy,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Go-Live Opening-Balance Wizard',
                      style: TextStyle(
                        fontSize: constraints.maxWidth < 360 ? 16 : 18,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'One-time migration setup: establish cutoff date, starting balances, and virtual inventory.',
                      style: TextStyle(fontSize: 11, color: ErpColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          );

          final errorBanner = _errorMessage != null
              ? Container(
                  margin: const EdgeInsets.only(bottom: 12),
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
                )
              : null;

          if (isCompact) {
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: hPadding,
                vertical: vPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  headerWidget,
                  const SizedBox(height: 12),
                  _buildStepIndicator(),
                  const SizedBox(height: 12),
                  ?errorBanner,
                  contentForStep(true),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 10),
                  footerWidget,
                ],
              ),
            );
          }

          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: hPadding,
              vertical: vPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                headerWidget,
                const SizedBox(height: 16),
                _buildStepIndicator(),
                const SizedBox(height: 16),
                ?errorBanner,
                Expanded(child: contentForStep(false)),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                footerWidget,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStepIndicator() {
    final steps = [
      '1. Cutoff Date',
      '2. Bank & Cash',
      '3. Parties',
      '4. Inventory',
      '5. Review & Post',
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: List.generate(steps.length, (idx) {
        final isActive = _currentStep == idx;
        final isDone = _currentStep > idx;

        return InkWell(
          onTap: () => setState(() => _currentStep = idx),
          borderRadius: BorderRadius.circular(ErpRadii.card),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isActive
                  ? ErpColors.navy
                  : isDone
                  ? ErpColors.navy.withValues(alpha: 0.12)
                  : ErpColors.canvas,
              borderRadius: BorderRadius.circular(ErpRadii.card),
              border: Border.all(
                color: isActive ? ErpColors.navy : ErpColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isDone)
                  const Icon(LucideIcons.check, size: 12, color: ErpColors.navy)
                else
                  Text(
                    '${idx + 1}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isActive ? Colors.white : ErpColors.charcoal,
                    ),
                  ),
                const SizedBox(width: 6),
                Text(
                  steps[idx].substring(3),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: isActive ? Colors.white : ErpColors.charcoal,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildCurrentStep(
    List<OwnedAccount> accounts,
    List<Party> parties, {
    bool isScrollableParent = false,
  }) {
    switch (_currentStep) {
      case 0:
        return _buildStep1Date(isScrollableParent: isScrollableParent);
      case 1:
        return _buildStep2Accounts(
          accounts,
          isScrollableParent: isScrollableParent,
        );
      case 2:
        return _buildStep3Parties(
          parties,
          isScrollableParent: isScrollableParent,
        );
      case 3:
        return _buildStep4Inventory(isScrollableParent: isScrollableParent);
      case 4:
        return _buildStep5Review(
          accounts,
          parties,
          isScrollableParent: isScrollableParent,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildStep1Date({bool isScrollableParent = false}) {
    return _wrapStepContent(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Step 1: Set Go-Live Accounting Cutoff Date',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ErpColors.charcoal,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'This date locks in your official software launch. All normal routine vouchers (purchases, sales, payments) '
            'cannot be dated prior to this cutoff date. All opening balances will be anchored as of this date.',
            style: TextStyle(fontSize: 13, color: ErpColors.muted),
          ),
          const SizedBox(height: 20),
          InkWell(
            onTap: _selectGoLiveDate,
            borderRadius: BorderRadius.circular(ErpRadii.control),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ErpColors.canvas,
                borderRadius: BorderRadius.circular(ErpRadii.control),
                border: Border.all(color: ErpColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.calendar,
                    size: 24,
                    color: ErpColors.navy,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Go-Live Cutoff Date',
                          style: TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _goLiveDate.formatHuman(),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: ErpColors.muted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      isScrollableParent: isScrollableParent,
    );
  }

  Widget _buildStep2Accounts(
    List<OwnedAccount> accounts, {
    bool isScrollableParent = false,
  }) {
    for (final acc in accounts) {
      _accountControllers.putIfAbsent(
        acc.id.value,
        () => TextEditingController(),
      );
    }

    return _wrapStepContent(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Step 2: Bank & Cash Starting Balances',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Enter starting funds for each account at go-live.',
                    style: TextStyle(fontSize: 12, color: ErpColors.muted),
                  ),
                ],
              ),
              Text(
                'Total: ${_computeTotalAccountFunds().formatPkr()}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: ErpColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (accounts.isEmpty)
            const Text(
              'No bank or cash accounts found. Create them in Banking first.',
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: accounts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final acc = accounts[index];
                final controller = _accountControllers[acc.id.value]!;

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.canvas,
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    border: Border.all(color: ErpColors.border),
                  ),
                  child: LayoutBuilder(
                    builder: (context, cardConstraints) {
                      final isCardCompact = cardConstraints.maxWidth < 360;
                      if (isCardCompact) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  acc.type == OwnedAccountType.cash
                                      ? LucideIcons.wallet
                                      : LucideIcons.landmark,
                                  color: ErpColors.navy,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        acc.label,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        acc.type == OwnedAccountType.cash
                                            ? 'Cash Register'
                                            : (acc.bankName ?? 'Bank'),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: ErpColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: controller,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}'),
                                ),
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: '0',
                                prefixText: 'Rs ',
                                isDense: true,
                              ),
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Icon(
                            acc.type == OwnedAccountType.cash
                                ? LucideIcons.wallet
                                : LucideIcons.landmark,
                            color: ErpColors.navy,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  acc.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  acc.type == OwnedAccountType.cash
                                      ? 'Cash Register'
                                      : (acc.bankName ?? 'Bank'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 160,
                            child: TextFormField(
                              controller: controller,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}'),
                                ),
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: '0',
                                prefixText: 'Rs ',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
        ],
      ),
      isScrollableParent: isScrollableParent,
    );
  }

  Widget _buildStep3Parties(
    List<Party> parties, {
    bool isScrollableParent = false,
  }) {
    for (final p in parties) {
      _partyControllers.putIfAbsent(p.id.value, () => TextEditingController());
      _partyIsReceivable.putIfAbsent(p.id.value, () => p.isCustomer);
    }

    final totalRec = _computeTotalReceivables(parties);
    final totalPay = _computeTotalPayables(parties);

    return _wrapStepContent(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Step 3: Supplier & Customer Signed Balances',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Receivable (+) = Customer owes dealer. Payable (-) = Dealer owes supplier.',
                    style: TextStyle(fontSize: 12, color: ErpColors.muted),
                  ),
                ],
              ),
              Wrap(
                spacing: 12,
                children: [
                  Text(
                    'Receivables: ${totalRec.formatPkr()}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.success,
                    ),
                  ),
                  Text(
                    'Payables: ${totalPay.formatPkr()}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.error,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (parties.isEmpty)
            const Text(
              'No parties found. Create suppliers and customers first.',
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: parties.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final party = parties[index];
                final controller = _partyControllers[party.id.value]!;
                final isReceivable = _partyIsReceivable[party.id.value] ?? true;

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.canvas,
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    border: Border.all(color: ErpColors.border),
                  ),
                  child: LayoutBuilder(
                    builder: (context, cardConstraints) {
                      final isCardCompact = cardConstraints.maxWidth < 460;
                      if (isCardCompact) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  party.isCustomer
                                      ? LucideIcons.userCheck
                                      : LucideIcons.truck,
                                  color: isReceivable
                                      ? ErpColors.success
                                      : ErpColors.error,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        party.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        party.isCustomer && party.isSupplier
                                            ? 'Customer & Supplier'
                                            : party.isCustomer
                                            ? 'Customer'
                                            : 'Supplier',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: ErpColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SegmentedButton<bool>(
                                  segments: const [
                                    ButtonSegment(
                                      value: true,
                                      label: Text(
                                        '+ Rec',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ),
                                    ButtonSegment(
                                      value: false,
                                      label: Text(
                                        '- Pay',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ],
                                  selected: {isReceivable},
                                  onSelectionChanged: (set) {
                                    setState(() {
                                      _partyIsReceivable[party.id.value] =
                                          set.first;
                                    });
                                  },
                                ),
                                SizedBox(
                                  width: cardConstraints.maxWidth < 320
                                      ? double.infinity
                                      : 150,
                                  child: TextFormField(
                                    controller: controller,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d+\.?\d{0,2}'),
                                      ),
                                    ],
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                      hintText: '0',
                                      prefixText: 'Rs ',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Icon(
                            party.isCustomer
                                ? LucideIcons.userCheck
                                : LucideIcons.truck,
                            color: isReceivable
                                ? ErpColors.success
                                : ErpColors.error,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  party.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  party.isCustomer && party.isSupplier
                                      ? 'Customer & Supplier'
                                      : party.isCustomer
                                      ? 'Customer'
                                      : 'Supplier',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                value: true,
                                label: Text(
                                  '+ Rec',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                              ButtonSegment(
                                value: false,
                                label: Text(
                                  '- Pay',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                            selected: {isReceivable},
                            onSelectionChanged: (set) {
                              setState(() {
                                _partyIsReceivable[party.id.value] = set.first;
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 140,
                            child: TextFormField(
                              controller: controller,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}'),
                                ),
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: '0',
                                prefixText: 'Rs ',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
        ],
      ),
      isScrollableParent: isScrollableParent,
    );
  }

  Widget _buildStep4Inventory({bool isScrollableParent = false}) {
    final totalValuation = _computeTotalInventoryValuation();

    return _wrapStepContent(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Step 4: Legacy Unsold Coal Inventory',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Coal physically in stock or in transit awaiting sale at go-live.',
                    style: TextStyle(fontSize: 12, color: ErpColors.muted),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: _addInventoryLot,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text('Add Coal Lot'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_inventoryLots.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Total Opening Inventory Valuation: ${totalValuation.formatPkr()}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.navy,
                ),
              ),
            ),
          if (_inventoryLots.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ErpColors.canvas,
                borderRadius: BorderRadius.circular(ErpRadii.control),
                border: Border.all(color: ErpColors.border),
              ),
              child: const Text(
                'No legacy unsold coal lots added. (Optional: click "+ Add Coal Lot" if you had coal in stock at go-live).',
                style: TextStyle(fontSize: 13, color: ErpColors.muted),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _inventoryLots.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final lot = _inventoryLots[index];
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.canvas,
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    border: Border.all(color: ErpColors.border),
                  ),
                  child: LayoutBuilder(
                    builder: (context, lotConstraints) {
                      final isLotCompact = lotConstraints.maxWidth < 450;
                      return Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                'Lot #${index + 1}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: lot.dealNumberController,
                                  decoration: const InputDecoration(
                                    labelText: 'Deal Number',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: lot.mineNameController,
                                  decoration: const InputDecoration(
                                    labelText: 'Mine / Source',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  LucideIcons.trash2,
                                  size: 16,
                                  color: ErpColors.error,
                                ),
                                onPressed: () => _removeInventoryLot(index),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (isLotCompact) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: lot.weightController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Weight (MT)',
                                      suffixText: 'MT',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: lot.rateController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Rate / MT',
                                      prefixText: 'Rs ',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Cost Basis Valuation',
                                isDense: true,
                              ),
                              child: Text(
                                lot.costBasis.formatPkr(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: ErpColors.navy,
                                ),
                              ),
                            ),
                          ] else
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: lot.weightController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Weight (MT)',
                                      suffixText: 'MT',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: lot.rateController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Rate / MT',
                                      prefixText: 'Rs ',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Cost Basis Valuation',
                                      isDense: true,
                                    ),
                                    child: Text(
                                      lot.costBasis.formatPkr(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: ErpColors.navy,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
        ],
      ),
      isScrollableParent: isScrollableParent,
    );
  }

  Widget _buildStep5Review(
    List<OwnedAccount> accounts,
    List<Party> parties, {
    bool isScrollableParent = false,
  }) {
    final totalAccounts = _computeTotalAccountFunds();
    final totalReceivables = _computeTotalReceivables(parties);
    final totalPayables = _computeTotalPayables(parties);
    final totalInventory = _computeTotalInventoryValuation();

    final totalAssets = PkrAmount.fromPaisa(
      totalAccounts.paisa + totalReceivables.paisa + totalInventory.paisa,
    );
    final totalLiabilities = totalPayables;
    final netEquity = PkrAmount.fromPaisa(
      totalAssets.paisa - totalLiabilities.paisa,
    );

    return _wrapStepContent(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Step 5: Review Opening Trial Balance & Equity',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ErpColors.charcoal,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Confirm the initial financial snapshot. Every opening voucher creates a balanced journal posting.',
            style: TextStyle(fontSize: 12, color: ErpColors.muted),
          ),
          const SizedBox(height: 16),

          // Trial balance breakdown cards
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ErpColors.canvas,
              borderRadius: BorderRadius.circular(ErpRadii.control),
              border: Border.all(color: ErpColors.border),
            ),
            child: Column(
              children: [
                _buildReviewRow(
                  'Go-Live Date Cutoff:',
                  _goLiveDate.formatHuman(),
                  isBold: true,
                ),
                const Divider(),
                _buildReviewRow(
                  'Cash & Bank Starting Funds (Asset):',
                  totalAccounts.formatPkr(),
                ),
                _buildReviewRow(
                  'Customer Receivables (Asset):',
                  totalReceivables.formatPkr(),
                ),
                _buildReviewRow(
                  'Legacy Coal Inventory (Asset):',
                  totalInventory.formatPkr(),
                ),
                const Divider(),
                _buildReviewRow(
                  'Total Opening Assets:',
                  totalAssets.formatPkr(),
                  isBold: true,
                  color: ErpColors.navy,
                ),
                const SizedBox(height: 8),
                _buildReviewRow(
                  'Supplier Payables (Liability):',
                  totalPayables.formatPkr(),
                  color: ErpColors.error,
                ),
                const Divider(),
                _buildReviewRow(
                  'Net Owner Opening Equity:',
                  netEquity.formatPkr(),
                  isBold: true,
                  color: ErpColors.success,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ErpColors.amber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(ErpRadii.control),
              border: Border.all(color: ErpColors.amber.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(
                  LucideIcons.alertTriangle,
                  size: 20,
                  color: ErpColors.amberDark,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Once established, go-live opening balances cannot be overwritten directly. '
                    'Any subsequent adjustments require Opening-Balance Adjustment Vouchers.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: ErpColors.charcoal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      isScrollableParent: isScrollableParent,
    );
  }

  Widget _buildReviewRow(
    String label,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
                color: ErpColors.charcoal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 15 : 13,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
              color: color ?? ErpColors.charcoal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterActions(List<OwnedAccount> accounts, List<Party> parties) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (_currentStep > 0)
          OutlinedButton.icon(
            onPressed: _isSubmitting
                ? null
                : () => setState(() => _currentStep--),
            icon: const Icon(LucideIcons.chevronLeft, size: 16),
            label: const Text('Back'),
          )
        else
          TextButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        if (_currentStep < 4)
          ElevatedButton.icon(
            onPressed: () => setState(() => _currentStep++),
            icon: const Icon(LucideIcons.chevronRight, size: 16),
            label: const Text('Next'),
            style: ElevatedButton.styleFrom(
              backgroundColor: ErpColors.navy,
              foregroundColor: Colors.white,
            ),
          )
        else
          ElevatedButton.icon(
            onPressed: _isSubmitting
                ? null
                : () => _handleSubmit(accounts, parties),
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
              _isSubmitting ? 'Establishing...' : 'Establish Go-Live Balances',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: ErpColors.navy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
      ],
    );
  }
}
