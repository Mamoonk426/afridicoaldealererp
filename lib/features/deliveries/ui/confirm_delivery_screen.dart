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
import '../providers/delivery_providers.dart';

/// Workspace page for manually confirming physical destination delivery for a coal deal (CT-062).
///
/// Invariants (PRD-OPS-02 / OP-02 / CT-062 Acceptance):
/// - Records dealer-confirmed delivered quantity and actual delivery date.
/// - Sale finalization confirms delivery from its reviewed delivered weight;
///   this separate screen is for confirming delivery before a sale.
/// - Retains immutable delivery history; append-only outbox operations.
/// - Does not alter financial ledgers or sale pricing without explicit commercial review.
class ConfirmDeliveryScreen extends ConsumerStatefulWidget {
  const ConfirmDeliveryScreen({super.key, required this.dealId});

  final DealId dealId;

  /// Opens the workspace page.
  static Future<void> open(BuildContext context, {required DealId dealId}) {
    return ErpWorkflowScreen.open<void>(
      context,
      routeName: '/deals/${dealId.value}/delivery',
      builder: (ctx) => ConfirmDeliveryScreen(dealId: dealId),
    );
  }

  @override
  ConsumerState<ConfirmDeliveryScreen> createState() =>
      _ConfirmDeliveryScreenState();
}

class _ConfirmDeliveryScreenState extends ConsumerState<ConfirmDeliveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _receiverController = TextEditingController();
  final _locationController = TextEditingController();
  final _slipController = TextEditingController();
  final _notesController = TextEditingController();

  BusinessDate _deliveryDate = BusinessDate.today();
  DeliveryStatus _status = DeliveryStatus.confirmed;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _weightController.dispose();
    _receiverController.dispose();
    _locationController.dispose();
    _slipController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final weightMt = double.tryParse(_weightController.text.trim()) ?? 0.0;
      final draft = DeliveryDraft(
        dealId: widget.dealId,
        deliveredWeight: WeightMt.fromMt(weightMt),
        deliveryDate: _deliveryDate,
        status: _status,
        receiverName: _receiverController.text.trim().isEmpty
            ? null
            : _receiverController.text.trim(),
        destinationLocation: _locationController.text.trim().isEmpty
            ? null
            : _locationController.text.trim(),
        receivingSlipNumber: _slipController.text.trim().isEmpty
            ? null
            : _slipController.text.trim(),
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      await ref.read(deliveryServiceProvider).confirmDelivery(draft: draft);

      if (mounted) {
        Navigator.of(context).pop();
        ErpToast.success(
          context,
          title: 'Delivery Confirmed',
          message: 'Destination delivery confirmed successfully.',
        );
      }
    } on AppFailure catch (e) {
      if (mounted) {
        ErpToast.error(
          context,
          title: 'Confirmation Failed',
          message: e.message,
        );
        setState(() => _errorMessage = e.message);
      }
    } catch (e) {
      if (mounted) {
        ErpToast.error(context, title: 'Error', message: e.toString());
        setState(() => _errorMessage = e.toString());
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(
        _deliveryDate.year,
        _deliveryDate.month,
        _deliveryDate.day,
      ),
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      setState(() {
        _deliveryDate = BusinessDate(picked.year, picked.month, picked.day);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dealAsync = ref.watch(dealAggregateStreamProvider(widget.dealId));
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
                    onPressed: _isSubmitting ? null : _submit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(LucideIcons.check, size: 16),
                    label: const Text('Confirm Delivery'),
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
                onPressed: _isSubmitting ? null : _submit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(LucideIcons.check, size: 16),
                label: const Text('Confirm Delivery'),
              ),
            ],
          );

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Confirm delivery',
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
                      const Icon(
                        LucideIcons.truck,
                        size: 24,
                        color: ErpColors.navy,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Confirm Destination Delivery',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Deal Context Reference Card
                  dealAsync.when(
                    data: (aggregate) {
                      if (aggregate == null) return const SizedBox.shrink();
                      final purchase = aggregate.purchase;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ErpColors.surfaceLow,
                          borderRadius: BorderRadius.circular(ErpRadii.control),
                          border: Border.all(color: ErpColors.border),
                        ),
                        child: LayoutBuilder(
                          builder: (context, refConstraints) {
                            final stack = refConstraints.maxWidth < 380;
                            if (stack) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        'Deal ${aggregate.deal.dealNumber}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: ErpColors.navy.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            ErpRadii.small,
                                          ),
                                        ),
                                        child: const Text(
                                          'Confirmation Req.',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: ErpColors.navy,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    purchase != null
                                        ? 'Loading: ${purchase.purchasedWeight.format()} (${purchase.purchasedWeight.inKg} kg)'
                                        : 'No purchase loading weight',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: ErpColors.slate,
                                    ),
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Deal ${aggregate.deal.dealNumber}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        purchase != null
                                            ? 'Loading Weight: ${purchase.purchasedWeight.format()} (${purchase.purchasedWeight.inKg} kg)'
                                            : 'No purchase loading weight',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: ErpColors.slate,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ErpColors.navy.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      ErpRadii.small,
                                    ),
                                  ),
                                  child: const Text(
                                    'Manual Confirmation',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: ErpColors.navy,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 16),

                  if (_errorMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ErpColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(ErpRadii.control),
                        border: Border.all(color: ErpColors.error),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.alertTriangle,
                            size: 18,
                            color: ErpColors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: ErpColors.error,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Delivered Weight Input
                  TextFormField(
                    controller: _weightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Confirmed Delivered Weight (MT) *',
                      hintText: 'e.g. 39.850',
                      suffixText: 'MT',
                      prefixIcon: Icon(LucideIcons.scale, size: 18),
                    ),
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Delivered weight is required.';
                      }
                      final parsed = double.tryParse(value.trim());
                      if (parsed == null || parsed <= 0) {
                        return 'Enter a valid positive weight in MT.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Live Shortage / Comparison Banner
                  dealAsync.maybeWhen(
                    data: (aggregate) {
                      if (aggregate?.purchase == null) {
                        return const SizedBox.shrink();
                      }
                      final enteredWeight =
                          double.tryParse(_weightController.text.trim()) ?? 0.0;
                      if (enteredWeight <= 0) return const SizedBox.shrink();

                      final loadingMt =
                          aggregate!.purchase!.purchasedWeight.inMt;
                      final varianceMt = enteredWeight - loadingMt;
                      final hasShortage = varianceMt < 0;

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: hasShortage
                              ? ErpColors.amber.withValues(alpha: 0.15)
                              : ErpColors.success.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(ErpRadii.small),
                          border: Border.all(
                            color: hasShortage
                                ? ErpColors.amberDark
                                : ErpColors.success,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              hasShortage
                                  ? LucideIcons.alertCircle
                                  : LucideIcons.checkCircle2,
                              size: 16,
                              color: hasShortage
                                  ? ErpColors.amberDark
                                  : ErpColors.success,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                hasShortage
                                    ? 'Transit Shortage: ${(-varianceMt).toStringAsFixed(3)} MT (${((-varianceMt) * 1000).round()} kg)'
                                    : 'Full Delivery: +${varianceMt.toStringAsFixed(3)} MT surplus',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: hasShortage
                                      ? ErpColors.amberDark
                                      : ErpColors.success,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    orElse: () => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 16),

                  // Delivery Date & Status Row
                  ErpResponsiveRow(
                    breakpoint: 400,
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(ErpRadii.control),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Delivery Date *',
                              prefixIcon: Icon(LucideIcons.calendar, size: 18),
                            ),
                            child: Text(_deliveryDate.formatIso()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ErpSelectFormField<DeliveryStatus>(
                          initialValue: _status,
                          label: 'Delivery Status',
                          showFloatingLabel: true,
                          prefixIcon: LucideIcons.checkSquare,
                          items: DeliveryStatus.values.map((status) {
                            return ErpSelectItem<DeliveryStatus>(
                              value: status,
                              label: status.displayName,
                              icon: LucideIcons.checkSquare,
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _status = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Receiver Name & Destination Location Row
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stack = constraints.maxWidth < 360;
                      if (stack) {
                        return Column(
                          children: [
                            TextFormField(
                              controller: _receiverController,
                              decoration: const InputDecoration(
                                labelText: 'Receiver Name / Gate Signee',
                                hintText: 'e.g. Aslam Khan',
                                prefixIcon: Icon(
                                  LucideIcons.userCheck,
                                  size: 18,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _locationController,
                              decoration: const InputDecoration(
                                labelText: 'Destination / Unloading Point',
                                hintText: 'e.g. Fauji Factory Gate 2',
                                prefixIcon: Icon(LucideIcons.mapPin, size: 18),
                              ),
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _receiverController,
                              decoration: const InputDecoration(
                                labelText: 'Receiver Name / Gate Signee',
                                hintText: 'e.g. Aslam Khan',
                                prefixIcon: Icon(
                                  LucideIcons.userCheck,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _locationController,
                              decoration: const InputDecoration(
                                labelText: 'Destination / Unloading Point',
                                hintText: 'e.g. Fauji Factory Gate 2',
                                prefixIcon: Icon(LucideIcons.mapPin, size: 18),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Receiving Slip Number & Notes
                  TextFormField(
                    controller: _slipController,
                    decoration: const InputDecoration(
                      labelText: 'Receiving Slip # / Customer GRN',
                      hintText: 'e.g. GRN-88210',
                      prefixIcon: Icon(LucideIcons.receipt, size: 18),
                    ),
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Operational Notes (Optional)',
                      hintText: 'Physical condition, moisture, or weighbridge remarks',
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Invariant Disclaimer
                  const Text(
                    'Confirm the actual delivered quantity and arrival date. Sale-price corrections are recorded separately.',
                    style: TextStyle(fontSize: 11, color: ErpColors.muted),
                  ),
                  if (!isMobile) ...[const SizedBox(height: 20), actionButtons],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
