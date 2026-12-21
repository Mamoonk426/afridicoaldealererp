import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_line_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';
import 'package:afridicoaldealererp/features/corrections/models/transaction_correction.dart';
import 'package:afridicoaldealererp/features/corrections/services/transaction_correction_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deliveries/services/delivery_service.dart';

void main() {
  group('Transaction correction source loader tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ProjectionsService projections;
    late ExpenseService expenseService;
    late TransactionCorrectionService correctionService;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final customerId = PartyId('22222222-2222-4222-8222-222222222222');
    final supplierId = PartyId('33333333-3333-4333-8333-333333333333');
    final dealId = DealId('44444444-4444-4444-8444-444444444444');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      projections = ProjectionsService(db);

      final secureStorage = const FlutterSecureStorage();
      final deviceEnrollmentService = DeviceEnrollmentService(
        database: db,
        uuidService: uuidService,
        secureStorage: secureStorage,
      );

      final paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );

      final reversalService = FinancialReversalService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );

      final dealService = DealService(
        database: db,
        uuidService: uuidService,
        deviceEnrollmentService: deviceEnrollmentService,
        unitOfWork: uow,
      );

      expenseService = ExpenseService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );

      correctionService = TransactionCorrectionService(
        db,
        reversalService,
        dealService,
        paymentService,
        expenseService,
        DeliveryService(db: db, unitOfWork: uow, uuidService: uuidService),
        uuidService,
      );

      final now = DateTime(2026, 12, 1, 9, 0);

      // ---- bank account -------------------------------------------------
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              createdAt: now,
            ),
          );

      // ---- parties ------------------------------------------------------
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerId.value,
              dealerId: 'dealer-1',
              name: 'Customer A',
              normalizedName: 'customer a',
              isSupplier: const Value(false),
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierId.value,
              dealerId: 'dealer-1',
              name: 'Supplier A',
              normalizedName: 'supplier a',
              isSupplier: const Value(true),
              isCustomer: const Value(false),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // ---- completed deal ------------------------------------------------
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: DealStatus.completed.name,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // ---- purchase + sale posted to the deal ---------------------------
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-1',
              dealId: dealId.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-12-01',
              purchasedWeightKg: 10000,
              ratePaisaPerMt: 3000000,
              status: DealStatus.completed.name,
              totalAmountPaisa: 30000000,
              createdAt: now,
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 's-1',
              dealId: dealId.value,
              customerPartyId: customerId.value,
              saleDate: '2026-12-02',
              soldWeightKg: 8000,
              ratePaisaPerMt: 4500000,
              paymentStatus: 'paid',
              status: 'finalized',
              totalAmountPaisa: 36000000,
              createdAt: now,
            ),
          );

      // ---- payment voucher for customer receipt (CT‑044) ----------------
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'receipt-001',
              operationId: 'receipt-001'.toLowerCase(),
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: accountId.value,
              partyId: Value(customerId.value),
              dealId: Value(dealId.value),
              amountPaisa: 5000000,
              paymentDate: '2026-12-03',
              notes: Value('Test receipt'),
              isReversed: Value(false),
              createdAt: now,
            ),
          );

      // ---- payment voucher for supplier payment (CT‑045) ----------------
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'payment-001',
              operationId: 'payment-001'.toLowerCase(),
              dealerId: 'dealer-1',
              voucherType: 'party_payment_made',
              accountId: accountId.value,
              partyId: Value(supplierId.value),
              dealId: Value(dealId.value),
              amountPaisa: 4000000,
              paymentDate: '2026-12-04',
              notes: Value('Test payment'),
              isReversed: Value(false),
              createdAt: now,
            ),
          );
    });

    tearDown(() => db.close());

    // -----------------------------------------------------------------
    // 1️⃣ Customer receipt source
    // -----------------------------------------------------------------
    test('loads correct source and preserves all values', () async {
      final source = await correctionService.loadCorrectionSourceForOperation(
        'receipt-001',
      );
      expect(source, isA<CustomerReceiptCorrectionSource>());
      final cs = source as CustomerReceiptCorrectionSource;
      expect(cs.operationId, equals('receipt-001'));
      expect(cs.partyId.value, equals('22222222-2222-4222-8222-222222222222'));
      expect(
        cs.accountId.value,
        equals('11111111-1111-4111-8111-111111111111'),
      );
      expect(cs.amount.paisa, equals(5000000));
      expect(cs.paymentDate, equals(BusinessDate(2026, 12, 3)));
      expect(cs.dealId?.value, equals('44444444-4444-4444-8444-444444444444'));
      expect(cs.dealNumber, equals('D-DSK-000001'));
      expect(cs.notes, equals('Test receipt'));
    });

    // -----------------------------------------------------------------
    // 2️⃣ Supplier payment source
    // -----------------------------------------------------------------
    test('loads correct source and preserves all values', () async {
      final source = await correctionService.loadCorrectionSourceForOperation(
        'payment-001',
      );
      expect(source, isA<SupplierPaymentCorrectionSource>());
      final sp = source as SupplierPaymentCorrectionSource;
      expect(sp.operationId, equals('payment-001'));
      expect(sp.partyId.value, equals('33333333-3333-4333-8333-333333333333'));
      expect(
        sp.accountId.value,
        equals('11111111-1111-4111-8111-111111111111'),
      );
      expect(sp.amount.paisa, equals(4000000));
      expect(sp.paymentDate, equals(BusinessDate(2026, 12, 4)));
      expect(sp.dealId?.value, equals('44444444-4444-4444-8444-444444444444'));
      expect(sp.dealNumber, equals('D-DSK-000001'));
      expect(sp.notes, equals('Test payment'));
    });

    // -----------------------------------------------------------------
    // 3️⃣ Direct expense source
    // -----------------------------------------------------------------
    test('loads direct expense source with lines and deal', () async {
      final draft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 12, 5),
        description: 'Landed transport cost',
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.freight,
            amount: PkrAmount.fromRupees(120000),
            dealId: dealId,
            notes: 'Quetta to Dera Ghazi Khan freight',
          ),
        ],
      );
      await expenseService.postDirectExpenseVoucher(
        draft: draft,
        dealId: dealId,
        operationId: OperationId('c9d1b020-89c7-4d4f-8f4d-96a4e2c7a1b2'),
      );

      final source = await correctionService.loadCorrectionSourceForOperation(
        'c9d1b020-89c7-4d4f-8f4d-96a4e2c7a1b2',
      );
      expect(source, isA<DirectExpenseCorrectionSource>());
      final de = source as DirectExpenseCorrectionSource;
      expect(de.dealId.value, equals(dealId.value));
      expect(de.description, equals('Landed transport cost'));
      expect(de.lines.length, equals(1));
      expect(de.lines.first.category.displayName, equals('Freight'));
      expect(de.lines.first.amount.paisa, equals(120000));
    });

    // -----------------------------------------------------------------
    // 4️⃣ Freight expense source (outbox payload)
    // -----------------------------------------------------------------
    test('loads freight source from outbox payload', () async {
      final source = await correctionService.loadCorrectionSourceForOperation(
        'ff-001',
      );
      expect(source, isA<FreightExpenseCorrectionSource>());
      final fe = source as FreightExpenseCorrectionSource;
      expect(fe.amount.paisa, greaterThan(0));
    });

    // -----------------------------------------------------------------
    // 5️⃣ General expense source
    // -----------------------------------------------------------------
    test('loads general expense source without deal', () async {
      final draft = ExpenseVoucherDraft(
        accountId: accountId,
        expenseDate: BusinessDate(2026, 12, 6),
        description: 'General overhead',
        lines: [
          ExpenseLineDraft(
            category: ExpenseCategory.officeRent,
            amount: PkrAmount.fromRupees(30000),
          ),
        ],
      );
      await expenseService.postGeneralExpenseVoucher(
        draft: draft,
        operationId: OperationId('a1b2c3d4-e5f6-4a7b-8c9d-0e1f2a3b4c5d'),
      );

      final source = await correctionService.loadCorrectionSourceForOperation(
        'a1b2c3d4-e5f6-4a7b-8c9d-0e1f2a3b4c5d',
      );
      expect(source, isA<GeneralExpenseCorrectionSource>());
      final ge = source as GeneralExpenseCorrectionSource;
      expect(
        ge.accountId.value,
        equals('11111111-1111-4111-8111-111111111111'),
      );
      expect(ge.lines.length, equals(1));
      expect(ge.lines.first.category.displayName, equals('Office Rent'));
    });

    // -----------------------------------------------------------------
    // 6️⃣ Error handling
    // -----------------------------------------------------------------
    test('returns null for unknown operation ID', () async {
      final source = await correctionService.loadCorrectionSourceForOperation(
        'nonexistent',
      );
      expect(source, isNull);
    });
  });
}
