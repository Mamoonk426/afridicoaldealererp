import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../settings/models/dealer_profile.dart';
import '../models/party_ledger_report_models.dart';
import 'report_export_models.dart';

/// Maps existing read-only party ledger projections to the shared XLSX engine.
abstract final class PartyLedgerWorkbook {
  static ReportExportDocument detailed({
    required PartyDetailedLedgerStatement statement,
    required DealerProfile profile,
  }) {
    return ReportExportDocument(
      metadata: ReportExportMetadata(
        title: 'Party Ledger - ${statement.partyName}',
        ticketCode: 'CT-072',
        profile: profile,
        dateScopeLabel: _scope(statement.fromDate, statement.toDate),
        kpis: [
          ReportKpiItem(
            label: 'Opening Position',
            value: statement.openingSignedBalance.format(),
          ),
          ReportKpiItem(
            label: 'Net Movement',
            value: _signed(statement.periodDebits - statement.periodCredits),
          ),
          ReportKpiItem(
            label: 'Closing Position',
            value: statement.closingSignedBalance.format(),
          ),
          ReportKpiItem(
            label: 'Ton Sold',
            value: statement.totalSoldWeight.format(),
          ),
          ReportKpiItem(
            label: 'Ton Purchased',
            value: statement.totalPurchasedWeight.format(),
          ),
        ],
      ),
      columns: const [
        ReportTableColumn(header: 'Date'),
        ReportTableColumn(header: 'Deal Reference'),
        ReportTableColumn(header: 'Movement / Memo'),
        ReportTableColumn(header: 'Sold (MT)'),
        ReportTableColumn(header: 'Purchased (MT)'),
        ReportTableColumn(header: 'Rate / MT (PKR)'),
        ReportTableColumn(header: 'Signed Effect (PKR)'),
        ReportTableColumn(header: 'Running Balance (PKR)'),
      ],
      rows: [
        ReportTableRow(
          cells: [
            ReportCell.text(statement.fromDate?.formatIso() ?? '-'),
            ReportCell.text('-'),
            ReportCell.text('Opening Balance (Prior to period window)'),
            for (var i = 0; i < 4; i++) ReportCell.text('-'),
            ReportCell.text(statement.openingSignedBalance.format()),
          ],
        ),
        for (final entry in statement.entries)
          ReportTableRow(
            cells: [
              ReportCell.text(entry.accountingDate),
              ReportCell.text(entry.dealNumber ?? '-'),
              ReportCell.text(entry.description),
              ReportCell.text(
                entry.soldWeight?.format(includeUnit: false) ?? '-',
              ),
              ReportCell.text(
                entry.purchasedWeight?.format(includeUnit: false) ?? '-',
              ),
              ReportCell.text(
                entry.ratePerMt?.format(includeUnit: false) ?? '-',
              ),
              ReportCell.text(_signed(entry.signedEffect)),
              ReportCell.text(entry.runningSignedBalance.format()),
            ],
          ),
      ],
    );
  }

  static ReportExportDocument directory({
    required List<PartyBalanceSummaryItem> items,
    required DealershipPartyLedgerSummary summary,
    required DealerProfile profile,
    BusinessDate? fromDate,
    BusinessDate? toDate,
    String roleFilter = 'all',
    String? searchQuery,
  }) {
    return ReportExportDocument(
      metadata: ReportExportMetadata(
        title: 'Party Balances Directory',
        ticketCode: 'CT-072',
        profile: profile,
        dateScopeLabel: _scope(fromDate, toDate),
        filterParameters: {
          'Role': roleFilter,
          if (searchQuery != null && searchQuery.trim().isNotEmpty)
            'Search': searchQuery.trim(),
        },
        kpis: [
          ReportKpiItem(
            label: 'Parties',
            value: summary.totalPartiesCount.toString(),
          ),
          ReportKpiItem(
            label: 'Receivables',
            value: summary.totalReceivables.format(),
          ),
          ReportKpiItem(
            label: 'Payables',
            value: summary.totalPayables.format(),
          ),
          ReportKpiItem(
            label: 'Net Position',
            value: summary.netDealershipPosition.format(),
          ),
        ],
      ),
      columns: const [
        ReportTableColumn(header: 'Party Name'),
        ReportTableColumn(header: 'Role'),
        ReportTableColumn(header: 'Phone'),
        ReportTableColumn(header: 'Signed Balance (PKR)'),
        ReportTableColumn(header: 'Position'),
        ReportTableColumn(header: 'Last Activity'),
      ],
      rows: [
        for (final item in items)
          ReportTableRow(
            cells: [
              ReportCell.text(item.partyName),
              ReportCell.text(item.roleLabel),
              ReportCell.text(item.phone ?? '-'),
              ReportCell.text(item.signedBalance.format()),
              ReportCell.text(
                item.isReceivable
                    ? 'Receivable'
                    : item.isPayable
                    ? 'Payable'
                    : 'Settled',
              ),
              ReportCell.text(item.lastActivityDate?.formatIso() ?? '-'),
            ],
          ),
      ],
    );
  }

  static String _scope(BusinessDate? from, BusinessDate? to) {
    if (from == null && to == null) return 'All-time statement';
    return '${from?.formatIso() ?? 'Earliest'} to ${to?.formatIso() ?? 'Latest'}';
  }

  static String _signed(PkrAmount amount) =>
      amount.isPositive ? '+${amount.format()}' : amount.format();
}
