import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/receipt_pdf_service.dart';

export '../models/receipt_variant.dart';
export '../services/receipt_pdf_service.dart';

/// Provider for [ReceiptPdfService].
final receiptPdfServiceProvider = Provider<ReceiptPdfService>((ref) {
  return const ReceiptPdfService();
});
