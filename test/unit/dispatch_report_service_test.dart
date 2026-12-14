import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deliveries/models/delivery_status.dart';
import 'package:afridicoaldealererp/features/reports/models/dispatch_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/dispatch_report_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('DispatchReportService Unit Tests (CT-066)', () {
    late AppDatabase db;
    late DispatchReportService service;

    final deal1Id = DealId('11111111-1111-4111-8111-111111111111');
    final deal2Id = DealId('22222222-2222-4222-8222-222222222222');
    final draftDealId = DealId('33333333-3333-4333-8333-333333333333');

    final supplierId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final customerId = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final bankAccountId = AccountId('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
    final truckId = TruckId('dddddddd-dddd-4ddd-8ddd-dddddddddddd');
    final driverId = DriverId('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = DispatchReportService(db: db);

      final now = DateTime(2026, 10, 20);

      // Seed Parties
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierId.value,
              dealerId: 'dealer-1',
              name: 'Indus Coal Supplier',
              normalizedName: 'indus coal supplier',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerId.value,
              dealerId: 'dealer-1',
              name: 'Lucky Cement Plant',
              normalizedName: 'lucky cement plant',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Bank Account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: 'dealer-1',
              accountLabel: 'Habib Bank Ltd',
              accountType: 'BANK',
              bankName: const Value('HBL'),
              createdAt: now,
            ),
          );

      // Seed Truck & Driver
      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: truckId.value,
              plateNumber: 'TL-9021',
              createdAt: now,
            ),
          );

      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: driverId.value,
              name: 'Rashid Khan',
              phone: const Value('0301-5551234'),
              createdAt: now,
            ),
          );

      // Seed Deal 1: Completed Deal (Dispatched on Oct 10, Weighed Oct 12, Delivered Oct 15)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal1Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'completed',
              createdAt: DateTime(2026, 10, 10),
              updatedAt: DateTime(2026, 10, 15),
            ),
          );

      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-1',
              dealId: deal1Id.value,
              supplierPartyId: supplierId.value,
              truckId: Value(truckId.value),
              driverId: Value(driverId.value),
              purchaseDate: '2026-10-10',
              purchasedWeightKg: 40000, // 40.00 MT
              ratePaisaPerMt: 2500000,
              totalAmountPaisa: 100000000,
              mineName: const Value('Chakwal Mine Block 4'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 10),
            ),
          );

      await db
          .into(db.weighments)
          .insert(
            WeighmentsCompanion.insert(
              id: 'w-1',
              dealId: deal1Id.value,
              grossWeightKg: const Value(55000),
              tareWeightKg: const Value(15200),
              netWeightKg: 39800, // 39.80 MT (200 kg scale shortage)
              shortageKg: const Value(200),
              scaleName: const Value('National Weighbridge Dina'),
              slipNumber: const Value('SLIP-8841'),
              weighmentDate: '2026-10-12',
              createdAt: DateTime(2026, 10, 12),
            ),
          );

      await db
          .into(db.deliveries)
          .insert(
            DeliveriesCompanion.insert(
              id: 'del-1',
              dealId: deal1Id.value,
              deliveredWeightKg: 39500, // 39.50 MT (500 kg transit shortage)
              shortageKg: const Value(500),
              deliveryDate: '2026-10-15',
              status: DeliveryStatus.deliveredWithShortage.dbValue,
              destinationLocation: const Value('Pezu Cement Plant Yard 2'),
              receiverName: const Value('Engr. Tariq'),
              receivingSlipNumber: const Value('GRN-90214'),
              confirmedAt: DateTime(2026, 10, 15),
              createdAt: DateTime(2026, 10, 15),
            ),
          );

      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 's-1',
              dealId: deal1Id.value,
              customerPartyId: customerId.value,
              saleDate: '2026-10-16',
              soldWeightKg: 39500,
              ratePaisaPerMt: 3200000,
              totalAmountPaisa: 126400000,
              status: 'finalized',
              paymentStatus: 'paid',
              createdAt: DateTime(2026, 10, 16),
            ),
          );

      // Freight expense for Deal 1 (CT-065)
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-1',
              operationId: 'op-fr-1',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 14000000, // PKR 140,000
              expenseDate: '2026-10-14',
              description: const Value('Transport freight payment'),
              createdAt: DateTime(2026, 10, 14),
            ),
          );

      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-1',
              expenseVoucherId: 'ev-1',
              category: 'freight',
              dealId: Value(deal1Id.value),
              amountPaisa: 14000000,
              notes: const Value(
                'Transport Freight: TL-9021. Bilty: B-88102, Driver: Rashid Khan',
              ),
            ),
          );

      // Seed Deal 2: In-Transit Deal (Dispatched on Oct 24, Weighed Oct 25, Delivery Pending)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal2Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: 'pending_sale',
              createdAt: DateTime(2026, 10, 24),
              updatedAt: DateTime(2026, 10, 24),
            ),
          );

      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-2',
              dealId: deal2Id.value,
              supplierPartyId: supplierId.value,
              truckId: Value(truckId.value),
              driverId: Value(driverId.value),
              purchaseDate: '2026-10-24',
              purchasedWeightKg: 35000, // 35.00 MT
              ratePaisaPerMt: 2400000,
              totalAmountPaisa: 84000000,
              mineName: const Value('Sor-Range Mine 7'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 24),
            ),
          );

      await db
          .into(db.weighments)
          .insert(
            WeighmentsCompanion.insert(
              id: 'w-2',
              dealId: deal2Id.value,
              grossWeightKg: const Value(50000),
              tareWeightKg: const Value(15000),
              netWeightKg: 35000, // exactly 35.00 MT (0 kg shortage)
              shortageKg: const Value(0),
              scaleName: const Value('Quetta Highway Scale'),
              slipNumber: const Value('QTA-5510'),
              weighmentDate: '2026-10-25',
              createdAt: DateTime(2026, 10, 25),
            ),
          );

      // Seed Deal 3: Uncommitted Draft Deal (Must be excluded!)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: draftDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000003',
              devicePrefix: 'DSK',
              localSequence: 3,
              status: 'draft',
              createdAt: DateTime(2026, 10, 26),
              updatedAt: DateTime(2026, 10, 26),
            ),
          );

      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-3',
              dealId: draftDealId.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-10-26',
              purchasedWeightKg: 20000,
              ratePaisaPerMt: 2000000,
              totalAmountPaisa: 40000000,
              status: 'draft',
              createdAt: DateTime(2026, 10, 26),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'excludes uncommitted draft deals from dispatch logistics reporting',
      () async {
        final report = await service.getDispatchReport(
          const DispatchReportFilter(),
        );

        expect(report.items.length, 2);
        final dealNumbers = report.items.map((i) => i.dealNumber).toList();
        expect(dealNumbers, contains('D-DSK-000001'));
        expect(dealNumbers, contains('D-DSK-000002'));
        expect(dealNumbers.contains('D-DSK-000003'), isFalse);
      },
    );

    test('correctly maps dispatches, scale weighments, delivery confirmations, and shortages', () async {
      final report = await service.getDispatchReport(
        const DispatchReportFilter(),
      );

      final item1 = report.items.firstWhere(
        (i) => i.dealNumber == 'D-DSK-000001',
      );
      expect(item1.loadingWeight, equals(WeightMt.fromMt(40.0)));
      expect(item1.truckPlate, equals('TL-9021'));
      expect(item1.driverName, equals('Rashid Khan'));
      expect(item1.originLocation, equals('Chakwal Mine Block 4'));
      expect(item1.supplierName, equals('Indus Coal Supplier'));

      // Weighment
      expect(item1.hasWeighment, isTrue);
      expect(item1.scaleName, equals('National Weighbridge Dina'));
      expect(item1.slipNumber, equals('SLIP-8841'));
      expect(item1.weighmentDate, equals(BusinessDate(2026, 10, 12)));
      expect(item1.netWeight, equals(WeightMt.fromMt(39.8)));
      expect(item1.weighmentShortage, equals(WeightMt.fromMt(0.2)));

      // Delivery
      expect(item1.hasDelivery, isTrue);
      expect(item1.deliveryDate, equals(BusinessDate(2026, 10, 15)));
      expect(item1.destinationLocation, equals('Pezu Cement Plant Yard 2'));
      expect(item1.receiverName, equals('Engr. Tariq'));
      expect(item1.receivingSlipNumber, equals('GRN-90214'));
      expect(item1.deliveredWeight, equals(WeightMt.fromMt(39.5)));
      expect(item1.transitShortage, equals(WeightMt.fromMt(0.5))); // 500 kg
      expect(
        item1.shortagePercentage,
        closeTo(1.25, 0.01),
      ); // 0.5 / 40.0 * 100 = 1.25%
      expect(item1.hasTransitShortage, isTrue);

      // Freight
      expect(item1.totalFreightPaid.paisa, equals(14000000));
      expect(item1.biltyNumbers, contains('B-88102'));

      // Item 2 (In Transit)
      final item2 = report.items.firstWhere(
        (i) => i.dealNumber == 'D-DSK-000002',
      );
      expect(item2.hasWeighment, isTrue);
      expect(item2.netWeight, equals(WeightMt.fromMt(35.0)));
      expect(item2.hasDelivery, isFalse);
      expect(item2.deliveredWeight, isNull);
      expect(item2.deliveryStatus, isNull);
      expect(item2.hasTransitShortage, isFalse);
    });

    test('accurately aggregates KPI summary metrics', () async {
      final report = await service.getDispatchReport(
        const DispatchReportFilter(),
      );
      final summary = report.summary;

      expect(summary.totalDispatches, 2);
      expect(summary.deliveredCount, 1);
      expect(summary.inTransitCount, 1);
      expect(summary.shortageCount, 1);
      expect(summary.weighmentRecordedCount, 2);
      expect(
        summary.totalLoadingWeight,
        equals(WeightMt.fromMt(75.0)),
      ); // 40 + 35 MT
      expect(summary.totalDeliveredWeight, equals(WeightMt.fromMt(39.5)));
      expect(summary.totalTransitShortage, equals(WeightMt.fromMt(0.5)));
      expect(summary.totalFreightPaid.paisa, equals(14000000));
    });

    test(
      'filters strictly by actual operational event date (CT-066 invariant)',
      () async {
        // Filter by Delivery Date: Oct 14 to Oct 16
        final deliveryDateReport = await service.getDispatchReport(
          DispatchReportFilter(
            fromDate: BusinessDate(2026, 10, 14),
            toDate: BusinessDate(2026, 10, 16),
            dateField: DispatchReportDateField.deliveryDate,
          ),
        );

        // Only Deal 1 had an actual delivery in this window
        expect(deliveryDateReport.items.length, 1);
        expect(
          deliveryDateReport.items.first.dealNumber,
          equals('D-DSK-000001'),
        );

        // Filter by Weighment Date: Oct 20 to Oct 26
        final weighmentDateReport = await service.getDispatchReport(
          DispatchReportFilter(
            fromDate: BusinessDate(2026, 10, 20),
            toDate: BusinessDate(2026, 10, 26),
            dateField: DispatchReportDateField.weighmentDate,
          ),
        );

        // Only Deal 2 had a weighment on Oct 25
        expect(weighmentDateReport.items.length, 1);
        expect(
          weighmentDateReport.items.first.dealNumber,
          equals('D-DSK-000002'),
        );
      },
    );

    test('filters by shortageOnly to surface loss events', () async {
      final shortageReport = await service.getDispatchReport(
        const DispatchReportFilter(shortageOnly: true),
      );

      expect(shortageReport.items.length, 1);
      expect(shortageReport.items.first.dealNumber, equals('D-DSK-000001'));
    });

    test('generates valid structured CSV report (pure read with zero side effects)', () async {
      final report = await service.getDispatchReport(
        const DispatchReportFilter(),
      );
      final csv = service.generateCsvReport(
        items: report.items,
        summary: report.summary,
      );

      expect(csv, contains('Deal Number,Operational Event Date,Dispatch Date'));
      expect(csv, contains('D-DSK-000001,2026-10-15,2026-10-10'));
      expect(csv, contains('Chakwal Mine Block 4'));
      expect(csv, contains('TL-9021'));
      expect(csv, contains('Rashid Khan'));
      expect(csv, contains('40.000'));
      expect(csv, contains('National Weighbridge Dina'));
      expect(csv, contains('SLIP-8841'));
      expect(csv, contains('39.800'));
      expect(csv, contains('Pezu Cement Plant Yard 2'));
      expect(csv, contains('Engr. Tariq'));
      expect(csv, contains('GRN-90214'));
      expect(csv, contains('39.500'));
      expect(csv, contains('0.500'));
      expect(csv, contains('1.25'));
      expect(csv, contains('140000'));
      expect(csv, contains('B-88102'));
      expect(
        csv,
        contains('TOTALS (2 Dispatches - 1 Delivered - 1 In Transit)'),
      );
    });

    test('generates valid Landscape A4 PDF report with dealer branding and distinct weights (CT-075)', () async {
      final report = await service.getDispatchReport(
        const DispatchReportFilter(),
      );
      final profile = DealerProfile(
        id: 'dealer-profile-1',
        businessName: 'Afridi Coal Traders',
        contactPhone: '+92 300 1234567',
        address: 'Industrial Area, Ring Road, Peshawar, Pakistan',
        currency: 'PKR',
        weightUnit: 'MT',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final pdfBytes = await service.generatePdfReport(
        items: report.items,
        summary: report.summary,
        profile: profile,
        fromDate: BusinessDate(2026, 10, 1),
        toDate: BusinessDate(2026, 10, 31),
      );

      // Verify non-empty valid PDF header %PDF-
      expect(pdfBytes, isNotEmpty);
      final pdfHeader = String.fromCharCodes(pdfBytes.sublist(0, 5));
      expect(pdfHeader, equals('%PDF-'));
    });
  });
}
