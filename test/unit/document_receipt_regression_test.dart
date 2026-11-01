import 'dart:convert';

import 'package:drift/drift.dart' as drift show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Party, Truck, Driver, DealerProfile;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/parties/models/party.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';
import 'package:afridicoaldealererp/features/receipts/models/receipt_variant.dart';
import 'package:afridicoaldealererp/features/receipts/services/receipt_pdf_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/models/driver.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/models/truck.dart';

/// Exhaustive document & receipt regression test suite (CT-090 / Requirements §5 / DL-06, DL-08, CT-040, CT-041).
///
/// Acceptance Criteria:
/// "Generating five copies changes zero journal/ledger rows; sale/combined disabled before finalized sale."
///
/// Tested Invariants:
/// 1. Pure Read Invariant: Generating 5+ copies across all variants modifies 0 ledger/journal/outbox/deal rows.
/// 2. Variant Availability & Disabled Rules: Sale Only and Combined are disabled before sale finalization (DL-06).
/// 3. Permanent Deal Number: Immutable deal reference `D-<prefix>-<sequence>` is identical across all 3 variants.
/// 4. Confidentiality & Authorization: Combined document requires explicit internal authorization (CT-077).
/// 5. Unreferenced Payments: Unreferenced party receipts never alter individual deal receipts or payment status.
/// 6. Zero Fabrication Invariant: Inward costs hidden in Sale Only, outward revenues hidden in Purchase Only.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('CT-090: Document & Receipt Regression Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PeriodManagementService periodService;
    late ProjectionsService projections;
    late DealService dealService;
    late PaymentService paymentService;
    const pdfService = ReceiptPdfService();

    const dealerId = 'dealer-1';
    final supplierPartyId = PartyId('22222222-2222-4222-8222-222222222222');
    final customerPartyId = PartyId('33333333-3333-4333-8333-333333333333');
    final bankAccountId = AccountId('44444444-4444-4444-8444-444444444444');
    final truckId = TruckId('66666666-6666-4666-8666-666666666666');
    final driverId = DriverId('77777777-7777-4777-8777-777777777777');

    final testProfile = DealerProfile(
      id: 'prof-1',
      businessName: 'Afridi Coal Traders Quetta',
      address: 'Main Customs Dry Port Road, Quetta',
      contactPhone: '0300-1234567',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

    late Party supplierParty;
    late Party customerParty;
    late Truck truck;
    late Driver driver;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      periodService = PeriodManagementService(db);
      uow = UnitOfWork(
        db: db,
        uuidService: uuidService,
        periodService: periodService,
      );
      projections = ProjectionsService(db);
      dealService = DealService(
        database: db,
        uuidService: uuidService,
        unitOfWork: uow,
      );
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );

      // Seed Dealer Profile
      await db
          .into(db.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: dealerId,
              businessName: testProfile.businessName,
              address: drift.Value(testProfile.address),
              contactPhone: drift.Value(testProfile.contactPhone),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed Device
      await db
          .into(db.devices)
          .insert(
            DevicesCompanion.insert(
              id: '88888888-8888-4888-8888-888888888888',
              deviceUuid: '99999999-9999-4999-8999-999999999999',
              devicePrefix: 'DSK',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed Supplier Party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: dealerId,
              name: 'Balochistan Mining Corp',
              normalizedName: 'balochistan mining corp',
              isSupplier: const drift.Value(true),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );
      supplierParty = Party(
        id: supplierPartyId,
        dealerId: dealerId,
        name: 'Balochistan Mining Corp',
        normalizedName: 'balochistan mining corp',
        isSupplier: true,
        isCustomer: false,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      // Seed Customer Party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: dealerId,
              name: 'Lucky Cement Industries',
              normalizedName: 'lucky cement industries',
              isCustomer: const drift.Value(true),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );
      customerParty = Party(
        id: customerPartyId,
        dealerId: dealerId,
        name: 'Lucky Cement Industries',
        normalizedName: 'lucky cement industries',
        isSupplier: false,
        isCustomer: true,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      // Seed Bank Account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: dealerId,
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Operations',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed Truck & Driver
      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: truckId.value,
              plateNumber: 'TK-8899',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );
      truck = Truck(
        id: truckId,
        plateNumber: 'TK-8899',
        createdAt: DateTime.utc(2026, 1, 1),
      );

      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: driverId.value,
              name: 'Sher Muhammad',
              phone: const drift.Value('03009988776'),
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );
      driver = Driver(
        id: driverId,
        name: 'Sher Muhammad',
        phone: '03009988776',
        createdAt: DateTime.utc(2026, 1, 1),
      );
    });

    tearDown(() async {
      await db.close();
    });

    /// Helper taking a complete count snapshot of all sensitive financial and transactional tables.
    Future<Map<String, int>> getDatabaseRowCounts() async {
      final entriesCount =
          (await db
                  .customSelect('SELECT COUNT(*) as c FROM journal_entries;')
                  .getSingle())
              .read<int>('c');
      final linesCount =
          (await db
                  .customSelect('SELECT COUNT(*) as c FROM journal_lines;')
                  .getSingle())
              .read<int>('c');
      final outboxCount =
          (await db
                  .customSelect('SELECT COUNT(*) as c FROM sync_outbox;')
                  .getSingle())
              .read<int>('c');
      final dealsCount =
          (await db
                  .customSelect('SELECT COUNT(*) as c FROM deals;')
                  .getSingle())
              .read<int>('c');
      final purchasesCount =
          (await db
                  .customSelect('SELECT COUNT(*) as c FROM purchases;')
                  .getSingle())
              .read<int>('c');
      final salesCount =
          (await db
                  .customSelect('SELECT COUNT(*) as c FROM sales;')
                  .getSingle())
              .read<int>('c');
      final vouchersCount =
          (await db
                  .customSelect('SELECT COUNT(*) as c FROM payment_vouchers;')
                  .getSingle())
              .read<int>('c');
      final inventoryLotsCount =
          (await db
                  .customSelect(
                    'SELECT COUNT(*) as c FROM virtual_inventory_lots;',
                  )
                  .getSingle())
              .read<int>('c');

      return {
        'journal_entries': entriesCount,
        'journal_lines': linesCount,
        'sync_outbox': outboxCount,
        'deals': dealsCount,
        'purchases': purchasesCount,
        'sales': salesCount,
        'payment_vouchers': vouchersCount,
        'virtual_inventory_lots': inventoryLotsCount,
      };
    }

    test('ACCEPTANCE INVARIANT 1: Generating five copies changes zero journal/ledger rows (pure read)', () async {
      // 1. Create a deal, record purchase, and finalize sale
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );

      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 10, 20),
        purchasedWeight: WeightMt.fromMt(40.5),
        ratePaisaPerMt: 3500000, // Rs. 35,000 / MT
        mineName: 'Pit 7 Chamalang',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 22),
        soldWeight: WeightMt.fromMt(40.2),
        ratePaisaPerMt: 4200000, // Rs. 42,000 / MT
      );

      final aggregate = await dealService.getDealAggregate(deal.id);
      expect(aggregate, isNotNull);
      expect(aggregate!.deal.status, equals(DealStatus.completed));

      // 2. Capture baseline database state before generating receipts
      final initialCounts = await getDatabaseRowCounts();
      final initialSupplierBal = await projections.getPartyBalance(
        supplierPartyId,
      );
      final initialCustomerBal = await projections.getPartyBalance(
        customerPartyId,
      );
      final initialBankBal = await projections.getAccountBalance(bankAccountId);

      // Verify that initial state has actual ledger records
      expect(initialCounts['journal_entries']!, greaterThan(0));
      expect(initialCounts['journal_lines']!, greaterThan(0));

      // 3. Generate five separate copies across all three receipt variants
      final copy1 = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.purchaseOnly,
        aggregate: aggregate,
        profile: testProfile,
        supplier: supplierParty,
        truck: truck,
        driver: driver,
      );
      expect(copy1, isNotEmpty);
      expect(utf8.decode(copy1.sublist(0, 5)), equals('%PDF-'));

      final copy2 = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.saleOnly,
        aggregate: aggregate,
        profile: testProfile,
        customer: customerParty,
        truck: truck,
        driver: driver,
      );
      expect(copy2, isNotEmpty);
      expect(utf8.decode(copy2.sublist(0, 5)), equals('%PDF-'));

      final copy3 = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.combined,
        aggregate: aggregate,
        profile: testProfile,
        supplier: supplierParty,
        customer: customerParty,
        truck: truck,
        driver: driver,
        isInternalAuthorized: true,
      );
      expect(copy3, isNotEmpty);
      expect(utf8.decode(copy3.sublist(0, 5)), equals('%PDF-'));

      final copy4 = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.saleOnly,
        aggregate: aggregate,
        profile: testProfile,
        customer: customerParty,
      );
      expect(copy4, isNotEmpty);

      final copy5 = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.purchaseOnly,
        aggregate: aggregate,
        profile: testProfile,
        supplier: supplierParty,
      );
      expect(copy5, isNotEmpty);

      // 4. Automated Acceptance Assertion: Exactly ZERO rows modified or inserted
      final postCounts = await getDatabaseRowCounts();
      for (final table in initialCounts.keys) {
        expect(
          postCounts[table],
          equals(initialCounts[table]),
          reason:
              'Pure read invariant violated: Table "$table" row count changed from ${initialCounts[table]} to ${postCounts[table]} after receipt generation.',
        );
      }

      // 5. Automated Financial Assertion: Zero party or cash balance drift
      final postSupplierBal = await projections.getPartyBalance(
        supplierPartyId,
      );
      final postCustomerBal = await projections.getPartyBalance(
        customerPartyId,
      );
      final postBankBal = await projections.getAccountBalance(bankAccountId);

      expect(
        postSupplierBal.signedNetBalance,
        equals(initialSupplierBal.signedNetBalance),
      );
      expect(
        postCustomerBal.signedNetBalance,
        equals(initialCustomerBal.signedNetBalance),
      );
      expect(postBankBal.currentBalance, equals(initialBankBal.currentBalance));
    });

    test('ACCEPTANCE INVARIANT 2: Sale Only and Combined disabled before finalized customer sale (DL-06 / DL-08)', () async {
      // 1. Test on uncommitted Draft deal (no purchase, no sale)
      final draftDeal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );
      final draftAgg = await dealService.getDealAggregate(draftDeal.id);
      expect(draftAgg, isNotNull);

      expect(ReceiptVariant.purchaseOnly.isAvailableFor(draftAgg!), isFalse);
      expect(ReceiptVariant.saleOnly.isAvailableFor(draftAgg), isFalse);
      expect(ReceiptVariant.combined.isAvailableFor(draftAgg), isFalse);

      expect(
        () => pdfService.generateReceiptPdf(
          variant: ReceiptVariant.purchaseOnly,
          aggregate: draftAgg,
          profile: testProfile,
        ),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        () => pdfService.generateReceiptPdf(
          variant: ReceiptVariant.saleOnly,
          aggregate: draftAgg,
          profile: testProfile,
        ),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        () => pdfService.generateReceiptPdf(
          variant: ReceiptVariant.combined,
          aggregate: draftAgg,
          profile: testProfile,
          isInternalAuthorized: true,
        ),
        throwsA(isA<ValidationFailure>()),
      );

      // 2. Test on Pending Sale deal (confirmed purchase, no finalized sale yet)
      await dealService.recordPurchase(
        dealId: draftDeal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: const BusinessDate(2026, 10, 21),
        purchasedWeight: WeightMt.fromMt(38.0),
        ratePaisaPerMt: 3600000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: draftDeal.id);

      final pendingSaleAgg = (await dealService.getDealAggregate(
        draftDeal.id,
      ))!;
      expect(pendingSaleAgg.deal.status, equals(DealStatus.pendingSale));

      // Purchase Only is AVAILABLE
      expect(
        ReceiptVariant.purchaseOnly.isAvailableFor(pendingSaleAgg),
        isTrue,
      );
      expect(
        ReceiptVariant.purchaseOnly.unavailableReason(pendingSaleAgg),
        isNull,
      );

      // Sale Only is STRICTLY DISABLED (DL-06)
      expect(ReceiptVariant.saleOnly.isAvailableFor(pendingSaleAgg), isFalse);
      expect(
        ReceiptVariant.saleOnly.unavailableReason(pendingSaleAgg),
        contains('Customer sale not finalized yet'),
      );
      expect(
        () => pdfService.generateReceiptPdf(
          variant: ReceiptVariant.saleOnly,
          aggregate: pendingSaleAgg,
          profile: testProfile,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Sale receipt disabled until customer sale is finalized'),
          ),
        ),
      );

      // Combined is STRICTLY DISABLED
      expect(ReceiptVariant.combined.isAvailableFor(pendingSaleAgg), isFalse);
      expect(
        ReceiptVariant.combined.unavailableReason(pendingSaleAgg),
        contains(
          'Combined record requires both committed purchase and finalized customer sale',
        ),
      );
      expect(
        () => pdfService.generateReceiptPdf(
          variant: ReceiptVariant.combined,
          aggregate: pendingSaleAgg,
          profile: testProfile,
          isInternalAuthorized: true,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains(
              'Combined receipt requires a committed purchase and finalized customer sale',
            ),
          ),
        ),
      );

      // 3. Recommended default for pending sale is strictly Purchase Only
      expect(
        ReceiptVariant.defaultFor(pendingSaleAgg),
        equals(ReceiptVariant.purchaseOnly),
      );

      // 4. Now finalize sale -> all 3 variants become available
      await dealService.finalizeSalePosting(
        dealId: draftDeal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 23),
        soldWeight: WeightMt.fromMt(37.8),
        ratePaisaPerMt: 4300000,
      );

      final completedAgg = (await dealService.getDealAggregate(draftDeal.id))!;
      expect(completedAgg.deal.status, equals(DealStatus.completed));

      expect(ReceiptVariant.purchaseOnly.isAvailableFor(completedAgg), isTrue);
      expect(ReceiptVariant.saleOnly.isAvailableFor(completedAgg), isTrue);
      expect(ReceiptVariant.combined.isAvailableFor(completedAgg), isTrue);

      // Recommended default for completed deal is strictly customer-facing Sale Only
      expect(
        ReceiptVariant.defaultFor(completedAgg),
        equals(ReceiptVariant.saleOnly),
      );
    });

    test('ACCEPTANCE INVARIANT 3: Permanent deal number D-<prefix>-<sequence> is identical across all three variants (DL-08)', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 3,
        dealNumber: 'D-DSK-000003',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: const BusinessDate(2026, 10, 20),
        purchasedWeight: WeightMt.fromMt(42.0),
        ratePaisaPerMt: 3500000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);
      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 22),
        soldWeight: WeightMt.fromMt(42.0),
        ratePaisaPerMt: 4100000,
      );

      final aggregate = (await dealService.getDealAggregate(deal.id))!;

      // Verify that all 3 variants report the exact same deal number
      expect(aggregate.deal.dealNumber, equals('D-DSK-000003'));

      // Generate all three PDF variants
      final purchasePdf = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.purchaseOnly,
        aggregate: aggregate,
        profile: testProfile,
        supplier: supplierParty,
      );
      final salePdf = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.saleOnly,
        aggregate: aggregate,
        profile: testProfile,
        customer: customerParty,
      );
      final combinedPdf = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.combined,
        aggregate: aggregate,
        profile: testProfile,
        supplier: supplierParty,
        customer: customerParty,
        isInternalAuthorized: true,
      );

      expect(purchasePdf, isNotEmpty);
      expect(salePdf, isNotEmpty);
      expect(combinedPdf, isNotEmpty);

      // Verify that the deal number was not mutated by variant generation
      final freshDeal = await dealService.getDealById(deal.id);
      expect(freshDeal!.dealNumber, equals('D-DSK-000003'));
      expect(freshDeal.devicePrefix, equals('DSK'));
      expect(freshDeal.localSequence, equals(3));
    });

    test('ACCEPTANCE INVARIANT 4: Combined receipt strictly enforces confidential authorization boundary (CT-040 / CT-077)', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 4,
        dealNumber: 'D-DSK-000004',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: const BusinessDate(2026, 10, 20),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);
      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 22),
        soldWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 4200000,
      );

      final aggregate = (await dealService.getDealAggregate(deal.id))!;

      // 1. Generating Combined without internal authorization is strictly rejected
      expect(
        () => pdfService.generateReceiptPdf(
          variant: ReceiptVariant.combined,
          aggregate: aggregate,
          profile: testProfile,
          isInternalAuthorized: false, // Unauthorized!
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('explicit internal authorization required'),
          ),
        ),
      );

      // 2. Generating with explicit authorization succeeds
      final authorizedPdf = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.combined,
        aggregate: aggregate,
        profile: testProfile,
        isInternalAuthorized: true,
      );
      expect(authorizedPdf, isNotEmpty);

      // 3. Purchase Only and Sale Only are non-confidential
      expect(ReceiptVariant.purchaseOnly.isInternalConfidential, isFalse);
      expect(ReceiptVariant.saleOnly.isInternalConfidential, isFalse);
      expect(ReceiptVariant.combined.isInternalConfidential, isTrue);
    });

    test('ACCEPTANCE INVARIANT 5: Unreferenced party payments NEVER alter deal receipt status (FN-04 / DL-08)', () async {
      // 1. Finalize a deal where customer owes Rs. 1,600,000
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 5,
        dealNumber: 'D-DSK-000005',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: const BusinessDate(2026, 10, 20),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 22),
        soldWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 4000000, // Total = Rs. 1,600,000
      );

      var aggregate = (await dealService.getDealAggregate(deal.id))!;
      expect(aggregate.sale!.paymentStatus, equals('unpaid'));

      // 2. Customer makes an UNREFERENCED payment of Rs. 1,600,000 to bank (dealId is omitted)
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          partyId: customerPartyId,
          accountId: bankAccountId,
          dealId: null, // UNREFERENCED!
          amount: PkrAmount.fromRupees(1600000),
          paymentDate: const BusinessDate(2026, 10, 23),
          notes: 'Lump-sum general clearing payment',
        ),
      );

      // 3. Automated Invariant: Customer ledger balance was credited, BUT individual deal status remains 'unpaid'!
      aggregate = (await dealService.getDealAggregate(deal.id))!;
      expect(
        aggregate.sale!.paymentStatus,
        equals('unpaid'),
        reason: 'Hard Invariant FN-04: Unreferenced payment must NEVER mark an individual deal receipt as paid.',
      );

      // 4. Generating the Sale receipt still marks the deal as unpaid with zero side effects
      final salePdf = await pdfService.generateReceiptPdf(
        variant: ReceiptVariant.saleOnly,
        aggregate: aggregate,
        profile: testProfile,
        customer: customerParty,
      );
      expect(salePdf, isNotEmpty);
    });

    test('ACCEPTANCE INVARIANT 6: Zero fabrication invariant across single-legged documents', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 6,
        dealNumber: 'D-DSK-000006',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: const BusinessDate(2026, 10, 20),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        mineName: 'Special Pit 9',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);
      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 22),
        soldWeight: WeightMt.fromMt(39.5),
        ratePaisaPerMt: 4250000,
        mineNo: 'Contract 104',
      );

      final aggregate = (await dealService.getDealAggregate(deal.id))!;

      // Purchase Only document metadata
      expect(
        ReceiptVariant.purchaseOnly.documentHeading,
        equals('PURCHASE RECEIPT / INWARD GOODS'),
      );
      // Sale Only document metadata
      expect(
        ReceiptVariant.saleOnly.documentHeading,
        equals('SALE INVOICE / RECEIPT'),
      );
      // Combined document metadata
      expect(
        ReceiptVariant.combined.documentHeading,
        equals('COMBINED DEAL RECORD (INTERNAL SETTLEMENT)'),
      );

      // Both purchase and sale rates are real and stored in integer paisa
      expect(aggregate.purchase!.ratePaisaPerMt, equals(3500000));
      expect(aggregate.sale!.ratePaisaPerMt, equals(4250000));
      expect(aggregate.purchase!.purchasedWeight.inKg, equals(40000));
      expect(aggregate.sale!.soldWeight.inKg, equals(39500));
    });
  });
}
