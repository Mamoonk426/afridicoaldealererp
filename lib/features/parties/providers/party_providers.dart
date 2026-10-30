import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' hide Party;
import '../../../core/identity/identity_providers.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../models/party.dart';
import '../services/party_service.dart';

export '../models/party.dart';
export '../services/party_service.dart';

/// Provider for [PartyService].
final partyServiceProvider = Provider<PartyService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final uuidService = ref.watch(uuidServiceProvider);
  final supabase = ref.watch(supabaseClientProvider);
  return PartyService(
    database: db,
    uuidService: uuidService,
    supabaseClient: supabase,
  );
});

/// Stream of all active (non-archived) trading parties.
final partiesStreamProvider = StreamProvider<List<Party>>((ref) {
  final service = ref.watch(partyServiceProvider);
  return service.watchParties(includeArchived: false);
});

/// Stream of all trading parties including archived records.
final allPartiesStreamProvider = StreamProvider<List<Party>>((ref) {
  final service = ref.watch(partyServiceProvider);
  return service.watchParties(includeArchived: true);
});

/// Search filter text for parties screen.
final partySearchQueryProvider = StateProvider<String>((ref) => '');

/// Role filter for parties screen: null (all), 'supplier', 'customer', 'transporter', 'miner'.
final partyRoleFilterProvider = StateProvider<String?>((ref) => null);

/// Filtered parties provider combining search query and role filter.
final filteredPartiesProvider = Provider<AsyncValue<List<Party>>>((ref) {
  final partiesAsync = ref.watch(partiesStreamProvider);
  final query = ref.watch(partySearchQueryProvider).trim().toLowerCase();
  final roleFilter = ref.watch(partyRoleFilterProvider);

  return partiesAsync.when(
    loading: () => const AsyncLoading(),
    error: (err, st) => AsyncError(err, st),
    data: (parties) {
      var list = parties;

      // Filter by search text (name, phone, address)
      if (query.isNotEmpty) {
        list = list.where((p) {
          return p.normalizedName.contains(query) ||
              p.name.toLowerCase().contains(query) ||
              (p.phone?.toLowerCase().contains(query) ?? false) ||
              (p.address?.toLowerCase().contains(query) ?? false);
        }).toList();
      }

      // Filter by operational role
      if (roleFilter != null) {
        list = list.where((p) {
          switch (roleFilter) {
            case 'supplier':
              return p.isSupplier;
            case 'customer':
              return p.isCustomer;
            case 'transporter':
              return p.isTransporter;
            case 'miner':
              return p.isMiner;
            default:
              return true;
          }
        }).toList();
      }

      return AsyncData(list);
    },
  );
});
