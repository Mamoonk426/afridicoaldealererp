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
import '../../reports/export/report_export_dialog.dart';
import '../../reports/export/report_export_models.dart';
import '../../reports/ui/dispatch_report_screen.dart';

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
  DateTimeRange? _dateRange;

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

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _dateRange,
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  List<DeliveryRecord> _filterDeliveries(List<DeliveryRecord> deliveries) {
    return deliveries.where((d) {
      if (_dateRange != null) {
        final dt = d.deliveryDate.toDateTime();
        if (dt.isBefore(_dateRange!.start) ||
            dt.isAfter(_dateRange!.end.add(const Duration(days: 1)))) {
          return false;
        }
      }
      if (_searchQuery.isEmpty) return true;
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

  Future<void> _exportDeliveries(List<DeliveryRecord> filtered) {
    final scope = formatDateRangeLabel(_dateRange);
    return showReportExportDialog(
      context: context,
      ref: ref,
      title: 'Destination Deliveries Report',
      dateScopeLabel: scope,
      recordCount: filtered.length,
      suggestedFileName:
          'Dispatches_Deliveries_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      buildDocument: (profile) {
        var totalDeliveredKg = 0;
        var totalShortageKg = 0;
        for (final d in filtered) {
          totalDeliveredKg += d.deliveredWeight.inKg;
          totalShortageKg += d.shortage.inKg;
        }
        return ReportExportDocument(
          metadata: ReportExportMetadata(
            title: 'Destination Deliveries Report',
            subtitle: 'Confirmed destination arrivals & transit shortages',
            ticketCode: 'CT-062',
            profile: profile,
            dateScopeLabel: scope,
          ),
          columns: const [
            ReportTableColumn(header: 'Deal Ref'),
            ReportTableColumn(header: 'Delivery Date'),
            ReportTableColumn(header: 'GRN Slip #'),
            ReportTableColumn(header: 'Destination'),
            ReportTableColumn(header: 'Receiver'),
            ReportTableColumn(
              header: 'Delivered (MT)',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
            ReportTableColumn(
              header: 'Shortage (MT)',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
            ReportTableColumn(header: 'Status'),
          ],
          rows: [
            for (final d in filtered)
              ReportTableRow(
                cells: [
                  ReportCell.text(d.dealNumber ?? '—'),
                  ReportCell.text(d.deliveryDate.formatIso()),
                  ReportCell.text(d.receivingSlipNumber ?? '—'),
                  ReportCell.text(d.destinationLocation ?? '—'),
                  ReportCell.text(d.receiverName ?? '—'),
                  ReportCell.numeric(
                    d.deliveredWeight.inKg / 1000.0,
                    formatted: d.deliveredWeight.format(),
                  ),
                  ReportCell.numeric(
                    d.shortage.inKg / 1000.0,
                    formatted: d.shortage.format(),
                  ),
                  ReportCell.text(d.status.displayName),
                ],
              ),
          ],
          totalsRow: ReportTableRow(
            isTotal: true,
            cells: [
              ReportCell.text('TOTAL (${filtered.length})', isBold: true),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.numeric(
                totalDeliveredKg / 1000.0,
                formatted: WeightMt.fromKg(totalDeliveredKg).format(),
                isBold: true,
              ),
              ReportCell.numeric(
                totalShortageKg / 1000.0,
                formatted: WeightMt.fromKg(totalShortageKg).format(),
                isBold: true,
              ),
              ReportCell.text(''),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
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
                      'Dispatches',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Track destination deliveries and shortage reviews.',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    if (constraints.maxWidth < 520)
                      OutlinedButton.icon(
                        key: const ValueKey('btn_logistics_report'),
                        onPressed: () => DispatchReportScreen.show(context),
                        icon: const Icon(LucideIcons.fileSpreadsheet, size: 16),
                        label: const Text('Logistics Report'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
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
                          'Dispatches',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Track destination deliveries and shortage reviews.',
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
                ],
              );
            },
          ),
          const SizedBox(height: 24),

          deliveriesAsync.when(
            data: (deliveries) {
              if (deliveries.isEmpty) {
                return _buildEmptyState(context);
              }

              final filteredDeliveries = _filterDeliveries(deliveries);

              // Calculate KPI summaries from deliveries only
              int totalDeliveredKg = 0;
              int totalShortageKg = 0;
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
                        'Destination Deliveries',
                        '${deliveries.length}',
                        LucideIcons.packageCheck,
                        color: ErpColors.navy,
                        subtitle: 'Dealer confirmed arrivals',
                      ),
                      ErpMetric(
                        'Delivered Coal',
                        WeightMt.fromKg(totalDeliveredKg).format(),
                        LucideIcons.weight,
                        color: ErpColors.success,
                        subtitle: '$totalDeliveredKg kg delivered MT',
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

                  // Search Bar + Date Range + Export
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 680;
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
                                    hintText: 'Search deliveries by deal #, slip #, location, or receiver...',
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

                      final actionsRow = Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ReportDateRangeControl(
                            dateRange: _dateRange,
                            onPick: _pickDateRange,
                            onReset: () => setState(() => _dateRange = null),
                          ),
                          ReportExportButton(
                            onPressed: () =>
                                _exportDeliveries(filteredDeliveries),
                          ),
                        ],
                      );

                      if (isNarrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            searchCard,
                            const SizedBox(height: 10),
                            actionsRow,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: searchCard),
                          const SizedBox(width: 12),
                          actionsRow,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Deliveries List (CT-062)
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
                              padding: const EdgeInsets.symmetric(vertical: 32),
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
                            LayoutBuilder(
                              builder: (context, constraints) {
                                if (constraints.maxWidth < 600) {
                                  return ListView.separated(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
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
                                  );
                                }
                                return _DeliveriesDataTable(
                                  items: filteredDeliveries,
                                  minWidth: constraints.maxWidth,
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
                    'No destination deliveries recorded yet',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Confirm destination deliveries from Deal Detail to track delivered coal and transit shortages.',
                    style: TextStyle(fontSize: 13, color: ErpColors.muted),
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

class _DeliveriesDataTable extends StatelessWidget {
  const _DeliveriesDataTable({required this.items, required this.minWidth});

  final List<DeliveryRecord> items;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: ErpColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ErpRadii.control),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: minWidth),
            child: DataTable(
              key: const ValueKey('dispatches_deliveries_table'),
              showCheckboxColumn: false,
              headingRowColor: WidgetStateProperty.all(ErpColors.surfaceLow),
              headingRowHeight: 44,
              dataRowMinHeight: 56,
              dataRowMaxHeight: 68,
              horizontalMargin: 16,
              columnSpacing: 20,
              columns: const [
                DataColumn(
                  label: Text(
                    'DEAL REF',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: ErpColors.slate,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'DELIVERY DATE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: ErpColors.slate,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'GRN SLIP #',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: ErpColors.slate,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'DESTINATION & RECEIVER',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: ErpColors.slate,
                    ),
                  ),
                ),
                DataColumn(
                  numeric: true,
                  label: Text(
                    'DELIVERED WEIGHT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: ErpColors.slate,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'STATUS / SHORTAGE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: ErpColors.slate,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'ACTIONS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: ErpColors.slate,
                    ),
                  ),
                ),
              ],
              rows: [for (final item in items) _buildRow(context, item)],
            ),
          ),
        ),
      ),
    );
  }

  DataRow _buildRow(BuildContext context, DeliveryRecord item) {
    final hasGrn =
        item.receivingSlipNumber != null &&
        item.receivingSlipNumber!.isNotEmpty;
    final hasLocation =
        item.destinationLocation != null &&
        item.destinationLocation!.isNotEmpty;
    final hasReceiver =
        item.receiverName != null && item.receiverName!.isNotEmpty;

    return DataRow(
      onSelectChanged: (_) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                ErpWorkspaceRoute(child: DealDetailScreen(dealId: item.dealId)),
          ),
        );
      },
      cells: [
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: ErpColors.navy.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(ErpRadii.small),
              border: Border.all(color: ErpColors.navy.withValues(alpha: 0.2)),
            ),
            child: Text(
              item.dealNumber ?? 'Deal Ref',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: ErpColors.navy,
              ),
            ),
          ),
        ),
        DataCell(
          Text(
            item.deliveryDate.formatIso(),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: ErpColors.charcoal,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        DataCell(
          hasGrn
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: ErpColors.surfaceLow,
                    borderRadius: BorderRadius.circular(ErpRadii.small),
                  ),
                  child: Text(
                    '#${item.receivingSlipNumber}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: ErpColors.charcoal,
                    ),
                  ),
                )
              : const Text('—', style: TextStyle(color: ErpColors.muted)),
        ),
        DataCell(
          hasLocation || hasReceiver
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasLocation)
                      Text(
                        item.destinationLocation!,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: ErpColors.charcoal,
                        ),
                      ),
                    if (hasReceiver)
                      Text(
                        item.receiverName!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: ErpColors.muted,
                        ),
                      ),
                  ],
                )
              : const Text('—', style: TextStyle(color: ErpColors.muted)),
        ),
        DataCell(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                item.deliveredWeight.format(),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ErpColors.navy,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '${item.deliveredWeight.inKg} kg',
                style: const TextStyle(
                  fontSize: 11,
                  color: ErpColors.muted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        DataCell(
          ErpAnimatedStatusBadge(
            status: item.status,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                  color: item.hasShortage ? ErpColors.error : ErpColors.success,
                ),
              ),
            ),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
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
              IconButton(
                icon: const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: ErpColors.slate,
                ),
                tooltip: 'View Deal',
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
          ),
        ),
      ],
    );
  }
}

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
              ? '-${item.shortage.format()}'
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
