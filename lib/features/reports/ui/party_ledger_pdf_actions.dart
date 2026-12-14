import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../settings/providers/settings_providers.dart';
import '../providers/party_ledger_report_providers.dart';

/// Shared pure-read PDF export for a detailed party ledger statement (CT-043 / CT-072).
///
/// Reads the party ledger report service and dealer profile, builds an A4
/// landscape statement, and hands the bytes to the platform print/share dialog.
/// This performs no financial writes and has zero ledger side effects.
Future<void> exportDetailedPartyLedgerPdf(
  WidgetRef ref,
  PartyDetailedLedgerStatement statement,
) async {
  final service = ref.read(partyLedgerReportServiceProvider);
  final profile = await ref.read(dealerProfileServiceProvider).getProfile();

  final pdfBytes = await service.generateDetailedPdfReport(
    statement: statement,
    profile: profile,
    pageFormat: PdfPageFormat.a4.landscape,
  );

  await Printing.layoutPdf(
    format: PdfPageFormat.a4.landscape,
    dynamicLayout: false,
    onLayout: (_) async => pdfBytes,
    name:
        'Party_Ledger_${statement.partyName.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf',
  );
}
