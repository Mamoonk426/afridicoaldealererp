import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accounting/projections_providers.dart';
import '../../../core/database/app_database.dart' hide Party;
import '../../../core/identity/identity_providers.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../../../core/types/pkr_amount.dart';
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

/// Role filter for parties screen: null (all), 'supplier', 'customer', 'transporter', 'miner', 'service_provider', 'payables'.
final partyRoleFilterProvider = StateProvider<String?>((ref) => null);

/// Payees eligible for on-account direct deal expenses (active transporters and service providers).
final eligibleExpensePayeesProvider = Provider<AsyncValue<List<Party>>>((ref) {
  final partiesAsync = ref.watch(partiesStreamProvider);
  return partiesAsync.whenData(
    (parties) => parties
        .where((p) => p.isActive && (p.isTransporter || p.isServiceProvider))
        .toList(),
  );
});

/// Summary of payable parties (negative signed balance) and total outstanding payable.
class PayablesSummary {
  const PayablesSummary({
    required this.parties,
    required this.balancesByPartyId,
    required this.totalOutstanding,
  });

  final List<Party> parties;
  final Map<String, PkrAmount> balancesByPartyId;
  final PkrAmount totalOutstanding;
}

/// Provides all active payees with a negative balance ("We owe") sorted by amount owed descending.
final partyPayablesSummaryProvider = Provider<AsyncValue<PayablesSummary>>((
  ref,
) {
  final partiesAsync = ref.watch(partiesStreamProvider);
  final balancesAsync = ref.watch(allPartyBalancesStreamProvider);

  return partiesAsync.when(
    loading: () => const AsyncLoading(),
    error: (err, st) => AsyncError(err, st),
    data: (parties) => balancesAsync.when(
      loading: () => const AsyncLoading(),
      error: (err, st) => AsyncError(err, st),
      data: (balancesMap) {
        final payableParties = <Party>[];
        final owedByParty = <String, PkrAmount>{};
        var totalOwedPaisa = 0;

        for (final party in parties) {
          final proj = balancesMap[party.id.value.toLowerCase()];
          final netPaisa = proj?.signedNetBalance.paisa ?? 0;
          if (netPaisa < 0) {
            payableParties.add(party);
            owedByParty[party.id.value.toLowerCase()] = PkrAmount.fromPaisa(
              -netPaisa,
            );
            totalOwedPaisa += -netPaisa;
          }
        }

        payableParties.sort((a, b) {
          final aOwed = owedByParty[a.id.value.toLowerCase()]?.paisa ?? 0;
          final bOwed = owedByParty[b.id.value.toLowerCase()]?.paisa ?? 0;
          return bOwed.compareTo(aOwed);
        });

        return AsyncData(
          PayablesSummary(
            parties: payableParties,
            balancesByPartyId: owedByParty,
            totalOutstanding: PkrAmount.fromPaisa(totalOwedPaisa),
          ),
        );
      },
    ),
  );
});

/// Filtered parties provider combining search query and role/payables filter.
final filteredPartiesProvider = Provider<AsyncValue<List<Party>>>((ref) {
  final roleFilter = ref.watch(partyRoleFilterProvider);
  final query = ref.watch(partySearchQueryProvider).trim().toLowerCase();

  final AsyncValue<List<Party>> sourceAsync = roleFilter == 'payables'
      ? ref.watch(partyPayablesSummaryProvider).whenData((s) => s.parties)
      : ref.watch(partiesStreamProvider);

  return sourceAsync.when(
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
      if (roleFilter != null && roleFilter != 'payables') {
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
            case 'service_provider':
              return p.isServiceProvider;
            default:
              return true;
          }
        }).toList();
      }

      return AsyncData(list);
    },
  );
});

class PartyFormState {
  const PartyFormState({
    this.isSupplier = true,
    this.isCustomer = true,
    this.isTransporter = false,
    this.isMiner = false,
    this.isServiceProvider = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.potentialDuplicates = const [],
  });

  final bool isSupplier;
  final bool isCustomer;
  final bool isTransporter;
  final bool isMiner;
  final bool isServiceProvider;
  final bool isSubmitting;
  final String? errorMessage;
  final List<Party> potentialDuplicates;

  PartyFormState copyWith({
    bool? isSupplier,
    bool? isCustomer,
    bool? isTransporter,
    bool? isMiner,
    bool? isServiceProvider,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    List<Party>? potentialDuplicates,
  }) => PartyFormState(
    isSupplier: isSupplier ?? this.isSupplier,
    isCustomer: isCustomer ?? this.isCustomer,
    isTransporter: isTransporter ?? this.isTransporter,
    isMiner: isMiner ?? this.isMiner,
    isServiceProvider: isServiceProvider ?? this.isServiceProvider,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    potentialDuplicates: potentialDuplicates ?? this.potentialDuplicates,
  );
}

class PartyFormController extends AutoDisposeNotifier<PartyFormState> {
  Timer? _duplicateDebounce;
  var _duplicateRequest = 0;
  var _initialized = false;

  @override
  PartyFormState build() {
    ref.onDispose(() => _duplicateDebounce?.cancel());
    return const PartyFormState();
  }

  void initialize(
    Party? party, {
    bool defaultSupplier = true,
    bool defaultCustomer = true,
    bool defaultTransporter = false,
    bool defaultMiner = false,
    bool defaultServiceProvider = false,
  }) {
    if (_initialized) return;
    _initialized = true;
    state = PartyFormState(
      isSupplier: party?.isSupplier ?? defaultSupplier,
      isCustomer: party?.isCustomer ?? defaultCustomer,
      isTransporter: party?.isTransporter ?? defaultTransporter,
      isMiner: party?.isMiner ?? defaultMiner,
      isServiceProvider: party?.isServiceProvider ?? defaultServiceProvider,
    );
  }

  void setSupplier(bool value) => state = state.copyWith(isSupplier: value);
  void setCustomer(bool value) => state = state.copyWith(isCustomer: value);
  void setTransporter(bool value) =>
      state = state.copyWith(isTransporter: value);
  void setMiner(bool value) => state = state.copyWith(isMiner: value);
  void setServiceProvider(bool value) =>
      state = state.copyWith(isServiceProvider: value);

  void searchPotentialDuplicates(String name, {Party? excluding}) {
    _duplicateDebounce?.cancel();
    final request = ++_duplicateRequest;
    final cleanName = name.trim();
    if (cleanName.length < 2) {
      state = state.copyWith(potentialDuplicates: const []);
      return;
    }

    _duplicateDebounce = Timer(const Duration(milliseconds: 250), () async {
      try {
        final duplicates = await ref
            .read(partyServiceProvider)
            .findPotentialDuplicates(
              name: cleanName,
              excludePartyId: excluding?.id,
            );
        if (request != _duplicateRequest) return;
        state = state.copyWith(potentialDuplicates: duplicates);
      } catch (_) {
        if (request == _duplicateRequest) {
          state = state.copyWith(potentialDuplicates: const []);
        }
      }
    });
  }

  Future<bool> submit({
    Party? existingParty,
    required String name,
    required String phone,
    required String email,
    required String address,
    required String notes,
  }) async {
    return (await submitAndReturn(
          existingParty: existingParty,
          name: name,
          phone: phone,
          email: email,
          address: address,
          notes: notes,
        )) !=
        null;
  }

  Future<Party?> submitAndReturn({
    Party? existingParty,
    required String name,
    required String phone,
    required String email,
    required String address,
    required String notes,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final service = ref.read(partyServiceProvider);
      final cleanPhone = phone.trim().isEmpty ? null : phone.trim();
      final cleanEmail = email.trim().isEmpty ? null : email.trim();
      final cleanAddress = address.trim().isEmpty ? null : address.trim();
      final cleanNotes = notes.trim().isEmpty ? null : notes.trim();
      final Party saved;
      if (existingParty == null) {
        saved = await service.createParty(
          name: name.trim(),
          phone: cleanPhone,
          email: cleanEmail,
          address: cleanAddress,
          notes: cleanNotes,
          isSupplier: state.isSupplier,
          isCustomer: state.isCustomer,
          isTransporter: state.isTransporter,
          isMiner: state.isMiner,
          isServiceProvider: state.isServiceProvider,
        );
      } else {
        saved = await service.updateParty(
          id: existingParty.id,
          name: name.trim(),
          phone: cleanPhone,
          email: cleanEmail,
          address: cleanAddress,
          notes: cleanNotes,
          isSupplier: state.isSupplier,
          isCustomer: state.isCustomer,
          isTransporter: state.isTransporter,
          isMiner: state.isMiner,
          isServiceProvider: state.isServiceProvider,
        );
      }
      state = state.copyWith(isSubmitting: false, clearError: true);
      return saved;
    } catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.toString(),
      );
      return null;
    }
  }
}

final partyFormControllerProvider =
    AutoDisposeNotifierProvider<PartyFormController, PartyFormState>(
      PartyFormController.new,
    );

class PartyDeleteController extends AutoDisposeNotifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<bool> delete(Party party) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();
    try {
      await ref.read(partyServiceProvider).deleteParty(party.id);
      state = const AsyncData(null);
      return true;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      return false;
    }
  }
}

final partyDeleteControllerProvider =
    AutoDisposeNotifierProvider<PartyDeleteController, AsyncValue<void>>(
      PartyDeleteController.new,
    );
