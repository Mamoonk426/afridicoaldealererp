import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../deals/providers/deal_providers.dart';
import '../../parties/providers/party_providers.dart';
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

  DateTime _purchaseDate = DateTime.now();
  String? _partyId;
  String? _truckId;
  String? _driverId;
  bool _saving = false;
  bool _initialized = false;
  String? _dealNumber;

  @override
  void initState() {
    super.initState();
    _weightController.addListener(_updateCalculatedTotal);
    _rateController.addListener(_updateCalculatedTotal);
  }

  @override
  void dispose() {
    _weightController.removeListener(_updateCalculatedTotal);
    _rateController.removeListener(_updateCalculatedTotal);
    _weightController.dispose();
    _rateController.dispose();
    _mineController.dispose();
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
  }

  Future<DealId?> _persistDraft() async {
    if (!(_formKey.currentState?.validate() ?? false) || _partyId == null) {
      setState(() {});
      return null;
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

  Future<void> _confirmAndPostPurchase() async {
    if (!(_formKey.currentState?.validate() ?? false) || _partyId == null) {
      setState(() {});
      return;
    }

    final total = _estimatedTotal?.formatPkr() ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Purchase Posting?'),
        content: Text(
          'Confirming this purchase will:\n'
          '• Post a balanced double-entry journal ($total) to general ledger\n'
          '• Recognize virtual coal inventory lot (Asset)\n'
          '• Record supplier payable (Liability)\n'
          '• Advance deal status to Pending Sale\n\n'
          'Posted financial records are permanent and immutable (CT-033).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ErpColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm & Post'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _saving = true);
      try {
        final targetDealId = await _persistDraft();
        if (targetDealId != null) {
          final aggregate = await ref
              .read(dealServiceProvider)
              .confirmPurchasePosting(dealId: targetDealId);
          if (mounted) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Purchase confirmed & posted for ${aggregate.deal.dealNumber}. Virtual inventory recognized.',
                ),
                backgroundColor: ErpColors.success,
              ),
            );
            Navigator.of(context).pop();
          }
        }
      } catch (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to post purchase: $err'),
              backgroundColor: ErpColors.error,
            ),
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
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Draft deal $_dealNumber deleted.'),
              backgroundColor: ErpColors.slate,
            ),
          );
          Navigator.of(context).pop();
        }
      } catch (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete draft: $err'),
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
    if (widget.dealId != null) {
      final aggregateAsync = ref.watch(dealAggregateProvider(widget.dealId!));
      aggregateAsync.whenData((agg) {
        if (agg != null) _initFromAggregate(agg);
      });
    }

    final parties = ref.watch(partiesStreamProvider);
    final trucks = ref.watch(trucksStreamProvider);
    final drivers = ref.watch(driversStreamProvider);

    final isEdit = widget.dealId != null;
    final title = isEdit
        ? 'Edit Purchase Draft (${_dealNumber ?? '...'})'
        : 'New Purchase Draft';

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        title: Text(title),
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
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(ErpSpacing.page),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Purchase details',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Drafts are editable and post no payable, inventory, cash, journal, or sync event (CT-031).',
                        style: TextStyle(color: ErpColors.muted),
                      ),
                      const SizedBox(height: 24),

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
                        onChanged: (value) => setState(() => _partyId = value),
                      ),
                      const SizedBox(height: 16),

                      // Truck (Optional) & Driver (Optional)
                      Row(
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
                      const SizedBox(height: 16),

                      // Purchase Date
                      InkWell(
                        onTap: _pickDate,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Purchase date *',
                            suffixIcon: Icon(Icons.calendar_today, size: 18),
                          ),
                          child: Text(_formatDate(_purchaseDate)),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Weight (MT) and Rate (PKR/MT)
                      Row(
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
                      const SizedBox(height: 16),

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
                            border: Border.all(color: ErpColors.borderStrong),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      const SizedBox(height: 16),

                      // Mine / Source
                      TextFormField(
                        controller: _mineController,
                        decoration: const InputDecoration(
                          labelText: 'Mine / source (optional)',
                          hintText: 'e.g. Duki Pit 4',
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Actions
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (isEdit)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: ErpColors.error,
                                ),
                                onPressed: _saving ? null : _confirmDelete,
                                icon: const Icon(LucideIcons.trash2, size: 16),
                                label: const Text('Delete Draft'),
                              )
                            else
                              const SizedBox.shrink(),
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              alignment: WrapAlignment.end,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedButton(
                                  onPressed: _saving
                                      ? null
                                      : () => Navigator.of(context).pop(),
                                  child: const Text('Cancel'),
                                ),
                                OutlinedButton(
                                  onPressed: _saving ? null : _saveDraft,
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
                                  onPressed: _saving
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
      data: (list) => DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: items(list),
        onChanged: onChanged,
        validator: (selected) {
          if (isRequired && (selected == null || selected.isEmpty)) {
            return 'Select $label'.toLowerCase();
          }
          return null;
        },
      ),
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
