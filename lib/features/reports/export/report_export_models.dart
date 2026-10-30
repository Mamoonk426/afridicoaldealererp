import 'package:flutter/foundation.dart';

import '../../settings/models/dealer_profile.dart';

/// Text and numerical alignment for report table columns and cells (CT-076).
enum ReportColumnAlignment {
  left,
  center,
  right,
}

/// A summary KPI metric displayed in report banners and spreadsheet headers (CT-076).
@immutable
class ReportKpiItem {
  const ReportKpiItem({
    required this.label,
    required this.value,
    this.subtitle,
  });

  final String label;
  final String value;
  final String? subtitle;
}

/// Metadata describing the report, dealership branding, filters, and audit timestamp.
///
/// Invariants (PRD-REP-01, CT-076 Acceptance):
/// - Explicit dealer profile header ensures branding consistency.
/// - Scoped date and filter descriptions prevent ambiguous data presentation.
/// - System generated-at timestamp provides audit reproducibility.
/// - Pure read-only operation: exports never post journal entries or alter ledgers.
@immutable
class ReportExportMetadata {
  ReportExportMetadata({
    required this.title,
    this.subtitle,
    required this.ticketCode,
    required this.profile,
    required this.dateScopeLabel,
    DateTime? generatedAt,
    this.filterParameters = const {},
    this.kpis = const [],
    this.legalDisclaimer =
        'Pure read-only report. Scoped strictly by recorded transactions. Zero financial side effects.',
  }) : generatedAt = generatedAt ?? DateTime.now();

  final String title;
  final String? subtitle;
  final String ticketCode;
  final DealerProfile profile;
  final String dateScopeLabel;
  final DateTime generatedAt;
  final Map<String, String> filterParameters;
  final List<ReportKpiItem> kpis;
  final String legalDisclaimer;
}

/// Definition of a single column in the report table.
@immutable
class ReportTableColumn {
  const ReportTableColumn({
    required this.header,
    this.alignment = ReportColumnAlignment.left,
    this.widthFactor = 1.0,
    this.isNumeric = false,
  });

  final String header;
  final ReportColumnAlignment alignment;
  final double widthFactor;
  final bool isNumeric;
}

/// A cell in a report row with raw typed value and formatted display representation.
@immutable
class ReportCell {
  const ReportCell({
    this.rawValue,
    required this.displayText,
    this.alignment,
    this.isBold = false,
  });

  /// Factory for a text cell.
  factory ReportCell.text(
    String text, {
    ReportColumnAlignment alignment = ReportColumnAlignment.left,
    bool isBold = false,
  }) {
    return ReportCell(
      rawValue: text,
      displayText: text,
      alignment: alignment,
      isBold: isBold,
    );
  }

  /// Factory for a numeric/monetary/weight cell.
  factory ReportCell.numeric(
    num number, {
    String? formatted,
    bool isBold = false,
  }) {
    return ReportCell(
      rawValue: number,
      displayText: formatted ?? number.toString(),
      alignment: ReportColumnAlignment.right,
      isBold: isBold,
    );
  }

  final Object? rawValue;
  final String displayText;
  final ReportColumnAlignment? alignment;
  final bool isBold;
}

/// A single row of table cells.
@immutable
class ReportTableRow {
  const ReportTableRow({
    required this.cells,
    this.isTotal = false,
  });

  final List<ReportCell> cells;
  final bool isTotal;
}

/// Complete report document definition ready for export into PDF, XLSX, or CSV (CT-076).
@immutable
class ReportExportDocument {
  const ReportExportDocument({
    required this.metadata,
    required this.columns,
    required this.rows,
    this.totalsRow,
    this.isLandscape = true,
  });

  final ReportExportMetadata metadata;
  final List<ReportTableColumn> columns;
  final List<ReportTableRow> rows;
  final ReportTableRow? totalsRow;
  final bool isLandscape;
}
