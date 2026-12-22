import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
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
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/internal_transfer_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/freight_payment_draft.dart';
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
    late PaymentService paymentService;
    late TransactionCorrectionService correctionService;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final destinationAccountId = AccountId(
      '55555555-5555-4555-8555-555555555555',
    );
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

      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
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

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: destinationAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Cash Counter',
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

      // Seed an opening balance so paid expense and supplier-payment posting
      // services can enforce their normal insufficient-funds checks.
      await uow.executeCommand(
        operationId: OperationId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
        aggregateType: 'account',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: BusinessDate(2026, 12, 1),
        journalEntry: JournalEntryDraft(
          memo: 'Test opening balance',
          lines: [
            JournalLineDraft.debit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(1000000),
            ),
          ],
        ),
        payload: const {},
        action: (_) async {},
      );

      // Post receipts/payments through PaymentService so voucher and original
      // journal rows are created atomically, as they are in production.
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: customerId,
          dealId: dealId,
          amount: PkrAmount.fromPaisa(5000000),
          paymentDate: BusinessDate(2026, 12, 3),
          notes: 'Test receipt',
        ),
        operationId: OperationId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
      );
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierId,
          dealId: dealId,
          amount: PkrAmount.fromPaisa(4000000),
          paymentDate: BusinessDate(2026, 12, 4),
          notes: 'Test payment',
        ),
        operationId: OperationId('cccccccc-cccc-4ccc-8ccc-cccccccccccc'),
      );
    });

    tearDown(() => db.close());

    // -----------------------------------------------------------------
    // 1️⃣ Customer receipt source
    // -----------------------------------------------------------------
    test('loads correct source and preserves all values', () async {
      final source = await correctionService.loadCorrectionSourceForOperation(
        'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      );
      expect(source, isA<CustomerReceiptCorrectionSource>());
      final cs = source as CustomerReceiptCorrectionSource;
      expect(cs.operationId, equals('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'));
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
        'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
      );
      expect(source, isA<SupplierPaymentCorrectionSource>());
      final sp = source as SupplierPaymentCorrectionSource;
      expect(sp.operationId, equals('cccccccc-cccc-4ccc-8ccc-cccccccccccc'));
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
    // 3️⃣ Internal transfer source
    // -----------------------------------------------------------------
    test(
      'loads internal transfer source with both accounts and values',
      () async {
        const operationId = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
        await paymentService.postInternalTransferVoucher(
          draft: InternalTransferDraft(
            sourceAccountId: accountId,
            destinationAccountId: destinationAccountId,
            amount: PkrAmount.fromRupees(25000),
            transferDate: BusinessDate(2026, 12, 5),
            notes: 'Cash replenishment',
          ),
          operationId: OperationId(operationId),
        );

        final source = await correctionService.loadCorrectionSourceForOperation(
          operationId,
        );
        expect(source, isA<InternalTransferCorrectionSource>());
        final transfer = source as InternalTransferCorrectionSource;
        expect(transfer.operationId, operationId);
        expect(transfer.sourceAccountId, accountId);
        expect(transfer.destinationAccountId, destinationAccountId);
        expect(transfer.amount, PkrAmount.fromRupees(25000));
        expect(transfer.transferDate, BusinessDate(2026, 12, 5));
        expect(transfer.notes, 'Cash replenishment');
      },
    );

    // -----------------------------------------------------------------
    // 4️⃣ Direct expense source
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
      expect(
        de.lines.first.category.displayName,
        equals('Freight / Transport'),
      );
      expect(de.lines.first.amount.paisa, equals(12000000));
    });

    // -----------------------------------------------------------------
    // 4️⃣ Freight expense source (outbox payload)
    // -----------------------------------------------------------------
    test(
      'loads freight source from its posted voucher and outbox payload',
      () async {
        const operationId = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
        await expenseService.postTransportFreightPayment(
          draft: FreightPaymentDraft(
            dealId: dealId,
            accountId: accountId,
            amount: PkrAmount.fromRupees(65000),
            paymentDate: BusinessDate(2026, 12, 5),
            truckPlate: 'TK-8899',
            driverName: 'Sher Khan',
            biltyNumber: 'BL-1001',
            transporterName: 'Quetta Goods',
            notes: 'Freight test',
          ),
          operationId: OperationId(operationId),
        );

        final source = await correctionService.loadCorrectionSourceForOperation(
          operationId,
        );
        expect(source, isA<FreightExpenseCorrectionSource>());
        final freight = source as FreightExpenseCorrectionSource;
        expect(freight.operationId, operationId);
        expect(freight.amount.paisa, PkrAmount.fromRupees(65000).paisa);
        expect(freight.biltyNumber, 'BL-1001');
        expect(freight.truckPlate, 'TK-8899');
        expect(freight.transporterName, 'Quetta Goods');
      },
    );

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
