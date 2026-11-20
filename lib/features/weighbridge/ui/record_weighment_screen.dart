import '../../../core/widgets/erp_components.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/weight_mt.dart';
import '../../deals/providers/deal_providers.dart';
import '../providers/weighbridge_providers.dart';

/// Workspace page for capturing an official physical weighbridge scale ticket (CT-061).
///
/// Invariants (PRD-OPS-02, OP-02, OP-04):
/// - Valid target DealId required.
/// - Valid weighment date required.
/// - Positive verified net weight required (via Gross - Tare or Direct Net).
/// - Non-negative net weight; Gross >= Tare.
/// - Pure operational record: does not modify GL ledgers directly.
class RecordWeighmentScreen extends ConsumerStatefulWidget {
  const RecordWeighmentScreen({super.key, this.preselectedDealId});

  final DealId? preselectedDealId;

  /// Shows the modal dialog and returns the created [WeighmentRecord] if saved.
  static Future<WeighmentRecord?> open(
    BuildContext context, {
    DealId? preselectedDealId,
  }) {
    return ErpWorkflowScreen.open<WeighmentRecord>(
      context,
      routeName: '/dispatches/weighments/new',

      builder: (ctx) =>
          RecordWeighmentScreen(preselectedDealId: preselectedDealId),
    );
  }

  @override
  ConsumerState<RecordWeighmentScreen> createState() =>
      _RecordWeighmentScreenState();
}

class _RecordWeighmentScreenState extends ConsumerState<RecordWeighmentScreen> {
  final _formKey = GlobalKey<FormState>();

  DealId? _selectedDealId;
  late BusinessDate _weighmentDate;
  bool _useGrossTare = true;

  late final TextEditingController _grossController;
  late final TextEditingController _tareController;
  late final TextEditingController _directNetController;
  late final TextEditingController _scaleNameController;
  late final TextEditingController _slipNumberController;

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedDealId = widget.preselectedDealId;
    _weighmentDate = BusinessDate.today();

    _grossController = TextEditingController();
    _tareController = TextEditingController();
    _directNetController = TextEditingController();
    _scaleNameController = TextEditingController();
    _slipNumberController = TextEditingController();

    _grossController.addListener(_onWeightChanged);
    _tareController.addListener(_onWeightChanged);
    _directNetController.addListener(_onWeightChanged);
  }

  @override
  void dispose() {
    _grossController.removeListener(_onWeightChanged);
    _tareController.removeListener(_onWeightChanged);
    _directNetController.removeListener(_onWeightChanged);

    _grossController.dispose();
    _tareController.dispose();
    _directNetController.dispose();
    _scaleNameController.dispose();
    _slipNumberController.dispose();
    super.dispose();
  }

  void _onWeightChanged() {
    setState(() {
      _errorMessage = null;
    });
  }

  WeightMt? _getComputedNet() {
    if (_useGrossTare) {
      final gross = WeightMt.tryParse(_grossController.text);
      final tare = WeightMt.tryParse(_tareController.text);
      if (gross != null && tare != null && gross.inKg >= tare.inKg) {
        return WeightMt.fromKg(gross.inKg - tare.inKg);
      }
      return null;
    } else {
      return WeightMt.tryParse(_directNetController.text);
    }
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _weighmentDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );

    if (picked != null) {
      setState(() {
        _weighmentDate = BusinessDate.fromDateTime(picked);
      });
    }
  }

  Future<void> _submit() async {
    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedDealId == null) {
      setState(() {
        _errorMessage = 'Please select a deal for this weighbridge slip.';
      });
      return;
    }

    WeightMt? gross;
    WeightMt? tare;
    WeightMt? directNet;

    if (_useGrossTare) {
      gross = WeightMt.tryParse(_grossController.text);
      tare = WeightMt.tryParse(_tareController.text);

      if (gross == null) {
        setState(() => _errorMessage = 'Please enter a valid gross weight.');
        return;
      }
      if (tare == null) {
        setState(
          () => _errorMessage = 'Please enter a valid empty tare weight.',
        );
        return;
      }
      if (gross.inKg < tare.inKg) {
        setState(
          () => _errorMessage =
              'Gross weight cannot be less than empty tare weight.',
        );
        return;
      }
      if (gross.inKg == tare.inKg) {
        setState(
          () => _errorMessage = 'Net coal weight must be greater than zero.',
        );
        return;
      }
    } else {
      directNet = WeightMt.tryParse(_directNetController.text);
      if (directNet == null || directNet.inKg <= 0) {
        setState(
          () =>
              _errorMessage = 'Please enter a valid positive net coal weight.',
        );
        return;
      }
    }

    final draft = WeighmentDraft(
      dealId: _selectedDealId!,
      weighmentDate: _weighmentDate,
      grossWeight: gross,
      tareWeight: tare,
      directNetWeight: directNet,
      scaleName: _scaleNameController.text.trim().isEmpty
          ? null
          : _scaleNameController.text.trim(),
      slipNumber: _slipNumberController.text.trim().isEmpty
          ? null
          : _slipNumberController.text.trim(),
    );

    setState(() {
      _isSubmitting = true;
    });

    try {
      final service = ref.read(weighbridgeServiceProvider);
      final record = await service.recordWeighment(draft: draft);

      if (mounted) {
        Navigator.of(context).pop(record);
        ErpToast.success(
          context,
          title: 'Slip Recorded',
          message:
              'Weighbridge slip recorded: ${record.netWeight.format()} Net MT for deal ${record.dealNumber ?? ""}.',
        );
      }
    } on AppFailure catch (e) {
      if (mounted) {
        ErpToast.error(
          context,
          title: 'Record Failed',
          message: e.displayMessage,
        );
        setState(() {
          _errorMessage = e.displayMessage;
          _isSubmitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ErpToast.error(
          context,
          title: 'Error',
          message: 'Failed to record weighbridge slip: $e',
        );
        setState(() {
          _errorMessage = 'Failed to record weighbridge slip: $e';
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dealsAsync = ref.watch(dealsStreamProvider);
    final computedNet = _getComputedNet();

    // Check deal purchase loading weight if a deal is selected
    DealAggregate? selectedAggregate;
    if (_selectedDealId != null) {
      final aggAsync = ref.watch(dealAggregateStreamProvider(_selectedDealId!));
      selectedAggregate = aggAsync.value;
    }

    final purchaseWeight = selectedAggregate?.purchase?.purchasedWeight;
    int? varianceKg;
    if (purchaseWeight != null && computedNet != null) {
      varianceKg = computedNet.inKg - purchaseWeight.inKg;
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;
    final isCompact = screenWidth < 420;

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
                        : const Icon(LucideIcons.check, size: 16),
                    label: const Text('Save Slip'),
                  ),
                ),
              ],
            ),
          )
        : ErpResponsiveRow(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: _isSubmitting
                    ? null
                    : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),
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
                    : const Icon(LucideIcons.check, size: 16),
                label: const Text('Save Weighbridge Slip'),
              ),
            ],
          );

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Record weighment',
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
      child: Container(
        width: 600,
        constraints: isMobile ? null : const BoxConstraints(maxHeight: 760),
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
                      borderRadius: BorderRadius.circular(ErpRadii.control),
                    ),
                    child: const Icon(
                      LucideIcons.scale,
                      color: ErpColors.navy,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Record Weighbridge Slip',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: ErpColors.navy,
                              ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Capture official weighbridge scale readings, gross/tare weights, and slips.',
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
              const Divider(height: 24),

              // Error banner
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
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
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Form Body
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Select Deal
                      dealsAsync.when(
                        data: (deals) {
                          final eligibleDeals = deals
                              .where((d) => !d.isDraft && !d.isReversed)
                              .toList();

                          if (widget.preselectedDealId != null) {
                            final match = deals.firstWhere(
                              (d) => d.id == widget.preselectedDealId,
                              orElse: () => deals.first,
                            );
                            return TextFormField(
                              initialValue:
                                  '${match.dealNumber} (Selected Deal)',
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Linked Coal Deal',
                                prefixIcon: Icon(
                                  LucideIcons.handshake,
                                  size: 18,
                                ),
                              ),
                            );
                          }

                          return ErpSelectFormField<DealId>(
                            initialValue: _selectedDealId,
                            label: 'Select Coal Deal',
                            isRequired: true,
                            showFloatingLabel: true,
                            prefixIcon: LucideIcons.handshake,
                            searchable: true,
                            items: eligibleDeals.map((deal) {
                              return ErpSelectItem<DealId>(
                                value: deal.id,
                                label:
                                    '${deal.dealNumber} (${deal.status.displayName})',
                                subtitle: 'Deal #${deal.dealNumber}',
                                icon: LucideIcons.fileText,
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() {
                                _selectedDealId = val;
                              });
                            },
                            validator: (val) => val == null
                                ? 'Please select a coal deal'
                                : null,
                          );
                        },
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (err, _) => Text(
                          'Failed to load deals: $err',
                          style: const TextStyle(color: ErpColors.error),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 2. Weighment Date & Slip Number
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final stack = constraints.maxWidth < 360;
                          if (stack) {
                            return Column(
                              children: [
                                InkWell(
                                  onTap: _selectDate,
                                  borderRadius: BorderRadius.circular(
                                    ErpRadii.control,
                                  ),
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Weighment Date *',
                                      prefixIcon: Icon(
                                        LucideIcons.calendar,
                                        size: 18,
                                      ),
                                    ),
                                    child: Text(
                                      _weighmentDate.formatIso(),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _slipNumberController,
                                  decoration: const InputDecoration(
                                    labelText: 'Weighbridge Slip # (Optional)',
                                    hintText: 'e.g. WB-49210',
                                    prefixIcon: Icon(
                                      LucideIcons.fileText,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: _selectDate,
                                  borderRadius: BorderRadius.circular(
                                    ErpRadii.control,
                                  ),
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Weighment Date *',
                                      prefixIcon: Icon(
                                        LucideIcons.calendar,
                                        size: 18,
                                      ),
                                    ),
                                    child: Text(
                                      _weighmentDate.formatIso(),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _slipNumberController,
                                  decoration: const InputDecoration(
                                    labelText: 'Weighbridge Slip # (Optional)',
                                    hintText: 'e.g. WB-49210',
                                    prefixIcon: Icon(
                                      LucideIcons.fileText,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 14),

                      // 3. Scale Station Name
                      TextFormField(
                        controller: _scaleNameController,
                        decoration: const InputDecoration(
                          labelText:
                              'Weighbridge Scale Name / Location (Optional)',
                          hintText:
                              'e.g. Quetta Central Scale, Chamalang Station #2',
                          prefixIcon: Icon(LucideIcons.mapPin, size: 18),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 4. Weight Mode Toggle
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Measurement Method:',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment<bool>(
                                  value: true,
                                  label: Text(
                                    'Gross & Tare',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  icon: Icon(LucideIcons.scale, size: 14),
                                ),
                                ButtonSegment<bool>(
                                  value: false,
                                  label: Text(
                                    'Direct Net MT',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  icon: Icon(LucideIcons.weight, size: 14),
                                ),
                              ],
                              selected: {_useGrossTare},
                              onSelectionChanged: (set) {
                                setState(() {
                                  _useGrossTare = set.first;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // 5. Weight Entry Inputs
                      if (_useGrossTare) ...[
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final stack = constraints.maxWidth < 360;
                            if (stack) {
                              return Column(
                                children: [
                                  TextFormField(
                                    controller: _grossController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Gross Truck Weight (MT) *',
                                      hintText: 'e.g. 42.500',
                                      suffixText: 'MT',
                                      prefixIcon: Icon(
                                        LucideIcons.truck,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _tareController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Empty Tare Weight (MT) *',
                                      hintText: 'e.g. 14.100',
                                      suffixText: 'MT',
                                      prefixIcon: Icon(
                                        LucideIcons.arrowDown,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _grossController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Gross Truck Weight (MT) *',
                                      hintText: 'e.g. 42.500',
                                      suffixText: 'MT',
                                      prefixIcon: Icon(
                                        LucideIcons.truck,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _tareController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Empty Tare Weight (MT) *',
                                      hintText: 'e.g. 14.100',
                                      suffixText: 'MT',
                                      prefixIcon: Icon(
                                        LucideIcons.arrowDown,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ] else ...[
                        TextFormField(
                          controller: _directNetController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Verified Net Coal Weight (MT) *',
                            hintText: 'e.g. 28.400',
                            suffixText: 'MT',
                            prefixIcon: Icon(LucideIcons.weight, size: 18),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // 6. Live Computed Net & Comparison Banner
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: ErpColors.canvas,
                          borderRadius: BorderRadius.circular(ErpRadii.control),
                          border: Border.all(color: ErpColors.border),
                        ),
                        child: Column(
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              runSpacing: 4,
                              children: [
                                const Text(
                                  'Weighbridge Net Weight:',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: ErpColors.slate,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  computedNet != null
                                      ? '${computedNet.format()} (${computedNet.inKg} kg)'
                                      : '— MT',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: computedNet != null
                                        ? ErpColors.navy
                                        : ErpColors.muted,
                                  ),
                                ),
                              ],
                            ),
                            if (purchaseWeight != null) ...[
                              const Divider(height: 18),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                runSpacing: 4,
                                children: [
                                  const Text(
                                    'Purchase Loading Weight:',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: ErpColors.slate,
                                    ),
                                  ),
                                  Text(
                                    '${purchaseWeight.format()} (${purchaseWeight.inKg} kg)',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: ErpColors.charcoal,
                                    ),
                                  ),
                                ],
                              ),
                              if (varianceKg != null) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  runSpacing: 4,
                                  children: [
                                    const Text(
                                      'Transit Weight Variance:',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: ErpColors.slate,
                                      ),
                                    ),
                                    Text(
                                      varianceKg < 0
                                          ? 'Shortage: ${(varianceKg / 1000.0).toStringAsFixed(3)} MT ($varianceKg kg)'
                                          : (varianceKg == 0
                                                ? 'Exact Match (0 kg)'
                                                : 'Surplus: +${(varianceKg / 1000.0).toStringAsFixed(3)} MT (+$varianceKg kg)'),
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: varianceKg < 0
                                            ? ErpColors.error
                                            : (varianceKg == 0
                                                  ? ErpColors.charcoal
                                                  : ErpColors.success),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (!isMobile) ...[const SizedBox(height: 20), actionButtons],
            ],
          ),
        ),
      ),
    );
  }
}
