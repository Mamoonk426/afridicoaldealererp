/// Physical destination delivery status for a coal deal dispatch (CT-062).
enum DeliveryStatus {
  confirmed('confirmed', 'Confirmed Delivered'),
  deliveredWithShortage('delivered_with_shortage', 'Delivered with Shortage'),
  shortageApproved('shortage_approved', 'Shortage Approved & Posted'),
  partial('partial', 'Partial Delivery'),
  rejected('rejected', 'Delivery Rejected');

  const DeliveryStatus(this.dbValue, this.displayName);

  final String dbValue;
  final String displayName;

  static DeliveryStatus fromDbValue(String value) {
    switch (value.toLowerCase()) {
      case 'confirmed':
      case 'delivered':
        return DeliveryStatus.confirmed;
      case 'delivered_with_shortage':
      case 'shortage':
        return DeliveryStatus.deliveredWithShortage;
      case 'shortage_approved':
      case 'shortageapproved':
        return DeliveryStatus.shortageApproved;
      case 'partial':
        return DeliveryStatus.partial;
      case 'rejected':
        return DeliveryStatus.rejected;
      default:
        return DeliveryStatus.confirmed;
    }
  }
}
