import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart' hide Party;
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/parties/services/party_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Party Duplicate Warning & Safe Review Tests (CT-023 / MD-02)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late PartyService partyService;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      partyService = PartyService(
        database: db,
        uuidService: uuidService,
        dealerId: 'dealer-0001',
      );

      // Seed initial party
      await partyService.createParty(
        name: 'Al-Madina Coal Traders',
        phone: '+92 300 1234567',
        address: 'Sariab Road, Quetta',
        notes: 'Primary supplier',
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('exact normalized match detects potential duplicate', () async {
      final matches = await partyService.findPotentialDuplicates(
        name: 'Al-Madina Coal Traders',
      );

      expect(matches, hasLength(1));
      expect(matches.first.name, equals('Al-Madina Coal Traders'));
    });

    test(
      'case and punctuation variation detects potential duplicate',
      () async {
        // Different casing and no hyphen
        final matches = await partyService.findPotentialDuplicates(
          name: 'al madina coal traders',
        );

        expect(matches, hasLength(1));
        expect(matches.first.name, equals('Al-Madina Coal Traders'));
      },
    );

    test(
      'substring match detects potential duplicate when length >= 4',
      () async {
        final matches = await partyService.findPotentialDuplicates(
          name: 'Al-Madina',
        );

        expect(matches, hasLength(1));
        expect(matches.first.name, equals('Al-Madina Coal Traders'));
      },
    );

    test(
      'significant word token overlap detects potential duplicate',
      () async {
        final matches = await partyService.findPotentialDuplicates(
          name: 'Madina Coal Enterprise',
        );

        expect(matches, hasLength(1));
        expect(matches.first.name, equals('Al-Madina Coal Traders'));
      },
    );

    test(
      'completely distinct party name returns zero potential duplicates',
      () async {
        final matches = await partyService.findPotentialDuplicates(
          name: 'Punjab Cement Corporation',
        );

        expect(matches, isEmpty);
      },
    );

    test(
      'short input under 2 characters returns zero potential duplicates',
      () async {
        final matches = await partyService.findPotentialDuplicates(name: 'A');

        expect(matches, isEmpty);
      },
    );

    test(
      'excludePartyId excludes current party when updating existing record',
      () async {
        final existing = (await partyService.getParties()).first;

        final matches = await partyService.findPotentialDuplicates(
          name: existing.name,
          excludePartyId: existing.id,
        );

        expect(matches, isEmpty);
      },
    );

    test('acceptance invariant: deliberate review allows creating distinct same-name party without auto-merge', () async {
      // Existing party exists
      final partiesBefore = await partyService.getParties();
      expect(partiesBefore, hasLength(1));
      final firstPartyId = partiesBefore.first.id;

      // Duplicate warning exists
      final warnings = await partyService.findPotentialDuplicates(
        name: 'Al-Madina Coal Traders',
      );
      expect(warnings, isNotEmpty);

      // User deliberately proceeds with creation of another legal entity with same trade name
      final secondParty = await partyService.createParty(
        name: 'Al-Madina Coal Traders',
        phone: '+92 321 9876543',
        address: 'Branch 2, Chamalang, Loralai',
        notes: 'Distinct sister firm under same brand',
      );

      expect(secondParty.id, isNot(equals(firstPartyId)));

      final allParties = await partyService.getParties();
      expect(allParties, hasLength(2));
      expect(
        allParties.map((p) => p.id),
        containsAll([firstPartyId, secondParty.id]),
      );
      expect(
        allParties.map((p) => p.phone),
        containsAll(['+92 300 1234567', '+92 321 9876543']),
      );
    });
  });
}
