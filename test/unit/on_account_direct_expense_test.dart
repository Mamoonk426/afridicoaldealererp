import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide ExpenseLine, ExpenseVoucher, Party, PaymentVoucher;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/device_installation.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/operation_dedup_service.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_validation_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/database_restore_service.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_line_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/freight_payment_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/parties/services/party_service.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';
import 'package:afridicoaldealererp/features/reports/models/expense_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/expense_report_service.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('On-account direct expenses ("pay later")', () {
    late AppDatabase db;
    late UuidService uuidService;
    late PeriodManagementService periodService;
    late UnitOfWork uow;
    late ProjectionsService projections;
    late ExpenseService expenseService;
    late PaymentService paymentService;
    late PartyService partyService;
    late FinancialReversalService reversalService;
    late ExpenseReportService reportService;

    const dealerId = '11111111-1111-4111-8111-111111111111';
    final fundedAccountId = AccountId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final zeroCashAccountId = AccountId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final pendingDealId = DealId('22222222-2222-4222-8222-222222222222');
    final completedDealId = DealId('33333333-3333-4333-8333-333333333333');
    final draftDealId = DealId('44444444-4444-4444-8444-444444444444');
    final supplierPartyId = PartyId('55555555-5555-4555-8555-555555555555');
    final transporterPartyId = PartyId('66666666-6666-4666-8666-666666666666');
    final serviceProviderPartyId = PartyId(
      '77777777-7777-4777-8777-777777777777',
    );
    final archivedTransporterId = PartyId(
      '88888888-8888-4888-8888-888888888888',
    );
    final customerPartyId = PartyId('99999999-9999-4999-8999-999999999999');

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
      expenseService = ExpenseService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );
      partyService = PartyService(
        database: db,
        uuidService: uuidService,
        dealerId: dealerId,
      );
      reversalService = FinancialReversalService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        periodService: periodService,
        today: () => const BusinessDate(2026, 11, 15),
      );
      reportService = ExpenseReportService(db: db);

      final now = DateTime.utc(2026, 10, 1);

      await db
          .into(db.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: dealerId,
              businessName: 'Afridi Coal Traders',
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.devices)
          .insert(
            DevicesCompanion.insert(
              id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
              deviceUuid: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
              devicePrefix: 'DSK',
              createdAt: now,
            ),
          );

      // Funded bank account + zero cash account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: fundedAccountId.value,
              dealerId: dealerId,
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Main',
              createdAt: now,
            ),
          );
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: zeroCashAccountId.value,
              dealerId: dealerId,
              accountType: 'CASH',
              accountLabel: 'Empty Cash Box',
              isSystemCash: const Value(true),
              createdAt: now,
            ),
          );

      // Fund Meezan Bank with PKR 1,000,000; leave Empty Cash Box at 0.
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: fundedAccountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: const BusinessDate(2026, 10, 1),
        journalEntry: JournalEntryDraft(
          memo: 'Opening bank balance',
          lines: [
            JournalLineDraft.debit(
              accountId: fundedAccountId,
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

      // Parties: supplier-only, customer-only, transporter, service provider, archived transporter
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: dealerId,
              name: 'Quetta Pit Supplier',
              normalizedName: 'quetta pit supplier',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: dealerId,
              name: 'Brick Kiln Customer',
              normalizedName: 'brick kiln customer',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: transporterPartyId.value,
              dealerId: dealerId,
              name: 'Khyber Freight Carriers',
              normalizedName: 'khyber freight carriers',
              isTransporter: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: serviceProviderPartyId.value,
              dealerId: dealerId,
              name: 'Yard Loading Contractors',
              normalizedName: 'yard loading contractors',
              isServiceProvider: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: archivedTransporterId.value,
              dealerId: dealerId,
              name: 'Old Retired Transport',
              normalizedName: 'old retired transport',
              isTransporter: const Value(true),
              archivedAt: Value(now),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Unsold deal (pending_sale) with PKR 400,000 purchase
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: pendingDealId.value,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000101',
              devicePrefix: 'DSK',
              localSequence: 101,
              status: DealStatus.pendingSale.dbValue,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'pur-101',
              dealId: pendingDealId.value,
              supplierPartyId: supplierPartyId.value,
              purchaseDate: '2026-10-05',
              purchasedWeightKg: 20000,
              ratePaisaPerMt: 2000000,
              totalAmountPaisa: 40000000, // 400,000 PKR
              status: 'posted',
              createdAt: now,
            ),
          );

      // Completed deal with finalized sale
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: completedDealId.value,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000102',
              devicePrefix: 'DSK',
              localSequence: 102,
              status: DealStatus.completed.dbValue,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'pur-102',
              dealId: completedDealId.value,
              supplierPartyId: supplierPartyId.value,
              purchaseDate: '2026-10-05',
              purchasedWeightKg: 20000,
              ratePaisaPerMt: 2000000,
              totalAmountPaisa: 40000000,
              status: 'posted',
              createdAt: now,
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 'sale-102',
              dealId: completedDealId.value,
              customerPartyId: customerPartyId.value,
              saleDate: '2026-10-08',
              soldWeightKg: 20000,
              ratePaisaPerMt: 2600000,
              totalAmountPaisa: 52000000, // 520,000 PKR
              status: 'finalized',
              paymentStatus: 'unpaid',
              createdAt: now,
            ),
          );

      // Draft deal
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: draftDealId.value,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000103',
              devicePrefix: 'DSK',
              localSequence: 103,
              status: DealStatus.draft.dbValue,
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'on_account direct expense posts balanced journal without bank line, decreases payee balance, leaves cash/bank unchanged, and works with zero cash',
      () async {
        final bankBefore = await projections.getAccountBalance(fundedAccountId);
        final cashBefore = await projections.getAccountBalance(
          zeroCashAccountId,
        );
        expect(cashBefore.currentBalance.paisa, 0);

        final voucher = await expenseService.postDirectExpenseVoucher(
          dealId: pendingDealId,
          draft: ExpenseVoucherDraft(
            payeeId: serviceProviderPartyId,
            expenseDate: const BusinessDate(2026, 10, 10),
            description: 'Loading crew pay later',
            lines: [
              ExpenseLineDraft(
                category: ExpenseCategory.loading,
                amount: PkrAmount.fromRupees(12000),
                notes: 'Mine yard loading',
              ),
              ExpenseLineDraft(
                category: ExpenseCategory.weighbridge,
                amount: PkrAmount.fromRupees(3000),
                notes: 'Kanta slip',
              ),
            ],
          ),
        );

        expect(voucher.settlementMode, 'on_account');
        expect(voucher.isOnAccount, isTrue);
        expect(voucher.accountId, isNull);
        expect(voucher.payeeId, serviceProviderPartyId);
        expect(voucher.totalAmount.paisa, 1500000);

        // Journal has Dr asset (unsold -> Inventory), Cr liability (payee), and ZERO bank/cash lines
        final entry = await (db.select(
          db.journalEntries,
        )..where((e) => e.operationId.equals(voucher.operationId.value))).getSingle();
        final lines = await (db.select(
          db.journalLines,
        )..where((l) => l.entryId.equals(entry.id))).get();

        expect(lines, hasLength(2));
        expect(lines.where((l) => l.accountId != null), isEmpty);

        final debitLine = lines.singleWhere((l) => l.debitPaisa > 0);
        final creditLine = lines.singleWhere((l) => l.creditPaisa > 0);
        expect(debitLine.accountType, AccountType.asset.name);
        expect(debitLine.debitPaisa, 1500000);
        expect(creditLine.accountType, AccountType.liability.name);
        expect(creditLine.partyId, serviceProviderPartyId.value);
        expect(creditLine.creditPaisa, 1500000);

        // Payee balance becomes -15,000 PKR (payable)
        final payeeBal = await projections.getPartyBalance(
          serviceProviderPartyId,
        );
        expect(payeeBal.signedNetBalance.paisa, -1500000);

        // Cash and bank balances remain completely unchanged
        final bankAfter = await projections.getAccountBalance(fundedAccountId);
        final cashAfter = await projections.getAccountBalance(
          zeroCashAccountId,
        );
        expect(bankAfter.currentBalance, bankBefore.currentBalance);
        expect(cashAfter.currentBalance.paisa, 0);

        // Reports & deal landed cost include on-account expense immediately
        final dealProf = await projections.getDealProfitability(pendingDealId);
        expect(dealProf.directExpenses.paisa, 1500000);
        expect(dealProf.totalLandedCogs.paisa, 41500000); // 400k + 15k

        final expReport = await reportService.getExpenseReport(
          const ExpenseReportFilter(
            fromDate: BusinessDate(2026, 10, 10),
            toDate: BusinessDate(2026, 10, 10),
          ),
        );
        expect(expReport.summary.totalDirectExpenses.paisa, 1500000);
        expect(expReport.items.first.payingAccountId, isNull);
        expect(
          expReport.items.first.payingAccountLabel,
          'On Account: Yard Loading Contractors',
        );
      },
    );

    test(
      'unsold deal debits asset (Inventory) while sold deal debits expense (COGS)',
      () async {
        final vUnsold = await expenseService.postDirectExpenseVoucher(
          dealId: pendingDealId,
          draft: ExpenseVoucherDraft(
            payeeId: serviceProviderPartyId,
            expenseDate: const BusinessDate(2026, 10, 10),
            lines: [
              ExpenseLineDraft(
                category: ExpenseCategory.loading,
                amount: PkrAmount.fromRupees(5000),
              ),
            ],
          ),
        );
        final vSold = await expenseService.postDirectExpenseVoucher(
          dealId: completedDealId,
          draft: ExpenseVoucherDraft(
            payeeId: transporterPartyId,
            expenseDate: const BusinessDate(2026, 10, 11),
            lines: [
              ExpenseLineDraft(
                category: ExpenseCategory.freight,
                amount: PkrAmount.fromRupees(25000),
              ),
            ],
          ),
        );

        final unsoldEntry = await (db.select(
          db.journalEntries,
        )..where((e) => e.operationId.equals(vUnsold.operationId.value))).getSingle();
        final unsoldLines = await (db.select(
          db.journalLines,
        )..where((l) => l.entryId.equals(unsoldEntry.id))).get();
        expect(
          unsoldLines.singleWhere((l) => l.debitPaisa > 0).accountType,
          AccountType.asset.name,
        );

        final soldEntry = await (db.select(
          db.journalEntries,
        )..where((e) => e.operationId.equals(vSold.operationId.value))).getSingle();
        final soldLines = await (db.select(
          db.journalLines,
        )..where((l) => l.entryId.equals(soldEntry.id))).get();
        expect(
          soldLines.singleWhere((l) => l.debitPaisa > 0).accountType,
          AccountType.expense.name,
        );

        // Deal profitability for sold deal absorbs the 25k on-account COGS immediately
        final soldProf = await projections.getDealProfitability(completedDealId);
        expect(soldProf.directExpenses.paisa, 2500000);
        expect(soldProf.totalLandedCogs.paisa, 42500000); // 400k + 25k
        expect(soldProf.grossProfit?.paisa, 9500000); // 520k - 425k
      },
    );

    test(
      'paid mode direct expense behavior is unchanged (strict funds check + bank credit line)',
      () async {
        // Zero-cash paid attempt still fails with InsufficientFundsFailure
        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: pendingDealId,
            draft: ExpenseVoucherDraft(
              accountId: zeroCashAccountId,
              expenseDate: const BusinessDate(2026, 10, 10),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.loading,
                  amount: PkrAmount.fromRupees(1000),
                ),
              ],
            ),
          ),
          throwsA(isA<InsufficientFundsFailure>()),
        );

        final paidVoucher = await expenseService.postDirectExpenseVoucher(
          dealId: pendingDealId,
          draft: ExpenseVoucherDraft(
            accountId: fundedAccountId,
            expenseDate: const BusinessDate(2026, 10, 10),
            lines: [
              ExpenseLineDraft(
                category: ExpenseCategory.loading,
                amount: PkrAmount.fromRupees(10000),
              ),
            ],
          ),
        );

        expect(paidVoucher.settlementMode, 'paid');
        expect(paidVoucher.isPaid, isTrue);
        expect(paidVoucher.accountId, fundedAccountId);
        expect(paidVoucher.payeeId, isNull);

        final bankAfter = await projections.getAccountBalance(fundedAccountId);
        expect(bankAfter.currentBalance.paisa, 99000000); // 1,000,000 - 10,000
      },
    );

    test(
      'freight payment supports on_account through same path with transporter payee',
      () async {
        final freightVoucher = await expenseService.postTransportFreightPayment(
          draft: FreightPaymentDraft(
            dealId: pendingDealId,
            payeeId: transporterPartyId,
            amount: PkrAmount.fromRupees(45000),
            paymentDate: const BusinessDate(2026, 10, 12),
            truckPlate: 'TL-8844',
            biltyNumber: 'BL-2026',
            transporterName: 'Khyber Freight Carriers',
          ),
        );

        expect(freightVoucher.isOnAccount, isTrue);
        expect(freightVoucher.accountId, isNull);
        expect(freightVoucher.payeeId, transporterPartyId);
        expect(
          (await projections.getPartyBalance(transporterPartyId))
              .signedNetBalance
              .paisa,
          -4500000,
        );
      },
    );

    test(
      'rejects invalid account/payee combinations and blocks on_account for general expenses',
      () async {
        // Both accountId and payeeId set on ExpenseVoucherDraft
        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: pendingDealId,
            draft: ExpenseVoucherDraft(
              accountId: fundedAccountId,
              payeeId: transporterPartyId,
              expenseDate: const BusinessDate(2026, 10, 10),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.loading,
                  amount: PkrAmount.fromRupees(1000),
                ),
              ],
            ),
          ),
          throwsA(isA<ValidationFailure>()),
        );

        // Neither accountId nor payeeId set on ExpenseVoucherDraft
        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: pendingDealId,
            draft: ExpenseVoucherDraft(
              expenseDate: const BusinessDate(2026, 10, 10),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.loading,
                  amount: PkrAmount.fromRupees(1000),
                ),
              ],
            ),
          ),
          throwsA(isA<ValidationFailure>()),
        );

        // FreightPaymentDraft invalid combinations
        expect(
          () => FreightPaymentDraft(
            dealId: pendingDealId,
            accountId: fundedAccountId,
            payeeId: transporterPartyId,
            amount: PkrAmount.fromRupees(5000),
            paymentDate: const BusinessDate(2026, 10, 10),
          ).validate(),
          throwsA(isA<ValidationFailure>()),
        );
        expect(
          () => FreightPaymentDraft(
            dealId: pendingDealId,
            amount: PkrAmount.fromRupees(5000),
            paymentDate: const BusinessDate(2026, 10, 10),
          ).validate(),
          throwsA(isA<ValidationFailure>()),
        );

        // General expense rejects on_account mode strictly
        await expectLater(
          expenseService.postGeneralExpenseVoucher(
            draft: ExpenseVoucherDraft(
              payeeId: serviceProviderPartyId,
              expenseDate: const BusinessDate(2026, 10, 10),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.officeRent,
                  amount: PkrAmount.fromRupees(50000),
                ),
              ],
            ),
          ),
          throwsA(isA<ValidationFailure>()),
        );
      },
    );

    test(
      'rejects missing, archived, or non-transporter/non-service-provider payees and draft deals',
      () async {
        // Missing payee
        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: pendingDealId,
            draft: ExpenseVoucherDraft(
              payeeId: PartyId('00000000-0000-4000-8000-000000000099'),
              expenseDate: const BusinessDate(2026, 10, 10),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.loading,
                  amount: PkrAmount.fromRupees(2000),
                ),
              ],
            ),
          ),
          throwsA(isA<InvalidReferenceFailure>()),
        );

        // Archived transporter
        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: pendingDealId,
            draft: ExpenseVoucherDraft(
              payeeId: archivedTransporterId,
              expenseDate: const BusinessDate(2026, 10, 10),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.freight,
                  amount: PkrAmount.fromRupees(2000),
                ),
              ],
            ),
          ),
          throwsA(isA<ValidationFailure>()),
        );

        // Supplier-only (neither transporter nor service provider)
        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: pendingDealId,
            draft: ExpenseVoucherDraft(
              payeeId: supplierPartyId,
              expenseDate: const BusinessDate(2026, 10, 10),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.loading,
                  amount: PkrAmount.fromRupees(2000),
                ),
              ],
            ),
          ),
          throwsA(isA<ValidationFailure>()),
        );

        // Draft deal rejected
        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: draftDealId,
            draft: ExpenseVoucherDraft(
              payeeId: serviceProviderPartyId,
              expenseDate: const BusinessDate(2026, 10, 10),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.loading,
                  amount: PkrAmount.fromRupees(2000),
                ),
              ],
            ),
          ),
          throwsA(isA<ValidationFailure>()),
        );
      },
    );

    test(
      'settlement via Make Payment (without dealId): full brings payee to 0, partial reduces payable, overpay creates advance, and deal supplier projection stays unaffected',
      () async {
        // Post PKR 50,000 on-account freight for transporter on pendingDealId
        await expenseService.postTransportFreightPayment(
          draft: FreightPaymentDraft(
            dealId: pendingDealId,
            payeeId: transporterPartyId,
            amount: PkrAmount.fromRupees(50000),
            paymentDate: const BusinessDate(2026, 10, 10),
          ),
        );
        expect(
          (await projections.getPartyBalance(transporterPartyId))
              .signedNetBalance
              .paisa,
          -5000000,
        );

        // 1. Partial settlement (PKR 20,000, dealId: null) -> -30,000 remaining
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            partyId: transporterPartyId,
            accountId: fundedAccountId,
            amount: PkrAmount.fromRupees(20000),
            paymentDate: const BusinessDate(2026, 10, 12),
          ),
        );
        expect(
          (await projections.getPartyBalance(transporterPartyId))
              .signedNetBalance
              .paisa,
          -3000000,
        );

        // 2. Remaining settlement (PKR 30,000, dealId: null) -> 0
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            partyId: transporterPartyId,
            accountId: fundedAccountId,
            amount: PkrAmount.fromRupees(30000),
            paymentDate: const BusinessDate(2026, 10, 13),
          ),
        );
        expect(
          (await projections.getPartyBalance(transporterPartyId))
              .signedNetBalance
              .paisa,
          0,
        );

        // Deal supplier settlement remains untouched (0 paid to coal supplier)
        final settlement = await projections.getDealSettlement(pendingDealId);
        expect(settlement.supplierPaidAmount.paisa, 0);

        // 3. Overpayment (PKR 10,000) -> advance (+10,000)
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            partyId: transporterPartyId,
            accountId: fundedAccountId,
            amount: PkrAmount.fromRupees(10000),
            paymentDate: const BusinessDate(2026, 10, 14),
          ),
        );
        expect(
          (await projections.getPartyBalance(transporterPartyId))
              .signedNetBalance
              .paisa,
          1000000,
        );
      },
    );

    test(
      'reversing on_account expense after payment does not block and surfaces advance warning',
      () async {
        final voucher = await expenseService.postDirectExpenseVoucher(
          dealId: pendingDealId,
          draft: ExpenseVoucherDraft(
            payeeId: serviceProviderPartyId,
            expenseDate: const BusinessDate(2026, 10, 10),
            lines: [
              ExpenseLineDraft(
                category: ExpenseCategory.loading,
                amount: PkrAmount.fromRupees(30000),
              ),
            ],
          ),
        );

        // Settle the payee in full (balance becomes 0)
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            partyId: serviceProviderPartyId,
            accountId: fundedAccountId,
            amount: PkrAmount.fromRupees(30000),
            paymentDate: const BusinessDate(2026, 10, 11),
          ),
        );
        expect(
          (await projections.getPartyBalance(serviceProviderPartyId))
              .signedNetBalance
              .paisa,
          0,
        );

        // Reverse the on-account expense after settlement
        final originalEntry = await (db.select(
          db.journalEntries,
        )..where((e) => e.operationId.equals(voucher.operationId.value))).getSingle();
        final result = await reversalService.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: JournalEntryId(originalEntry.id),
            reason: 'Duplicate loading charge entered in error',
          ),
        );

        // Not blocked, warning string surfaced, payee balance is now +30,000 advance
        expect(result.warning, isNotNull);
        expect(result.warning, contains('Yard Loading Contractors'));
        expect(result.warning, contains('advance'));
        expect(
          (await projections.getPartyBalance(serviceProviderPartyId))
              .signedNetBalance
              .paisa,
          3000000,
        );

        // Reversed expense voucher marked reversed and removed from deal landed cost
        final reversedRow = await (db.select(
          db.expenseVouchers,
        )..where((v) => v.id.equals(voucher.id))).getSingle();
        expect(reversedRow.isReversed, isTrue);
        expect(
          (await projections.getDealProfitability(pendingDealId))
              .directExpenses
              .paisa,
          0,
        );
      },
    );

    test(
      'rejects closed accounting period and enforces duplicate operationId idempotency',
      () async {
        final period = await periodService.getOrCreatePeriodForDate(
          const BusinessDate(2026, 9, 15),
        );
        await periodService.closePeriod(period.periodName, closedBy: 'dealer');

        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: pendingDealId,
            draft: ExpenseVoucherDraft(
              payeeId: transporterPartyId,
              expenseDate: const BusinessDate(2026, 9, 15),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.freight,
                  amount: PkrAmount.fromRupees(10000),
                ),
              ],
            ),
          ),
          throwsA(isA<LockedPeriodFailure>()),
        );

        final fixedOpId = uuidService.generateOperationId();
        await expenseService.postDirectExpenseVoucher(
          dealId: pendingDealId,
          operationId: fixedOpId,
          draft: ExpenseVoucherDraft(
            payeeId: transporterPartyId,
            expenseDate: const BusinessDate(2026, 10, 15),
            lines: [
              ExpenseLineDraft(
                category: ExpenseCategory.freight,
                amount: PkrAmount.fromRupees(10000),
              ),
            ],
          ),
        );

        await expectLater(
          expenseService.postDirectExpenseVoucher(
            dealId: pendingDealId,
            operationId: fixedOpId,
            draft: ExpenseVoucherDraft(
              payeeId: transporterPartyId,
              expenseDate: const BusinessDate(2026, 10, 15),
              lines: [
                ExpenseLineDraft(
                  category: ExpenseCategory.freight,
                  amount: PkrAmount.fromRupees(10000),
                ),
              ],
            ),
          ),
          throwsA(isA<DuplicateOperationException>()),
        );

        expect(
          (await projections.getPartyBalance(transporterPartyId))
              .signedNetBalance
              .paisa,
          -1000000,
        );
      },
    );

    test(
      'backup export & restore round-trip preserves isServiceProvider and on_account expense voucher',
      () async {
        final createdProvider = await partyService.createParty(
          name: 'Kanta Weighbridge Services',
          isSupplier: false,
          isCustomer: false,
          isServiceProvider: true,
        );
        expect(createdProvider.isServiceProvider, isTrue);

        final voucher = await expenseService.postDirectExpenseVoucher(
          dealId: pendingDealId,
          draft: ExpenseVoucherDraft(
            payeeId: createdProvider.id,
            expenseDate: const BusinessDate(2026, 10, 18),
            description: 'On-account weighbridge fee',
            lines: [
              ExpenseLineDraft(
                category: ExpenseCategory.weighbridge,
                amount: PkrAmount.fromRupees(4500),
              ),
            ],
          ),
        );

        expect(await partyService.isPartyInUse(createdProvider.id), isTrue);

        final deviceService = DeviceEnrollmentService(
          database: db,
          uuidService: uuidService,
          defaultPlatform: DevicePlatform.desktop,
        );
        final exportService = BackupExportService(
          database: db,
          uuidService: uuidService,
          deviceEnrollmentService: deviceService,
        );
        final package = await exportService.createBackupPackage();

        // Restore into a fresh database
        final restoreDb = AppDatabase.forTesting(NativeDatabase.memory());
        final safetyDir = await Directory.systemTemp.createTemp(
          'on_account_restore_',
        );
        try {
          final restoreDeviceService = DeviceEnrollmentService(
            database: restoreDb,
            uuidService: uuidService,
            defaultPlatform: DevicePlatform.desktop,
          );
          final restoreExport = BackupExportService(
            database: restoreDb,
            uuidService: uuidService,
            deviceEnrollmentService: restoreDeviceService,
          );
          final restoreService = DatabaseRestoreService(
            database: restoreDb,
            validationService: const BackupValidationService(),
            exportService: restoreExport,
          );

          await restoreService.executeRestore(
            package: package,
            currentDealerId: dealerId,
            userConfirmed: true,
            safetyBackupDir: safetyDir,
          );

          final restoredParty = await (restoreDb.select(
            restoreDb.parties,
          )..where((p) => p.id.equals(createdProvider.id.value))).getSingle();
          expect(restoredParty.isServiceProvider, isTrue);

          final restoredVoucher = await (restoreDb.select(
            restoreDb.expenseVouchers,
          )..where((v) => v.id.equals(voucher.id))).getSingle();
          expect(restoredVoucher.settlementMode, 'on_account');
          expect(restoredVoucher.accountId, isNull);
          expect(restoredVoucher.payeePartyId, createdProvider.id.value);

          final restoredProj = ProjectionsService(restoreDb);
          final restoredBal = await restoredProj.getPartyBalance(
            createdProvider.id,
          );
          expect(restoredBal.signedNetBalance.paisa, -450000);
        } finally {
          await restoreDb.close();
          safetyDir.deleteSync(recursive: true);
        }
      },
    );
  });
}
