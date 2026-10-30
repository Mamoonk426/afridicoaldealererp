import 'package:flutter/foundation.dart';

final _uuidRegex = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
);

/// Base strongly-typed UUID identifier enforcing RFC 4122 compliance.
abstract class UuidIdentifier {
  const UuidIdentifier(this.value);

  final String value;

  static void validate(String value, String typeName) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, typeName, '$typeName cannot be empty.');
    }
    if (!_uuidRegex.hasMatch(value)) {
      throw ArgumentError.value(
        value,
        typeName,
        '$typeName must be a valid RFC 4122 UUID. Got: "$value"',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UuidIdentifier &&
          runtimeType == other.runtimeType &&
          value.toLowerCase() == other.value.toLowerCase();

  @override
  int get hashCode => value.toLowerCase().hashCode;

  @override
  String toString() => value.toLowerCase();
}

/// Unique ID for a discrete business command / sync event.
@immutable
class OperationId extends UuidIdentifier {
  OperationId(super.value) {
    UuidIdentifier.validate(value, 'OperationId');
  }
}

/// Unique ID for a Deal aggregate root.
@immutable
class DealId extends UuidIdentifier {
  DealId(super.value) {
    UuidIdentifier.validate(value, 'DealId');
  }
}

/// Unique ID for a Purchase record.
@immutable
class PurchaseId extends UuidIdentifier {
  PurchaseId(super.value) {
    UuidIdentifier.validate(value, 'PurchaseId');
  }
}

/// Unique ID for a Sale record.
@immutable
class SaleId extends UuidIdentifier {
  SaleId(super.value) {
    UuidIdentifier.validate(value, 'SaleId');
  }
}

/// Unique ID for a Party (Supplier, Customer, Transporter, Miner).
@immutable
class PartyId extends UuidIdentifier {
  PartyId(super.value) {
    UuidIdentifier.validate(value, 'PartyId');
  }
}

/// Unique ID for a Bank or Cash Account.
@immutable
class AccountId extends UuidIdentifier {
  AccountId(super.value) {
    UuidIdentifier.validate(value, 'AccountId');
  }
}

/// Unique ID for a Truck entity.
@immutable
class TruckId extends UuidIdentifier {
  TruckId(super.value) {
    UuidIdentifier.validate(value, 'TruckId');
  }
}

/// Unique ID for a Driver entity.
@immutable
class DriverId extends UuidIdentifier {
  DriverId(super.value) {
    UuidIdentifier.validate(value, 'DriverId');
  }
}

/// Unique ID for a Voucher (Payment, Expense, Drawing).
@immutable
class VoucherId extends UuidIdentifier {
  VoucherId(super.value) {
    UuidIdentifier.validate(value, 'VoucherId');
  }
}

/// Unique ID for a Journal Entry header.
@immutable
class JournalEntryId extends UuidIdentifier {
  JournalEntryId(super.value) {
    UuidIdentifier.validate(value, 'JournalEntryId');
  }
}

/// Unique ID for an installed Device.
@immutable
class DeviceId extends UuidIdentifier {
  DeviceId(super.value) {
    UuidIdentifier.validate(value, 'DeviceId');
  }
}

/// Unique ID for a Weighment record.
@immutable
class WeighmentId extends UuidIdentifier {
  WeighmentId(super.value) {
    UuidIdentifier.validate(value, 'WeighmentId');
  }
}

/// Unique ID for a confirmed Delivery record (CT-062).
@immutable
class DeliveryId extends UuidIdentifier {
  DeliveryId(super.value) {
    UuidIdentifier.validate(value, 'DeliveryId');
  }
}

