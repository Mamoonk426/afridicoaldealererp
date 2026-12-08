import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../app/theme/app_theme.dart';
import '../../settings/providers/settings_providers.dart';
import 'export_providers.dart';
import 'report_file_saver.dart';

/// Formats an optional [DateTimeRange] into a human-readable scope label.
String formatDateRangeLabel(DateTimeRange? range) {
  if (range == null) return 'All Dates';
  String fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return '${fmt(range.start)} to ${fmt(range.end)}';
}

/// Reusable two-date range picker button + optional reset button for data tables.
class ReportDateRangeControl extends StatelessWidget {
  const ReportDateRangeControl({
    super.key,
    required this.dateRange,
    required this.onPick,
    required this.onReset,
    this.buttonKey,
  });

  final DateTimeRange? dateRange;
  final VoidCallback onPick;
  final VoidCallback onReset;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          key: buttonKey,
          onPressed: onPick,
          icon: const Icon(LucideIcons.calendar, size: 16),
          label: Text(
            formatDateRangeLabel(dateRange),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
        ),
        if (dateRange != null) ...[
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Clear date range',
            onPressed: onReset,
            icon: const Icon(LucideIcons.x, size: 16, color: ErpColors.muted),
          ),
        ],
      ],
    );
  }
}

/// Reusable Export button triggering [showReportExportDialog].
class ReportExportButton extends StatelessWidget {
  const ReportExportButton({
    super.key,
    required this.onPressed,
    this.label = 'Export',
  });

  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      key: const ValueKey('btn_export_report'),
      onPressed: onPressed,
      icon: const Icon(LucideIcons.download, size: 16),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: ErpColors.navy,
        foregroundColor: ErpColors.surface,
        disabledBackgroundColor: ErpColors.navy.withValues(alpha: 0.35),
        disabledForegroundColor: ErpColors.surface.withValues(alpha: 0.7),
        elevation: 0,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ErpRadii.pill),
        ),
      ),
    );
  }
}

enum _ExportChoice { excel, pdf }

/// Displays a polished dialog allowing the user to export a pure-read report
/// as either an Excel workbook (.xlsx) or a print-ready PDF (.pdf).
Future<void> showReportExportDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String title,
  required String dateScopeLabel,
  required int recordCount,
  required String suggestedFileName,
  required FutureOr<ReportExportDocument> Function(DealerProfile profile)
  buildDocument,
}) async {
  final choice = await showDialog<_ExportChoice>(
    context: context,
    builder: (ctx) => _ReportExportDialog(
      title: title,
      dateScopeLabel: dateScopeLabel,
      recordCount: recordCount,
    ),
  );
  if (choice == null || !context.mounted) return;

  try {
    final profile = await ref.read(dealerProfileServiceProvider).getProfile();
    final document = await buildDocument(profile);
    final engine = ref.read(genericReportExportEngineProvider);

    if (choice == _ExportChoice.excel) {
      final bytes = await engine.generateXlsx(document);
      final location = await ref
          .read(reportFileSaverProvider)
          .saveWorkbook(bytes: bytes, suggestedName: suggestedFileName);
      if (!context.mounted || location == null) return;
      final shown = location.startsWith('content://')
          ? 'the selected location'
          : location;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Excel report saved to $shown.'),
          backgroundColor: ErpColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      final bytes = await engine.generatePdf(document);
      final safeName = suggestedFileName.replaceAll(
        RegExp(r'\.xlsx$', caseSensitive: false),
        '',
      );
      await Printing.layoutPdf(
        format: document.isLandscape
            ? PdfPageFormat.a4.landscape
            : PdfPageFormat.a4,
        dynamicLayout: false,
        onLayout: (_) async => bytes,
        name: '$safeName.pdf',
      );
    }
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Export failed: $error'),
        backgroundColor: ErpColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _ReportExportDialog extends StatelessWidget {
  const _ReportExportDialog({
    required this.title,
    required this.dateScopeLabel,
    required this.recordCount,
  });

  final String title;
  final String dateScopeLabel;
  final int recordCount;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.dialog),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: ErpColors.infoSurface,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                    ),
                    child: const Icon(
                      LucideIcons.download,
                      size: 20,
                      color: ErpColors.navy,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Export Report',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: ErpColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: ErpColors.surfaceLow,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: ErpColors.border),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.calendar,
                          size: 14,
                          color: ErpColors.slate,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          dateScopeLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.charcoal,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '$recordCount ${recordCount == 1 ? 'record' : 'records'}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.navy,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Choose export format',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.slate,
                ),
              ),
              const SizedBox(height: 10),
              _ExportFormatTile(
                key: const ValueKey('export_option_excel'),
                icon: LucideIcons.fileSpreadsheet,
                accentColor: ErpColors.success,
                surfaceColor: ErpColors.successSurface,
                title: 'Excel Workbook (.xlsx)',
                subtitle: 'Formatted columns, totals, and numeric cells',
                onTap: () => Navigator.of(context).pop(_ExportChoice.excel),
              ),
              const SizedBox(height: 10),
              _ExportFormatTile(
                key: const ValueKey('export_option_pdf'),
                icon: LucideIcons.fileText,
                accentColor: ErpColors.error,
                surfaceColor: ErpColors.errorSurface,
                title: 'PDF Document (.pdf)',
                subtitle: 'Print-ready landscape table with dealer header',
                onTap: () => Navigator.of(context).pop(_ExportChoice.pdf),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExportFormatTile extends StatelessWidget {
  const _ExportFormatTile({
    super.key,
    required this.icon,
    required this.accentColor,
    required this.surfaceColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final Color surfaceColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(ErpRadii.control);
    return Material(
      color: ErpColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: const BorderSide(color: ErpColors.border),
      ),
      child: InkWell(
        borderRadius: borderRadius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                ),
                child: Icon(icon, size: 20, color: accentColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: ErpColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: ErpColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
