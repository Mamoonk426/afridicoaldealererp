import '../../../core/identity/identifiers.dart';

class Driver {
  const Driver({
    required this.id,
    required this.name,
    required this.createdAt,
    this.phone,
    this.cnic,
    this.notes,
    this.archivedAt,
  });

  final DriverId id;
  final String name;
  final String? phone;
  final String? cnic;
  final String? notes;
  final DateTime? archivedAt;
  final DateTime createdAt;

  bool get isArchived => archivedAt != null;
}
