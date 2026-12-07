import '../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/widgets/erp_motion.dart';
import '../../purchases/ui/purchase_draft_screen.dart';
import '../../reports/export/report_export_dialog.dart';
import '../../reports/export/report_export_models.dart';
import '../providers/deal_providers.dart';
import 'deal_detail_screen.dart';
import '../../settings/ui/financial_reversal_screen.dart';

/// Screen listing and filtering Coal Deals (CT-029, CT-034).
///
/// Features (CT-034):
/// - Live stream of deals with unique permanent sequence `D-<prefix>-<seq>`.
/// - Status tabs: All Deals, Drafts, Pending Sale, Completed (and Reversed if present).
/// - Dynamic text search by Deal Reference, Supplier, and Customer.
/// - Date range filter using recorded purchase date.
/// - Displays recorded purchase date, supplier, weight MT, and amount.
/// - Invariant: Filters strictly use recorded transaction data, never assumed
///   paid/delivered statuses.
class DealsScreen extends ConsumerStatefulWidget {
  const DealsScreen({super.key});

  @override
  ConsumerState<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends ConsumerState<DealsScreen> {
  DealStatus? _selectedStatus;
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

  List<Deal> _applyDealFilters(List<Deal> deals) {
    var filtered = deals;
    if (_selectedStatus != null) {
      filtered = filtered.where((d) => d.status == _selectedStatus).toList();
    }
    if (_searchController.text.trim().isNotEmpty) {
      final q = _searchController.text.trim().toLowerCase();
      filtered = filtered.where((d) {
        final matchNum = d.dealNumber.toLowerCase().contains(q);
        final matchSup = d.supplierName?.toLowerCase().contains(q) ?? false;
        final matchCust = d.customerName?.toLowerCase().contains(q) ?? false;
        return matchNum || matchSup || matchCust;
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

  Future<void> _exportDeals(List<Deal> deals) {
    final filtered = _applyDealFilters(deals);
    final scope = formatDateRangeLabel(_dateRange);
    return showReportExportDialog(
      context: context,
      ref: ref,
      title: 'Coal Deals Report',
      dateScopeLabel: scope,
      recordCount: filtered.length,
      suggestedFileName:
          'Coal_Deals_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      buildDocument: (profile) {
        var totalPurchasePaisa = 0;
        var totalSalePaisa = 0;
        var totalWeightKg = 0;
        for (final d in filtered) {
          totalPurchasePaisa += d.purchaseTotal?.paisa ?? 0;
          totalSalePaisa += d.saleTotal?.paisa ?? 0;
          totalWeightKg += d.purchasedWeight?.inKg ?? 0;
        }
        return ReportExportDocument(
          metadata: ReportExportMetadata(
            title: 'Coal Deals Report',
            subtitle: 'Purchases, sales & active deals',
            ticketCode: 'CT-034',
            profile: profile,
            dateScopeLabel: scope,
            kpis: [
              ReportKpiItem(label: 'Deals', value: '${filtered.length}'),
              ReportKpiItem(
                label: 'Purchased MT',
                value: WeightMt.fromKg(totalWeightKg).format(),
              ),
            ],
          ),
          columns: const [
            ReportTableColumn(header: 'Deal Ref'),
            ReportTableColumn(header: 'Date'),
            ReportTableColumn(header: 'Supplier'),
            ReportTableColumn(header: 'Customer'),
            ReportTableColumn(header: 'Status'),
            ReportTableColumn(
              header: 'Weight (MT)',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
            ReportTableColumn(
              header: 'Purchase Total',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
            ReportTableColumn(
              header: 'Sale Total',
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
                  ReportCell.text(d.customerName ?? '—'),
                  ReportCell.text(d.status.displayName),
                  ReportCell.numeric(
                    (d.purchasedWeight?.inKg ?? 0) / 1000.0,
                    formatted: d.purchasedWeight?.format() ?? '—',
                  ),
                  ReportCell.numeric(
                    (d.purchaseTotal?.paisa ?? 0) / 100.0,
                    formatted: d.purchaseTotal?.formatPkr() ?? '—',
                  ),
                  ReportCell.numeric(
                    (d.saleTotal?.paisa ?? 0) / 100.0,
                    formatted: d.saleTotal?.formatPkr() ?? '—',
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
              ReportCell.numeric(
                totalWeightKg / 1000.0,
                formatted: WeightMt.fromKg(totalWeightKg).format(),
                isBold: true,
              ),
              ReportCell.numeric(
                totalPurchasePaisa / 100.0,
                formatted: PkrAmount.fromPaisa(totalPurchasePaisa).formatPkr(),
                isBold: true,
              ),
              ReportCell.numeric(
                totalSalePaisa / 100.0,
                formatted: PkrAmount.fromPaisa(totalSalePaisa).formatPkr(),
                isBold: true,
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final dealsAsync = ref.watch(dealsStreamProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 768;
    final isMobile = screenWidth < ErpBreakpoints.compact;
    final pagePad = isMobile ? ErpSpacing.md : ErpSpacing.page;
    final cardPad = isMobile ? ErpSpacing.md : ErpSpacing.xl;

    return SingleChildScrollView(
      padding: EdgeInsets.all(pagePad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with "New Coal Deal" action
          if (isMobile) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Coal Deals Management',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: ErpColors.charcoal,
                                ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Purchases, sales & active deals',
                            style: TextStyle(
                              color: ErpColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ErpWorkspaceRoute(
                            child: const PurchaseDraftScreen(),
                          ),
                        ),
                      ),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('New Deal'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.amber,
                        foregroundColor: ErpColors.charcoal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ] else if (isCompact) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Coal Deals Management',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Manage coal purchases, sales, and transaction records.',
                  style: TextStyle(color: ErpColors.muted, fontSize: 14),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ErpWorkspaceRoute(child: const PurchaseDraftScreen()),
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('New Coal Deal'),
                ),
              ],
            ),
          ] else ...[
            ErpResponsiveRow(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Coal Deals Management',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Manage coal purchases, sales, and transaction records.',
                        style: TextStyle(color: ErpColors.muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ErpWorkspaceRoute(child: const PurchaseDraftScreen()),
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('New Coal Deal'),
                ),
              ],
            ),
          ],
          SizedBox(height: isMobile ? 16 : 24),

          // Main Deals Card
          ErpMetricGrid(
            metrics: [
              ErpMetric(
                'Total Deals',
                dealsAsync.valueOrNull?.length.toString(),
                LucideIcons.receipt,
              ),
              ErpMetric(
                'Completed Sales',
                dealsAsync.valueOrNull
                    ?.where((d) => d.isCompleted)
                    .length
                    .toString(),
                LucideIcons.circleCheck,
                color: ErpColors.success,
              ),
              ErpMetric(
                'Pending Sales',
                dealsAsync.valueOrNull
                    ?.where((d) => d.isPendingSale)
                    .length
                    .toString(),
                LucideIcons.clock,
                color: ErpColors.amberDark,
              ),
              ErpMetric(
                'Draft Deals',
                dealsAsync.valueOrNull
                    ?.where((d) => d.isDraft)
                    .length
                    .toString(),
                LucideIcons.filePen,
              ),
            ],
          ),
          SizedBox(height: isMobile ? 16 : 24),
          Card(
            child: Padding(
              padding: EdgeInsets.all(cardPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Filter Tabs
                  dealsAsync.when(
                    data: (deals) {
                      final reversedCount = deals
                          .where(
                            (d) =>
                                d.isReversed || d.status == DealStatus.reversed,
                          )
                          .length;
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterTab(
                              label: 'All Deals (${deals.length})',
                              isSelected: _selectedStatus == null,
                              onTap: () =>
                                  setState(() => _selectedStatus = null),
                            ),
                            const SizedBox(width: 8),
                            _FilterTab(
                              label:
                                  'Drafts (${deals.where((d) => d.isDraft).length})',
                              isSelected: _selectedStatus == DealStatus.draft,
                              onTap: () => setState(
                                () => _selectedStatus = DealStatus.draft,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterTab(
                              label:
                                  'Pending Sale (${deals.where((d) => d.isPendingSale).length})',
                              isSelected:
                                  _selectedStatus == DealStatus.pendingSale,
                              onTap: () => setState(
                                () => _selectedStatus = DealStatus.pendingSale,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterTab(
                              label:
                                  'Completed (${deals.where((d) => d.isCompleted).length})',
                              isSelected:
                                  _selectedStatus == DealStatus.completed,
                              onTap: () => setState(
                                () => _selectedStatus = DealStatus.completed,
                              ),
                            ),
                            if (reversedCount > 0) ...[
                              const SizedBox(width: 8),
                              _FilterTab(
                                label: 'Reversed ($reversedCount)',
                                isSelected:
                                    _selectedStatus == DealStatus.reversed,
                                onTap: () => setState(
                                  () => _selectedStatus = DealStatus.reversed,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                    loading: () => const SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _FilterTab(label: 'All Deals', isSelected: true),
                        ],
                      ),
                    ),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                  SizedBox(height: isMobile ? 14 : 20),

                  // Search and Date Filter Bar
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
                                hintText:
                                    'Search deal #, supplier, or customer...',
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
                                          ? 'All Dates'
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
                                  onPressed: dealsAsync.valueOrNull == null
                                      ? null
                                      : () => _exportDeals(
                                          dealsAsync.valueOrNull!,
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
                                hintText:
                                    'Search deal #, supplier, or customer...',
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
                                  ? 'All Dates'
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
                            onPressed: dealsAsync.valueOrNull == null
                                ? null
                                : () => _exportDeals(dealsAsync.valueOrNull!),
                          ),
                        ],
                      );
                    },
                  ),
                  SizedBox(height: isMobile ? 16 : 24),

                  // Deals List or Empty State
                  dealsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Error loading deals: $err'),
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
                          child: const Column(
                            children: [
                              Icon(
                                LucideIcons.briefcase,
                                size: 40,
                                color: ErpColors.muted,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'No coal deals registered yet',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Each deal records one purchase with permanent sequence D-<prefix>-<seq>.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ErpColors.muted,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      // Apply local in-memory filters (CT-034)
                      var filtered = deals;
                      if (_selectedStatus != null) {
                        filtered = filtered
                            .where((d) => d.status == _selectedStatus)
                            .toList();
                      }

                      if (_searchController.text.trim().isNotEmpty) {
                        final q = _searchController.text.trim().toLowerCase();
                        filtered = filtered.where((d) {
                          final matchNum = d.dealNumber.toLowerCase().contains(
                            q,
                          );
                          final matchSup =
                              d.supplierName?.toLowerCase().contains(q) ??
                              false;
                          final matchCust =
                              d.customerName?.toLowerCase().contains(q) ??
                              false;
                          return matchNum || matchSup || matchCust;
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
                                'No coal deals match your filter',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Try clearing the search query, date filter, or selecting "All Deals".',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedStatus = null;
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
                            'Date',
                            'Supplier',
                            'Customer',
                            'Truck',
                            'Quantity (MT)',
                            'Purchase Amount',
                            'Sale Amount',
                            'Status',
                            'Actions',
                          ],
                          numericColumns: const {5, 6, 7},
                          rows: [
                            for (final deal in filtered)
                              [
                                TextButton(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => deal.isDraft
                                          ? PurchaseDraftScreen(dealId: deal.id)
                                          : DealDetailScreen(dealId: deal.id),
                                    ),
                                  ),
                                  child: Text(deal.dealNumber),
                                ),
                                Text(deal.purchaseDate?.formatIso() ?? '—'),
                                Text(deal.supplierName ?? '—'),
                                Text(deal.customerName ?? 'Not assigned'),
                                Text(deal.truckPlate ?? '—'),
                                Text(deal.purchasedWeight?.format() ?? '—'),
                                Text(deal.purchaseTotal?.formatPkr() ?? '—'),
                                Text(deal.saleTotal?.formatPkr() ?? '—'),
                                Text(
                                  deal.status == DealStatus.pendingSale
                                      ? 'Pending Sale'
                                      : deal.status == DealStatus.completed
                                      ? 'Completed'
                                      : deal.status == DealStatus.draft
                                      ? 'Draft (Unposted)'
                                      : 'Reversed',
                                ),
                                ReverseDealAction(
                                  dealId: deal.id,
                                  compact: true,
                                ),
                              ],
                          ],
                        );
                      }
                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final deal = filtered[index];
                          return ErpEntrance(
                            key: ValueKey(deal.id),
                            index: index < 8 ? index : 0,
                            child: _DealRow(deal: deal),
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

class _DealRow extends StatelessWidget {
  const _DealRow({required this.deal});

  final Deal deal;

  @override
  Widget build(BuildContext context) {
    final (badgeLabel, badgeColor, badgeBg) = switch (deal.status) {
      DealStatus.draft => (
        'Draft (Unposted)',
        ErpColors.slate,
        ErpColors.surfaceLow,
      ),
      DealStatus.pendingSale => (
        'Pending Sale',
        ErpColors.amberDark,
        ErpColors.amberSurface,
      ),
      DealStatus.completed => (
        'Completed',
        ErpColors.success,
        ErpColors.success.withValues(alpha: 0.1),
      ),
      DealStatus.reversed => (
        'Reversed',
        ErpColors.error,
        ErpColors.errorSurface,
      ),
    };

    final purchaseDateStr = deal.purchaseDate != null
        ? deal.purchaseDate!.toIsoDate()
        : (deal.isDraft ? 'Not set' : '—');

    void openDeal() {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => deal.isDraft
              ? PurchaseDraftScreen(dealId: deal.id)
              : DealDetailScreen(dealId: deal.id),
        ),
      );
    }

    final amountStr = deal.status == DealStatus.completed
        ? deal.saleTotal?.formatPkr()
        : deal.purchaseTotal?.formatPkr();

    return ExpandableDataCard(
      title: deal.dealNumber,
      subtitle: 'Date: $purchaseDateStr',
      leadingIcon: LucideIcons.package,
      primaryAmount: amountStr,
      statusBadge: ErpAnimatedStatusBadge(
        status: deal.status,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(ErpRadii.pill),
            border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
          ),
          child: Text(
            badgeLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: badgeColor,
            ),
          ),
        ),
      ),
      summaryItems: [
        if (deal.supplierName != null)
          CardSummaryItem(label: 'Supplier', value: deal.supplierName!),
        if (deal.customerName != null)
          CardSummaryItem(label: 'Customer', value: deal.customerName!),
      ],
      detailFields: [
        CardDetailField(
          label: 'Deal Sequence',
          value: 'Seq #${deal.localSequence} • Prefix: ${deal.devicePrefix}',
        ),
        CardDetailField(label: 'Purchase Date', value: purchaseDateStr),
        CardDetailField(label: 'Supplier', value: deal.supplierName ?? '—'),
        CardDetailField(
          label: 'Customer',
          value: deal.customerName ?? 'Not assigned',
        ),
        CardDetailField(label: 'Assigned Truck', value: deal.truckPlate ?? '—'),
        CardDetailField(
          label: 'Purchased Weight',
          value: deal.purchasedWeight?.format() ?? '—',
        ),
        CardDetailField(
          label: 'Purchase Total',
          value: deal.purchaseTotal?.formatPkr() ?? '—',
          isEmphasized: true,
        ),
        CardDetailField(
          label: 'Sale Total',
          value: deal.saleTotal?.formatPkr() ?? '—',
          isEmphasized: true,
        ),
        CardDetailField(
          label: 'Status',
          value: badgeLabel,
          valueColor: badgeColor,
          isEmphasized: true,
        ),
      ],
      actions: [
        ReverseDealAction(dealId: deal.id),
        OutlinedButton.icon(
          onPressed: openDeal,
          icon: const Icon(LucideIcons.eye, size: 14),
          label: const Text('View Deal Details'),
        ),
      ],
    );
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({required this.label, required this.isSelected, this.onTap});

  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ErpRadii.pill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? ErpColors.navy : ErpColors.surface,
          borderRadius: BorderRadius.circular(ErpRadii.pill),
          border: Border.all(
            color: isSelected ? ErpColors.navy : ErpColors.border,
            width: 1,
          ),
          boxShadow: isSelected
              ? const [
                  BoxShadow(
                    color: Color(0x180f172a),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : ErpColors.slate,
          ),
        ),
      ),
    );
  }
}
