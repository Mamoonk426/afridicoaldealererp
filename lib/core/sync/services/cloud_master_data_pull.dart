import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/app_database.dart';
import 'mutable_record_sync.dart';

/// Downloads real, owner-scoped master rows before financial event replay.
abstract class CloudMasterDataPull {
  Future<void> pull({required String dealerId});
}

class SupabaseCloudMasterDataPull implements CloudMasterDataPull {
  const SupabaseCloudMasterDataPull({required this.db, required this.client});

  final AppDatabase db;
  final SupabaseClient client;

  Future<List<Map<String, dynamic>>> _all(String table, String dealerId) async {
    final result = <Map<String, dynamic>>[];
    const pageSize = 500;
    for (var start = 0; ; start += pageSize) {
      final page = await client
          .from(table)
          .select()
          .eq('dealer_id', dealerId)
          .order('id')
          .range(start, start + pageSize - 1);
      result.addAll(page);
      if (page.length < pageSize) break;
    }
    return result;
  }

  DateTime _time(Object? value) => DateTime.parse(value as String);

  Future<bool> _wasDeleted(String type, String id) async {
    final key = MutableRecordSync.streamName(type, id);
    final row = await (db.select(
      db.syncWatermarks,
    )..where((w) => w.streamName.equals(key))).getSingleOrNull();
    return row?.lastCursor == 'deleted';
  }

  @override
  Future<void> pull({required String dealerId}) async {
    if (client.auth.currentUser?.id != dealerId) {
      throw StateError('Cloud master data owner does not match the session.');
    }

    final profile = await client
        .from('dealer_profiles')
        .select()
        .eq('id', dealerId)
        .maybeSingle();
    if (profile == null) {
      throw StateError('Dealer profile is missing from Supabase.');
    }
    final parties = await _all('parties', dealerId);
    final accounts = await _all('bank_accounts', dealerId);
    final trucks = await _all('trucks', dealerId);
    final drivers = await _all('drivers', dealerId);

    await db.transaction(() async {
      await db
          .into(db.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: dealerId,
              businessName: profile['business_name'] as String,
              contactPhone: Value(profile['contact_phone'] as String?),
              address: Value(profile['address'] as String?),
              currency: Value(profile['currency'] as String),
              weightUnit: Value(profile['weight_unit'] as String),
              createdAt: _time(profile['created_at']),
              updatedAt: _time(profile['updated_at']),
            ),
            mode: InsertMode.insertOrIgnore,
          );
      for (final row in parties) {
        if (await _wasDeleted('PARTY', row['id'] as String)) continue;
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: row['id'] as String,
                dealerId: dealerId,
                name: row['name'] as String,
                normalizedName: row['normalized_name'] as String,
                phone: Value(row['phone'] as String?),
                email: Value(row['email'] as String?),
                address: Value(row['address'] as String?),
                notes: Value(row['notes'] as String?),
                isSupplier: Value(row['is_supplier'] as bool),
                isCustomer: Value(row['is_customer'] as bool),
                isTransporter: Value(row['is_transporter'] as bool),
                isMiner: Value(row['is_miner'] as bool),
                isServiceProvider: Value(
                  (row['is_service_provider'] as bool?) ?? false,
                ),
                archivedAt: Value(
                  row['archived_at'] == null ? null : _time(row['archived_at']),
                ),
                createdAt: _time(row['created_at']),
                updatedAt: _time(row['updated_at']),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      for (final row in accounts) {
        if (await _wasDeleted('BANK_ACCOUNT', row['id'] as String)) continue;
        await db
            .into(db.bankAccounts)
            .insert(
              BankAccountsCompanion.insert(
                id: row['id'] as String,
                dealerId: dealerId,
                accountType: row['account_type'] as String,
                accountLabel: row['account_label'] as String,
                bankName: Value(row['bank_name'] as String?),
                accountNumber: Value(row['account_number'] as String?),
                iban: Value(row['iban'] as String?),
                branchName: Value(row['branch_name'] as String?),
                isSystemCash: Value(row['is_system_cash'] as bool),
                archivedAt: Value(
                  row['archived_at'] == null ? null : _time(row['archived_at']),
                ),
                createdAt: _time(row['created_at']),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      for (final row in trucks) {
        if (await _wasDeleted('TRUCK', row['id'] as String)) continue;
        await db
            .into(db.trucks)
            .insert(
              TrucksCompanion.insert(
                id: row['id'] as String,
                plateNumber: row['plate_number'] as String,
                notes: Value(row['notes'] as String?),
                archivedAt: Value(
                  row['archived_at'] == null ? null : _time(row['archived_at']),
                ),
                createdAt: _time(row['created_at']),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      for (final row in drivers) {
        if (await _wasDeleted('DRIVER', row['id'] as String)) continue;
        await db
            .into(db.drivers)
            .insert(
              DriversCompanion.insert(
                id: row['id'] as String,
                name: row['name'] as String,
                phone: Value(row['phone'] as String?),
                cnic: Value(row['cnic'] as String?),
                notes: Value(row['notes'] as String?),
                archivedAt: Value(
                  row['archived_at'] == null ? null : _time(row['archived_at']),
                ),
                createdAt: _time(row['created_at']),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    });
  }
}
