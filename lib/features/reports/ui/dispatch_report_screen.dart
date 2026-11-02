import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/shell/erp_workspace_route.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/types/business_date.dart';
import '../../deals/ui/deal_detail_screen.dart';
import '../../deliveries/models/delivery_status.dart';
import '../../settings/providers/settings_providers.dart';
import '../providers/dispatch_report_providers.dart';

/// Screen 38: Dispatch and Delivery Report (/reports/dispatch) (CT-066 / CT-075).
///
/// Invariants (PRD-OPS-02, OP-02, CT-066, CT-075 Acceptance, AGENTS.md):
/// - Pure read-only event report uses event timestamps (not purchase date) for actual logistics.
/// - Pithead loading weight vs weighbridge scale weight vs destination delivered weight distinct.
/// - No confirmed deliveries inferred from sale; unconfirmed events remain in transit.
/// - Generic PDF & CSV exports reflect actual logistics with zero financial side effects.
/// - Unsold coal deal dispatches are tracked without fabricating customer or price.
class DispatchReportScreen extends ConsumerStatefulWidget {
  const DispatchReportScreen({super.key});

  /// Shows the report as a workspace page.
  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ErpWorkspaceRoute(child: const DispatchReportScreen()),
      ),
    );
  }

  @override
  ConsumerState<DispatchReportScreen> createState() =>
      _DispatchReportScreenState();
}

enum _DatePreset { allTime, thisMonth, last30Days, custom }

class _DispatchReportScreenState extends ConsumerState<DispatchReportScreen> {
  _DatePreset _preset = _DatePreset.allTime;
  BusinessDate? _fromDate;
  BusinessDate? _toDate;
  DispatchReportDateField _dateField =
      DispatchReportDateField.effectiveEventDate;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _shortageOnly = false;
  DeliveryStatus? _selectedDeliveryStatus;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applyPreset(_DatePreset preset) {
    final today = BusinessDate.today();
    setState(() {
      _preset = preset;
      switch (preset) {
        case _DatePreset.allTime:
          _fromDate = null;
          _toDate = null;
          break;
        case _DatePreset.thisMonth:
          final lastDay = DateTime(today.year, today.month + 1, 0).day;
          _fromDate = BusinessDate(today.year, today.month, 1);
          _toDate = BusinessDate(today.year, today.month, lastDay);
          break;
        case _DatePreset.last30Days:
          final start = DateTime(
            today.year,
            today.month,
            today.day,
          ).subtract(const Duration(days: 30));
          _fromDate = BusinessDate(start.year, start.month, start.day);
          _toDate = today;
          break;
        case _DatePreset.custom:
          break;
      }
    });
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _fromDate != null && _toDate != null
          ? DateTimeRange(
              start: DateTime(
                _fromDate!.year,
                _fromDate!.month,
                _fromDate!.day,
              ),
              end: DateTime(_toDate!.year, _toDate!.month, _toDate!.day),
            )
          : null,
    );

    if (picked != null) {
      setState(() {
        _preset = _DatePreset.custom;
        _fromDate = BusinessDate(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        _toDate = BusinessDate(
          picked.end.year,
          picked.end.month,
          picked.end.day,
        );
      });
    }
  }

  Future<void> _exportPdf(
    List<DispatchWeighmentReportItem> items,
    DispatchWeighmentReportSummary summary,
  ) async {
    try {
      final service = ref.read(dispatchReportServiceProvider);
      final profile = await ref.read(dealerProfileServiceProvider).getProfile();
      final pdfBytes = await service.generatePdfReport(
        items: items,
        summary: summary,
        profile: profile,
        fromDate: _fromDate,
        toDate: _toDate,
      );

      await Printing.layoutPdf(
        onLayout: (_) async => pdfBytes,
        name:
            'Dispatch_Delivery_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export PDF: $e'),
            backgroundColor: ErpColors.error,
          ),
        );
      }
    }
  }

  void _exportCsv(
    List<DispatchWeighmentReportItem> items,
    DispatchWeighmentReportSummary summary,
  ) {
    final service = ref.read(dispatchReportServiceProvider);
    final csv = service.generateCsvReport(items: items, summary: summary);

    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Exported ${items.length} dispatch logistics records to CSV (copied to clipboard). ',
        ),
        backgroundColor: ErpColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = DispatchReportFilter(
      fromDate: _fromDate,
      toDate: _toDate,
      dateField: _dateField,
      dealNumberQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
      truckOrDriverQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
      shortageOnly: _shortageOnly,
      deliveryStatus: _selectedDeliveryStatus,
    );

    final reportAsync = ref.watch(dispatchReportStreamProvider(filter));

    return Scaffold(
      backgroundColor: ErpColors.canvas,
      appBar: AppBar(
        title: const Text('Dispatch & Delivery Report'),
        backgroundColor: ErpColors.surface,
        elevation: 0,
        actions: [
          reportAsync.maybeWhen(
            data: (data) => ErpResponsiveRow(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(LucideIcons.printer),
                  tooltip: 'Print / Export PDF (Pure Read)',
                  onPressed: () => _exportPdf(data.items, data.summary),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.download),
                  tooltip: 'Export CSV (Pure Read)',
                  onPressed: () => _exportCsv(data.items, data.summary),
                ),
              ],
            ),
            orElse: () => const SizedBox.shrink(),
          ),
          IconButton(
            icon: const Icon(LucideIcons.x),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(ErpSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Guidance banner
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ErpColors.navy.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: ErpColors.navy.withValues(alpha: 0.2),
                ),
              ),
              child: const ErpResponsiveRow(
                children: [
                  Icon(LucideIcons.info, size: 16, color: ErpColors.navy),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This report uses actual dispatch, weighment, and delivery dates. Purchased, weighed, and delivered quantities are shown separately.',
                      style: TextStyle(
                        fontSize: 12,
                        color: ErpColors.navy,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Controls Bar
            _buildControlsBar(),
            const SizedBox(height: 20),

            // Async Report Content
            reportAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Text(
                    'Error loading dispatch report: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
              ),
              data: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // KPI Summary Cards
                  _buildKpiSummary(data.summary),
                  const SizedBox(height: 24),

                  // Results header
                  ErpResponsiveRow(
                    children: [
                      Text(
                        'Dispatch Logistics Records (${data.items.length})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: ErpColors.charcoal,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _preset == _DatePreset.allTime
                            ? 'All-Time Operational Records'
                            : '${_fromDate?.formatIso() ?? ''} — ${_toDate?.formatIso() ?? ''} (${_dateField.label})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: ErpColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Item Cards List
                  if (data.items.isEmpty)
                    _buildEmptyState()
                  else
                    MediaQuery.sizeOf(context).width >= 900
                        ? ErpDataGrid(
                            columns: [
                              'Dispatch date',
                              'Deal ID',
                              'Truck',
                              'Supplier',
                              'Loading weight',
                              'Weighbridge net',
                              'Delivered weight',
                              'Actions',
                            ],
                            numericColumns: {4, 5, 6},
                            rows: [
                              for (final item in data.items)
                                [
                                  Text(item.dispatchDate.formatIso()),
                                  Text(item.dealNumber),
                                  Text(item.truckPlate ?? '—'),
                                  Text(item.supplierName ?? '—'),
                                  Text(item.loadingWeight.format()),
                                  Text(item.netWeight?.format() ?? '—'),
                                  Text(item.deliveredWeight?.format() ?? '—'),
                                  TextButton(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ErpWorkspaceRoute(
                                          child: DealDetailScreen(
                                            dealId: item.dealId,
                                          ),
                                        ),
                                      ),
                                    ),
                                    child: const Text('View Deal'),
                                  ),
                                ],
                            ],
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: data.items.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              return _DispatchReportCard(
                                item: data.items[index],
                              );
                            },
                          ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsBar() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            // Row 1: Presets & Date Field
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('All Time'),
                  selected: _preset == _DatePreset.allTime,
                  onSelected: (_) => _applyPreset(_DatePreset.allTime),
                ),
                ChoiceChip(
                  label: const Text('This Month'),
                  selected: _preset == _DatePreset.thisMonth,
                  onSelected: (_) => _applyPreset(_DatePreset.thisMonth),
                ),
                ChoiceChip(
                  label: const Text('Last 30 Days'),
                  selected: _preset == _DatePreset.last30Days,
                  onSelected: (_) => _applyPreset(_DatePreset.last30Days),
                ),
                ActionChip(
                  avatar: const Icon(LucideIcons.calendar, size: 14),
                  label: Text(
                    _preset == _DatePreset.custom &&
                            _fromDate != null &&
                            _toDate != null
                        ? '${_fromDate!.formatIso()} - ${_toDate!.formatIso()}'
                        : 'Custom Range',
                  ),
                  onPressed: _pickCustomDateRange,
                ),
                const SizedBox(width: 8),
                // Date field selector
                SizedBox(
                  width: 230,
                  child: DropdownButton<DispatchReportDateField>(
                    isExpanded: true,
                    value: _dateField,
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: ErpColors.navy,
                      fontWeight: FontWeight.w600,
                    ),
                    items: DispatchReportDateField.values.map((f) {
                      return DropdownMenuItem(value: f, child: Text(f.label));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _dateField = val);
                      }
                    },
                  ),
                ),
              ],
            ),
            const Divider(height: 20),

            // Row 2: Search & Status Filters
            ErpResponsiveRow(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by Deal #, Truck Plate, Driver, Scale Slip, or GRN #...',
                      prefixIcon: const Icon(LucideIcons.search, size: 16),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(LucideIcons.x, size: 16),
                              onPressed: () => _searchController.clear(),
                            )
                          : null,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: ErpColors.border),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FilterChip(
                  avatar: const Icon(
                    LucideIcons.triangleAlert,
                    size: 14,
                    color: ErpColors.error,
                  ),
                  label: const Text('Shortage Only'),
                  selected: _shortageOnly,
                  onSelected: (val) => setState(() => _shortageOnly = val),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiSummary(DispatchWeighmentReportSummary summary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _KpiCard(
              title: 'TOTAL DISPATCHES',
              value: '${summary.totalDispatches}',
              subtitle:
                  '${summary.deliveredCount} Delivered • ${summary.inTransitCount} In Transit',
              icon: LucideIcons.truck,
              width: isWide
                  ? (constraints.maxWidth - 48) / 4
                  : (constraints.maxWidth - 12) / 2,
            ),
            _KpiCard(
              title: 'LOADING WEIGHT',
              value: summary.totalLoadingWeight.format(),
              subtitle: '${summary.totalLoadingWeight.inKg} kg initial load',
              icon: LucideIcons.package,
              width: isWide
                  ? (constraints.maxWidth - 48) / 4
                  : (constraints.maxWidth - 12) / 2,
            ),
            _KpiCard(
              title: 'DELIVERED WEIGHT',
              value: summary.totalDeliveredWeight.format(),
              subtitle: 'Destination verified MT',
              icon: LucideIcons.checkCheck,
              width: isWide
                  ? (constraints.maxWidth - 48) / 4
                  : (constraints.maxWidth - 12) / 2,
            ),
            _KpiCard(
              title: 'TRANSIT SHORTAGE',
              value: '-${summary.totalTransitShortage.format()}',
              subtitle:
                  '${summary.averageShortagePercentage.toStringAsFixed(2)}% transit variance (${summary.shortageCount} lots)',
              icon: LucideIcons.trendingDown,
              isAlert: summary.totalTransitShortage.inKg > 0,
              width: isWide
                  ? (constraints.maxWidth - 48) / 4
                  : (constraints.maxWidth - 12) / 2,
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(
              LucideIcons.truck,
              size: 48,
              color: ErpColors.muted.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            const Text(
              'No dispatch records match the selected operational filters.',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: ErpColors.slate,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Try adjusting the date range, clearing search terms, or resetting filters.',
              style: TextStyle(fontSize: 13, color: ErpColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.width,
    this.isAlert = false,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final double width;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isAlert
            ? ErpColors.error.withValues(alpha: 0.05)
            : ErpColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isAlert
              ? ErpColors.error.withValues(alpha: 0.3)
              : ErpColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            children: [
              Icon(
                icon,
                size: 16,
                color: isAlert ? ErpColors.error : ErpColors.navy,
              ),
              const Spacer(),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.muted,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isAlert ? ErpColors.error : ErpColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11, color: ErpColors.muted),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _DispatchReportCard extends StatelessWidget {
  const _DispatchReportCard({required this.item});

  final DispatchWeighmentReportItem item;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return ExpandableDataCard(
            key: ValueKey('dispatch_report_card_${item.dealId.value}'),
            leadingIcon: LucideIcons.truck,
            title: item.dealNumber,
            subtitle: item.effectiveEventDate.formatIso(),
            primaryAmount: item.loadingWeight.format(),
            statusBadge: CardStatusBadge(
              label: item.dealStatus.toUpperCase(),
              color: item.dealStatus == 'completed'
                  ? ErpColors.success
                  : ErpColors.navy,
              backgroundColor: item.dealStatus == 'completed'
                  ? ErpColors.success.withValues(alpha: 0.1)
                  : ErpColors.navy.withValues(alpha: 0.1),
            ),
            summaryItems: [
              CardSummaryItem(
                label: 'Truck',
                value: item.truckPlate ?? 'Unassigned',
              ),
              CardSummaryItem(
                label: 'Driver',
                value: item.driverName ?? 'Unassigned',
              ),
              if (item.hasDelivery)
                CardSummaryItem(
                  label: 'Delivered',
                  value: item.deliveredWeight!.format(),
                )
              else
                const CardSummaryItem(label: 'Delivery', value: 'In Transit'),
            ],
            detailFields: [
              CardDetailField(label: 'Deal Number', value: item.dealNumber),
              CardDetailField(
                label: 'Operational Event Date',
                value: item.effectiveEventDate.formatIso(),
              ),
              CardDetailField(
                label: 'Deal Status',
                value: item.dealStatus.toUpperCase(),
              ),
              CardDetailField(
                label: 'Truck Plate',
                value: item.truckPlate ?? 'Unassigned Truck',
              ),
              CardDetailField(
                label: 'Driver',
                value: item.driverName ?? 'Unassigned',
              ),
              CardDetailField(
                label: 'Loading Weight',
                value: item.loadingWeight.format(),
              ),
              CardDetailField(
                label: 'Mine / Origin',
                value: item.originLocation ?? 'N/A',
              ),
              if (item.hasWeighment) ...[
                CardDetailField(
                  label: 'Scale Net Weight',
                  value: item.netWeight!.format(),
                ),
                CardDetailField(
                  label: 'Weighbridge Scale',
                  value: item.scaleName ?? 'Standard Scale',
                ),
                CardDetailField(
                  label: 'Scale Slip Info',
                  value:
                      'Slip #${item.slipNumber ?? 'N/A'} • ${item.weighmentDate?.formatIso() ?? ''}',
                ),
              ] else
                const CardDetailField(
                  label: 'Scale Weighment',
                  value: 'Pending Scale Slip',
                ),
              if (item.hasDelivery) ...[
                CardDetailField(
                  label: 'Delivered Weight',
                  value: item.deliveredWeight!.format(),
                ),
                CardDetailField(
                  label: 'Destination',
                  value: item.destinationLocation ?? 'Destination unassigned',
                ),
                CardDetailField(
                  label: 'Receiving GRN Info',
                  value:
                      'GRN #${item.receivingSlipNumber ?? 'N/A'} • ${item.deliveryDate?.formatIso() ?? ''}',
                ),
              ] else
                const CardDetailField(
                  label: 'Delivery Status',
                  value: 'In Transit (Pending)',
                  valueColor: ErpColors.warning,
                ),
              if (item.hasTransitShortage)
                CardDetailField(
                  label: 'Transit Shortage',
                  value:
                      '-${item.transitShortage!.format()} (${item.shortagePercentage.toStringAsFixed(1)}%)',
                  valueColor: ErpColors.error,
                )
              else if (item.hasDelivery)
                const CardDetailField(
                  label: 'Transit Shortage',
                  value: 'Zero Transit Shortage',
                  valueColor: ErpColors.success,
                )
              else
                const CardDetailField(
                  label: 'Transit Shortage',
                  value: 'Shortage Pending',
                ),
              CardDetailField(
                label: 'Freight Paid',
                value: item.totalFreightPaid.format(),
              ),
              if (item.biltyNumbers.isNotEmpty)
                CardDetailField(
                  label: 'Bilty Numbers',
                  value: item.biltyNumbers.join(', '),
                ),
            ],
            actions: [
              OutlinedButton.icon(
                key: ValueKey('view_dispatch_deal_${item.dealId.value}'),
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

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: ErpColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Deal ID, Status Badge, Event Date
                ErpResponsiveRow(
                  children: [
                    InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ErpWorkspaceRoute(
                              child: DealDetailScreen(dealId: item.dealId),
                            ),
                          ),
                        );
                      },
                      child: ErpResponsiveRow(
                        children: [
                          Text(
                            item.dealNumber,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: ErpColors.navy,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            LucideIcons.externalLink,
                            size: 12,
                            color: ErpColors.navy,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: item.dealStatus == 'completed'
                            ? ErpColors.success.withValues(alpha: 0.1)
                            : ErpColors.navy.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.dealStatus.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: item.dealStatus == 'completed'
                              ? ErpColors.success
                              : ErpColors.navy,
                        ),
                      ),
                    ),
                    const Spacer(),
                    ErpResponsiveRow(
                      children: [
                        const Icon(
                          LucideIcons.calendar,
                          size: 13,
                          color: ErpColors.muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Operational Event: ${item.effectiveEventDate.formatIso()}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.slate,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 18),

                // 4-Column operational details
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 800;
                    return Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        // Col 1: Dispatch & Truck Details
                        SizedBox(
                          width: isWide
                              ? (constraints.maxWidth - 48) / 4
                              : (constraints.maxWidth - 16) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'DISPATCH & TRUCK',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.truckPlate ?? 'Unassigned Truck',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              Text(
                                'Driver: ${item.driverName ?? 'Unassigned'}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: ErpColors.slate,
                                ),
                              ),
                              Text(
                                'Loading MT: ${item.loadingWeight.format()}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.navy,
                                ),
                              ),
                              Text(
                                'Mine: ${item.originLocation ?? 'N/A'}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: ErpColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Col 2: Scale Weighment Reading (CT-061)
                        SizedBox(
                          width: isWide
                              ? (constraints.maxWidth - 48) / 4
                              : (constraints.maxWidth - 16) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'WEIGHBRIDGE SLIP',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (item.hasWeighment) ...[
                                Text(
                                  'Net: ${item.netWeight!.format()}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: ErpColors.charcoal,
                                  ),
                                ),
                                Text(
                                  'Scale: ${item.scaleName ?? 'Standard Scale'}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.slate,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'Slip #${item.slipNumber ?? 'N/A'} • ${item.weighmentDate?.formatIso() ?? ''}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ErpColors.border.withValues(
                                      alpha: 0.5,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Pending Scale Slip',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: ErpColors.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // Col 3: Delivery Confirmation (CT-062)
                        SizedBox(
                          width: isWide
                              ? (constraints.maxWidth - 48) / 4
                              : (constraints.maxWidth - 16) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'DESTINATION DELIVERY',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (item.hasDelivery) ...[
                                Text(
                                  'Delivered: ${item.deliveredWeight!.format()}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: ErpColors.navy,
                                  ),
                                ),
                                Text(
                                  item.destinationLocation ??
                                      'Destination unassigned',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.slate,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'GRN #${item.receivingSlipNumber ?? 'N/A'} • ${item.deliveryDate?.formatIso() ?? ''}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ErpColors.warning.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'In Transit (Pending)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: ErpColors.warning,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // Col 4: Shortage & Freight Costs (CT-065)
                        SizedBox(
                          width: isWide
                              ? (constraints.maxWidth - 48) / 4
                              : (constraints.maxWidth - 16) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'SHORTAGE & FREIGHT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (item.hasTransitShortage) ...[
                                Text(
                                  'Shortage: -${item.transitShortage!.format()} (${item.shortagePercentage.toStringAsFixed(1)}%)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: ErpColors.error,
                                  ),
                                ),
                              ] else if (item.hasDelivery) ...[
                                const Text(
                                  'Zero Transit Shortage',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: ErpColors.success,
                                  ),
                                ),
                              ] else ...[
                                const Text(
                                  'Shortage Pending',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: ErpColors.muted,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 2),
                              Text(
                                'Freight: ${item.totalFreightPaid.format()}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              if (item.biltyNumbers.isNotEmpty)
                                Text(
                                  'Bilty: ${item.biltyNumbers.join(", ")}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ErpColors.muted,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
