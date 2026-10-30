import 'dart:developer' as developer;

import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/database/app_database.dart' hide Party;
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../models/party.dart';

/// Service managing unified trading party operations and cascade deletion prevention.
///
/// Invariants (CT-022):
/// - Unified party model: a party can be selected for both purchase and sale.
/// - Hard cascade guard: deleting a party referenced in purchases, sales, or vouchers is strictly prevented.
/// - Soft archive allows hiding inactive parties without breaking transaction integrity.
class PartyService {
  PartyService({
    required AppDatabase database,
    required this.uuidService,
    SupabaseClient? supabaseClient,
    String? dealerId,
  }) : _db = database,
       _supabase = supabaseClient,
       _dealerId = dealerId ?? '00000000-0000-0000-0000-000000000001';

  final AppDatabase _db;
  final UuidService uuidService;
  final SupabaseClient? _supabase;
  final String _dealerId;

  String get dealerId => _supabase?.auth.currentUser?.id ?? _dealerId;

  /// Streams parties ordered by name, optionally filtering archived ones.
  Stream<List<Party>> watchParties({bool includeArchived = false}) {
    final query = _db.select(_db.parties);
    if (!includeArchived) {
      query.where((tbl) => tbl.archivedAt.isNull());
    }
    query.orderBy([(tbl) => OrderingTerm.asc(tbl.name)]);

    return query.watch().map((rows) => rows.map(_mapRowToModel).toList());
  }

  /// Fetches all parties once, optionally including archived records.
  Future<List<Party>> getParties({bool includeArchived = false}) async {
    final query = _db.select(_db.parties);
    if (!includeArchived) {
      query.where((tbl) => tbl.archivedAt.isNull());
    }
    query.orderBy([(tbl) => OrderingTerm.asc(tbl.name)]);

    final rows = await query.get();
    return rows.map(_mapRowToModel).toList();
  }

  /// Fetches a single party by its UUID.
  Future<Party?> getPartyById(PartyId id) async {
    final rows = await (_db.select(
      _db.parties,
    )..where((tbl) => tbl.id.equals(id.value))).get();
    if (rows.isEmpty) return null;
    return _mapRowToModel(rows.first);
  }

  /// Searches existing active parties for potential duplicates based on normalized name matching (CT-023 / MD-02).
  ///
  /// Criteria:
  /// - Exact match on [Party.normalize]
  /// - Substring match when normalized query or target length >= 4
  /// - Significant word token overlap (tokens >= 3 chars)
  ///
  /// Invariant:
  /// - Returns matches for deliberate user warning only.
  /// - Never performs automatic merge or overrides distinct UUIDs.
  Future<List<Party>> findPotentialDuplicates({
    required String name,
    PartyId? excludePartyId,
  }) async {
    final normalized = Party.normalize(name);
    if (normalized.length < 2) return [];

    final allParties = await getParties(includeArchived: false);
    final inputTokens = normalized
        .split(' ')
        .where((t) => t.length >= 3)
        .toSet();

    return allParties.where((party) {
      if (excludePartyId != null && party.id == excludePartyId) {
        return false;
      }

      final partyNorm = party.normalizedName;

      // 1. Exact match on normalized form
      if (partyNorm == normalized) return true;

      // 2. Substring match
      if (normalized.length >= 4 && partyNorm.contains(normalized)) {
        return true;
      }
      if (partyNorm.length >= 4 && normalized.contains(partyNorm)) {
        return true;
      }

      // 3. Significant word token overlap (including sub-token matches like "madina" in "almadina")
      if (inputTokens.isNotEmpty) {
        final partyTokens = partyNorm
            .split(' ')
            .where((t) => t.length >= 3)
            .toSet();

        int matchedTokens = 0;
        for (final it in inputTokens) {
          for (final pt in partyTokens) {
            if (it == pt) {
              matchedTokens++;
              break;
            } else if (it.length >= 4 &&
                pt.length >= 4 &&
                (it.contains(pt) || pt.contains(it))) {
              matchedTokens++;
              break;
            }
          }
        }

        if (matchedTokens >= 2 ||
            (inputTokens.length <= 2 && matchedTokens >= 1)) {
          return true;
        }
      }

      return false;
    }).toList();
  }

  /// Creates a new unified trading party.
  Future<Party> createParty({
    required String name,
    String? phone,
    String? email,
    String? address,
    String? notes,
    bool isSupplier = true,
    bool isCustomer = true,
    bool isTransporter = false,
    bool isMiner = false,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const ValidationFailure(
        message: 'Party name is mandatory and cannot be empty.',
      );
    }

    final id = uuidService.generatePartyId();
    final normalized = Party.normalize(cleanName);
    final now = DateTime.now();

    final party = Party(
      id: id,
      dealerId: dealerId,
      name: cleanName,
      normalizedName: normalized,
      phone: phone?.trim(),
      email: email?.trim(),
      address: address?.trim(),
      notes: notes?.trim(),
      isSupplier: isSupplier,
      isCustomer: isCustomer,
      isTransporter: isTransporter,
      isMiner: isMiner,
      createdAt: now,
      updatedAt: now,
    );
    party.validate();

    // 1. Local SQLite insertion
    await _db
        .into(_db.parties)
        .insert(
          PartiesCompanion(
            id: Value(party.id.value),
            dealerId: Value(party.dealerId),
            name: Value(party.name),
            normalizedName: Value(party.normalizedName),
            phone: Value(party.phone),
            email: Value(party.email),
            address: Value(party.address),
            notes: Value(party.notes),
            isSupplier: Value(party.isSupplier),
            isCustomer: Value(party.isCustomer),
            isTransporter: Value(party.isTransporter),
            isMiner: Value(party.isMiner),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

    // 2. Remote Supabase insertion if online
    await _syncPartyRemote(party);

    return party;
  }

  /// Updates an existing party profile.
  Future<Party> updateParty({
    required PartyId id,
    required String name,
    String? phone,
    String? email,
    String? address,
    String? notes,
    bool? isSupplier,
    bool? isCustomer,
    bool? isTransporter,
    bool? isMiner,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const ValidationFailure(message: 'Party name cannot be empty.');
    }

    final current = await getPartyById(id);
    if (current == null) {
      throw ValidationFailure(message: 'Party with ID "$id" does not exist.');
    }

    final now = DateTime.now();
    final updated = current.copyWith(
      name: cleanName,
      normalizedName: Party.normalize(cleanName),
      phone: phone?.trim(),
      email: email?.trim(),
      address: address?.trim(),
      notes: notes?.trim(),
      isSupplier: isSupplier,
      isCustomer: isCustomer,
      isTransporter: isTransporter,
      isMiner: isMiner,
      updatedAt: now,
    );
    updated.validate();

    await (_db.update(
      _db.parties,
    )..where((tbl) => tbl.id.equals(id.value))).write(
      PartiesCompanion(
        name: Value(updated.name),
        normalizedName: Value(updated.normalizedName),
        phone: Value(updated.phone),
        email: Value(updated.email),
        address: Value(updated.address),
        notes: Value(updated.notes),
        isSupplier: Value(updated.isSupplier),
        isCustomer: Value(updated.isCustomer),
        isTransporter: Value(updated.isTransporter),
        isMiner: Value(updated.isMiner),
        updatedAt: Value(now),
      ),
    );

    await _syncPartyRemote(updated);
    return updated;
  }

  /// Checks whether this party is referenced in historical deals, purchases, sales, or vouchers.
  Future<bool> isPartyInUse(PartyId id) async {
    // 1. Check purchases
    final purchases =
        await (_db.select(_db.purchases)
              ..where((tbl) => tbl.supplierPartyId.equals(id.value))
              ..limit(1))
            .get();
    if (purchases.isNotEmpty) return true;

    // 2. Check sales
    final sales =
        await (_db.select(_db.sales)
              ..where((tbl) => tbl.customerPartyId.equals(id.value))
              ..limit(1))
            .get();
    if (sales.isNotEmpty) return true;

    // 3. Check payment vouchers
    final vouchers =
        await (_db.select(_db.paymentVouchers)
              ..where((tbl) => tbl.partyId.equals(id.value))
              ..limit(1))
            .get();
    if (vouchers.isNotEmpty) return true;

    // 4. Check journal lines
    final lines =
        await (_db.select(_db.journalLines)
              ..where((tbl) => tbl.partyId.equals(id.value))
              ..limit(1))
            .get();
    if (lines.isNotEmpty) return true;

    return false;
  }

  /// Deletes a party if and only if it has never been referenced in any recorded transaction.
  /// Throws [ValidationFailure] if the party has historical transactions (CT-022 Acceptance).
  Future<void> deleteParty(PartyId id) async {
    final party = await getPartyById(id);
    if (party == null) return;

    final inUse = await isPartyInUse(id);
    if (inUse) {
      throw ValidationFailure(
        message:
            'Cannot delete party "${party.name}" because it is referenced in historical transactions. '
            'Archive the party instead to hide it from selection while preserving accounting integrity.',
      );
    }

    // Delete from local SQLite
    await (_db.delete(
      _db.parties,
    )..where((tbl) => tbl.id.equals(id.value))).go();

    // Delete from Supabase if online
    if (_supabase != null && _supabase.auth.currentUser != null) {
      try {
        await _supabase.from('parties').delete().eq('id', id.value);
      } catch (e) {
        developer.log('Remote party deletion failed: $e', name: 'PartyService');
      }
    }
  }

  /// Soft-archives a party, hiding it from active pickers while preserving all transaction history.
  Future<Party> archiveParty(PartyId id) async {
    final now = DateTime.now();
    await (_db.update(_db.parties)..where((tbl) => tbl.id.equals(id.value)))
        .write(PartiesCompanion(archivedAt: Value(now), updatedAt: Value(now)));

    final updated = (await getPartyById(id))!;
    await _syncPartyRemote(updated);
    return updated;
  }

  /// Unarchives an archived party, restoring it to active selection.
  Future<Party> unarchiveParty(PartyId id) async {
    final now = DateTime.now();
    await (_db.update(
      _db.parties,
    )..where((tbl) => tbl.id.equals(id.value))).write(
      PartiesCompanion(archivedAt: const Value(null), updatedAt: Value(now)),
    );

    final updated = (await getPartyById(id))!;
    await _syncPartyRemote(updated);
    return updated;
  }

  Party _mapRowToModel(dynamic row) {
    return Party(
      id: PartyId(row.id),
      dealerId: row.dealerId,
      name: row.name,
      normalizedName: row.normalizedName,
      phone: row.phone,
      email: row.email,
      address: row.address,
      notes: row.notes,
      isSupplier: row.isSupplier,
      isCustomer: row.isCustomer,
      isTransporter: row.isTransporter,
      isMiner: row.isMiner,
      archivedAt: row.archivedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  Future<void> _syncPartyRemote(Party party) async {
    final client = _supabase;
    if (client == null || client.auth.currentUser == null) return;

    try {
      await client.from('parties').upsert({
        'id': party.id.value,
        'dealer_id': party.dealerId,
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
        'archived_at': party.archivedAt?.toIso8601String(),
        'updated_at': party.updatedAt.toIso8601String(),
      });
    } catch (e) {
      developer.log('Remote party sync failed: $e', name: 'PartyService');
    }
  }
}
