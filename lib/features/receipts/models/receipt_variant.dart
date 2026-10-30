import '../../deals/models/deal_aggregate.dart';

/// The three distinct print/receipt document formats for a coal deal (CT-040 / DL-08).
///
/// Invariants:
/// - Purchase Only, Sale Only, and Combined are PRINT/RECEIPT formats for the SAME saved deal,
///   never transaction entry modes (DL-08).
/// - Printing or rendering any receipt variant is a strictly pure read with ZERO financial side effects.
/// - Sale Only is disabled before a finalized sale exists (DL-06).
/// - Combined receipt exposes internal purchase cost and selling price, and is strictly
///   protected by internal authorization choice (CT-040 / CT-077).
enum ReceiptVariant {
  purchaseOnly(
    title: 'Purchase Only',
    subtitle: 'Inward goods voucher with supplier details, loading weight & purchase cost.',
    documentHeading: 'PURCHASE RECEIPT / INWARD GOODS',
    isInternalConfidential: false,
  ),
  saleOnly(
    title: 'Sale Only',
    subtitle: 'Customer-facing outward invoice with customer details, delivered weight & billing total.',
    documentHeading: 'SALE INVOICE / RECEIPT',
    isInternalConfidential: false,
  ),
  combined(
    title: 'Purchase + Sale Combined',
    subtitle: 'Confidential internal deal settlement exposing both purchase cost and selling revenue.',
    documentHeading: 'COMBINED DEAL RECORD (INTERNAL SETTLEMENT)',
    isInternalConfidential: true,
  );

  const ReceiptVariant({
    required this.title,
    required this.subtitle,
    required this.documentHeading,
    required this.isInternalConfidential,
  });

  final String title;
  final String subtitle;
  final String documentHeading;
  final bool isInternalConfidential;

  /// Determines if this receipt variant is available for rendering given the current [DealAggregate] state.
  bool isAvailableFor(DealAggregate aggregate) {
    switch (this) {
      case ReceiptVariant.purchaseOnly:
        // Available if an associated purchase record exists
        return aggregate.purchase != null;
      case ReceiptVariant.saleOnly:
        // Strictly available ONLY if a finalized customer sale exists (DL-06)
        return aggregate.sale != null && aggregate.sale!.isFinalized;
      case ReceiptVariant.combined:
        // Available only if both purchase and finalized sale exist
        return aggregate.purchase != null &&
            aggregate.sale != null &&
            aggregate.sale!.isFinalized;
    }
  }

  /// Explanation why a receipt variant is disabled for the given deal state.
  String? unavailableReason(DealAggregate aggregate) {
    if (isAvailableFor(aggregate)) return null;

    switch (this) {
      case ReceiptVariant.purchaseOnly:
        return 'No purchase record recorded for this deal.';
      case ReceiptVariant.saleOnly:
        return 'Customer sale not finalized yet. Sale receipt disabled until sale completion (DL-06).';
      case ReceiptVariant.combined:
        return 'Combined record requires both committed purchase and finalized customer sale.';
    }
  }

  /// Returns the recommended safe default variant for a deal (CT-077 / Confirmed Decision v5):
  /// - For completed deals with finalized sales, customer-facing default is strictly [ReceiptVariant.saleOnly].
  /// - For pending sales or purchases without finalized sales, default is [ReceiptVariant.purchaseOnly].
  static ReceiptVariant defaultFor(DealAggregate aggregate) {
    if (aggregate.sale != null && aggregate.sale!.isFinalized) {
      return ReceiptVariant.saleOnly;
    }
    return ReceiptVariant.purchaseOnly;
  }

  /// Whether this variant is the customer-facing outward invoice default.
  bool get isCustomerFacingDefault => this == ReceiptVariant.saleOnly;
}
