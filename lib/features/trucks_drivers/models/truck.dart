import '../../../core/identity/identifiers.dart';

class Truck {
  const Truck({
    required this.id,
    required this.plateNumber,
    required this.createdAt,
    this.notes,
    this.archivedAt,
  });

  final TruckId id;
  final String plateNumber;
  final String? notes;
  final DateTime? archivedAt;
  final DateTime createdAt;

  bool get isArchived => archivedAt != null;
}
