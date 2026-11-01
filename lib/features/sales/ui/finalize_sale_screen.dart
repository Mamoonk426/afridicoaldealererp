import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../deals/providers/deal_providers.dart';
import '../../deliveries/providers/delivery_providers.dart';
import '../../parties/providers/party_providers.dart';
import '../providers/sale_providers.dart';

/// Screen for recording and finalizing a customer sale against a committed purchase (CT-036).
///
/// Invariants (DL-06 / DL-07):
/// - Saved sale linked strictly to existing purchase; purchased MT never automatically becomes sold MT.
/// - One customer per deal; multi-customer split strictly prohibited.
/// - Customer, Mine No., sold MT, sale per-MT rate, and date are required.
/// - Manual confirmation dialog required before saving sale.
class FinalizeSaleScreen extends ConsumerStatefulWidget {
  const FinalizeSaleScreen({super.key, required this.dealId});

  final DealId dealId;

  @override
  ConsumerState<FinalizeSaleScreen> createState() => _FinalizeSaleScreenState();
}

class _FinalizeSaleScreenState extends ConsumerState<FinalizeSaleScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mineNoController = TextEditingController();
  final _soldWeightController = TextEditingController();
  final _saleRateController = TextEditingController();

  // Immediate Receipt State (CT-038)
  bool _recordImmediateReceipt = false;
  AccountId? _selectedAccountId;
  final _receiptAmountController = TextEditingController();
  final _receiptNotesController = TextEditingController();

  String? _customerId;
  BusinessDate _saleDate = BusinessDate.today();
  bool _saving = false;
  bool _draftSaleLoaded = false;

  void _loadDraftSale(DealAggregate aggregate) {
    if (_draftSaleLoaded) return;
    _draftSaleLoaded = true;
    final sale = aggregate.sale;
    if (sale == null || sale.status != 'draft') return;
    _customerId = sale.customerPartyId.value;
    _saleDate = sale.saleDate;
    _mineNoController.text = sale.mineNo ?? '';
    _soldWeightController.text = sale.soldWeight.inMt.toString();
    _saleRateController.text = (sale.ratePaisaPerMt / 100).toStringAsFixed(2);
  }

  @override
  void dispose() {
    _mineNoController.dispose();
    _soldWeightController.dispose();
    _saleRateController.dispose();
    _receiptAmountController.dispose();
    _receiptNotesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _saleDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      setState(
        () => _saleDate = BusinessDate(picked.year, picked.month, picked.day),
      );
    }
  }

  String? _validateCustomer(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please select a customer';
    }
    final supplierId = ref
        .read(dealAggregateProvider(widget.dealId))
        .valueOrNull
        ?.purchase
        ?.supplierPartyId
        .value;
    if (value.toLowerCase() == supplierId?.toLowerCase()) {
      return 'Customer and supplier must be different parties for this deal.';
    }
    return null;
  }

  String? _validateMineNo(String? value) {
    try {
      ref.read(saleCalculationServiceProvider).validateMineNo(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    }
  }

  String? _validateSoldWeight(String? value) {
    try {
      ref.read(saleCalculationServiceProvider).validateSoldWeight(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    }
  }

  String? _validateSaleRate(String? value) {
    try {
      ref.read(saleCalculationServiceProvider).validateSaleRate(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    }
  }

  Future<void> _submitForm(DealAggregate aggregate) async {
    if (!_formKey.currentState!.validate()) return;
    if (_customerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a customer before finalizing.'),
          backgroundColor: ErpColors.error,
        ),
      );
      return;
    }

    // Validate immediate receipt if enabled (CT-038)
    PkrAmount? immediateAmount;
    OwnedAccount? selectedAccount;
    if (_recordImmediateReceipt) {
      if (_selectedAccountId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select an owned bank/cash account for immediate receipt.',
            ),
            backgroundColor: ErpColors.error,
          ),
        );
        return;
      }
      final amountDouble =
          double.tryParse(_receiptAmountController.text.trim()) ?? 0.0;
      if (amountDouble <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter a valid positive receipt amount.'),
            backgroundColor: ErpColors.error,
          ),
        );
        return;
      }
      immediateAmount = PkrAmount.fromRupees(amountDouble);
      final accounts = ref.read(ownedAccountsStreamProvider).valueOrNull ?? [];
      selectedAccount = accounts.cast<OwnedAccount?>().firstWhere(
        (a) => a?.id == _selectedAccountId,
        orElse: () => null,
      );
    }

    final calcService = ref.read(saleCalculationServiceProvider);
    final soldWeight = calcService.validateSoldWeight(
      _soldWeightController.text,
    );
    final saleRate = calcService.validateSaleRate(_saleRateController.text);
    final calcResult = calcService.calculate(
      soldWeight: soldWeight,
      rate: saleRate,
      purchasedWeight: aggregate.purchase?.purchasedWeight,
    );
    final confirmedDelivery = await ref
        .read(deliveryServiceProvider)
        .getDeliveryForDeal(widget.dealId);
    if (!mounted) return;
    if (confirmedDelivery != null &&
        confirmedDelivery.deliveredWeight != soldWeight) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Delivered weight must match the earlier confirmation: ${confirmedDelivery.deliveredWeight.format()}.',
            ),
            backgroundColor: ErpColors.error,
          ),
        );
      }
      return;
    }

    // Fetch customer name for display
    final parties = ref.read(partiesStreamProvider).valueOrNull ?? [];
    final customer = parties.cast<Party?>().firstWhere(
      (p) => p?.id.value == _customerId,
      orElse: () => null,
    );

    final isFullPaid =
        immediateAmount != null && immediateAmount >= calcResult.totalAmount;

    // Manual confirmation modal (CT-036 / CT-038)
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Confirm Sale Finalization (${aggregate.deal.dealNumber})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Please review the delivered weight and sale details. Confirmation posts revenue and COGS, records delivery, and recognizes any dealer-borne shortage.',
              style: TextStyle(fontSize: 13, color: ErpColors.slate),
            ),
            const SizedBox(height: 16),
            _SummaryConfirmRow(
              label: 'Deal Reference',
              value: aggregate.deal.dealNumber,
            ),
            _SummaryConfirmRow(
              label: 'Customer',
              value: customer?.name ?? _customerId!,
            ),
            _SummaryConfirmRow(
              label: 'Mine No.',
              value: _mineNoController.text.trim(),
            ),
            _SummaryConfirmRow(
              label: 'Delivered / Billable Weight',
              value: calcResult.formattedSoldWeight,
            ),
            _SummaryConfirmRow(
              label: 'Sale Rate',
              value: calcResult.formattedRate,
            ),
            _SummaryConfirmRow(
              label: 'Billable Total',
              value: calcResult.formattedTotal,
              isBold: true,
            ),
            if (calcResult.weightVarianceKg != null) ...[
              const SizedBox(height: 8),
              _SummaryConfirmRow(
                label: 'Weight Variance',
                value: calcResult.hasShortage
                    ? 'Shortage: -${calcResult.shortageMt.toStringAsFixed(3)} MT (-${calcResult.shortageKg} kg)'
                    : '+${(calcResult.weightVarianceKg! / 1000.0).toStringAsFixed(3)} MT',
                valueColor: calcResult.hasShortage
                    ? ErpColors.error
                    : ErpColors.success,
              ),
              if (calcResult.hasShortage)
                _SummaryConfirmRow(
                  label: 'Dealer Shortage Loss',
                  value: PkrAmount.fromPaisa(
                    (calcResult.shortageKg *
                            aggregate.purchase!.ratePaisaPerMt /
                            1000)
                        .round(),
                  ).format(),
                  valueColor: ErpColors.error,
                ),
            ],
            const SizedBox(height: 8),
            if (_recordImmediateReceipt && immediateAmount != null) ...[
              _SummaryConfirmRow(
                label: 'Immediate Receipt',
                value:
                    '${immediateAmount.format()} (${isFullPaid ? "Paid in Full" : "Partial Collection"})',
                valueColor: isFullPaid ? ErpColors.success : ErpColors.amber,
                isBold: true,
              ),
              _SummaryConfirmRow(
                label: 'Receiving Account',
                value:
                    selectedAccount?.label ??
                    (_selectedAccountId?.value ?? 'Account'),
              ),
            ] else ...[
              const _SummaryConfirmRow(
                label: 'Immediate Receipt',
                value: 'None (Deal Collection: Unpaid)',
                valueColor: ErpColors.slate,
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: ErpColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(LucideIcons.checkCheck, size: 16),
            label: const Text('Confirm Finalization'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _saving = true);
      try {
        final dealService = ref.read(dealServiceProvider);
        await dealService.finalizeSalePosting(
          dealId: widget.dealId,
          customerPartyId: PartyId(_customerId!),
          saleDate: _saleDate,
          soldWeight: soldWeight,
          ratePaisaPerMt: saleRate.paisaPerMt,
          mineNo: _mineNoController.text.trim(),
          immediateReceiptAccountId: _recordImmediateReceipt
              ? _selectedAccountId
              : null,
          immediateReceiptAmount: immediateAmount,
          immediateReceiptNotes: _recordImmediateReceipt
              ? _receiptNotesController.text.trim()
              : null,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Sale finalized and posted for deal ${aggregate.deal.dealNumber}.',
              ),
              backgroundColor: ErpColors.success,
            ),
          );
          Navigator.of(context).pop(true);
        }
      } catch (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to finalize sale: $err'),
              backgroundColor: ErpColors.error,
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final aggregateAsync = ref.watch(dealAggregateProvider(widget.dealId));
    aggregateAsync.whenData((aggregate) {
      if (aggregate != null) _loadDraftSale(aggregate);
    });
    final partiesAsync = ref.watch(partiesStreamProvider);

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(title: const Text('Complete Pending Sale')),
      body: aggregateAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error loading deal: $err',
              style: const TextStyle(color: ErpColors.error),
            ),
          ),
        ),
        data: (aggregate) {
          if (aggregate == null) {
            return const Center(child: Text('Deal not found.'));
          }

          final deal = aggregate.deal;
          final purchase = aggregate.purchase;

          if (purchase == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Deal ${deal.dealNumber} does not have an active purchase. A purchase must be recorded first.',
                  style: const TextStyle(color: ErpColors.error, fontSize: 16),
                ),
              ),
            );
          }

          final calcResult = ref
              .read(saleCalculationServiceProvider)
              .tryCalculate(
                rawSoldWeight: _soldWeightController.text,
                rawSaleRate: _saleRateController.text,
                purchasedWeight: purchase.purchasedWeight,
              );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(ErpSpacing.page),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Reference Purchase Card (Read-Only)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ErpResponsiveRow(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                ErpResponsiveRow(
                                  children: [
                                    const Icon(
                                      LucideIcons.package,
                                      size: 20,
                                      color: ErpColors.slate,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Committed Purchase: ${deal.dealNumber}',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ErpColors.amberSurface,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: ErpColors.amber.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'Pending Sale',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: ErpColors.amberDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Divider(height: 1),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 24,
                              runSpacing: 12,
                              children: [
                                _ReferenceItem(
                                  label: 'Purchase Date',
                                  value: purchase.purchaseDate.toIsoDate(),
                                ),
                                _ReferenceItem(
                                  label: 'Purchased Weight',
                                  value: purchase.purchasedWeight.format(),
                                  isHighlight: true,
                                ),
                                _ReferenceItem(
                                  label: 'Purchase Rate',
                                  value:
                                      '${(purchase.ratePaisaPerMt / 100).toStringAsFixed(0)} PKR/MT',
                                ),
                                _ReferenceItem(
                                  label: 'Cost Basis',
                                  value: purchase.totalAmount.format(),
                                  isHighlight: true,
                                ),
                                if (purchase.mineName != null)
                                  _ReferenceItem(
                                    label: 'Source Mine',
                                    value: purchase.mineName!,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: ErpColors.surfaceLow,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: ErpColors.border),
                              ),
                              child: const ErpResponsiveRow(
                                children: [
                                  Icon(
                                    LucideIcons.info,
                                    size: 16,
                                    color: ErpColors.slate,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Purchased weight is shown for audit reference. '
                                      'Enter the actual delivered and billable weight below.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: ErpColors.slate,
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
                    const SizedBox(height: 24),

                    // Finalize Sale Form Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Finalize Customer Sale',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Record the delivered weight as the billable sale weight. Confirmation also records delivery and any dealer-borne shortage.',
                                style: TextStyle(color: ErpColors.muted),
                              ),
                              const SizedBox(height: 24),

                              // Customer Dropdown (Mandatory)
                              _customerDropdown(
                                partiesAsync,
                                purchase.supplierPartyId.value,
                              ),
                              const SizedBox(height: 16),

                              // Mine No. (Mandatory)
                              TextFormField(
                                controller: _mineNoController,
                                decoration: const InputDecoration(
                                  labelText: 'Mine No. *',
                                  hintText: 'e.g. Pit 4, Chamalang Mine 12',
                                ),
                                validator: _validateMineNo,
                              ),
                              const SizedBox(height: 16),

                              // Sold Weight (MT) & Sale Rate (PKR/MT)
                              ErpResponsiveRow(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _soldWeightController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: const InputDecoration(
                                        labelText: 'Delivered weight (MT) *',
                                        hintText: 'e.g. 40.20',
                                        helperText:
                                            'Actual delivered and billable MT',
                                      ),
                                      validator: _validateSoldWeight,
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _saleRateController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: const InputDecoration(
                                        labelText: 'Sale rate (PKR/MT) *',
                                        hintText: 'e.g. 42000',
                                        helperText:
                                            'Agreed selling price per MT',
                                      ),
                                      validator: _validateSaleRate,
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Sale Date
                              InkWell(
                                onTap: _pickDate,
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Sale / Delivery Date *',
                                    suffixIcon: Icon(
                                      LucideIcons.calendar,
                                      size: 18,
                                    ),
                                  ),
                                  child: Text(_saleDate.toIsoDate()),
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Live Calculation Preview Card
                              if (calcResult != null)
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: ErpColors.surfaceLow,
                                    borderRadius: BorderRadius.circular(
                                      ErpRadii.control,
                                    ),
                                    border: Border.all(color: ErpColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        alignment: WrapAlignment.spaceBetween,
                                        spacing: 12,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          const Text(
                                            'Estimated Billable Sale Total:',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: ErpColors.slate,
                                            ),
                                          ),
                                          Text(
                                            calcResult.formattedTotal,
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w800,
                                              color: ErpColors.charcoal,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      const Divider(height: 1),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        alignment: WrapAlignment.spaceBetween,
                                        spacing: 12,
                                        runSpacing: 4,
                                        children: [
                                          Text(
                                            'Purchased: ${purchase.purchasedWeight.format()}  →  Delivered: ${calcResult.formattedSoldWeight}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: ErpColors.muted,
                                            ),
                                          ),
                                          if (calcResult.weightVarianceKg !=
                                              null)
                                            Text(
                                              calcResult.hasShortage
                                                  ? 'Shortage: -${calcResult.shortageMt.toStringAsFixed(3)} MT (-${calcResult.shortageKg} kg)'
                                                  : 'Variance: +${(calcResult.weightVarianceKg! / 1000.0).toStringAsFixed(3)} MT',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: calcResult.hasShortage
                                                    ? ErpColors.error
                                                    : ErpColors.success,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 20),

                              // Immediate Receipt (CT-038)
                              _immediateReceiptSection(calcResult),
                              const SizedBox(height: 28),

                              // Form Actions
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  alignment: WrapAlignment.end,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    OutlinedButton(
                                      onPressed: _saving
                                          ? null
                                          : () => Navigator.of(context).pop(),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: ErpColors.navy,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 14,
                                        ),
                                      ),
                                      onPressed: _saving
                                          ? null
                                          : () => _submitForm(aggregate),
                                      icon: const Icon(
                                        LucideIcons.checkCheck,
                                        size: 16,
                                      ),
                                      label: Text(
                                        _saving
                                            ? 'Processing...'
                                            : 'Confirm & Finalize Sale',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _customerDropdown(
    AsyncValue<List<Party>> asyncParties,
    String supplierId,
  ) {
    return asyncParties.when(
      loading: () => const LinearProgressIndicator(),
      error: (err, _) => Text(
        'Error loading customers: $err',
        style: const TextStyle(color: ErpColors.error),
      ),
      data: (parties) {
        // Prefer parties marked isCustomer, or fallback to all parties
        final customers = parties.where((p) => p.isCustomer).isNotEmpty
            ? parties.where((p) => p.isCustomer).toList()
            : parties;

        return DropdownButtonFormField<String>(
          initialValue: _customerId,
          decoration: const InputDecoration(
            labelText: 'Customer *',
            helperText: 'Select a party different from this deal’s supplier.',
          ),
          items: customers
              .map(
                (p) => DropdownMenuItem(
                  value: p.id.value,
                  enabled: p.id.value.toLowerCase() != supplierId.toLowerCase(),
                  child: Text(p.name),
                ),
              )
              .toList(),
          onChanged: (val) => setState(() => _customerId = val),
          validator: _validateCustomer,
        );
      },
    );
  }

  Widget _immediateReceiptSection(SaleCalculationResult? calcResult) {
    final accountsAsync = ref.watch(ownedAccountsStreamProvider);
    final accounts = accountsAsync.valueOrNull ?? [];

    if (_selectedAccountId == null && accounts.isNotEmpty) {
      _selectedAccountId = accounts.first.id;
    }

    final doubleVal =
        double.tryParse(_receiptAmountController.text.trim()) ?? 0.0;
    final currentAmount = PkrAmount.fromRupees(doubleVal);
    final isFullPaid =
        calcResult != null &&
        currentAmount >= calcResult.totalAmount &&
        currentAmount.isPositive;
    final isPartial =
        calcResult != null &&
        currentAmount.isPositive &&
        currentAmount < calcResult.totalAmount;

    return Material(
      color: _recordImmediateReceipt
          ? ErpColors.surfaceLow
          : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.control),
        side: BorderSide(
          color: _recordImmediateReceipt
              ? ErpColors.navy.withValues(alpha: 0.3)
              : ErpColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            title: const Text(
              'Record Immediate Receipt',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            subtitle: const Text(
              'Collect payment now to mark deal Paid or Partial atomically.',
              style: TextStyle(fontSize: 12, color: ErpColors.slate),
            ),
            value: _recordImmediateReceipt,
            activeTrackColor: ErpColors.navy,
            onChanged: (val) {
              setState(() {
                _recordImmediateReceipt = val;
                if (val &&
                    calcResult != null &&
                    _receiptAmountController.text.trim().isEmpty) {
                  _receiptAmountController.text =
                      (calcResult.totalAmount.paisa / 100.0).toStringAsFixed(2);
                }
              });
            },
          ),
          if (_recordImmediateReceipt) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Receiving Account Dropdown
                  DropdownButtonFormField<AccountId>(
                    initialValue:
                        accounts.any((a) => a.id == _selectedAccountId)
                        ? _selectedAccountId
                        : (accounts.isNotEmpty
                              ? accounts.first.id
                              : _selectedAccountId),
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Receiving Bank/Cash Account *',
                      helperText: 'Owned account receiving customer funds',
                      prefixIcon: Icon(LucideIcons.landmark, size: 18),
                    ),
                    items: [
                      if (_selectedAccountId != null &&
                          !accounts.any((a) => a.id == _selectedAccountId))
                        DropdownMenuItem<AccountId>(
                          value: _selectedAccountId,
                          child: Text(
                            'Account (${_selectedAccountId!.value.substring(0, 8)}...)',
                          ),
                        ),
                      ...accounts.map((acc) {
                        final isCash =
                            acc.type == OwnedAccountType.cash ||
                            acc.isSystemCash;
                        return DropdownMenuItem<AccountId>(
                          value: acc.id,
                          child: ErpResponsiveRow(
                            children: [
                              Icon(
                                isCash
                                    ? LucideIcons.wallet
                                    : LucideIcons.building,
                                size: 14,
                                color: ErpColors.slate,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${acc.label} (${isCash ? "Cash in Hand" : acc.bankName ?? "Bank"})',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    onChanged: (val) =>
                        setState(() => _selectedAccountId = val),
                    validator: (val) {
                      if (_recordImmediateReceipt && val == null) {
                        return 'Please select a receiving account';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Receipt Amount Field & Quick-Fill Actions
                  ErpResponsiveRow(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _receiptAmountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Receipt Amount (PKR) *',
                            hintText: 'e.g. 500000',
                            prefixText: 'Rs ',
                            helperText: isFullPaid
                                ? 'Full payment collected: deal marked Paid'
                                : (isPartial
                                      ? 'Partial collection: deal marked Partial'
                                      : 'Positive PKR amount'),
                            helperStyle: TextStyle(
                              color: isFullPaid
                                  ? ErpColors.success
                                  : (isPartial
                                        ? ErpColors.amber
                                        : ErpColors.slate),
                              fontWeight: isFullPaid || isPartial
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                          onChanged: (_) => setState(() {}),
                          validator: (val) {
                            if (!_recordImmediateReceipt) return null;
                            if (val == null || val.trim().isEmpty) {
                              return 'Enter receipt amount';
                            }
                            final n = double.tryParse(val.trim());
                            if (n == null || n <= 0) {
                              return 'Must be positive amount';
                            }
                            return null;
                          },
                        ),
                      ),
                      if (calcResult != null) ...[
                        const SizedBox(width: 12),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: OutlinedButton.icon(
                            icon: const Icon(LucideIcons.coins, size: 14),
                            label: const Text('Fill Full Total'),
                            onPressed: () {
                              setState(() {
                                _receiptAmountController.text =
                                    (calcResult.totalAmount.paisa / 100.0)
                                        .toStringAsFixed(2);
                              });
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Optional Receipt Notes
                  TextFormField(
                    controller: _receiptNotesController,
                    decoration: const InputDecoration(
                      labelText: 'Receipt Notes (Optional)',
                      hintText: 'e.g. Online transfer Ref #8892, Cheque #1029',
                      prefixIcon: Icon(LucideIcons.fileText, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReferenceItem extends StatelessWidget {
  const _ReferenceItem({
    required this.label,
    required this.value,
    this.isHighlight = false,
  });

  final String label;
  final String value;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: ErpColors.muted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w600,
            color: isHighlight ? ErpColors.charcoal : ErpColors.slate,
          ),
        ),
      ],
    );
  }
}

class _SummaryConfirmRow extends StatelessWidget {
  const _SummaryConfirmRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: ErpResponsiveRow(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: ErpColors.muted),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              color:
                  valueColor ?? (isBold ? ErpColors.charcoal : ErpColors.slate),
            ),
          ),
        ],
      ),
    );
  }
}
