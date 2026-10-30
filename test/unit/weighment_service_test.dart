import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/operation_dedup_service.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/weighbridge/models/weighment_draft.dart';
import 'package:afridicoaldealererp/features/weighbridge/services/weighbridge_service.dart';

void main() {
  group('WeighbridgeService Weighment Capture Unit Tests (CT-061)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late WeighbridgeService weighbridgeService;

    final dealId = DealId('33333333-3333-4333-8333-333333333333');
    final draftDealId = DealId('44444444-4444-4444-8444-444444444444');
    final supplierPartyId = PartyId('22222222-2222-4222-8222-222222222222');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      weighbridgeService = WeighbridgeService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );

      final now = DateTime(2026, 10, 25);

      // Seed supplier party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mines Supplier',
              normalizedName: 'balochistan mines supplier',
              phone: const Value('0300-1122334'),
              address: const Value('Quetta Mine Depot'),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed committed deal (Pending Sale)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'pending_sale',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed draft deal
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: draftDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: 'draft',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed purchase on the committed deal (Loading weight = 28.500 MT / 28,500 kg)
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'purchase-1',
              dealId: dealId.value,
              supplierPartyId: supplierPartyId.value,
              purchaseDate: '2026-10-25',
              purchasedWeightKg: 28500, // 28.5 MT
              ratePaisaPerMt: 2500000,
              totalAmountPaisa: 71250000,
              status: 'posted',
              createdAt: now,
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('records weighment with Gross and Tare, auto-calculating Net MT and shortage (CT-061)', () async {
      final draft = WeighmentDraft(
        dealId: dealId,
        weighmentDate: const BusinessDate(2026, 10, 26),
        grossWeight: WeightMt.fromMt(42.500), // 42,500 kg
        tareWeight: WeightMt.fromMt(
          14.500,
        ), // 14,500 kg -> Net = 28.000 MT (28,000 kg)
        scaleName: 'Quetta Central Weighbridge',
        slipNumber: 'WB-99120',
      );

      final record = await weighbridgeService.recordWeighment(draft: draft);

      expect(record.dealId, equals(dealId));
      expect(record.dealNumber, equals('D-DSK-000001'));
      expect(record.netWeight.inMt, equals(28.000));
      expect(record.netWeight.inKg, equals(28000));
      expect(record.hasGrossAndTare, isTrue);
      expect(record.grossWeight?.inMt, equals(42.500));
      expect(record.tareWeight?.inMt, equals(14.500));
      expect(record.scaleName, equals('Quetta Central Weighbridge'));
      expect(record.slipNumber, equals('WB-99120'));

      // Loading weight was 28.500 MT, verified net is 28.000 MT -> Shortage = 0.500 MT (500 kg)
      expect(record.hasShortage, isTrue);
      expect(record.shortage.inKg, equals(500));
      expect(record.shortage.inMt, equals(0.500));

      // Check SQLite table persistence
      final rows = await (db.select(
        db.weighments,
      )..where((tbl) => tbl.id.equals(record.id.value))).get();
      expect(rows, hasLength(1));
      expect(rows.first.netWeightKg, equals(28000));
      expect(rows.first.shortageKg, equals(500));
      expect(rows.first.slipNumber, equals('WB-99120'));
    });

    test(
      'records weighment with Direct Net MT without gross and tare',
      () async {
        final draft = WeighmentDraft(
          dealId: dealId,
          weighmentDate: const BusinessDate(2026, 10, 26),
          directNetWeight: WeightMt.fromMt(28.500), // Exact match: 28,500 kg
          scaleName: 'Mianwali Scale Station',
          slipNumber: 'MW-1029',
        );

        final record = await weighbridgeService.recordWeighment(draft: draft);

        expect(record.netWeight.inKg, equals(28500));
        expect(record.hasGrossAndTare, isFalse);
        expect(record.grossWeight, isNull);
        expect(record.tareWeight, isNull);
        expect(record.hasShortage, isFalse);
        expect(record.shortage.inKg, equals(0));
      },
    );

    test(
      'handles surplus delivery weight: shortage is zero (not negative)',
      () async {
        final draft = WeighmentDraft(
          dealId: dealId,
          weighmentDate: const BusinessDate(2026, 10, 26),
          directNetWeight: WeightMt.fromMt(
            28.700,
          ), // Surplus: 28,700 kg > 28,500 kg
        );

        final record = await weighbridgeService.recordWeighment(draft: draft);

        expect(record.netWeight.inKg, equals(28700));
        expect(record.hasShortage, isFalse);
        expect(record.shortage.inKg, equals(0));
      },
    );

    test('rejects weighment where gross weight is less than tare weight', () async {
      final draft = WeighmentDraft(
        dealId: dealId,
        weighmentDate: const BusinessDate(2026, 10, 26),
        grossWeight: WeightMt.fromMt(12.000), // Gross < Tare!
        tareWeight: WeightMt.fromMt(14.000),
      );

      expect(
        () => weighbridgeService.recordWeighment(draft: draft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains(
              'Gross laden weight cannot be less than empty truck tare weight',
            ),
          ),
        ),
      );
    });

    test('rejects weighment with zero or negative net weight', () async {
      final draft = WeighmentDraft(
        dealId: dealId,
        weighmentDate: const BusinessDate(2026, 10, 26),
        grossWeight: WeightMt.fromMt(14.000),
        tareWeight: WeightMt.fromMt(14.000), // Net = 0
      );

      expect(
        () => weighbridgeService.recordWeighment(draft: draft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Net coal weight must be strictly greater than 0 kg'),
          ),
        ),
      );
    });

    test('rejects weighment for nonexistent deal', () async {
      final nonExistentDealId = DealId('99999999-9999-4999-8999-999999999999');
      final draft = WeighmentDraft(
        dealId: nonExistentDealId,
        weighmentDate: const BusinessDate(2026, 10, 26),
        directNetWeight: WeightMt.fromMt(25.000),
      );

      expect(
        () => weighbridgeService.recordWeighment(draft: draft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('does not exist'),
          ),
        ),
      );
    });

    test('rejects weighment for uncommitted draft deal', () async {
      final draft = WeighmentDraft(
        dealId: draftDealId,
        weighmentDate: const BusinessDate(2026, 10, 26),
        directNetWeight: WeightMt.fromMt(25.000),
      );

      expect(
        () => weighbridgeService.recordWeighment(draft: draft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains(
              'Cannot record weighbridge slip for an uncommitted draft deal',
            ),
          ),
        ),
      );
    });

    test('verifies pure operational event: leaves financial journals with ZERO postings (CT-061)', () async {
      final draft = WeighmentDraft(
        dealId: dealId,
        weighmentDate: const BusinessDate(2026, 10, 26),
        directNetWeight: WeightMt.fromMt(28.000),
      );

      await weighbridgeService.recordWeighment(draft: draft);

      // Financial journals must NOT be modified
      final journalEntries = await db.select(db.journalEntries).get();
      final journalLines = await db.select(db.journalLines).get();

      expect(journalEntries, isEmpty);
      expect(journalLines, isEmpty);
    });

    test(
      'verifies outbox event creation with deal.weighment_recorded type',
      () async {
        final draft = WeighmentDraft(
          dealId: dealId,
          weighmentDate: const BusinessDate(2026, 10, 26),
          directNetWeight: WeightMt.fromMt(28.000),
          scaleName: 'Test Scale',
        );

        final record = await weighbridgeService.recordWeighment(draft: draft);

        final outboxEvents = await db.select(db.syncOutbox).get();
        expect(outboxEvents, hasLength(1));
        expect(outboxEvents.first.eventType, equals('deal.weighment_recorded'));
        expect(
          outboxEvents.first.aggregateId,
          equals(dealId.value.toLowerCase()),
        );
        expect(outboxEvents.first.payloadJson, contains(record.id.value));
      },
    );

    test('enforces idempotency: duplicate operationId is blocked', () async {
      final opId = OperationId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
      final draft = WeighmentDraft(
        dealId: dealId,
        weighmentDate: const BusinessDate(2026, 10, 26),
        directNetWeight: WeightMt.fromMt(28.000),
      );

      await weighbridgeService.recordWeighment(draft: draft, operationId: opId);

      // Replaying same opId must fail
      expect(
        () =>
            weighbridgeService.recordWeighment(draft: draft, operationId: opId),
        throwsA(isA<DuplicateOperationException>()),
      );
    });

    test('getWeighmentsForDeal and getAllWeighments return records with dealNumber', () async {
      final draft = WeighmentDraft(
        dealId: dealId,
        weighmentDate: const BusinessDate(2026, 10, 26),
        directNetWeight: WeightMt.fromMt(28.000),
        scaleName: 'Quetta Scale',
        slipNumber: 'WB-1',
      );

      await weighbridgeService.recordWeighment(draft: draft);

      final dealSlips = await weighbridgeService.getWeighmentsForDeal(dealId);
      expect(dealSlips, hasLength(1));
      expect(dealSlips.first.dealNumber, equals('D-DSK-000001'));
      expect(dealSlips.first.slipNumber, equals('WB-1'));

      final allSlips = await weighbridgeService.getAllWeighments();
      expect(allSlips, hasLength(1));
      expect(allSlips.first.dealNumber, equals('D-DSK-000001'));
    });
  });
}
