import '../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/widgets/erp_motion.dart';
import '../../../core/types/weight_mt.dart';
import '../../deals/ui/deal_detail_screen.dart';
import '../../deliveries/providers/delivery_providers.dart';
import '../../expenses/ui/pay_freight_screen.dart';
import '../../reports/ui/dispatch_report_screen.dart';
import '../../weighbridge/providers/weighbridge_providers.dart';
import '../../weighbridge/ui/record_weighment_screen.dart';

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

/// Compact, clearly selected tabs matching the dispatch search control.
class _DispatchSegmentSwitcher extends StatelessWidget {
  const _DispatchSegmentSwitcher({
    required this.weighmentCount,
    required this.deliveryCount,
    required this.selected,
    required this.onChanged,
  });

  final int weighmentCount;
  final int deliveryCount;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget segment({
      required int value,
      required String label,
      required IconData icon,
    }) {
      final active = selected == value;
      return Material(
        color: active
            ? ErpColors.amber.withValues(alpha: 0.13)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        child: InkWell(
          key: ValueKey('dispatch_segment_$value'),
          borderRadius: BorderRadius.circular(ErpRadii.small),
          onTap: () => onChanged(value),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ErpRadii.small),
              border: Border.all(
                color: active ? ErpColors.amber : Colors.transparent,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: active ? ErpColors.amberDark : ErpColors.slate,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    color: active ? ErpColors.charcoal : ErpColors.slate,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: ErpColors.surface,
          border: Border.all(color: ErpColors.border),
          borderRadius: BorderRadius.circular(ErpRadii.control),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            segment(
              value: 0,
              label: 'Weighbridge Slips ($weighmentCount)',
              icon: LucideIcons.scale,
            ),
            const SizedBox(width: 4),
            segment(
              value: 1,
              label: 'Destination Deliveries ($deliveryCount)',
              icon: LucideIcons.truck,
            ),
          ],
        ),
      ),
    );
  }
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
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;
    final pagePad = isMobile ? 12.0 : ErpSpacing.page;

    return SingleChildScrollView(
      padding: EdgeInsets.all(pagePad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 960;
              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dispatches & Weighbridge Receipts',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Manage truck dispatches, weighbridge readings, and delivery confirmations.',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    if (constraints.maxWidth < 520)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ElevatedButton.icon(
                            key: const ValueKey('btn_record_weighment_slip'),
                            onPressed: () =>
                                RecordWeighmentScreen.open(context),
                            icon: const Icon(LucideIcons.plus, size: 16),
                            label: const Text('Record Weighment Slip'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            key: const ValueKey('btn_logistics_report'),
                            onPressed: () => DispatchReportScreen.show(context),
                            icon: const Icon(
                              LucideIcons.fileSpreadsheet,
                              size: 16,
                            ),
                            label: const Text('Logistics Report'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            key: const ValueKey('btn_logistics_report'),
                            onPressed: () => DispatchReportScreen.show(context),
                            icon: const Icon(
                              LucideIcons.fileSpreadsheet,
                              size: 16,
                            ),
                            label: const Text('Logistics Report'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(160, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            key: const ValueKey('btn_record_weighment_slip'),
                            onPressed: () =>
                                RecordWeighmentScreen.open(context),
                            icon: const Icon(LucideIcons.plus, size: 16),
                            label: const Text('Record Weighment Slip'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(200, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                );
              }

              return Row(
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
                          'Manage truck dispatches, weighbridge readings, and delivery confirmations.',
                          style: TextStyle(
                            color: ErpColors.muted,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  OutlinedButton.icon(
                    key: const ValueKey('btn_logistics_report'),
                    onPressed: () => DispatchReportScreen.show(context),
                    icon: const Icon(LucideIcons.fileSpreadsheet, size: 16),
                    label: const Text('Logistics Report'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    key: const ValueKey('btn_record_weighment_slip'),
                    onPressed: () => RecordWeighmentScreen.open(context),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: const Text('Record Weighment Slip'),
                  ),
                ],
              );
            },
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
                  ErpMetricGrid(
                    metrics: [
                      ErpMetric(
                        'Weighbridge Slips',
                        '${weighments.length}',
                        LucideIcons.fileText,
                        color: ErpColors.navy,
                        subtitle: 'Verified scale tickets',
                      ),
                      ErpMetric(
                        'Destination Deliveries',
                        '${deliveries.length}',
                        LucideIcons.packageCheck,
                        color: ErpColors.navy,
                        subtitle: 'Dealer confirmed arrivals',
                      ),
                      ErpMetric(
                        'Total Coal',
                        WeightMt.fromKg(totalNetKg + totalDeliveredKg).format(),
                        LucideIcons.weight,
                        color: ErpColors.success,
                        subtitle:
                            '${(totalNetKg + totalDeliveredKg)} kg operational MT',
                      ),
                      ErpMetric(
                        'Transit Shortage',
                        WeightMt.fromKg(totalShortageKg).format(),
                        LucideIcons.trendingDown,
                        color: totalShortageKg > 0
                            ? ErpColors.error
                            : ErpColors.slate,
                        subtitle: totalShortageKg > 0
                            ? 'Dealer-borne shortage'
                            : 'Zero shortage detected',
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Search Bar and Segment Switcher
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 920;
                      final searchCard = Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.search,
                                size: 18,
                                color: ErpColors.muted,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  decoration: const InputDecoration(
                                    hintText: 'Search deal #, slip #, scale, or location...',
                                    border: InputBorder.none,
                                    isDense: true,
                                  ),
                                ),
                              ),
                              if (_searchQuery.isNotEmpty)
                                IconButton(
                                  icon: const Icon(LucideIcons.x, size: 16),
                                  onPressed: () => _searchController.clear(),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                            ],
                          ),
                        ),
                      );

                      final segmentButton = _DispatchSegmentSwitcher(
                        weighmentCount: weighments.length,
                        deliveryCount: deliveries.length,
                        selected: _selectedSegment,
                        onChanged: (segment) {
                          setState(() => _selectedSegment = segment);
                        },
                      );

                      if (isNarrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            searchCard,
                            const SizedBox(height: 12),
                            segmentButton,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(flex: 3, child: searchCard),
                          const SizedBox(width: 16),
                          segmentButton,
                        ],
                      );
                    },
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
                            ErpResponsiveRow(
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
                            ErpResponsiveRow(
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
                                  return _DeliveryListItem(
                                    key: ValueKey(item.id),
                                    item: item,
                                  );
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
                    onPressed: () => RecordWeighmentScreen.open(context),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          final shortageColor = item.hasShortage
              ? ErpColors.error
              : ErpColors.success;
          final shortageBg = item.hasShortage
              ? ErpColors.error.withValues(alpha: 0.1)
              : ErpColors.success.withValues(alpha: 0.1);
          final shortageLabel = item.hasShortage
              ? 'Shortage: -${item.shortage.format()}'
              : 'No Transit Shortage';

          return ExpandableDataCard(
            key: ValueKey('weighment_card_${item.id.value}'),
            leadingIcon: LucideIcons.scale,
            title: item.dealNumber ?? 'Deal Weighment',
            subtitle: item.weighmentDate.formatIso(),
            primaryAmount: 'Net: ${item.netWeight.format()}',
            statusBadge: CardStatusBadge(
              label: shortageLabel,
              color: shortageColor,
              backgroundColor: shortageBg,
            ),
            summaryItems: [
              if (item.slipNumber != null && item.slipNumber!.isNotEmpty)
                CardSummaryItem(label: 'Slip', value: '#${item.slipNumber}'),
              if (item.scaleName != null)
                CardSummaryItem(label: 'Scale', value: item.scaleName!),
            ],
            detailFields: [
              if (item.dealNumber != null)
                CardDetailField(label: 'Deal Number', value: item.dealNumber!),
              CardDetailField(
                label: 'Weighment Date',
                value: item.weighmentDate.formatIso(),
              ),
              if (item.slipNumber != null && item.slipNumber!.isNotEmpty)
                CardDetailField(label: 'Slip #', value: item.slipNumber!),
              if (item.scaleName != null)
                CardDetailField(label: 'Scale Station', value: item.scaleName!),
              CardDetailField(
                label: 'Net Weight',
                value: '${item.netWeight.format()} (${item.netWeight.inKg} kg)',
                isEmphasized: true,
              ),
              if (item.hasGrossAndTare) ...[
                CardDetailField(
                  label: 'Gross Weight',
                  value: item.grossWeight!.format(),
                ),
                CardDetailField(
                  label: 'Tare Weight',
                  value: item.tareWeight!.format(),
                ),
              ],
              CardDetailField(
                label: 'Shortage Status',
                value: shortageLabel,
                valueColor: shortageColor,
              ),
            ],
            actions: [
              OutlinedButton.icon(
                key: ValueKey('view_deal_weighment_${item.id.value}'),
                icon: const Icon(LucideIcons.externalLink, size: 14),
                label: const Text('View Deal Details'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ErpWorkspaceRoute(
                        child: DealDetailScreen(dealId: item.dealId),
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        }

        return InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ErpWorkspaceRoute(
                  child: DealDetailScreen(dealId: item.dealId),
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(ErpRadii.small),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: ErpResponsiveRow(
              children: [
                // Deal Number Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ErpColors.navy.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(ErpRadii.small),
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
                          ErpResponsiveRow(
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
                                borderRadius: BorderRadius.circular(
                                  ErpRadii.small,
                                ),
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
                      ErpResponsiveRow(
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
                          style: TextStyle(
                            fontSize: 11,
                            color: ErpColors.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Shortage Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: item.hasShortage
                        ? ErpColors.error.withValues(alpha: 0.1)
                        : ErpColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(ErpRadii.small),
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
                      color: item.hasShortage
                          ? ErpColors.error
                          : ErpColors.success,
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
      },
    );
  }
}

/// List item displaying destination delivery confirmation details (CT-062).
class _DeliveryListItem extends StatelessWidget {
  const _DeliveryListItem({super.key, required this.item});

  final DeliveryRecord item;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          final shortageColor = item.hasShortage
              ? ErpColors.error
              : ErpColors.success;
          final shortageBg = item.hasShortage
              ? ErpColors.error.withValues(alpha: 0.1)
              : ErpColors.success.withValues(alpha: 0.1);
          final statusLabel = item.hasShortage
              ? 'Shortage: -${item.shortage.format()}'
              : item.status.displayName;

          return ExpandableDataCard(
            key: ValueKey('delivery_card_${item.id.value}'),
            leadingIcon: LucideIcons.truck,
            title: item.dealNumber ?? 'Deal Delivery',
            subtitle: item.deliveryDate.formatIso(),
            primaryAmount: 'Delivered: ${item.deliveredWeight.format()}',
            statusBadge: CardStatusBadge(
              label: statusLabel,
              color: shortageColor,
              backgroundColor: shortageBg,
            ),
            summaryItems: [
              if (item.receivingSlipNumber != null &&
                  item.receivingSlipNumber!.isNotEmpty)
                CardSummaryItem(
                  label: 'GRN',
                  value: '#${item.receivingSlipNumber}',
                ),
              if (item.destinationLocation != null)
                CardSummaryItem(
                  label: 'Destination',
                  value: item.destinationLocation!,
                ),
            ],
            detailFields: [
              if (item.dealNumber != null)
                CardDetailField(label: 'Deal Number', value: item.dealNumber!),
              CardDetailField(
                label: 'Delivery Date',
                value: item.deliveryDate.formatIso(),
              ),
              if (item.receivingSlipNumber != null &&
                  item.receivingSlipNumber!.isNotEmpty)
                CardDetailField(
                  label: 'GRN Slip #',
                  value: item.receivingSlipNumber!,
                ),
              if (item.destinationLocation != null)
                CardDetailField(
                  label: 'Destination Location',
                  value: item.destinationLocation!,
                ),
              if (item.receiverName != null)
                CardDetailField(
                  label: 'Receiver Name',
                  value: item.receiverName!,
                ),
              CardDetailField(
                label: 'Delivered Weight',
                value:
                    '${item.deliveredWeight.format()} (${item.deliveredWeight.inKg} kg)',
                isEmphasized: true,
              ),
              CardDetailField(
                label: 'Delivery Status',
                value: item.status.displayName,
              ),
              if (item.hasShortage)
                CardDetailField(
                  label: 'Transit Shortage',
                  value: '-${item.shortage.format()}',
                  valueColor: ErpColors.error,
                  isEmphasized: true,
                ),
            ],
            actions: [
              FilledButton.icon(
                key: ValueKey('pay_freight_delivery_${item.id.value}'),
                icon: const Icon(LucideIcons.banknote, size: 14),
                label: const Text('Pay Freight'),
                onPressed: () {
                  PayFreightScreen.open(
                    context,
                    dealId: item.dealId,
                    dealNumber: item.dealNumber ?? 'Deal Ref',
                    deliveredWeight: item.deliveredWeight,
                  );
                },
              ),
              OutlinedButton.icon(
                key: ValueKey('view_deal_delivery_${item.id.value}'),
                icon: const Icon(LucideIcons.externalLink, size: 14),
                label: const Text('View Deal Details'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ErpWorkspaceRoute(
                        child: DealDetailScreen(dealId: item.dealId),
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        }

        return InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ErpWorkspaceRoute(
                  child: DealDetailScreen(dealId: item.dealId),
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(ErpRadii.small),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: ErpResponsiveRow(
              children: [
                // Deal Number Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ErpColors.navy.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(ErpRadii.small),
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
                          ErpResponsiveRow(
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
                                borderRadius: BorderRadius.circular(
                                  ErpRadii.small,
                                ),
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
                      ErpResponsiveRow(
                        children: [
                          const Icon(
                            LucideIcons.mapPin,
                            size: 12,
                            color: ErpColors.muted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              item.destinationLocation ??
                                  'Destination unassigned',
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
                        ErpResponsiveRow(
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
                ErpAnimatedStatusBadge(
                  status: item.status,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: item.hasShortage
                          ? ErpColors.error.withValues(alpha: 0.1)
                          : ErpColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(ErpRadii.small),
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
                        color: item.hasShortage
                            ? ErpColors.error
                            : ErpColors.success,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  icon: const Icon(
                    LucideIcons.banknote,
                    size: 16,
                    color: ErpColors.navy,
                  ),
                  tooltip: 'Pay Transport Freight',
                  onPressed: () {
                    PayFreightScreen.open(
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
      },
    );
  }
}
