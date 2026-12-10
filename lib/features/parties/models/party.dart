import 'package:flutter/foundation.dart';

import '../../../core/identity/identifiers.dart';

/// Trading party aggregate root participating in purchase, sale, transport or mining.
///
/// Invariants (CT-022 / PRD-PARTY-01):
/// - A party is identified by an immutable UUID [PartyId].
/// - Single unified party identity for both buying and selling (no separate customer/supplier tables).
/// - Mandatory fields: name, phone, address, notes. Email is optional (MD-01).
/// - Deleting a party referenced in historical financial records is strictly forbidden.
@immutable
class Party {
  const Party({
    required this.id,
    required this.dealerId,
    required this.name,
    required this.normalizedName,
    this.phone,
    this.email,
    this.address,
    this.notes,
    this.isSupplier = true,
    this.isCustomer = true,
    this.isTransporter = false,
    this.isMiner = false,
    this.isServiceProvider = false,
    this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Unique UUID of the party.
  final PartyId id;

  /// The dealer who owns this master record.
  final String dealerId;

  /// Business or individual legal name.
  final String name;

  /// Search-normalized name (lowercase, trimmed).
  final String normalizedName;

  /// Primary contact phone number.
  final String? phone;

  /// Contact email (explicitly optional).
  final String? email;

  /// Physical or office address.
  final String? address;

  /// Contextual notes / remarks.
  final String? notes;

  /// Whether party acts as coal supplier.
  final bool isSupplier;

  /// Whether party acts as coal customer.
  final bool isCustomer;

  /// Whether party provides transport services.
  final bool isTransporter;

  /// Whether party operates a mine / pit.
  final bool isMiner;

  /// Whether party is a service provider eligible for on-account direct expenses.
  final bool isServiceProvider;

  /// Soft-delete timestamp if archived.
  final DateTime? archivedAt;

  /// Creation timestamp.
  final DateTime createdAt;

  /// Last modification timestamp.
  final DateTime updatedAt;

  /// Whether this party is currently active (not archived).
  bool get isActive => archivedAt == null;

  /// Whether this party uses payee balance terminology ("We owe" / "Advance").
  bool get isPayeeRole =>
      isTransporter || isServiceProvider || (isSupplier && !isCustomer);

  /// Whether payments can be made to this party from the ledger screen.
  bool get canReceivePayments =>
      isSupplier || isTransporter || isServiceProvider || !isCustomer;

  /// Normalizes a human-entered party name for search and duplicate detection.
  static String normalize(String input) {
    return input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Validates party invariants before persistence.
  void validate() {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'Party name cannot be empty.');
    }
  }

  Party copyWith({
    PartyId? id,
    String? dealerId,
    String? name,
    String? normalizedName,
    String? phone,
    String? email,
    String? address,
    String? notes,
    bool? isSupplier,
    bool? isCustomer,
    bool? isTransporter,
    bool? isMiner,
    bool? isServiceProvider,
    DateTime? archivedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Party(
      id: id ?? this.id,
      dealerId: dealerId ?? this.dealerId,
      name: name ?? this.name,
      normalizedName: normalizedName ?? this.normalizedName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      isSupplier: isSupplier ?? this.isSupplier,
      isCustomer: isCustomer ?? this.isCustomer,
      isTransporter: isTransporter ?? this.isTransporter,
      isMiner: isMiner ?? this.isMiner,
      isServiceProvider: isServiceProvider ?? this.isServiceProvider,
      archivedAt: archivedAt ?? this.archivedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Party && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Party(id: $id, name: $name, phone: $phone)';
}
