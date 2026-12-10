import 'package:supabase_flutter/supabase_flutter.dart';

import '../../accounting/journal_draft.dart';
import '../../database/app_database.dart';

/// Ensures real local master records exist remotely before their journal is sent.
abstract class RemoteFinancialReferences {
  Future<void> ensureForJournal(
    JournalEntryDraft? journal, {
    Map<String, dynamic> payload = const {},
  });
}

class SupabaseRemoteFinancialReferences implements RemoteFinancialReferences {
  const SupabaseRemoteFinancialReferences({
    required this.db,
    required this.client,
  });

  final AppDatabase db;
  final SupabaseClient client;

  /// Backfills real master records from an existing installation for a new one.
  /// Existing remote rows are preserved; metadata conflicts need separate review.
  Future<void> publishAllMasters() async {
    await ensureForJournal(null);
    final dealerId = client.auth.currentUser!.id;
    for (final account in await db.select(db.bankAccounts).get()) {
      if (account.dealerId.toLowerCase() != dealerId) continue;
      await client
          .from('bank_accounts')
          .upsert(
            {
              'id': account.id,
              'dealer_id': dealerId,
              'account_type': account.accountType,
              'account_label': account.accountLabel,
              'bank_name': account.bankName,
              'account_number': account.accountNumber,
              'iban': account.iban,
              'branch_name': account.branchName,
              'is_system_cash': account.isSystemCash,
              'archived_at': account.archivedAt?.toUtc().toIso8601String(),
              'created_at': account.createdAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }
    for (final party in await db.select(db.parties).get()) {
      if (party.dealerId.toLowerCase() != dealerId) continue;
      await client
          .from('parties')
          .upsert(
            {
              'id': party.id,
              'dealer_id': dealerId,
              'name': party.name,
              'normalized_name': party.normalizedName,
              'phone': party.phone,
              'email': party.email,
              'address': party.address,
              'notes': party.notes,
              'is_supplier': party.isSupplier,
              'is_customer': party.isCustomer,
              'is_transporter': party.isTransporter,
              'is_miner': party.isMiner,
              'is_service_provider': party.isServiceProvider,
              'archived_at': party.archivedAt?.toUtc().toIso8601String(),
              'created_at': party.createdAt.toUtc().toIso8601String(),
              'updated_at': party.updatedAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }
    final localProfile = await (db.select(
      db.dealerProfiles,
    )..where((p) => p.id.equals(dealerId))).getSingleOrNull();
    final ownedDeals = await (db.select(
      db.deals,
    )..where((d) => d.dealerId.equals(dealerId))).get();
    final ownedDealIds = ownedDeals.map((deal) => deal.id).toSet();
    final ownedPurchases = (await db.select(db.purchases).get()).where(
      (purchase) => ownedDealIds.contains(purchase.dealId),
    );
    final referencedTrucks = ownedPurchases
        .map((purchase) => purchase.truckId)
        .whereType<String>()
        .toSet();
    final referencedDrivers = ownedPurchases
        .map((purchase) => purchase.driverId)
        .whereType<String>()
        .toSet();
    for (final truck in await db.select(db.trucks).get()) {
      if (localProfile == null && !referencedTrucks.contains(truck.id)) {
        continue;
      }
      await client
          .from('trucks')
          .upsert(
            {
              'id': truck.id,
              'dealer_id': dealerId,
              'plate_number': truck.plateNumber,
              'notes': truck.notes,
              'archived_at': truck.archivedAt?.toUtc().toIso8601String(),
              'created_at': truck.createdAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }
    for (final driver in await db.select(db.drivers).get()) {
      if (localProfile == null && !referencedDrivers.contains(driver.id)) {
        continue;
      }
      await client
          .from('drivers')
          .upsert(
            {
              'id': driver.id,
              'dealer_id': dealerId,
              'name': driver.name,
              'phone': driver.phone,
              'cnic': driver.cnic,
              'notes': driver.notes,
              'archived_at': driver.archivedAt?.toUtc().toIso8601String(),
              'created_at': driver.createdAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }
  }

  @override
  Future<void> ensureForJournal(
    JournalEntryDraft? journal, {
    Map<String, dynamic> payload = const {},
  }) async {
    final dealerId = client.auth.currentUser?.id;
    if (dealerId == null) {
      throw StateError('Sign in before synchronizing financial operations.');
    }

    // The profile is a parent FK for every remote master. Never invent one.
    final existingProfile = await client
        .from('dealer_profiles')
        .select('id')
        .eq('id', dealerId)
        .maybeSingle();
    if (existingProfile == null) {
      final profile = await (db.select(
        db.dealerProfiles,
      )..where((p) => p.id.equals(dealerId))).getSingleOrNull();
      if (profile == null) {
        throw StateError('Dealer profile is missing locally and remotely.');
      }
      await client
          .from('dealer_profiles')
          .upsert(
            {
              'id': profile.id,
              'business_name': profile.businessName,
              'contact_phone': profile.contactPhone,
              'address': profile.address,
              'currency': profile.currency,
              'weight_unit': profile.weightUnit,
              'created_at': profile.createdAt.toUtc().toIso8601String(),
              'updated_at': profile.updatedAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }

    final accountIds = (journal?.lines ?? const <JournalLineDraft>[])
        .map((line) => line.accountId?.value.toLowerCase())
        .whereType<String>()
        .toSet();
    final partyIds = (journal?.lines ?? const <JournalLineDraft>[])
        .map((line) => line.partyId?.value.toLowerCase())
        .whereType<String>()
        .toSet();

    for (final id in accountIds) {
      final account = await (db.select(
        db.bankAccounts,
      )..where((a) => a.id.equals(id))).getSingleOrNull();
      if (account == null || account.dealerId.toLowerCase() != dealerId) {
        throw StateError(
          'Referenced owned account is missing or has another dealer.',
        );
      }
      await client
          .from('bank_accounts')
          .upsert(
            {
              'id': account.id,
              'dealer_id': dealerId,
              'account_type': account.accountType,
              'account_label': account.accountLabel,
              'bank_name': account.bankName,
              'account_number': account.accountNumber,
              'iban': account.iban,
              'branch_name': account.branchName,
              'is_system_cash': account.isSystemCash,
              'archived_at': account.archivedAt?.toUtc().toIso8601String(),
              'created_at': account.createdAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }

    for (final id in partyIds) {
      final party = await (db.select(
        db.parties,
      )..where((p) => p.id.equals(id))).getSingleOrNull();
      if (party == null || party.dealerId.toLowerCase() != dealerId) {
        throw StateError('Referenced party is missing or has another dealer.');
      }
      await client
          .from('parties')
          .upsert(
            {
              'id': party.id,
              'dealer_id': dealerId,
              'name': party.name,
              'normalized_name': party.normalizedName,
              'phone': party.phone,
              'email': party.email,
              'address': party.address,
              'notes': party.notes,
              'is_supplier': party.isSupplier,
              'is_customer': party.isCustomer,
              'is_transporter': party.isTransporter,
              'is_miner': party.isMiner,
              'is_service_provider': party.isServiceProvider,
              'archived_at': party.archivedAt?.toUtc().toIso8601String(),
              'created_at': party.createdAt.toUtc().toIso8601String(),
              'updated_at': party.updatedAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }

    final truckId = payload['truck_id']?.toString();
    if (truckId != null && truckId.isNotEmpty) {
      final truck = await (db.select(
        db.trucks,
      )..where((t) => t.id.equals(truckId))).getSingleOrNull();
      if (truck == null) {
        throw StateError('Referenced truck is missing locally.');
      }
      await client
          .from('trucks')
          .upsert(
            {
              'id': truck.id,
              'dealer_id': dealerId,
              'plate_number': truck.plateNumber,
              'notes': truck.notes,
              'archived_at': truck.archivedAt?.toUtc().toIso8601String(),
              'created_at': truck.createdAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }

    final driverId = payload['driver_id']?.toString();
    if (driverId != null && driverId.isNotEmpty) {
      final driver = await (db.select(
        db.drivers,
      )..where((d) => d.id.equals(driverId))).getSingleOrNull();
      if (driver == null) {
        throw StateError('Referenced driver is missing locally.');
      }
      await client
          .from('drivers')
          .upsert(
            {
              'id': driver.id,
              'dealer_id': dealerId,
              'name': driver.name,
              'phone': driver.phone,
              'cnic': driver.cnic,
              'notes': driver.notes,
              'archived_at': driver.archivedAt?.toUtc().toIso8601String(),
              'created_at': driver.createdAt.toUtc().toIso8601String(),
            },
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    }
  }
}
