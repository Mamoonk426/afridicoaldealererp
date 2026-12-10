import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/widgets/erp_motion.dart';
import '../../../core/widgets/erp_review_dialog.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../deals/providers/deal_providers.dart';
import '../../expenses/models/expense_voucher_draft.dart';
import '../../expenses/ui/add_direct_expense_screen.dart';
import '../../parties/providers/party_providers.dart';
import '../../sales/providers/sale_providers.dart';
import '../../trucks_drivers/providers/truck_driver_providers.dart';
import '../providers/purchase_providers.dart';

class PurchaseDraftScreen extends ConsumerStatefulWidget {
  const PurchaseDraftScreen({super.key, this.dealId});

  final DealId? dealId;

  @override
  ConsumerState<PurchaseDraftScreen> createState() =>
      _PurchaseDraftScreenState();
}

class _PurchaseDraftScreenState extends ConsumerState<PurchaseDraftScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _rateController = TextEditingController();
  final _mineController = TextEditingController();
  final _saleMineController = TextEditingController();
  final _soldWeightController = TextEditingController();
  final _saleRateController = TextEditingController();

  DateTime _purchaseDate = DateTime.now();
  String? _partyId;
  String? _truckId;
  String? _driverId;
  bool _includeSale = false;
  String? _customerId;
  DateTime _saleDate = DateTime.now();
  bool _saving = false;
  bool _initialized = false;
  bool _expensesLoaded = false;
  String? _expenseLoadError;
  String? _dealNumber;
  final List<ExpenseVoucherDraft> _draftExpenses = [];

  @override
  void initState() {
    super.initState();
    _weightController.addListener(_updateCalculatedTotal);
    _rateController.addListener(_updateCalculatedTotal);
    _soldWeightController.addListener(_updateCalculatedTotal);
    _saleRateController.addListener(_updateCalculatedTotal);
    if (widget.dealId == null) {
      _expensesLoaded = true;
    } else {
      _loadDraftExpenses(widget.dealId!);
    }
  }

  Future<void> _loadDraftExpenses(DealId dealId) async {
    _expenseLoadError = null;
    try {
      final drafts = await ref
          .read(purchaseExpenseFlowServiceProvider)
          .getDraftExpenses(dealId);
      if (!mounted) return;
      setState(() {
        _draftExpenses.addAll(drafts);
        _expensesLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _expenseLoadError = error.toString());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load draft expenses: $error'),
          backgroundColor: ErpColors.error,
        ),
      );
    }
  }

  Future<void> _addExpense() async {
    final draft = await AddDirectExpenseScreen.stage(
      context,
      purchaseDate: BusinessDate.fromDateTime(_purchaseDate),
    );
    if (draft != null && mounted) {
      setState(() => _draftExpenses.add(draft));
    }
  }

  PkrAmount get _draftExpensesTotal => PkrAmount.fromPaisa(
    _draftExpenses.fold<int>(0, (sum, draft) => sum + draft.totalAmount.paisa),
  );

  @override
  void dispose() {
    _weightController.removeListener(_updateCalculatedTotal);
    _rateController.removeListener(_updateCalculatedTotal);
    _weightController.dispose();
    _rateController.dispose();
    _mineController.dispose();
    _soldWeightController.removeListener(_updateCalculatedTotal);
    _saleRateController.removeListener(_updateCalculatedTotal);
    _saleMineController.dispose();
    _soldWeightController.dispose();
    _saleRateController.dispose();
    super.dispose();
  }

  void _updateCalculatedTotal() {
    if (mounted) setState(() {});
  }

  PurchaseCalculationResult? get _calculationResult {
    return ref
        .read(purchaseCalculationServiceProvider)
        .tryCalculate(
          weightInput: _weightController.text,
          rateInput: _rateController.text,
        );
  }

  PkrAmount? get _estimatedTotal => _calculationResult?.totalAmount;

  void _initFromAggregate(DealAggregate aggregate) {
    if (_initialized) return;
    _initialized = true;

    _dealNumber = aggregate.deal.dealNumber;
    final purchase = aggregate.purchase;
    if (purchase != null) {
      _partyId = purchase.supplierPartyId.value;
      _truckId = purchase.truckId?.value;
      _driverId = purchase.driverId?.value;
      _purchaseDate = purchase.purchaseDate.toDateTime();
      _weightController.text = purchase.purchasedWeight.inMt.toString();
      _rateController.text = (purchase.ratePaisaPerMt / 100.0).toStringAsFixed(
        2,
      );
      _mineController.text = purchase.mineName ?? '';
    }
    final sale = aggregate.sale;
    if (sale != null && sale.status == 'draft') {
      _includeSale = true;
      _customerId = sale.customerPartyId.value;
      _saleDate = sale.saleDate.toDateTime();
      _saleMineController.text = sale.mineNo ?? '';
      _soldWeightController.text = sale.soldWeight.inMt.toString();
      _saleRateController.text = (sale.ratePaisaPerMt / 100).toStringAsFixed(2);
    }
  }

  Future<void> _persistSale(DealId dealId) async {
    final dealService = ref.read(dealServiceProvider);
    if (!_includeSale) {
      await dealService.removeDraftSale(dealId);
      return;
    }
    final calculation = ref.read(saleCalculationServiceProvider);
    await dealService.saveDraftSale(
      dealId: dealId,
      customerPartyId: PartyId(_customerId!),
      saleDate: BusinessDate.fromDateTime(_saleDate),
      soldWeight: calculation.validateSoldWeight(_soldWeightController.text),
      ratePaisaPerMt: calculation
          .validateSaleRate(_saleRateController.text)
          .paisaPerMt,
      mineNo: calculation.validateMineNo(_saleMineController.text),
    );
  }

  Future<DealId?> _persistDraft() async {
    if (!(_formKey.currentState?.validate() ?? false) || _partyId == null) {
      setState(() {});
      return null;
    }
    if (_includeSale && _customerId?.toLowerCase() == _partyId?.toLowerCase()) {
      throw const ValidationFailure(
        message:
            'Customer and supplier must be different parties for this deal.',
      );
    }
    final calcService = ref.read(purchaseCalculationServiceProvider);
    final calcResult = calcService.calculateFromStrings(
      weightInput: _weightController.text,
      rateInput: _rateController.text,
    );

    final truckId = _truckId != null && _truckId!.isNotEmpty
        ? TruckId(_truckId!)
        : null;
    final driverId = _driverId != null && _driverId!.isNotEmpty
        ? DriverId(_driverId!)
        : null;
    final businessDate = BusinessDate.fromDateTime(_purchaseDate);

    if (widget.dealId != null) {
      // Edit existing draft
      await ref
          .read(dealServiceProvider)
          .updateDraftPurchase(
            dealId: widget.dealId!,
            supplierPartyId: PartyId(_partyId!),
            truckId: truckId,
            driverId: driverId,
            purchaseDate: businessDate,
            purchasedWeight: calcResult.weight,
            ratePaisaPerMt: calcResult.rate.paisaPerMt,
            mineName: _mineController.text.trim().isEmpty
                ? null
                : _mineController.text.trim(),
          );
      await ref
          .read(purchaseExpenseFlowServiceProvider)
          .saveDraftExpenses(widget.dealId!, _draftExpenses);
      await _persistSale(widget.dealId!);
      return widget.dealId!;
    } else {
      // Create new draft
      final deal = await ref
          .read(dealServiceProvider)
          .createDraftDealWithAllocatedNumber();
      await ref
          .read(dealServiceProvider)
          .recordPurchase(
            dealId: deal.id,
            supplierPartyId: PartyId(_partyId!),
            truckId: truckId,
            driverId: driverId,
            purchaseDate: businessDate,
            purchasedWeight: calcResult.weight,
            ratePaisaPerMt: calcResult.rate.paisaPerMt,
            mineName: _mineController.text.trim().isEmpty
                ? null
                : _mineController.text.trim(),
            isDraft: true,
          );
      _dealNumber = deal.dealNumber;
      await ref
          .read(purchaseExpenseFlowServiceProvider)
          .saveDraftExpenses(deal.id, _draftExpenses);
      await _persistSale(deal.id);
      return deal.id;
    }
  }

  Future<void> _saveDraft() async {
    setState(() => _saving = true);
    try {
      final dealId = await _persistDraft();
      if (dealId != null && mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.dealId != null
                  ? 'Draft purchase for $_dealNumber updated.'
                  : 'Draft deal $_dealNumber saved.',
            ),
            backgroundColor: ErpColors.navy,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            backgroundColor: ErpColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmAndPostPurchase({bool finalizeSale = false}) async {
    if (!(_formKey.currentState?.validate() ?? false) || _partyId == null) {
      setState(() {});
      return;
    }

    final total = _estimatedTotal?.formatPkr() ?? '';
    final saleCalculation = finalizeSale
        ? ref
              .read(saleCalculationServiceProvider)
              .calculate(
                soldWeight: ref
                    .read(saleCalculationServiceProvider)
                    .validateSoldWeight(_soldWeightController.text),
                rate: ref
                    .read(saleCalculationServiceProvider)
                    .validateSaleRate(_saleRateController.text),
                purchasedWeight: _calculationResult?.weight,
              )
        : null;
    final shortageCost = saleCalculation?.hasShortage == true
        ? PkrAmount.fromPaisa(
            (saleCalculation!.shortageKg *
                    _calculationResult!.rate.paisaPerMt /
                    1000)
                .round(),
          )
        : null;
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: ErpMotion.dialogStyle(
        context,
        transitionDuration: ErpMotion.dealReview,
      ),
      builder: (ctx) => ErpReviewDialog(
        title: finalizeSale
            ? 'Confirm Purchase & Finalize Sale?'
            : 'Confirm Purchase Posting?',
        subtitle: finalizeSale
            ? 'Review the purchase, paid expenses, and delivered sale before posting.'
            : 'Review the purchase and any paid expenses before posting.',
        confirmLabel: finalizeSale ? 'Confirm & Finalize' : 'Confirm & Post',
        onCancel: () => Navigator.of(ctx).pop(false),
        onConfirm: () => Navigator.of(ctx).pop(true),
        sections: [
          ErpReviewSection(
            title: 'Purchase posting',
            icon: LucideIcons.shoppingCart,
            children: [
              ErpReviewRow(
                label: 'Purchase total',
                value: total,
                emphasized: true,
              ),
              const ErpReviewBullet(
                'Post a balanced double-entry journal to general ledger',
              ),
              const ErpReviewBullet(
                'Recognize virtual coal inventory lot (Asset)',
              ),
              const ErpReviewBullet('Record supplier payable (Liability)'),
            ],
          ),
          if (_draftExpenses.isNotEmpty)
            ErpReviewSection(
              title: 'Direct expenses',
              icon: LucideIcons.receipt,
              color: ErpColors.navy,
              children: [
                ErpReviewRow(
                  label: '${_draftExpenses.length} paid voucher(s)',
                  value: _draftExpensesTotal.formatPkr(),
                  emphasized: true,
                ),
                ErpReviewBullet(
                  'Pay ${_draftExpenses.length} direct expense voucher(s) totaling ${_draftExpensesTotal.formatPkr()} from the selected accounts',
                ),
              ],
            ),
          if (finalizeSale)
            ErpReviewSection(
              title: 'Sale & delivery',
              icon: LucideIcons.truck,
              color: ErpColors.success,
              children: [
                ErpReviewRow(
                  label: 'Delivered / billable weight',
                  value: saleCalculation!.formattedSoldWeight,
                ),
                ErpReviewRow(
                  label: 'Billable sale total',
                  value: saleCalculation.formattedTotal,
                  emphasized: true,
                  valueColor: ErpColors.success,
                ),
                const ErpReviewBullet(
                  'Finalize the customer sale and recognize revenue and COGS',
                ),
                const ErpReviewBullet('Complete the deal'),
              ],
            )
          else
            const ErpReviewSection(
              title: 'Next status',
              icon: LucideIcons.clock,
              color: ErpColors.amberDark,
              children: [
                ErpReviewBullet('Advance deal status to Pending Sale'),
              ],
            ),
          if (shortageCost != null)
            ErpReviewSection(
              title: 'Dealer-borne shortage',
              icon: LucideIcons.triangleAlert,
              color: ErpColors.error,
              children: [
                ErpReviewRow(
                  label:
                      '${saleCalculation!.shortageMt.toStringAsFixed(3)} MT shortage',
                  value: shortageCost.formatPkr(),
                  emphasized: true,
                  valueColor: ErpColors.error,
                ),
                const ErpReviewBullet(
                  'Recognize purchase-cost loss with no party-balance adjustment',
                  color: ErpColors.error,
                ),
              ],
            ),
        ],
        footer: const ErpReviewNotice(
          'Posted financial records are permanent and immutable.',
        ),
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _saving = true);
      try {
        final targetDealId = await _persistDraft();
        if (targetDealId != null) {
          final flow = ref.read(purchaseExpenseFlowServiceProvider);
          final aggregate = finalizeSale
              ? await flow.confirmPurchaseWithExpensesAndSale(targetDealId)
              : await flow.confirmPurchaseWithExpenses(targetDealId);
          if (mounted) {
            ErpToast.success(
              context,
              title: finalizeSale ? 'Sale Finalized' : 'Purchase Confirmed',
              message: finalizeSale
                  ? 'Purchase and sale finalized for ${aggregate.deal.dealNumber}.'
                  : _draftExpenses.isEmpty
                  ? 'Purchase confirmed & posted for ${aggregate.deal.dealNumber}. Virtual inventory recognized.'
                  : 'Purchase and ${_draftExpenses.length} direct expense voucher(s) posted for ${aggregate.deal.dealNumber}. Virtual inventory recognized.',
            );
            Navigator.of(context).pop();
          }
        }
      } catch (err) {
        if (mounted) {
          ErpToast.error(
            context,
            title: 'Action Failed',
            message: 'Failed to confirm deal: $err',
          );
        }
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Draft Deal?'),
        content: Text(
          'Are you sure you want to delete draft deal $_dealNumber? '
          'Because this deal has not posted, deleting it has zero financial or inventory consequences.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ErpColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Draft'),
          ),
        ],
      ),
    );

    if (confirmed == true && widget.dealId != null && mounted) {
      setState(() => _saving = true);
      try {
        await ref.read(dealServiceProvider).deleteDraftDeal(widget.dealId!);
        if (mounted) {
          ErpToast.neutral(
            context,
            title: 'Draft Deleted',
            message: 'Draft deal $_dealNumber deleted.',
          );
          Navigator.of(context).pop();
        }
      } catch (err) {
        if (mounted) {
          ErpToast.error(
            context,
            title: 'Delete Failed',
            message: 'Failed to delete draft: $err',
          );
        }
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.dealId != null) {
      final aggregateAsync = ref.watch(dealAggregateProvider(widget.dealId!));
      aggregateAsync.whenData((agg) {
        if (agg != null) _initFromAggregate(agg);
      });
    }

    final parties = ref.watch(partiesStreamProvider);
    final trucks = ref.watch(trucksStreamProvider);
    final drivers = ref.watch(driversStreamProvider);
    final accounts = ref.watch(ownedAccountsStreamProvider);

    final isEdit = widget.dealId != null;
    final title = isEdit
        ? 'Edit Purchase Draft (${_dealNumber ?? '...'})'
        : 'New Purchase Draft';

    return ErpContentScaffold(
      backgroundColor: ErpColors.canvas,
      heading: Text(title),
      actions: [
        if (isEdit)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: IconButton(
              icon: const Icon(LucideIcons.trash2, color: ErpColors.error),
              tooltip: 'Delete Draft',
              onPressed: _saving ? null : _confirmDelete,
            ),
          ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          final pagePad = isMobile ? 12.0 : ErpSpacing.page;
          final cardPad = isMobile ? 16.0 : 28.0;

          return SingleChildScrollView(
            padding: EdgeInsets.all(pagePad),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(cardPad),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // SECTION A: Purchase Details
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: ErpColors.surfaceLow,
                                  borderRadius: BorderRadius.circular(
                                    ErpRadii.small,
                                  ),
                                ),
                                child: const Icon(
                                  LucideIcons.packagePlus,
                                  size: 18,
                                  color: ErpColors.navy,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Purchase details',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontSize: isMobile ? 18 : 22,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      'Drafts are editable and post no payable, inventory, cash, journal, or sync event.',
                                      style: TextStyle(
                                        color: ErpColors.muted,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Supplier Dropdown (Mandatory)
                          _dropdown<Party>(
                            label: 'Supplier *',
                            value: _partyId,
                            async: parties,
                            isRequired: true,
                            items: (list) => list
                                .where((p) => p.isSupplier)
                                .map(
                                  (p) => DropdownMenuItem(
                                    value: p.id.value,
                                    child: Text(p.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setState(() => _partyId = value),
                          ),
                          const SizedBox(height: 14),

                          // Truck (Optional) & Driver (Optional)
                          if (isMobile) ...[
                            _dropdown<Truck>(
                              label: 'Truck (Optional)',
                              value: _truckId,
                              async: trucks,
                              isRequired: false,
                              items: (list) => [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text('None / Unassigned'),
                                ),
                                ...list.map(
                                  (t) => DropdownMenuItem(
                                    value: t.id.value,
                                    child: Text(t.plateNumber),
                                  ),
                                ),
                              ],
                              onChanged: (value) =>
                                  setState(() => _truckId = value),
                            ),
                            const SizedBox(height: 14),
                            _dropdown<Driver>(
                              label: 'Driver (Optional)',
                              value: _driverId,
                              async: drivers,
                              isRequired: false,
                              items: (list) => [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text('None / Unassigned'),
                                ),
                                ...list.map(
                                  (d) => DropdownMenuItem(
                                    value: d.id.value,
                                    child: Text(d.name),
                                  ),
                                ),
                              ],
                              onChanged: (value) =>
                                  setState(() => _driverId = value),
                            ),
                          ] else ...[
                            ErpResponsiveRow(
                              children: [
                                Expanded(
                                  child: _dropdown<Truck>(
                                    label: 'Truck (Optional)',
                                    value: _truckId,
                                    async: trucks,
                                    isRequired: false,
                                    items: (list) => [
                                      const DropdownMenuItem(
                                        value: null,
                                        child: Text('None / Unassigned'),
                                      ),
                                      ...list.map(
                                        (t) => DropdownMenuItem(
                                          value: t.id.value,
                                          child: Text(t.plateNumber),
                                        ),
                                      ),
                                    ],
                                    onChanged: (value) =>
                                        setState(() => _truckId = value),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _dropdown<Driver>(
                                    label: 'Driver (Optional)',
                                    value: _driverId,
                                    async: drivers,
                                    isRequired: false,
                                    items: (list) => [
                                      const DropdownMenuItem(
                                        value: null,
                                        child: Text('None / Unassigned'),
                                      ),
                                      ...list.map(
                                        (d) => DropdownMenuItem(
                                          value: d.id.value,
                                          child: Text(d.name),
                                        ),
                                      ),
                                    ],
                                    onChanged: (value) =>
                                        setState(() => _driverId = value),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 14),

                          // Purchase Date
                          InkWell(
                            onTap: _pickDate,
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Purchase date *',
                                suffixIcon: Icon(
                                  LucideIcons.calendar,
                                  size: 18,
                                ),
                              ),
                              child: Text(_formatDate(_purchaseDate)),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Weight (MT) and Rate (PKR/MT)
                          if (isMobile) ...[
                            TextFormField(
                              controller: _weightController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Purchased weight (MT) *',
                                hintText: 'e.g. 40.50',
                              ),
                              validator: _validateWeight,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _rateController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Purchase rate (PKR/MT) *',
                                hintText: 'e.g. 35000',
                              ),
                              validator: _validateRate,
                            ),
                          ] else ...[
                            ErpResponsiveRow(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _weightController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Purchased weight (MT) *',
                                      hintText: 'e.g. 40.50',
                                    ),
                                    validator: _validateWeight,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: TextFormField(
                                    controller: _rateController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Purchase rate (PKR/MT) *',
                                      hintText: 'e.g. 35000',
                                    ),
                                    validator: _validateRate,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 14),

                          // Estimated Total Display Card
                          if (_estimatedTotal != null)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: ErpColors.surfaceLow,
                                borderRadius: BorderRadius.circular(
                                  ErpRadii.control,
                                ),
                                border: Border.all(
                                  color: ErpColors.borderStrong,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Estimated Purchase Total:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: ErpColors.slate,
                                    ),
                                  ),
                                  Text(
                                    _estimatedTotal!.formatPkr(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                      color: ErpColors.navy,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 14),

                          // Mine / Source
                          TextFormField(
                            controller: _mineController,
                            decoration: const InputDecoration(
                              labelText: 'Mine / source (optional)',
                              hintText: 'e.g. Duki Pit 4',
                            ),
                          ),
                          const SizedBox(height: 20),

                          // SECTION B: Customer Sale Details (Conditional)
                          const Divider(color: ErpColors.border),
                          const SizedBox(height: 10),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Add customer sale details',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: const Text(
                              'Save with the draft, or finalize directly after confirming the purchase.',
                              style: TextStyle(
                                color: ErpColors.muted,
                                fontSize: 12.5,
                              ),
                            ),
                            value: _includeSale,
                            onChanged: _saving
                                ? null
                                : (value) =>
                                      setState(() => _includeSale = value),
                          ),
                          if (_includeSale) ...[
                            const SizedBox(height: 12),
                            _dropdown<Party>(
                              label: 'Customer *',
                              value: _customerId,
                              async: parties,
                              isRequired: true,
                              items: (list) => list
                                  .where((party) => party.isCustomer)
                                  .map(
                                    (party) => DropdownMenuItem(
                                      value: party.id.value,
                                      enabled:
                                          party.id.value.toLowerCase() !=
                                          _partyId?.toLowerCase(),
                                      child: Text(party.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) =>
                                  setState(() => _customerId = value),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _saleMineController,
                              decoration: const InputDecoration(
                                labelText: 'Sale Mine No. *',
                              ),
                              validator: (value) {
                                if (!_includeSale) return null;
                                try {
                                  ref
                                      .read(saleCalculationServiceProvider)
                                      .validateMineNo(value);
                                  return null;
                                } on ValidationFailure catch (error) {
                                  return error.message;
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            if (isMobile) ...[
                              TextFormField(
                                controller: _soldWeightController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Delivered weight (MT) *',
                                ),
                                validator: (value) {
                                  if (!_includeSale) return null;
                                  try {
                                    ref
                                        .read(saleCalculationServiceProvider)
                                        .validateSoldWeight(value);
                                    return null;
                                  } on ValidationFailure catch (error) {
                                    return error.message;
                                  }
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _saleRateController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Sale rate (PKR/MT) *',
                                ),
                                validator: (value) {
                                  if (!_includeSale) return null;
                                  try {
                                    ref
                                        .read(saleCalculationServiceProvider)
                                        .validateSaleRate(value);
                                    return null;
                                  } on ValidationFailure catch (error) {
                                    return error.message;
                                  }
                                },
                              ),
                            ] else ...[
                              ErpResponsiveRow(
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
                                      ),
                                      validator: (value) {
                                        if (!_includeSale) return null;
                                        try {
                                          ref
                                              .read(
                                                saleCalculationServiceProvider,
                                              )
                                              .validateSoldWeight(value);
                                          return null;
                                        } on ValidationFailure catch (error) {
                                          return error.message;
                                        }
                                      },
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
                                      ),
                                      validator: (value) {
                                        if (!_includeSale) return null;
                                        try {
                                          ref
                                              .read(
                                                saleCalculationServiceProvider,
                                              )
                                              .validateSaleRate(value);
                                          return null;
                                        } on ValidationFailure catch (error) {
                                          return error.message;
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 14),
                            InkWell(
                              onTap: () async {
                                final date = await showDatePicker(
                                  context: context,
                                  initialDate: _saleDate,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (date != null) {
                                  setState(() => _saleDate = date);
                                }
                              },
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Sale / delivery date *',
                                  suffixIcon: Icon(
                                    LucideIcons.calendar,
                                    size: 18,
                                  ),
                                ),
                                child: Text(_formatDate(_saleDate)),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Enter actual delivered weight and sale rate explicitly. This weight sets the billable sale quantity and records delivery when finalized.',
                              style: TextStyle(
                                color: ErpColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),

                          // SECTION C: Purchase Expenses
                          const Divider(color: ErpColors.border),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Purchase expenses',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: ErpColors.charcoal,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Optional paid freight and landed costs. Drafts save these details without moving money.',
                                      style: TextStyle(
                                        color: ErpColors.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: _saving || !_expensesLoaded
                                    ? null
                                    : _addExpense,
                                icon: const Icon(LucideIcons.plus, size: 16),
                                label: const Text('Add Expense'),
                              ),
                            ],
                          ),
                          if (_expenseLoadError != null) ...[
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () =>
                                  _loadDraftExpenses(widget.dealId!),
                              icon: const Icon(LucideIcons.refreshCw, size: 16),
                              label: const Text('Retry loading draft expenses'),
                            ),
                          ],
                          const SizedBox(height: 8),
                          for (var i = 0; i < _draftExpenses.length; i++)
                            Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: ErpColors.surfaceLow,
                                borderRadius: BorderRadius.circular(
                                  ErpRadii.small,
                                ),
                                border: Border.all(color: ErpColors.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _draftExpenses[i].lines
                                              .map(
                                                (line) =>
                                                    line.category.displayName,
                                              )
                                              .join(', '),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${_draftExpenses[i].isOnAccount ? 'On account' : (accounts.valueOrNull?.where((account) => account.id == _draftExpenses[i].accountId).firstOrNull?.label ?? 'Selected account')} • ${_draftExpenses[i].expenseDate.formatIso()}',
                                          style: const TextStyle(
                                            color: ErpColors.muted,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _draftExpenses[i].totalAmount.formatPkr(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: ErpColors.navy,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Remove expense',
                                    onPressed: _saving
                                        ? null
                                        : () => setState(
                                            () => _draftExpenses.removeAt(i),
                                          ),
                                    icon: const Icon(LucideIcons.x, size: 16),
                                  ),
                                ],
                              ),
                            ),
                          if (_draftExpenses.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Direct expenses to pay on confirmation: ${_draftExpensesTotal.formatPkr()}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: ErpColors.navy,
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),

                          // Actions
                          isMobile
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (isEdit)
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          foregroundColor: ErpColors.error,
                                        ),
                                        onPressed: _saving
                                            ? null
                                            : _confirmDelete,
                                        icon: const Icon(
                                          LucideIcons.trash2,
                                          size: 16,
                                        ),
                                        label: const Text('Delete Draft'),
                                      ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: _saving
                                                ? null
                                                : () =>
                                                      Navigator.of(context)
                                                          .pop(),
                                            child: const Text('Cancel'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed:
                                                _saving || !_expensesLoaded
                                                ? null
                                                : _saveDraft,
                                            child: Text(
                                              _saving
                                                  ? 'Saving...'
                                                  : (isEdit
                                                        ? 'Update Draft'
                                                        : 'Save Draft'),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: ErpColors.navy,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: _saving || !_expensesLoaded
                                          ? null
                                          : _confirmAndPostPurchase,
                                      icon: const Icon(
                                        LucideIcons.checkCheck,
                                        size: 16,
                                      ),
                                      label: Text(
                                        _saving
                                            ? 'Processing...'
                                            : 'Confirm & Post',
                                      ),
                                    ),
                                    if (_includeSale) ...[
                                      const SizedBox(height: 8),
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: ErpColors.success,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: _saving || !_expensesLoaded
                                            ? null
                                            : () => _confirmAndPostPurchase(
                                                finalizeSale: true,
                                              ),
                                        icon: const Icon(
                                          LucideIcons.checkCheck,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Confirm Purchase & Finalize Sale',
                                        ),
                                      ),
                                    ],
                                  ],
                                )
                              : SizedBox(
                                  width: double.infinity,
                                  child: Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (isEdit)
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            foregroundColor: ErpColors.error,
                                          ),
                                          onPressed: _saving
                                              ? null
                                              : _confirmDelete,
                                          icon: const Icon(
                                            LucideIcons.trash2,
                                            size: 16,
                                          ),
                                          label: const Text('Delete Draft'),
                                        )
                                      else
                                        const SizedBox.shrink(),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 8,
                                        alignment: WrapAlignment.end,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          OutlinedButton(
                                            onPressed: _saving
                                                ? null
                                                : () =>
                                                      Navigator.of(context)
                                                          .pop(),
                                            child: const Text('Cancel'),
                                          ),
                                          OutlinedButton(
                                            onPressed:
                                                _saving || !_expensesLoaded
                                                ? null
                                                : _saveDraft,
                                            child: Text(
                                              _saving
                                                  ? 'Saving...'
                                                  : (isEdit
                                                        ? 'Update Draft'
                                                        : 'Save Draft'),
                                            ),
                                          ),
                                          ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: ErpColors.navy,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed:
                                                _saving || !_expensesLoaded
                                                ? null
                                                : _confirmAndPostPurchase,
                                            icon: const Icon(
                                              LucideIcons.checkCheck,
                                              size: 16,
                                            ),
                                            label: Text(
                                              _saving
                                                  ? 'Processing...'
                                                  : 'Confirm & Post',
                                            ),
                                          ),
                                          if (_includeSale)
                                            ElevatedButton.icon(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    ErpColors.success,
                                                foregroundColor: Colors.white,
                                              ),
                                              onPressed:
                                                  _saving || !_expensesLoaded
                                                  ? null
                                                  : () =>
                                                        _confirmAndPostPurchase(
                                                          finalizeSale: true,
                                                        ),
                                              icon: const Icon(
                                                LucideIcons.checkCheck,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Confirm Purchase & Finalize Sale',
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _dropdown<T>({
    required String label,
    required String? value,
    required AsyncValue<List<T>> async,
    required bool isRequired,
    required List<DropdownMenuItem<String>> Function(List<T>) items,
    required ValueChanged<String?> onChanged,
  }) {
    return async.when(
      loading: () => InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: const LinearProgressIndicator(),
      ),
      error: (error, _) => InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: error.toString(),
        ),
        child: const SizedBox.shrink(),
      ),
      data: (list) {
        final menuItems = items(list);
        final erpItems = menuItems.map((item) {
          String text = '';
          if (item.child is Text) {
            text = (item.child as Text).data ?? '';
          }
          return ErpSelectItem<String>(
            value: item.value ?? '',
            label: text.isNotEmpty ? text : (item.value ?? 'None'),
            enabled: item.enabled,
          );
        }).toList();

        return ErpSelectFormField<String>(
          initialValue: value,
          label: label,
          isRequired: isRequired,
          showFloatingLabel: true,
          items: erpItems,
          onChanged: (selected) {
            if (selected == null || selected.isEmpty) {
              onChanged(null);
            } else {
              onChanged(selected);
            }
          },
          validator: (selected) {
            if (isRequired && (selected == null || selected.isEmpty)) {
              return 'Select $label'.toLowerCase();
            }
            return null;
          },
        );
      },
    );
  }

  String? _validateWeight(String? value) {
    try {
      ref.read(purchaseCalculationServiceProvider).validateWeight(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Enter a valid weight';
    }
  }

  String? _validateRate(String? value) {
    try {
      ref.read(purchaseCalculationServiceProvider).validateRate(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Enter a valid rate';
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: _purchaseDate,
    );
    if (date != null) setState(() => _purchaseDate = date);
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
