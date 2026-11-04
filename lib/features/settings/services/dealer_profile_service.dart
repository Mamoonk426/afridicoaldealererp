import 'dart:developer' as developer;

import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/identity/uuid_service.dart';
import '../../../core/sync/services/mutable_record_sync.dart';
import '../models/dealer_profile.dart';

/// Service managing dealer business profile and baseline preferences.
///
/// Invariants (CT-021):
/// - Manages legal trade identity, contact phone, and business address.
/// - Fixed baseline currency (PKR) and coal weight unit (MT).
/// - Pure metadata management: profile changes never post journal entries or modify financial ledgers.
class DealerProfileService {
  DealerProfileService({
    required AppDatabase database,
    required this.uuidService,
    SupabaseClient? supabaseClient,
  }) : _db = database,
       _mutable = MutableRecordSync(database),
       _supabase = supabaseClient;

  final AppDatabase _db;
  final MutableRecordSync _mutable;
  final UuidService uuidService;
  final SupabaseClient? _supabase;

  static const String defaultProfileId = '00000000-0000-0000-0000-000000000001';
  static const String defaultBusinessName = 'Afridi Coal Traders';
  static const String defaultContactPhone = '+92 300 1234567';
  static const String defaultAddress =
      'Industrial Area, Ring Road, Peshawar, Pakistan';

  /// Fetches the active dealer profile or creates the baseline profile if none exists.
  Future<DealerProfile> getProfile() async {
    final currentUserId = _supabase?.auth.currentUser?.id;
    final rows = await _db.select(_db.dealerProfiles).get();

    if (rows.isNotEmpty) {
      final matching = currentUserId != null
          ? rows.firstWhere(
              (r) => r.id == currentUserId,
              orElse: () => rows.first,
            )
          : rows.first;

      final effectiveId =
          (currentUserId != null && matching.id == defaultProfileId)
          ? currentUserId
          : matching.id;

      final profile = DealerProfile(
        id: effectiveId,
        businessName: matching.businessName,
        contactPhone: matching.contactPhone,
        address: matching.address,
        currency: matching.currency,
        weightUnit: matching.weightUnit,
        createdAt: matching.createdAt,
        updatedAt: matching.updatedAt,
      );

      return profile;
    }

    // Initialize baseline profile
    final now = DateTime.now();
    final newId = currentUserId ?? defaultProfileId;

    final initialProfile = DealerProfile(
      id: newId,
      businessName: defaultBusinessName,
      contactPhone: defaultContactPhone,
      address: defaultAddress,
      currency: 'PKR',
      weightUnit: 'MT',
      createdAt: now,
      updatedAt: now,
    );

    await _db
        .into(_db.dealerProfiles)
        .insert(
          DealerProfilesCompanion(
            id: Value(initialProfile.id),
            businessName: Value(initialProfile.businessName),
            contactPhone: Value(initialProfile.contactPhone),
            address: Value(initialProfile.address),
            currency: Value(initialProfile.currency),
            weightUnit: Value(initialProfile.weightUnit),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

    await _syncWithRemote(initialProfile);
    return initialProfile;
  }

  /// Updates dealer profile metadata without any financial side-effects.
  Future<DealerProfile> updateProfile({
    required String businessName,
    String? contactPhone,
    String? address,
  }) async {
    final current = await getProfile();

    final trimmedName = businessName.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(
        businessName,
        'businessName',
        'Business name cannot be empty.',
      );
    }

    final now = DateTime.now();
    final updated = current.copyWith(
      businessName: trimmedName,
      contactPhone: contactPhone?.trim(),
      address: address?.trim(),
      updatedAt: now,
    );
    updated.validate();

    await _db.transaction(() async {
      await (_db.update(
        _db.dealerProfiles,
      )..where((tbl) => tbl.id.equals(current.id))).write(
        DealerProfilesCompanion(
          businessName: Value(updated.businessName),
          contactPhone: Value(updated.contactPhone),
          address: Value(updated.address),
          currency: const Value('PKR'),
          weightUnit: const Value('MT'),
          updatedAt: Value(now),
        ),
      );
      final row = await (_db.select(
        _db.dealerProfiles,
      )..where((p) => p.id.equals(current.id))).getSingle();
      await _mutable.queue(
        dealerId: current.id,
        type: 'DEALER_PROFILE',
        id: current.id,
        record: row.toJson(),
      );
    });

    return updated;
  }

  Future<void> _syncWithRemote(DealerProfile profile) async {
    final client = _supabase;
    if (client == null || client.auth.currentUser == null) return;

    try {
      await client.from('dealer_profiles').upsert({
        'id': profile.id,
        'business_name': profile.businessName,
        'contact_phone': profile.contactPhone,
        'address': profile.address,
        'currency': profile.currency,
        'weight_unit': profile.weightUnit,
        'updated_at': profile.updatedAt.toIso8601String(),
      });
    } catch (e) {
      developer.log(
        'Remote dealer profile sync skipped: $e',
        name: 'DealerProfileService',
      );
    }
  }
}
