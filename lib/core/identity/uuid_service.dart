import 'package:uuid/uuid.dart';

import 'identifiers.dart';

/// Service responsible for generating and validating RFC 4122 v4 UUIDs.
class UuidService {
  const UuidService([Uuid? uuidGenerator])
    : _uuid = uuidGenerator ?? const Uuid();

  final Uuid _uuid;

  /// Generates a new cryptographically random RFC 4122 v4 UUID in lower-case format.
  String generate() => _uuid.v4().toLowerCase();

  /// Generates a strongly typed [OperationId] for transactional business actions and sync outbox events.
  OperationId generateOperationId() => OperationId(generate());

  OperationId generateDeterministicOperationId(String name) => OperationId(
    _uuid.v5(Uuid.NAMESPACE_URL, 'afridi-coal-erp:$name').toLowerCase(),
  );

  /// Generates a strongly typed [DealId].
  DealId generateDealId() => DealId(generate());

  /// Generates a strongly typed [PurchaseId].
  PurchaseId generatePurchaseId() => PurchaseId(generate());

  /// Generates a strongly typed [SaleId].
  SaleId generateSaleId() => SaleId(generate());

  /// Generates a strongly typed [PartyId].
  PartyId generatePartyId() => PartyId(generate());

  /// Generates a strongly typed [AccountId].
  AccountId generateAccountId() => AccountId(generate());

  /// Generates a strongly typed [TruckId].
  TruckId generateTruckId() => TruckId(generate());

  /// Generates a strongly typed [DriverId].
  DriverId generateDriverId() => DriverId(generate());

  /// Generates a strongly typed [VoucherId].
  VoucherId generateVoucherId() => VoucherId(generate());

  /// Generates a strongly typed [JournalEntryId].
  JournalEntryId generateJournalEntryId() => JournalEntryId(generate());

  /// Generates a strongly typed [DeviceId].
  DeviceId generateDeviceId() => DeviceId(generate());

  /// Checks if a string is a valid RFC 4122 UUID.
  bool isValid(String? value) {
    if (value == null) return false;
    try {
      UuidIdentifier.validate(value, 'UUID');
      return true;
    } catch (_) {
      return false;
    }
  }
}
