import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/services/owned_account_service.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_line_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/opening_balances/models/opening_balance_models.dart';
import 'package:afridicoaldealererp/features/opening_balances/services/opening_balance_service.dart';
import 'package:afridicoaldealererp/features/payments/models/internal_transfer_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/owner_drawing_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';
import 'package:afridicoaldealererp/features/reports/services/bank_cash_report_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';

void main() {
  group('Cash in Hand Comprehensive Diagnostic Test', () {
    late AppDatabase db;
    late UuidService uuidService;
    late OwnedAccountService accountService;
    late ProjectionsService projectionsService;
    late BankCashReportService reportService;
    late PaymentService paymentService;
    late ExpenseService expenseService;
    late OpeningBalanceService openingBalanceService;

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      projectionsService = ProjectionsService(db);
      reportService = BankCashReportService(db: db);
      accountService = OwnedAccountService(
        database: db,
        uuidService: uuidService,
        dealerId: '00000000-0000-0000-0000-000000000001',
      );
      paymentService = PaymentService(
        db: db,
        uuidService: uuidService,
        projectionsService: projectionsService,
      );
      expenseService = ExpenseService(
        db: db,
        uuidService: uuidService,
        projectionsService: projectionsService,
      );
      openingBalanceService = OpeningBalanceService(
        db: db,
        uuidService: uuidService,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('All cash movement types and query', () async {
      final cashAccount = await accountService.ensureCashInHand();
      final bankAccount = await accountService.createBankAccount(
        label: 'Meezan Current',
        bankName: 'Meezan Bank Ltd',
        accountNumber: '1234567890',
        iban: 'PK81MEZN0000000101010101',
      );

      final customerId = uuidService.generatePartyId();
      final supplierId = uuidService.generatePartyId();
      final today = BusinessDate.today();

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerId.value,
              dealerId: '00000000-0000-0000-0000-000000000001',
              name: 'Test Customer',
              normalizedName: 'test customer',
              isCustomer: const Value(true),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierId.value,
              dealerId: '00000000-0000-0000-0000-000000000001',
              name: 'Test Supplier',
              normalizedName: 'test supplier',
              isSupplier: const Value(true),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      // 1. Opening balance
      await openingBalanceService.postOpeningBalances(
        OpeningBalanceSetup(
          goLiveDate: today,
          accountBalances: [
            AccountOpeningBalanceDraft(
              accountId: cashAccount.id,
              accountLabel: 'Cash in Hand',
              type: OwnedAccountType.cash,
              balance: PkrAmount.fromRupees(100000),
            ),
          ],
          partyBalances: [],
          inventoryLots: [],
        ),
      );

      // 2. Customer payment received in cash
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: cashAccount.id,
          partyId: customerId,
          amount: PkrAmount.fromRupees(20000),
          paymentDate: today,
          notes: 'Customer receipt',
        ),
      );

      // 3. Supplier payment made in cash
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: cashAccount.id,
          partyId: supplierId,
          amount: PkrAmount.fromRupees(10000),
          paymentDate: today,
          notes: 'Supplier payment',
        ),
      );

      // 4. Transfer funds from bank to cash
      // First put some money in bank
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: bankAccount.id,
          partyId: customerId,
          amount: PkrAmount.fromRupees(50000),
          paymentDate: today,
          notes: 'Bank receipt',
        ),
      );

      await paymentService.postInternalTransferVoucher(
        draft: InternalTransferDraft(
          sourceAccountId: bankAccount.id,
          destinationAccountId: cashAccount.id,
          amount: PkrAmount.fromRupees(15000),
          transferDate: today,
          notes: 'ATM withdrawal to cash',
        ),
      );

      // 5. Owner drawing in cash
      await paymentService.postOwnerDrawingVoucher(
        draft: OwnerDrawingDraft(
          accountId: cashAccount.id,
          amount: PkrAmount.fromRupees(5000),
          drawingDate: today,
          notes: 'Personal drawing',
        ),
      );

      // 6. General expense in cash
      await expenseService.postGeneralExpenseVoucher(
        draft: ExpenseVoucherDraft(
          accountId: cashAccount.id,
          expenseDate: today,
          description: 'Office tea',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.teaRefreshment,
              amount: PkrAmount.fromRupees(1000),
              notes: 'Tea',
            ),
          ],
        ),
      );

      // Fetch projection statement
      final projStatement = await projectionsService.getAccountStatement(
        cashAccount.id,
      );

      // Fetch report statement
      final reportStatement = await reportService.getDetailedAccountStatement(
        accountId: cashAccount.id,
      );

      expect(projStatement.entries.length, 6);
      expect(reportStatement.movements.length, 6);
    });
  });
}
