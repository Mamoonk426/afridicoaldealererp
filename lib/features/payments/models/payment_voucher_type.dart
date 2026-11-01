/// Supported financial payment voucher types.
enum PaymentVoucherType {
  partyPaymentMade('party_payment_made', 'Payment Made'),
  partyReceiptReceived('party_receipt_received', 'Payment Received'),
  internalTransfer('internal_transfer', 'Internal Transfer'),
  ownerDrawing('owner_drawing', 'Owner Drawing');

  const PaymentVoucherType(this.dbValue, this.displayName);

  final String dbValue;
  final String displayName;

  static PaymentVoucherType parse(String value) {
    return PaymentVoucherType.values.firstWhere(
      (e) =>
          e.dbValue.toLowerCase() == value.toLowerCase() ||
          e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => throw ArgumentError.value(
        value,
        'PaymentVoucherType',
        'Unknown voucher type: $value',
      ),
    );
  }
}
