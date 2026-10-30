import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/types/weight_mt.dart';
import '../../deals/ui/deal_detail_screen.dart';
import '../../deliveries/providers/delivery_providers.dart';
import '../../deliveries/ui/confirm_delivery_dialog.dart';
import '../../expenses/ui/pay_freight_dialog.dart';
import '../../reports/ui/dispatch_report_screen.dart';
import '../../weighbridge/providers/weighbridge_providers.dart';
import '../../weighbridge/ui/record_weighment_dialog.dart';

/// Screen displaying all physical truck dispatches, verified weighbridge slips (CT-060 / CT-061),
/// and destination delivery confirmations (CT-062).
///
/// Invariants:
/// - Pure operational read: does not manufacture fake financial transactions.
/// - Clearly distinguishes Loading weight from verified Net weighbridge readings.
/// - Destination delivery confirmation is an explicit manual operational event (PRD-OPS-02).
/// - Shows transit shortages without automatically adjusting party balances without review (OP-04).
class DispatchesScreen extends ConsumerStatefulWidget {
  const DispatchesScreen({super.key});

  @override
  ConsumerState<DispatchesScreen> createState() => _DispatchesScreenState();
}

class _DispatchesScreenState extends ConsumerState<DispatchesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int _selectedSegment = 0; // 0: Weighbridge Slips, 1: Destination Deliveries

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<WeighmentRecord> _filterWeighments(List<WeighmentRecord> weighments) {
    if (_searchQuery.isEmpty) return weighments;
    return weighments.where((w) {
      final dealMatch =
          w.dealNumber?.toLowerCase().contains(_searchQuery) ?? false;
      final slipMatch =
          w.slipNumber?.toLowerCase().contains(_searchQuery) ?? false;
      final scaleMatch =
          w.scaleName?.toLowerCase().contains(_searchQuery) ?? false;
      return dealMatch || slipMatch || scaleMatch;
    }).toList();
  }

  List<DeliveryRecord> _filterDeliveries(List<DeliveryRecord> deliveries) {
    if (_searchQuery.isEmpty) return deliveries;
    return deliveries.where((d) {
      final dealMatch =
          d.dealNumber?.toLowerCase().contains(_searchQuery) ?? false;
      final slipMatch =
          d.receivingSlipNumber?.toLowerCase().contains(_searchQuery) ?? false;
      final locMatch =
          d.destinationLocation?.toLowerCase().contains(_searchQuery) ?? false;
      final recvMatch =
          d.receiverName?.toLowerCase().contains(_searchQuery) ?? false;
      return dealMatch || slipMatch || locMatch || recvMatch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final weighmentsAsync = ref.watch(allWeighmentsProvider);
    final deliveriesAsync = ref.watch(allDeliveriesStreamProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dispatches & Weighbridge Receipts',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Track truck dispatches, loaded MT weights, verified weighbridge slips (CT-061), and destination delivery confirmations (CT-062).',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              OutlinedButton.icon(
                onPressed: () => DispatchReportScreen.show(context),
                icon: const Icon(LucideIcons.fileSpreadsheet, size: 16),
                label: const Text('Logistics Report (CT-066)'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => RecordWeighmentDialog.show(context),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Record Weighment Slip'),
              ),
            ],
          ),
          const SizedBox(height: 24),

          weighmentsAsync.when(
            data: (weighments) {
              final deliveries = deliveriesAsync.valueOrNull ?? const [];

              if (weighments.isEmpty && deliveries.isEmpty) {
                return _buildEmptyState(context);
              }

              final filteredWeighments = _filterWeighments(weighments);
              final filteredDeliveries = _filterDeliveries(deliveries);

              // Calculate KPI summaries
              int totalNetKg = 0;
              int totalShortageKg = 0;
              for (final w in weighments) {
                totalNetKg += w.netWeight.inKg;
                totalShortageKg += w.shortage.inKg;
              }
              int totalDeliveredKg = 0;
              for (final d in deliveries) {
                totalDeliveredKg += d.deliveredWeight.inKg;
                totalShortageKg += d.shortage.inKg;
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // KPI Cards
                  Row(
                    children: [
                      Expanded(
                        child: _KpiCard(
                          label: 'Weighbridge Slips',
                          value: '${weighments.length}',
                          subtitle: 'Verified scale tickets (CT-061)',
                          icon: LucideIcons.fileText,
                          iconColor: ErpColors.navy,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _KpiCard(
                          label: 'Destination Deliveries',
                          value: '${deliveries.length}',
                          subtitle: 'Dealer confirmed arrivals (CT-062)',
                          icon: LucideIcons.packageCheck,
                          iconColor: ErpColors.navy,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _KpiCard(
                          label: 'Total Verified / Delivered Coal',
                          value: WeightMt.fromKg(totalNetKg + totalDeliveredKg)
                              .format(),
                          subtitle:
                              '${(totalNetKg + totalDeliveredKg)} kg operational MT',
                          icon: LucideIcons.weight,
                          iconColor: ErpColors.success,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _KpiCard(
                          label: 'Total Transit Shortage',
                          value: WeightMt.fromKg(totalShortageKg).format(),
                          subtitle: totalShortageKg > 0
                              ? 'Dealer-borne operational loss'
                              : 'Zero shortage detected',
                          icon: LucideIcons.trendingDown,
                          iconColor: totalShortageKg > 0
                              ? ErpColors.error
                              : ErpColors.slate,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Search Bar and Segment Switcher
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  LucideIcons.search,
                                  size: 18,
                                  color: ErpColors.muted,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _searchController,
                                    decoration: const InputDecoration(
                                      hintText: 'Search by deal #, slip #, scale, or destination location...',
                                      border: InputBorder.none,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                if (_searchQuery.isNotEmpty)
                                  IconButton(
                                    icon: const Icon(LucideIcons.x, size: 16),
                                    onPressed: () => _searchController.clear(),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      SegmentedButton<int>(
                        segments: [
                          ButtonSegment<int>(
                            value: 0,
                            label: Text(
                              'Weighbridge Slips (${weighments.length})',
                            ),
                            icon: const Icon(LucideIcons.scale, size: 16),
                          ),
                          ButtonSegment<int>(
                            value: 1,
                            label: Text(
                              'Destination Deliveries (${deliveries.length})',
                            ),
                            icon: const Icon(LucideIcons.truck, size: 16),
                          ),
                        ],
                        selected: {_selectedSegment},
                        onSelectionChanged: (newSelection) {
                          setState(() {
                            _selectedSegment = newSelection.first;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Tab 0: Weighments List
                  if (_selectedSegment == 0)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Recorded Weighbridge Slips (${filteredWeighments.length})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  'Filtered from ${weighments.length} total',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (filteredWeighments.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 32,
                                ),
                                alignment: Alignment.center,
                                child: const Text(
                                  'No weighbridge slips match your search criteria.',
                                  style: TextStyle(
                                    color: ErpColors.muted,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            else
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filteredWeighments.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 24),
                                itemBuilder: (context, index) {
                                  final item = filteredWeighments[index];
                                  return _WeighmentListItem(item: item);
                                },
                              ),
                          ],
                        ),
                      ),
                    ),

                  // Tab 1: Deliveries List (CT-062)
                  if (_selectedSegment == 1)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Destination Delivery Confirmations (${filteredDeliveries.length})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  'Filtered from ${deliveries.length} total',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (filteredDeliveries.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 32,
                                ),
                                alignment: Alignment.center,
                                child: const Column(
                                  children: [
                                    Icon(
                                      LucideIcons.packageOpen,
                                      size: 32,
                                      color: ErpColors.muted,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      'No destination deliveries confirmed yet.',
                                      style: TextStyle(
                                        color: ErpColors.charcoal,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Deliveries can be confirmed from the Operations tab of any active deal.',
                                      style: TextStyle(
                                        color: ErpColors.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filteredDeliveries.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 24),
                                itemBuilder: (context, index) {
                                  final item = filteredDeliveries[index];
                                  return _DeliveryListItem(item: item);
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Error loading dispatches: $err',
                  style: const TextStyle(color: ErpColors.error),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 48),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ErpColors.canvas,
                borderRadius: BorderRadius.circular(ErpRadii.control),
                border: Border.all(color: ErpColors.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    LucideIcons.truck,
                    size: 44,
                    color: ErpColors.muted,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'No weighbridge slips or deliveries recorded yet',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Capture gross & tare weights, official scale slips, and confirmed destination deliveries.',
                    style: TextStyle(fontSize: 13, color: ErpColors.muted),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () => RecordWeighmentDialog.show(context),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: const Text('Record First Weighment Slip'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeighmentListItem extends StatelessWidget {
  const _WeighmentListItem({required this.item});

  final WeighmentRecord item;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DealDetailScreen(dealId: item.dealId),
          ),
        );
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            // Deal Number Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: ErpColors.navy.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: ErpColors.navy.withValues(alpha: 0.2),
                ),
              ),
              child: Text(
                item.dealNumber ?? 'Deal Ref',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ErpColors.navy,
                ),
              ),
            ),
            const SizedBox(width: 16),

            // Date & Scale details
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.calendar,
                            size: 13,
                            color: ErpColors.slate,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.weighmentDate.formatIso(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      if (item.slipNumber != null &&
                          item.slipNumber!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: ErpColors.border.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Slip #${item.slipNumber}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.mapPin,
                        size: 12,
                        color: ErpColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        item.scaleName ?? 'Unspecified Scale Station',
                        style: const TextStyle(
                          fontSize: 12,
                          color: ErpColors.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Weights breakdown (Gross/Tare/Net)
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Net: ${item.netWeight.format()} (${item.netWeight.inKg} kg)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: ErpColors.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (item.hasGrossAndTare) ...[
                    Text(
                      'Gross: ${item.grossWeight!.format()} | Tare: ${item.tareWeight!.format()}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: ErpColors.slate,
                      ),
                    ),
                  ] else ...[
                    const Text(
                      'Direct net measurement',
                      style: TextStyle(fontSize: 11, color: ErpColors.muted),
                    ),
                  ],
                ],
              ),
            ),

            // Shortage Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: item.hasShortage
                    ? ErpColors.error.withValues(alpha: 0.1)
                    : ErpColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: item.hasShortage
                      ? ErpColors.error.withValues(alpha: 0.3)
                      : ErpColors.success.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                item.hasShortage
                    ? 'Shortage: -${item.shortage.format()}'
                    : 'No Transit Shortage',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: item.hasShortage ? ErpColors.error : ErpColors.success,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: ErpColors.slate,
            ),
          ],
        ),
      ),
    );
  }
}

/// List item displaying destination delivery confirmation details (CT-062).
class _DeliveryListItem extends StatelessWidget {
  const _DeliveryListItem({required this.item});

  final DeliveryRecord item;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DealDetailScreen(dealId: item.dealId),
          ),
        );
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            // Deal Number Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: ErpColors.navy.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: ErpColors.navy.withValues(alpha: 0.2),
                ),
              ),
              child: Text(
                item.dealNumber ?? 'Deal Ref',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ErpColors.navy,
                ),
              ),
            ),
            const SizedBox(width: 16),

            // Date & Destination details
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.calendar,
                            size: 13,
                            color: ErpColors.slate,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.deliveryDate.formatIso(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      if (item.receivingSlipNumber != null &&
                          item.receivingSlipNumber!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: ErpColors.border.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'GRN #${item.receivingSlipNumber}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.mapPin,
                        size: 12,
                        color: ErpColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          item.destinationLocation ?? 'Destination unassigned',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (item.receiverName != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.userCheck,
                          size: 12,
                          color: ErpColors.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Receiver: ${item.receiverName}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: ErpColors.slate,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Delivered Weights breakdown
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Delivered: ${item.deliveredWeight.format()} (${item.deliveredWeight.inKg} kg)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: ErpColors.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Destination confirmation',
                    style: TextStyle(fontSize: 11, color: ErpColors.muted),
                  ),
                ],
              ),
            ),

            // Shortage / Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: item.hasShortage
                    ? ErpColors.error.withValues(alpha: 0.1)
                    : ErpColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: item.hasShortage
                      ? ErpColors.error.withValues(alpha: 0.3)
                      : ErpColors.success.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                item.hasShortage
                    ? 'Shortage: -${item.shortage.format()}'
                    : item.status.displayName,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: item.hasShortage ? ErpColors.error : ErpColors.success,
                ),
              ),
            ),
            const SizedBox(width: 12),
            IconButton(
              icon: const Icon(
                LucideIcons.pencil,
                size: 15,
                color: ErpColors.navy,
              ),
              tooltip: 'Edit Delivery Confirmation',
              onPressed: () {
                ConfirmDeliveryDialog.show(context, dealId: item.dealId);
              },
            ),
            IconButton(
              icon: const Icon(
                LucideIcons.banknote,
                size: 16,
                color: ErpColors.navy,
              ),
              tooltip: 'Pay Transport Freight (CT-065)',
              onPressed: () {
                PayFreightDialog.show(
                  context,
                  dealId: item.dealId,
                  dealNumber: item.dealNumber ?? 'Deal Ref',
                  deliveredWeight: item.deliveredWeight,
                );
              },
            ),
            const SizedBox(width: 4),
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: ErpColors.slate,
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ErpColors.slate,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(icon, size: 18, color: iconColor),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: ErpColors.navy,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: ErpColors.slate),
            ),
          ],
        ),
      ),
    );
  }
}
