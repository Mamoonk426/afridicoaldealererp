import '../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/navigation_provider.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../reports/export/report_export_dialog.dart';
import '../../reports/export/report_export_models.dart';
import '../providers/deal_providers.dart';
import '../../sales/ui/finalize_sale_screen.dart';
import '../../settings/ui/financial_reversal_screen.dart';

/// Screen listing committed purchases awaiting finalized customer sale (CT-035).
///
/// Invariants:
/// - Unsold coal remains virtual inventory; COGS is recognized only when sale is finalized.
/// - Strictly NO estimated sale, customer, or profit fabricated before finalization.
/// - Every pending deal links directly to the sale completion workflow.
class PendingSalesScreen extends ConsumerStatefulWidget {
  const PendingSalesScreen({super.key, this.onFinalizeSale});

  /// Optional callback invoked when the user initiates finalizing a sale for a deal.
  final void Function(Deal deal)? onFinalizeSale;

  @override
  ConsumerState<PendingSalesScreen> createState() => _PendingSalesScreenState();
}

class _PendingSalesScreenState extends ConsumerState<PendingSalesScreen> {
  final _searchController = TextEditingController();
  DateTimeRange? _dateRange;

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

  List<Deal> _applyPendingFilters(List<Deal> deals) {
    var filtered = deals;
    if (_searchController.text.trim().isNotEmpty) {
      final q = _searchController.text.trim().toLowerCase();
      filtered = filtered.where((d) {
        final matchNum = d.dealNumber.toLowerCase().contains(q);
        final matchSup = d.supplierName?.toLowerCase().contains(q) ?? false;
        final matchTruck = d.truckPlate?.toLowerCase().contains(q) ?? false;
        final matchDriver = d.driverName?.toLowerCase().contains(q) ?? false;
        final matchMine = d.mineName?.toLowerCase().contains(q) ?? false;
        return matchNum || matchSup || matchTruck || matchDriver || matchMine;
      }).toList();
    }
    if (_dateRange != null) {
      filtered = filtered.where((d) {
        if (d.purchaseDate == null) return false;
        final dt = d.purchaseDate!.toDateTime();
        return !dt.isBefore(_dateRange!.start) &&
            !dt.isAfter(_dateRange!.end.add(const Duration(days: 1)));
      }).toList();
    }
    return filtered;
  }

  Future<void> _exportPendingSales(List<Deal> deals) {
    final filtered = _applyPendingFilters(deals);
    final scope = formatDateRangeLabel(_dateRange);
    return showReportExportDialog(
      context: context,
      ref: ref,
      title: 'Pending Sales Queue',
      dateScopeLabel: scope,
      recordCount: filtered.length,
      suggestedFileName:
          'Pending_Sales_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      buildDocument: (profile) {
        var totalWeightKg = 0;
        var totalCostPaisa = 0;
        for (final d in filtered) {
          totalWeightKg += d.purchasedWeight?.inKg ?? 0;
          totalCostPaisa += d.purchaseTotal?.paisa ?? 0;
        }
        return ReportExportDocument(
          metadata: ReportExportMetadata(
            title: 'Pending Sales Queue',
            subtitle: 'Virtual inventory awaiting customer sale',
            ticketCode: 'CT-035',
            profile: profile,
            dateScopeLabel: scope,
          ),
          columns: const [
            ReportTableColumn(header: 'Deal Ref'),
            ReportTableColumn(header: 'Purchase Date'),
            ReportTableColumn(header: 'Supplier'),
            ReportTableColumn(header: 'Truck'),
            ReportTableColumn(header: 'Driver'),
            ReportTableColumn(header: 'Mine'),
            ReportTableColumn(
              header: 'Weight (MT)',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
            ReportTableColumn(
              header: 'Purchase Cost',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
          ],
          rows: [
            for (final d in filtered)
              ReportTableRow(
                cells: [
                  ReportCell.text(d.dealNumber),
                  ReportCell.text(d.purchaseDate?.formatIso() ?? '—'),
                  ReportCell.text(d.supplierName ?? '—'),
                  ReportCell.text(d.truckPlate ?? '—'),
                  ReportCell.text(d.driverName ?? '—'),
                  ReportCell.text(d.mineName ?? '—'),
                  ReportCell.numeric(
                    (d.purchasedWeight?.inKg ?? 0) / 1000.0,
                    formatted: d.purchasedWeight?.format() ?? '—',
                  ),
                  ReportCell.numeric(
                    (d.purchaseTotal?.paisa ?? 0) / 100.0,
                    formatted: d.purchaseTotal?.formatPkr() ?? '—',
                  ),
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
              ReportCell.text(''),
              ReportCell.numeric(
                totalWeightKg / 1000.0,
                formatted: WeightMt.fromKg(totalWeightKg).format(),
                isBold: true,
              ),
              ReportCell.numeric(
                totalCostPaisa / 100.0,
                formatted: PkrAmount.fromPaisa(totalCostPaisa).formatPkr(),
                isBold: true,
              ),
            ],
          ),
        );
      },
    );
  }

  void _handleFinalizeSale(Deal deal) {
    if (widget.onFinalizeSale != null) {
      widget.onFinalizeSale!(deal);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ErpWorkspaceRoute(child: FinalizeSaleScreen(dealId: deal.id)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingDealsAsync = ref.watch(pendingSalesStreamProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;
    final pagePad = isMobile ? 12.0 : ErpSpacing.page;
    final cardPad = isMobile ? 12.0 : 20.0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(pagePad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header section
          ErpResponsiveRow(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pending Sales Queue',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Manage purchases awaiting sale completion.',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 16 : 24),

          // KPI Summary Cards (Real recorded virtual stock, zero fabricated profit)
          pendingDealsAsync.when(
            data: (deals) {
              var totalWeightKg = 0;
              var totalCostPaisa = 0;
              for (final d in deals) {
                totalWeightKg += d.purchasedWeight?.inKg ?? 0;
                totalCostPaisa += d.purchaseTotal?.paisa ?? 0;
              }
              final totalWeight = WeightMt.fromKg(totalWeightKg);
              final totalCost = PkrAmount.fromPaisa(totalCostPaisa);

              return ErpMetricGrid(
                metrics: [
                  ErpMetric(
                    'Pending Deals',
                    '${deals.length}',
                    LucideIcons.hourglass,
                    color: ErpColors.amber,
                    subtitle: 'Awaiting sale finalization',
                  ),
                  ErpMetric(
                    'Virtual Stock',
                    totalWeight.format(),
                    LucideIcons.package,
                    color: ErpColors.navy,
                    subtitle: 'Committed purchased coal',
                  ),
                  ErpMetric(
                    'Inventory Basis',
                    totalCost.format(),
                    LucideIcons.coins,
                    color: ErpColors.slate,
                    subtitle: 'Actual recorded purchase cost',
                  ),
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          SizedBox(height: isMobile ? 16 : 24),

          // Search & Date Filter Bar
          Card(
            child: Padding(
              padding: EdgeInsets.all(cardPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 600;
                      if (isNarrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _searchController,
                              decoration: InputDecoration(
                                hintText: 'Search deal #, supplier, truck, driver, or mine...',
                                prefixIcon: const Icon(
                                  LucideIcons.search,
                                  size: 18,
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(
                                          LucideIcons.x,
                                          size: 16,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() {});
                                        },
                                      )
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    icon: const Icon(
                                      LucideIcons.calendar,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _dateRange == null
                                          ? 'All Purchase Dates'
                                          : '${_dateRange!.start.day}/${_dateRange!.start.month} - ${_dateRange!.end.day}/${_dateRange!.end.month}/${_dateRange!.end.year}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onPressed: _pickDateRange,
                                  ),
                                ),
                                if (_dateRange != null) ...[
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    onPressed: () =>
                                        setState(() => _dateRange = null),
                                    icon: const Icon(LucideIcons.x, size: 14),
                                    label: const Text('Reset'),
                                  ),
                                ],
                                const SizedBox(width: 8),
                                ReportExportButton(
                                  onPressed:
                                      pendingDealsAsync.valueOrNull == null
                                      ? null
                                      : () => _exportPendingSales(
                                          pendingDealsAsync.valueOrNull!,
                                        ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              decoration: InputDecoration(
                                hintText: 'Search deal #, supplier, truck, driver, or mine...',
                                prefixIcon: const Icon(
                                  LucideIcons.search,
                                  size: 18,
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(
                                          LucideIcons.x,
                                          size: 16,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() {});
                                        },
                                      )
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            icon: const Icon(LucideIcons.calendar, size: 16),
                            label: Text(
                              _dateRange == null
                                  ? 'All Purchase Dates'
                                  : '${_dateRange!.start.day}/${_dateRange!.start.month} - ${_dateRange!.end.day}/${_dateRange!.end.month}/${_dateRange!.end.year}',
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: _pickDateRange,
                          ),
                          if (_dateRange != null) ...[
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: () =>
                                  setState(() => _dateRange = null),
                              icon: const Icon(LucideIcons.x, size: 14),
                              label: const Text('Reset Date'),
                            ),
                          ],
                          const SizedBox(width: 10),
                          ReportExportButton(
                            onPressed: pendingDealsAsync.valueOrNull == null
                                ? null
                                : () => _exportPendingSales(
                                    pendingDealsAsync.valueOrNull!,
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                  SizedBox(height: isMobile ? 14 : 20),

                  // Queue Content
                  pendingDealsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Error loading pending sales: $err'),
                    ),
                    data: (deals) {
                      if (deals.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            vertical: isMobile ? 28 : 48,
                            horizontal: 16,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ErpColors.canvas,
                            borderRadius: BorderRadius.circular(
                              ErpRadii.control,
                            ),
                            border: Border.all(color: ErpColors.border),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                LucideIcons.hourglass,
                                size: 40,
                                color: ErpColors.muted,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'No pending sales in queue',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'All committed purchases have been finalized or no purchases exist.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                onPressed: () {
                                  ref
                                      .read(navigationProvider.notifier)
                                      .select(AppNavDestination.coalDeals);
                                },
                                icon: const Icon(
                                  LucideIcons.handshake,
                                  size: 16,
                                ),
                                label: const Text('View Coal Deals'),
                              ),
                            ],
                          ),
                        );
                      }

                      // Apply local filtering
                      var filtered = deals;
                      if (_searchController.text.trim().isNotEmpty) {
                        final q = _searchController.text.trim().toLowerCase();
                        filtered = filtered.where((d) {
                          final matchNum = d.dealNumber.toLowerCase().contains(
                            q,
                          );
                          final matchSup =
                              d.supplierName?.toLowerCase().contains(q) ??
                              false;
                          final matchTruck =
                              d.truckPlate?.toLowerCase().contains(q) ?? false;
                          final matchDriver =
                              d.driverName?.toLowerCase().contains(q) ?? false;
                          final matchMine =
                              d.mineName?.toLowerCase().contains(q) ?? false;
                          return matchNum ||
                              matchSup ||
                              matchTruck ||
                              matchDriver ||
                              matchMine;
                        }).toList();
                      }

                      if (_dateRange != null) {
                        filtered = filtered.where((d) {
                          if (d.purchaseDate == null) return false;
                          final dt = d.purchaseDate!.toDateTime();
                          return !dt.isBefore(_dateRange!.start) &&
                              !dt.isAfter(
                                _dateRange!.end.add(const Duration(days: 1)),
                              );
                        }).toList();
                      }

                      if (filtered.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            vertical: isMobile ? 24 : 40,
                            horizontal: 16,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ErpColors.canvas,
                            borderRadius: BorderRadius.circular(
                              ErpRadii.control,
                            ),
                            border: Border.all(color: ErpColors.border),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                LucideIcons.searchX,
                                size: 36,
                                color: ErpColors.muted,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'No pending sales match your search',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Try clearing the search query or date filter.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton(
                                onPressed: () {
                                  setState(() {
                                    _searchController.clear();
                                    _dateRange = null;
                                  });
                                },
                                child: const Text('Reset Filters'),
                              ),
                            ],
                          ),
                        );
                      }

                      if (MediaQuery.sizeOf(context).width >= 900) {
                        return ErpDataGrid(
                          columns: const [
                            'Deal ID',
                            'Purchase Date',
                            'Supplier',
                            'Truck',
                            'Purchased Weight',
                            'Purchase Amount',
                            'Customer',
                            'Actions',
                          ],
                          numericColumns: const {4, 5},
                          rows: [
                            for (final deal in filtered)
                              [
                                Text(deal.dealNumber),
                                Text(deal.purchaseDate?.formatIso() ?? '—'),
                                Text(deal.supplierName ?? '—'),
                                Text(deal.truckPlate ?? '—'),
                                Text(deal.purchasedWeight?.format() ?? '—'),
                                Text(deal.purchaseTotal?.formatPkr() ?? '—'),
                                const Text('Not assigned'),
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: () =>
                                          _handleFinalizeSale(deal),
                                      icon: const Icon(
                                        LucideIcons.arrowRight,
                                        size: 16,
                                      ),
                                      label: const Text('Finalize Sale'),
                                    ),
                                    ReverseDealAction(
                                      dealId: deal.id,
                                      compact: true,
                                    ),
                                  ],
                                ),
                              ],
                          ],
                        );
                      }
                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final deal = filtered[index];
                          return _PendingSaleCard(
                            deal: deal,
                            onFinalizeSale: () => _handleFinalizeSale(deal),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingSaleCard extends StatelessWidget {
  const _PendingSaleCard({required this.deal, required this.onFinalizeSale});

  final Deal deal;
  final VoidCallback onFinalizeSale;

  @override
  Widget build(BuildContext context) {
    final purchaseRateStr = deal.purchaseRatePaisaPerMt != null
        ? '${(deal.purchaseRatePaisaPerMt! / 100).toStringAsFixed(0)} PKR/MT'
        : '—';

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return ExpandableDataCard(
            title: deal.dealNumber,
            subtitle: 'Purchase: ${deal.purchaseDate?.toIsoDate() ?? '—'}',
            leadingIcon: LucideIcons.hourglass,
            primaryAmount: deal.purchaseTotal?.format(),
            statusBadge: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: ErpColors.amberSurface,
                borderRadius: BorderRadius.circular(ErpRadii.small),
                border: Border.all(
                  color: ErpColors.amber.withValues(alpha: 0.3),
                ),
              ),
              child: const Text(
                'Pending Sale',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.amberDark,
                ),
              ),
            ),
            summaryItems: [
              if (deal.supplierName != null)
                CardSummaryItem(label: 'Supplier', value: deal.supplierName!),
              if (deal.truckPlate != null)
                CardSummaryItem(label: 'Truck', value: deal.truckPlate!),
            ],
            detailFields: [
              CardDetailField(
                label: 'Deal Sequence',
                value:
                    'Seq #${deal.localSequence} • Prefix: ${deal.devicePrefix}',
              ),
              CardDetailField(
                label: 'Purchase Date',
                value: deal.purchaseDate?.toIsoDate() ?? '—',
              ),
              CardDetailField(
                label: 'Supplier',
                value: deal.supplierName ?? '—',
              ),
              CardDetailField(
                label: 'Purchased Weight',
                value: deal.purchasedWeight?.format() ?? '—',
                isEmphasized: true,
              ),
              CardDetailField(label: 'Purchase Rate', value: purchaseRateStr),
              CardDetailField(
                label: 'Cost Basis',
                value: deal.purchaseTotal?.format() ?? '—',
                isEmphasized: true,
              ),
              if (deal.truckPlate != null)
                CardDetailField(label: 'Truck', value: deal.truckPlate!),
              if (deal.driverName != null)
                CardDetailField(label: 'Driver', value: deal.driverName!),
              if (deal.mineName != null)
                CardDetailField(label: 'Mine / Source', value: deal.mineName!),
              const CardDetailField(
                label: 'Virtual Inventory',
                value: 'Virtual Inventory active (awaiting sale finalization)',
                valueColor: ErpColors.amberDark,
              ),
            ],
            actions: [
              ReverseDealAction(dealId: deal.id),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ErpColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                onPressed: onFinalizeSale,
                icon: const Icon(LucideIcons.checkCheck, size: 16),
                label: const Text('Finalize Sale'),
              ),
            ],
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(ErpRadii.card),
            border: Border.all(color: ErpColors.border),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top bar: Deal ref, status badge, and "Finalize Sale" action
              ErpResponsiveRow(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ErpColors.amberSurface,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                    ),
                    child: const Icon(
                      LucideIcons.hourglass,
                      size: 20,
                      color: ErpColors.amberDark,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ErpResponsiveRow(
                          children: [
                            Text(
                              deal.dealNumber,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: ErpColors.amberSurface,
                                borderRadius: BorderRadius.circular(
                                  ErpRadii.small,
                                ),
                                border: Border.all(
                                  color: ErpColors.amber.withValues(alpha: 0.3),
                                ),
                              ),
                              child: const Text(
                                'Pending Sale',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: ErpColors.amberDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Seq #${deal.localSequence} • Prefix: ${deal.devicePrefix}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ErpColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    onPressed: onFinalizeSale,
                    icon: const Icon(LucideIcons.checkCheck, size: 16),
                    label: const Text('Finalize Sale'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Details grid: strictly recorded purchase information (zero fabricated customer/profit)
              Wrap(
                spacing: 24,
                runSpacing: 12,
                children: [
                  _InfoItem(
                    label: 'Purchase Date',
                    value: deal.purchaseDate?.toIsoDate() ?? '—',
                    icon: LucideIcons.calendar,
                  ),
                  _InfoItem(
                    label: 'Supplier',
                    value: deal.supplierName ?? '—',
                    icon: LucideIcons.user,
                  ),
                  _InfoItem(
                    label: 'Purchased Weight',
                    value: deal.purchasedWeight?.format() ?? '—',
                    icon: LucideIcons.scale,
                    isHighlight: true,
                  ),
                  _InfoItem(
                    label: 'Purchase Rate',
                    value: purchaseRateStr,
                    icon: LucideIcons.tag,
                  ),
                  _InfoItem(
                    label: 'Cost Basis',
                    value: deal.purchaseTotal?.format() ?? '—',
                    icon: LucideIcons.coins,
                    isHighlight: true,
                  ),
                  if (deal.truckPlate != null)
                    _InfoItem(
                      label: 'Truck',
                      value: deal.truckPlate!,
                      icon: LucideIcons.truck,
                    ),
                  if (deal.driverName != null)
                    _InfoItem(
                      label: 'Driver',
                      value: deal.driverName!,
                      icon: LucideIcons.userCheck,
                    ),
                  if (deal.mineName != null)
                    _InfoItem(
                      label: 'Mine / Source',
                      value: deal.mineName!,
                      icon: LucideIcons.mapPin,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // Virtual Inventory notice (DL-03 / DL-04)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: ErpColors.surfaceLow,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: ErpColors.border),
                ),
                child: const ErpResponsiveRow(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.info, size: 14, color: ErpColors.slate),
                    SizedBox(width: 8),
                    Text(
                      'Virtual Inventory active. Customer and COGS are finalized upon sale completion.',
                      style: TextStyle(fontSize: 12, color: ErpColors.slate),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({
    required this.label,
    required this.value,
    required this.icon,
    this.isHighlight = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            children: [
              Icon(icon, size: 12, color: ErpColors.muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: ErpColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w600,
              color: isHighlight ? ErpColors.charcoal : ErpColors.slate,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
