import 'package:flutter/foundation.dart';

/// Business profile and regional preferences for the coal trading dealership.
///
/// Invariants (CT-021 / PRD §4):
/// - Business currency is strictly fixed to Pakistani Rupee ('PKR').
/// - Coal measurement weight unit is strictly fixed to Metric Tons ('MT').
/// - Profile updates are pure metadata changes and never post journal lines or alter ledgers.
@immutable
class DealerProfile {
  const DealerProfile({
    required this.id,
    required this.businessName,
    this.contactPhone,
    this.address,
    this.currency = 'PKR',
    this.weightUnit = 'MT',
    required this.createdAt,
    required this.updatedAt,
  });

  /// The unique UUID of the dealer profile.
  final String id;

  /// Legal trading or trade name (e.g., 'Afridi Coal Traders').
  final String businessName;

  /// Primary business contact telephone number.
  final String? contactPhone;

  /// Business office, yard or registered address.
  final String? address;

  /// Fixed baseline currency (PKR).
  final String currency;

  /// Fixed baseline weight unit (MT).
  final String weightUnit;

  /// Timestamp when the profile was initialized.
  final DateTime createdAt;

  /// Timestamp when the profile was last modified.
  final DateTime updatedAt;

  /// Validates profile invariants before persistence.
  void validate() {
    if (businessName.trim().isEmpty) {
      throw ArgumentError.value(
        businessName,
        'businessName',
        'Business name cannot be empty.',
      );
    }
    if (currency != 'PKR') {
      throw ArgumentError.value(
        currency,
        'currency',
        'Currency baseline is strictly fixed to PKR.',
      );
    }
    if (weightUnit != 'MT') {
      throw ArgumentError.value(
        weightUnit,
        'weightUnit',
        'Weight unit baseline is strictly fixed to MT.',
      );
    }
  }

  DealerProfile copyWith({
    String? id,
    String? businessName,
    String? contactPhone,
    String? address,
    String? currency,
    String? weightUnit,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DealerProfile(
      id: id ?? this.id,
      businessName: businessName ?? this.businessName,
      contactPhone: contactPhone ?? this.contactPhone,
      address: address ?? this.address,
      currency: currency ?? this.currency,
      weightUnit: weightUnit ?? this.weightUnit,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DealerProfile &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          businessName == other.businessName &&
          contactPhone == other.contactPhone &&
          address == other.address &&
          currency == other.currency &&
          weightUnit == other.weightUnit;

  @override
  int get hashCode => Object.hash(
    id,
    businessName,
    contactPhone,
    address,
    currency,
    weightUnit,
  );

  @override
  String toString() =>
      'DealerProfile(id: $id, businessName: $businessName, currency: $currency, weightUnit: $weightUnit)';
}
