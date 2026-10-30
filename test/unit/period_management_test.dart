import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CT-012 Go-Live Cutoff and Month-Period Model Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late PeriodManagementService periodService;
    late UnitOfWork uow;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      periodService = PeriodManagementService(db);
      uow = UnitOfWork(
        db: db,
        uuidService: uuidService,
        periodService: periodService,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('sets and retrieves immutable go-live cutoff date', () async {
      expect(await periodService.getGoLiveDate(), isNull);

      const goLive = BusinessDate(2026, 10, 1);
      await periodService.setGoLiveDate(goLive);

      final retrieved = await periodService.getGoLiveDate();
      expect(retrieved, equals(goLive));
      expect(retrieved!.formatIso(), '2026-10-01');
    });

    test('pre-cutoff standard postings are blocked while opening vouchers are permitted', () async {
      const goLive = BusinessDate(2026, 10, 1);
      await periodService.setGoLiveDate(goLive);

      // Pre-cutoff standard date: 2026-09-25
      const preCutoffDate = BusinessDate(2026, 9, 25);
      expect(
        () => periodService.validatePostingDate(
          preCutoffDate,
          isOpeningVoucher: false,
        ),
        throwsA(isA<PreCutoffPostingException>()),
      );

      // Pre-cutoff opening voucher is permitted
      await expectLater(
        periodService.validatePostingDate(
          preCutoffDate,
          isOpeningVoucher: true,
        ),
        completes,
      );

      // Post-cutoff standard date: 2026-10-05 is permitted
      await expectLater(
        periodService.validatePostingDate(
          const BusinessDate(2026, 10, 5),
          isOpeningVoucher: false,
        ),
        completes,
      );
    });

    test('derives accurate monthly period bounds in Asia/Karachi timezone', () {
      final (octStart, octEnd) = PeriodManagementService.boundsForMonth(
        2026,
        10,
      );
      expect(octStart.formatIso(), '2026-10-01');
      expect(octEnd.formatIso(), '2026-10-31');

      final (febStart, febEnd) = PeriodManagementService.boundsForMonth(
        2026,
        2,
      );
      expect(febStart.formatIso(), '2026-02-01');
      expect(febEnd.formatIso(), '2026-02-28');

      final (decStart, decEnd) = PeriodManagementService.boundsForMonth(
        2026,
        12,
      );
      expect(decStart.formatIso(), '2026-12-01');
      expect(decEnd.formatIso(), '2026-12-31');
    });

    test(
      'closing an accounting period blocks subsequent postings to that month',
      () async {
        const octDate = BusinessDate(2026, 10, 15);
        final period = await periodService.getOrCreatePeriodForDate(octDate);
        expect(period.periodName, '2026-10');
        expect(period.isClosed, isFalse);

        // Close period 2026-10
        await periodService.closePeriod(
          '2026-10',
          closedBy: 'dealer-owner-uuid',
        );

        expect(await periodService.isPeriodClosed(octDate), isTrue);

        // Subsequent postings into closed 2026-10 must fail with LockedPeriodFailure
        expect(
          () => periodService.validatePostingDate(octDate),
          throwsA(isA<LockedPeriodFailure>()),
        );

        // Future open month (2026-11) remains open and writable
        const novDate = BusinessDate(2026, 11, 5);
        await expectLater(
          periodService.validatePostingDate(novDate),
          completes,
        );
      },
    );

    test(
      'UnitOfWork integration blocks pre-cutoff and closed-period commands',
      () async {
        const goLive = BusinessDate(2026, 10, 1);
        await periodService.setGoLiveDate(goLive);

        // Close month 2026-10
        await periodService.getOrCreatePeriodForDate(
          const BusinessDate(2026, 10, 10),
        );
        await periodService.closePeriod('2026-10', closedBy: 'admin');

        final journal = JournalEntryDraft(
          memo: 'Test entry',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(10000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(10000),
            ),
          ],
        );

        // 1. Pre-cutoff command fails
        expect(() async {
          await uow.executeCommand<void>(
            operationId: uuidService.generateOperationId(),
            aggregateType: 'DEAL',
            aggregateId: 'deal-1',
            eventType: 'DEAL_CREATED',
            accountingDate: const BusinessDate(2026, 9, 15),
            journalEntry: journal,
            payload: {},
            action: (ctx) async {},
          );
        }, throwsA(isA<PreCutoffPostingException>()));

        // 2. Closed-period command fails
        expect(() async {
          await uow.executeCommand<void>(
            operationId: uuidService.generateOperationId(),
            aggregateType: 'DEAL',
            aggregateId: 'deal-2',
            eventType: 'DEAL_CREATED',
            accountingDate: const BusinessDate(2026, 10, 15),
            journalEntry: journal,
            payload: {},
            action: (ctx) async {},
          );
        }, throwsA(isA<LockedPeriodFailure>()));

        // Verify zero rows written
        final allJournalEntries = await db.select(db.journalEntries).get();
        expect(allJournalEntries, isEmpty);
      },
    );
  });
}
