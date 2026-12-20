import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../../core/widgets/erp_components.dart';
import '../../parties/providers/party_providers.dart';
import '../../purchases/providers/purchase_providers.dart';
import '../../sales/providers/sale_providers.dart';
import '../../trucks_drivers/providers/truck_driver_providers.dart';
import '../providers/correction_providers.dart';

enum CorrectionWizardMode { reverseAndReplace, reverseOnly }

/// Full correction workflow for a posted purchase or sale.
///
/// The posted original remains immutable. Confirming posts a linked reversal
/// and, in replace mode, posts a corrected replacement transaction through the
/// atomic [TransactionCorrectionService].
class TransactionCorrectionWizard extends ConsumerStatefulWidget {
  const TransactionCorrectionWizard({
    super.key,
    required this.originalOperationId,
  });

  final String originalOperationId;

  static Future<TransactionCorrectionResult?> open(
    BuildContext context, {
    required String originalOperationId,
  }) {
    return Navigator.of(context).push<TransactionCorrectionResult>(
      MaterialPageRoute(
        builder: (_) => TransactionCorrectionWizard(
          originalOperationId: originalOperationId,
        ),
      ),
    );
  }

  @override
  ConsumerState<TransactionCorrectionWizard> createState() =>
      _TransactionCorrectionWizardState();
}

class _TransactionCorrectionWizardState
    extends ConsumerState<TransactionCorrectionWizard> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _rateController = TextEditingController();
  final _mineController = TextEditingController();
  final _reasonController = TextEditingController();

  CorrectionSource? _source;
  bool _loading = true;
  String? _loadError;
  String? _submitError;

  String? _partyId;
  String? _truckId;
  String? _driverId;
  BusinessDate _transactionDate = BusinessDate.today();
  BusinessDate _postingDate = BusinessDate.today();
  CorrectionWizardMode _mode = CorrectionWizardMode.reverseAndReplace;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _weightController.addListener(_onFieldChanged);
    _rateController.addListener(_onFieldChanged);
    _mineController.addListener(_onFieldChanged);
    _loadSource();
  }

  @override
  void dispose() {
    _weightController.removeListener(_onFieldChanged);
    _rateController.removeListener(_onFieldChanged);
    _mineController.removeListener(_onFieldChanged);
    _weightController.dispose();
    _rateController.dispose();
    _mineController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSource() async {
    try {
      final service = ref.read(transactionCorrectionServiceProvider);
      final source = await service.loadCorrectionSourceForOperation(
        widget.originalOperationId,
      );
      if (!mounted) return;
      if (source == null) {
        setState(() {
          _loading = false;
          _loadError = 'This correction form supports posted purchase and sale transactions.';
        });
        return;
      }
      setState(() {
        _source = source;
        _loading = false;
        _loadError = null;
        if (source is PurchaseCorrectionSource) {
          _partyId = source.supplierPartyId.value;
          _truckId = source.truckId?.value;
          _driverId = source.driverId?.value;
          _transactionDate = source.purchaseDate;
          _weightController.text = source.purchasedWeight.inMt.toString();
          _rateController.text = (source.ratePaisaPerMt / 100.0)
              .toStringAsFixed(2);
          _mineController.text = source.mineName ?? '';
        } else if (source is SaleCorrectionSource) {
          _partyId = source.customerPartyId.value;
          _transactionDate = source.saleDate;
          _weightController.text = source.soldWeight.inMt.toString();
          _rateController.text = (source.ratePaisaPerMt / 100.0)
              .toStringAsFixed(2);
          _mineController.text = source.mineNo ?? '';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error is AppFailure ? error.message : error.toString();
      });
    }
  }

  bool get _isPurchase => _source is PurchaseCorrectionSource;

  String get _title {
    if (_source is PurchaseCorrectionSource) return 'Correct Purchase';
    if (_source is SaleCorrectionSource) return 'Correct Sale';
    return 'Correct Transaction';
  }

  Future<void> _pickTransactionDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _transactionDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(
        () => _transactionDate = BusinessDate(
          picked.year,
          picked.month,
          picked.day,
        ),
      );
    }
  }

  Future<void> _pickPostingDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _postingDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(
        () =>
            _postingDate = BusinessDate(picked.year, picked.month, picked.day),
      );
    }
  }

  String? _validateWeight(String? value) {
    if (!_isPurchase) {
      try {
        ref.read(saleCalculationServiceProvider).validateSoldWeight(value);
        return null;
      } on ValidationFailure catch (e) {
        return e.message;
      } catch (_) {
        return 'Enter a valid weight';
      }
    }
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
    if (!_isPurchase) {
      try {
        ref.read(saleCalculationServiceProvider).validateSaleRate(value);
        return null;
      } on ValidationFailure catch (e) {
        return e.message;
      } catch (_) {
        return 'Enter a valid rate';
      }
    }
    try {
      ref.read(purchaseCalculationServiceProvider).validateRate(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Enter a valid rate';
    }
  }

  String? _validateMine(String? value) {
    if (_isPurchase) return null;
    try {
      ref.read(saleCalculationServiceProvider).validateMineNo(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    }
  }

  String? _validateReason(String? value) {
    if ((value ?? '').trim().length < 5) {
      return 'Enter at least 5 characters explaining the correction.';
    }
    return null;
  }

  String? _validateParty(String? value) {
    if (value == null || value.trim().isEmpty) {
      return _isPurchase
          ? 'Please select a supplier'
          : 'Please select a customer';
    }
    return null;
  }

  WeightMt? get _enteredWeight =>
      WeightMt.tryParse(_weightController.text.trim());

  PkrAmount? get _replacementTotal {
    final weight = _enteredWeight;
    if (weight == null || !weight.isPositive) return null;
    final rateRupees = double.tryParse(_rateController.text.trim());
    if (rateRupees == null || rateRupees <= 0) return null;
    final ratePaisa = (rateRupees * 100).round();
    final totalPaisa = (weight.inKg * ratePaisa / 1000).round();
    return PkrAmount.fromPaisa(totalPaisa);
  }

  CorrectionReplacement? _buildReplacement() {
    final source = _source;
    if (source == null || _mode == CorrectionWizardMode.reverseOnly) {
      return null;
    }
    if (_partyId == null) return null;
    if (source is PurchaseCorrectionSource) {
      final calc = ref.read(purchaseCalculationServiceProvider);
      final weight = calc.validateWeight(_weightController.text);
      final rate = calc.validateRate(_rateController.text);
      return PurchaseReplacement(
        supplierPartyId: PartyId(_partyId!),
        purchaseDate: _transactionDate,
        purchasedWeight: weight,
        ratePaisaPerMt: rate.paisaPerMt,
        mineName: _mineController.text.trim().isEmpty
            ? null
            : _mineController.text.trim(),
        truckId: _truckId == null || _truckId!.isEmpty
            ? null
            : TruckId(_truckId!),
        driverId: _driverId == null || _driverId!.isEmpty
            ? null
            : DriverId(_driverId!),
      );
    }
    if (source is SaleCorrectionSource) {
      final calc = ref.read(saleCalculationServiceProvider);
      final weight = calc.validateSoldWeight(_weightController.text);
      final rate = calc.validateSaleRate(_rateController.text);
      final mineNo = calc.validateMineNo(_mineController.text);
      return SaleReplacement(
        customerPartyId: PartyId(_partyId!),
        saleDate: _transactionDate,
        soldWeight: weight,
        ratePaisaPerMt: rate.paisaPerMt,
        mineNo: mineNo,
      );
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      final replacement = _buildReplacement();
      final service = ref.read(transactionCorrectionServiceProvider);
      final result = await service.correctTransaction(
        originalOperationId: widget.originalOperationId,
        reason: _reasonController.text.trim(),
        replacement: replacement,
        postingDate: _postingDate,
      );
      if (!mounted) return;
      await _showResultDialog(result);
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      final message = error is AppFailure ? error.message : error.toString();
      setState(() {
        _saving = false;
        _submitError = message;
      });
      ErpToast.error(context, title: 'Correction failed', message: message);
    }
  }

  Future<void> _showResultDialog(TransactionCorrectionResult result) async {
    final correction = result.correction;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('correction_result_dialog'),
        icon: const Icon(LucideIcons.circleCheck, color: ErpColors.success),
        title: Text(
          correction.hasReplacement
              ? 'Reversal and replacement posted'
              : 'Reversal posted',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (result.warning != null &&
                  result.warning!.trim().isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.warningSurface,
                    borderRadius: BorderRadius.circular(ErpRadii.small),
                    border: Border.all(color: ErpColors.amber),
                  ),
                  child: Text(result.warning!),
                ),
                const SizedBox(height: 12),
              ],
              _resultRow('Correction reference', correction.id),
              if (correction.reversalJournalEntryId != null)
                _resultRow(
                  'Reversal journal',
                  correction.reversalJournalEntryId!,
                ),
              if (correction.hasReplacement) ...[
                _resultRow(
                  'Replacement transaction reference',
                  correction.replacementTransactionId!,
                ),
                if (correction.replacementOperationId != null)
                  _resultRow(
                    'Replacement operation',
                    correction.replacementOperationId!,
                  ),
                if (correction.replacementDealId != null)
                  _resultRow('Replacement deal', correction.replacementDealId!),
              ],
              const SizedBox(height: 8),
              Text(
                'The original posted transaction remains unchanged. '
                'A linked correction entry was recorded in correction history '
                'and queued for sync.',
                style: const TextStyle(color: ErpColors.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            key: const ValueKey('correction_result_done'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _resultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: ErpColors.muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          SelectableText(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ErpColors.charcoal,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final partiesAsync = ref.watch(partiesStreamProvider);
    final trucksAsync = ref.watch(trucksStreamProvider);
    final driversAsync = ref.watch(driversStreamProvider);
    final parties = partiesAsync.valueOrNull ?? const <Party>[];
    final trucks = trucksAsync.valueOrNull ?? const <Truck>[];
    final drivers = driversAsync.valueOrNull ?? const <Driver>[];

    return ErpContentScaffold(
      backgroundColor: ErpColors.canvas,
      maxWidth: 920,
      heading: Text(_title),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          if (_loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_loadError != null || _source == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(ErpSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.alertTriangle,
                      color: ErpColors.warning,
                      size: 32,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _loadError ?? 'Unable to load the posted transaction.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('Go Back'),
                    ),
                  ],
                ),
              ),
            );
          }

          final source = _source!;
          return SingleChildScrollView(
            padding: EdgeInsets.all(
              isMobile ? ErpSpacing.compactPage : ErpSpacing.page,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildOriginalCard(source, parties, trucks, drivers),
                  const SizedBox(height: 16),
                  _buildModeSelector(),
                  const SizedBox(height: 16),
                  if (_mode == CorrectionWizardMode.reverseAndReplace) ...[
                    _buildReplacementCard(
                      source,
                      partiesAsync: partiesAsync,
                      trucksAsync: trucksAsync,
                      driversAsync: driversAsync,
                    ),
                    const SizedBox(height: 16),
                    _buildPreviewCard(source, parties),
                    const SizedBox(height: 16),
                  ],
                  _buildCorrectionDetailsCard(isMobile),
                  if (_submitError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ErpColors.errorSurface,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(color: ErpColors.error),
                      ),
                      child: Text(
                        _submitError!,
                        style: const TextStyle(color: ErpColors.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).maybePop(),
                        child: const Text('Cancel'),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('correction_submit_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: ErpColors.navy,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _saving ? null : _submit,
                        icon: const Icon(LucideIcons.rotateCcw, size: 16),
                        label: Text(
                          _saving
                              ? 'Posting...'
                              : (_mode == CorrectionWizardMode.reverseAndReplace
                                    ? 'Post reversal and replacement'
                                    : 'Post reversal only'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildOriginalCard(
    CorrectionSource source,
    List<Party> parties,
    List<Truck> trucks,
    List<Driver> drivers,
  ) {
    String partyName(String id) =>
        parties.where((p) => p.id.value == id).map((p) => p.name).firstOrNull ??
        id;

    String? truckName(String? id) => id == null
        ? null
        : trucks
                  .where((t) => t.id.value == id)
                  .map((t) => t.plateNumber)
                  .firstOrNull ??
              id;

    String? driverName(String? id) => id == null
        ? null
        : drivers
                  .where((d) => d.id.value == id)
                  .map((d) => d.name)
                  .firstOrNull ??
              id;

    final rows = <Widget>[];
    if (source is PurchaseCorrectionSource) {
      rows.addAll([
        _infoRow('Supplier', partyName(source.supplierPartyId.value)),
        _infoRow('Purchase date', source.purchaseDate.formatIso()),
        _infoRow('Purchased weight', source.purchasedWeight.format()),
        _infoRow('Rate', (source.ratePaisaPerMt / 100.0).toStringAsFixed(2)),
        _infoRow('Mine', source.mineName ?? '—'),
        _infoRow('Truck', truckName(source.truckId?.value) ?? '—'),
        _infoRow('Driver', driverName(source.driverId?.value) ?? '—'),
      ]);
    } else if (source is SaleCorrectionSource) {
      rows.addAll([
        _infoRow('Customer', partyName(source.customerPartyId.value)),
        _infoRow('Sale date', source.saleDate.formatIso()),
        _infoRow('Sold weight', source.soldWeight.format()),
        _infoRow('Rate', (source.ratePaisaPerMt / 100.0).toStringAsFixed(2)),
        _infoRow('Mine No.', source.mineNo ?? '—'),
      ]);
    }
    final dealNumber = switch (source) {
      PurchaseCorrectionSource s => s.dealNumber,
      SaleCorrectionSource s => s.dealNumber,
    };

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.history, color: ErpColors.navy),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Original posted ${_isPurchase ? 'purchase' : 'sale'}'
                    '${dealNumber == null ? '' : ' • $dealNumber'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'These posted values are immutable and remain unchanged after correction.',
              style: TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            ...rows,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Correction type',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const ValueKey('correction_mode_replace'),
                  label: const Text('Reverse and replace'),
                  selected: _mode == CorrectionWizardMode.reverseAndReplace,
                  onSelected: _saving
                      ? null
                      : (_) => setState(
                          () => _mode = CorrectionWizardMode.reverseAndReplace,
                        ),
                ),
                ChoiceChip(
                  key: const ValueKey('correction_mode_reverse_only'),
                  label: const Text('Reverse only'),
                  selected: _mode == CorrectionWizardMode.reverseOnly,
                  onSelected: _saving
                      ? null
                      : (_) => setState(
                          () => _mode = CorrectionWizardMode.reverseOnly,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplacementCard(
    CorrectionSource source, {
    required AsyncValue<List<Party>> partiesAsync,
    required AsyncValue<List<Truck>> trucksAsync,
    required AsyncValue<List<Driver>> driversAsync,
  }) {
    final isPurchase = source is PurchaseCorrectionSource;
    final partyLabel = isPurchase ? 'Supplier *' : 'Customer *';
    final partyItems = partiesAsync.when(
      loading: () => const <ErpSelectItem<String>>[],
      error: (_, _) => const <ErpSelectItem<String>>[],
      data: (parties) {
        final eligible = parties
            .where((p) => isPurchase ? p.isSupplier : p.isCustomer)
            .toList();
        final currentId = _partyId ?? '';
        if (currentId.isNotEmpty &&
            !eligible.any((p) => p.id.value == currentId)) {
          eligible.addAll(parties.where((p) => p.id.value == currentId));
        }
        return eligible
            .map((p) => ErpSelectItem<String>(value: p.id.value, label: p.name))
            .toList();
      },
    );

    final truckItems = trucksAsync.when(
      loading: () => const <ErpSelectItem<String>>[],
      error: (_, _) => const <ErpSelectItem<String>>[],
      data: (trucks) => [
        const ErpSelectItem<String>(value: '', label: 'None / Unassigned'),
        ...trucks.map(
          (t) => ErpSelectItem<String>(value: t.id.value, label: t.plateNumber),
        ),
        if (_truckId != null &&
            _truckId!.isNotEmpty &&
            !trucks.any((t) => t.id.value == _truckId))
          ErpSelectItem<String>(value: _truckId!, label: _truckId!),
      ],
    );

    final driverItems = driversAsync.when(
      loading: () => const <ErpSelectItem<String>>[],
      error: (_, _) => const <ErpSelectItem<String>>[],
      data: (drivers) => [
        const ErpSelectItem<String>(value: '', label: 'None / Unassigned'),
        ...drivers.map(
          (d) => ErpSelectItem<String>(value: d.id.value, label: d.name),
        ),
        if (_driverId != null &&
            _driverId!.isNotEmpty &&
            !drivers.any((d) => d.id.value == _driverId))
          ErpSelectItem<String>(value: _driverId!, label: _driverId!),
      ],
    );

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.pencil, color: ErpColors.navy),
                const SizedBox(width: 8),
                const Text(
                  'Replacement details',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Edit the values that should have been posted. A new replacement '
              'transaction will be posted alongside the linked reversal.',
              style: TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            partiesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Text(
                'Unable to load parties: $error',
                style: const TextStyle(color: ErpColors.error),
              ),
              data: (_) => ErpSelectFormField<String>(
                key: const ValueKey('correction_party_field'),
                initialValue: _partyId,
                label: partyLabel,
                isRequired: true,
                showFloatingLabel: true,
                items: partyItems,
                onChanged: (value) => setState(() => _partyId = value),
                validator: _validateParty,
              ),
            ),
            if (isPurchase) ...[
              const SizedBox(height: 14),
              ErpResponsiveRow(
                children: [
                  Expanded(
                    child: ErpSelectFormField<String>(
                      key: const ValueKey('correction_truck_field'),
                      initialValue: _truckId ?? '',
                      label: 'Truck (Optional)',
                      showFloatingLabel: true,
                      items: truckItems,
                      onChanged: (value) => setState(
                        () => _truckId = value == null || value.isEmpty
                            ? null
                            : value,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ErpSelectFormField<String>(
                      key: const ValueKey('correction_driver_field'),
                      initialValue: _driverId ?? '',
                      label: 'Driver (Optional)',
                      showFloatingLabel: true,
                      items: driverItems,
                      onChanged: (value) => setState(
                        () => _driverId = value == null || value.isEmpty
                            ? null
                            : value,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            InkWell(
              key: const ValueKey('correction_transaction_date'),
              onTap: _saving ? null : _pickTransactionDate,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: isPurchase ? 'Purchase date *' : 'Sale date *',
                  suffixIcon: const Icon(LucideIcons.calendar, size: 18),
                ),
                child: Text(_transactionDate.formatIso()),
              ),
            ),
            const SizedBox(height: 14),
            ErpResponsiveRow(
              children: [
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('correction_weight_field'),
                    controller: _weightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: isPurchase
                          ? 'Purchased weight (MT) *'
                          : 'Sold weight (MT) *',
                    ),
                    validator: _validateWeight,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('correction_rate_field'),
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: isPurchase
                          ? 'Purchase rate (PKR/MT) *'
                          : 'Sale rate (PKR/MT) *',
                    ),
                    validator: _validateRate,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('correction_mine_field'),
              controller: _mineController,
              decoration: InputDecoration(
                labelText: isPurchase ? 'Mine name (Optional)' : 'Mine No. *',
              ),
              validator: _validateMine,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard(CorrectionSource source, List<Party> parties) {
    String partyName(String id) =>
        parties.where((p) => p.id.value == id).map((p) => p.name).firstOrNull ??
        id;

    final total = _replacementTotal;
    final weight = _enteredWeight;
    final ratePaisa = (double.tryParse(_rateController.text.trim()) ?? 0) * 100;
    final isPurchase = source is PurchaseCorrectionSource;

    final changes = <String>[];
    if (source is PurchaseCorrectionSource) {
      if (weight != null && weight != source.purchasedWeight) {
        changes.add(
          'Weight: ${source.purchasedWeight.format()} → ${weight.format()}',
        );
      }
      if (ratePaisa.round() != source.ratePaisaPerMt) {
        changes.add(
          'Rate: ${(source.ratePaisaPerMt / 100.0).toStringAsFixed(2)} → '
          '${((ratePaisa.round()) / 100.0).toStringAsFixed(2)}',
        );
      }
      final mine = _mineController.text.trim();
      if (mine != (source.mineName ?? '')) {
        changes.add(
          'Mine: ${source.mineName ?? '—'} → ${mine.isEmpty ? '—' : mine}',
        );
      }
      if (_partyId != null && _partyId != source.supplierPartyId.value) {
        changes.add(
          'Supplier: ${partyName(source.supplierPartyId.value)} → '
          '${partyName(_partyId!)}',
        );
      }
    } else if (source is SaleCorrectionSource) {
      if (weight != null && weight != source.soldWeight) {
        changes.add(
          'Sold weight: ${source.soldWeight.format()} → ${weight.format()}',
        );
      }
      if (ratePaisa.round() != source.ratePaisaPerMt) {
        changes.add(
          'Rate: ${(source.ratePaisaPerMt / 100.0).toStringAsFixed(2)} → '
          '${((ratePaisa.round()) / 100.0).toStringAsFixed(2)}',
        );
      }
      final mine = _mineController.text.trim();
      if (mine != (source.mineNo ?? '')) {
        changes.add(
          'Mine No.: ${source.mineNo ?? '—'} → ${mine.isEmpty ? '—' : mine}',
        );
      }
      if (_partyId != null && _partyId != source.customerPartyId.value) {
        changes.add(
          'Customer: ${partyName(source.customerPartyId.value)} → '
          '${partyName(_partyId!)}',
        );
      }
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.eye, color: ErpColors.navy),
                const SizedBox(width: 8),
                const Text(
                  'Preview before posting',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'The original posted ${isPurchase ? 'purchase' : 'sale'} remains unchanged. '
              'Posting creates a linked reversal and a replacement ${isPurchase ? 'purchase' : 'sale'}.',
              style: const TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            if (changes.isEmpty)
              const Text(
                'No replacement value has been changed yet.',
                style: TextStyle(color: ErpColors.muted),
              )
            else
              ...changes.map(
                (change) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.arrowRight,
                        size: 14,
                        color: ErpColors.navy,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          change,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const Divider(height: 24),
            _infoRow(
              'Reversal',
              'Linked reversal posts on ${_postingDate.formatIso()}',
            ),
            _infoRow(
              'Replacement total',
              total == null ? 'Enter valid weight and rate' : total.formatPkr(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCorrectionDetailsCard(bool isMobile) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Correction audit details',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('correction_reason_field'),
              controller: _reasonController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Correction reason *',
                hintText: 'Explain why the original transaction is incorrect',
              ),
              validator: _validateReason,
            ),
            const SizedBox(height: 14),
            InkWell(
              key: const ValueKey('correction_posting_date'),
              onTap: _saving ? null : _pickPostingDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Posting date *',
                  suffixIcon: Icon(LucideIcons.calendar, size: 18),
                ),
                child: Text(_postingDate.formatIso()),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isMobile
                  ? 'Choose the posting date carefully. Closed accounting periods cannot be used.'
                  : 'Choose the posting date carefully. Closed accounting periods cannot be used; closed-period corrections post through an open current period.',
              style: const TextStyle(color: ErpColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
