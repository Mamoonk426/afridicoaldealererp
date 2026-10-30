import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart' hide Party;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/parties/services/party_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PartyService Unified CRUD & Cascade Protection (CT-022)', () {
    late AppDatabase db;
    late PartyService service;
    final uuidService = const UuidService();

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = PartyService(
        database: db,
        uuidService: uuidService,
        dealerId: 'dealer-1234',
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('createParty creates unified party with mandatory fields and optional email', () async {
      final party = await service.createParty(
        name: 'Al-Madina Mining & Trading',
        phone: '+92 300 1122334',
        email: 'info@almadina.pk',
        address: 'Plot 12, Quetta Industrial Estate',
        notes: 'Primary anthracite supplier',
        isSupplier: true,
        isCustomer: true,
      );

      expect(party.name, equals('Al-Madina Mining & Trading'));
      expect(party.normalizedName, equals('almadina mining trading'));
      expect(party.phone, equals('+92 300 1122334'));
      expect(party.email, equals('info@almadina.pk'));
      expect(party.isSupplier, isTrue);
      expect(party.isCustomer, isTrue);
      expect(party.isActive, isTrue);

      final fetched = await service.getPartyById(party.id);
      expect(fetched, isNotNull);
      expect(fetched!.name, equals('Al-Madina Mining & Trading'));
    });

    test('createParty rejects empty or whitespace name', () async {
      expect(
        () => service.createParty(name: ''),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        () => service.createParty(name: '   '),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test(
      'one party is selectable for both purchase and sale (unified role)',
      () async {
        final party = await service.createParty(
          name: 'Frontier Coal Logistics',
          phone: '+92 321 5566778',
          address: 'Peshawar Yard',
          notes: 'Trades and buys coal',
          isSupplier: true,
          isCustomer: true,
        );

        expect(party.isSupplier, isTrue);
        expect(party.isCustomer, isTrue);

        // Verify row in database
        final rows = await db.select(db.parties).get();
        expect(rows.first.isSupplier, isTrue);
        expect(rows.first.isCustomer, isTrue);
      },
    );

    test(
      'updateParty updates details and recalculates normalizedName',
      () async {
        final party = await service.createParty(
          name: 'Old Name Corp',
          phone: '+92 300 0000000',
          address: 'Old Yard',
          notes: 'Initial',
        );

        final updated = await service.updateParty(
          id: party.id,
          name: 'New Apex Energy',
          phone: '+92 300 9999999',
          email: 'contact@apex.pk',
          address: 'New Yard, Quetta',
          notes: 'Updated note',
        );

        expect(updated.name, equals('New Apex Energy'));
        expect(updated.normalizedName, equals('new apex energy'));
        expect(updated.phone, equals('+92 300 9999999'));
        expect(updated.email, equals('contact@apex.pk'));
      },
    );

    test('unused party can be deleted successfully', () async {
      final party = await service.createParty(
        name: 'Temporary Party',
        phone: '+92 300 1234567',
      );

      expect(await service.isPartyInUse(party.id), isFalse);

      await service.deleteParty(party.id);

      final fetched = await service.getPartyById(party.id);
      expect(fetched, isNull);
    });

    test(
      'CT-022 Acceptance: deleting party referenced in purchase is PREVENTED',
      () async {
        final supplier = await service.createParty(
          name: 'Quetta Mine Owner',
          phone: '+92 300 1234567',
        );

        // Create a deal and purchase referencing this supplier
        final dealId = uuidService.generateDealId();
        final purchaseId = uuidService.generate();
        final now = DateTime.now();

        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: dealId.value,
                dealerId: 'dealer-1234',
                dealNumber: 'D-DSK-000001',
                devicePrefix: 'DSK',
                localSequence: 1,
                status: 'pending_sale',
                createdAt: now,
                updatedAt: now,
              ),
            );

        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: purchaseId,
                dealId: dealId.value,
                supplierPartyId: supplier.id.value,
                ratePaisaPerMt: 1500000,
                purchasedWeightKg: 20000,
                totalAmountPaisa: 30000000,
                purchaseDate: '2026-10-27',
                status: 'posted',
                createdAt: now,
              ),
            );

        expect(await service.isPartyInUse(supplier.id), isTrue);

        // Attempting deletion must be rejected with ValidationFailure
        expect(
          () => service.deleteParty(supplier.id),
          throwsA(isA<ValidationFailure>()),
        );

        // Party still exists intact in the database
        final stillExists = await service.getPartyById(supplier.id);
        expect(stillExists, isNotNull);
        expect(stillExists!.name, equals('Quetta Mine Owner'));
      },
    );

    test('CT-022 Acceptance: deleting party referenced in payment voucher is PREVENTED', () async {
      final customer = await service.createParty(
        name: 'Lahore Brick Kiln',
        phone: '+92 300 7788990',
      );

      // Create bank account
      final accountId = uuidService.generateAccountId();
      final now = DateTime.now();

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1234',
              accountType: 'CASH',
              accountLabel: 'Cash in Hand',
              isSystemCash: const Value(true),
              createdAt: now,
            ),
          );

      // Insert payment voucher referencing customer
      final voucherId = uuidService.generateVoucherId();
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: voucherId.value,
              operationId: uuidService.generateOperationId().value,
              dealerId: 'dealer-1234',
              voucherType: 'party_receipt_received',
              accountId: accountId.value,
              partyId: Value(customer.id.value),
              amountPaisa: 5000000,
              paymentDate: '2026-10-27',
              createdAt: now,
            ),
          );

      expect(await service.isPartyInUse(customer.id), isTrue);

      // Deletion must be blocked
      expect(
        () => service.deleteParty(customer.id),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test(
      'archiveParty soft-deletes and hides party from active query',
      () async {
        final party = await service.createParty(
          name: 'Seasonal Trader',
          phone: '+92 300 3344556',
        );

        expect(party.isActive, isTrue);

        final archived = await service.archiveParty(party.id);
        expect(archived.isActive, isFalse);
        expect(archived.archivedAt, isNotNull);

        // Excluded from standard watchParties
        final activeList = await service.getParties(includeArchived: false);
        expect(activeList.any((p) => p.id == party.id), isFalse);

        // Included in includeArchived: true
        final allList = await service.getParties(includeArchived: true);
        expect(allList.any((p) => p.id == party.id), isTrue);

        // Unarchive restores party
        final restored = await service.unarchiveParty(party.id);
        expect(restored.isActive, isTrue);
        expect(restored.archivedAt, isNull);
      },
    );
  });
}
