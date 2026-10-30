import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/bank_cash/services/owned_account_service.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/services/truck_driver_service.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late TruckDriverService transport;
  late OwnedAccountService accounts;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    transport = TruckDriverService(
      database: db,
      uuidService: const UuidService(),
    );
    accounts = OwnedAccountService(
      database: db,
      uuidService: const UuidService(),
      dealerId: 'dealer-1',
    );
  });

  tearDown(() => db.close());

  test('CT-024/025 create reusable truck and driver records', () async {
    final truck = await transport.createTruck(
      plateNumber: ' pks-123 ',
      notes: 'Tipper',
    );
    final driver = await transport.createDriver(
      name: 'Ali Khan',
      phone: '0300-1234567',
    );

    expect(truck.plateNumber, 'PKS-123');
    expect(driver.name, 'Ali Khan');
    expect(await transport.watchTrucks().first, hasLength(1));
    expect(await transport.watchDrivers().first, hasLength(1));
  });

  test('CT-024 prevents duplicate truck plates', () async {
    await transport.createTruck(plateNumber: 'PKS-123');
    expect(
      () => transport.createTruck(plateNumber: ' pks-123 '),
      throwsA(isA<ValidationFailure>()),
    );
  });

  test(
    'CT-026 validates bank account and creates no opening posting',
    () async {
      expect(
        () => accounts.createBankAccount(
          label: 'Main',
          bankName: 'Meezan Bank',
          accountNumber: '0012',
          iban: 'PK00INVALID',
        ),
        throwsA(isA<ValidationFailure>()),
      );

      final account = await accounts.createBankAccount(
        label: 'Main',
        bankName: 'Meezan Bank',
        accountNumber: '0012',
        iban: 'PK81MEZN0000000101010101',
      );
      expect(account.isSystemCash, isFalse);
      expect(await db.select(db.journalEntries).get(), isEmpty);
      expect(await accounts.watchAccounts().first, hasLength(1));
    },
  );

  test('CT-027 creates exactly one Cash in Hand account', () async {
    final first = await accounts.ensureCashInHand();
    final second = await accounts.ensureCashInHand();

    expect(second.id, first.id);
    expect(await accounts.watchAccounts().first, hasLength(1));
    expect((await accounts.getCashInHand())?.label, 'Cash in Hand');
    expect(await db.select(db.journalEntries).get(), isEmpty);
  });

  test('CT-028 cannot delete Cash in Hand system account', () async {
    final cash = await accounts.ensureCashInHand();
    expect(
      () => accounts.deleteAccount(cash.id),
      throwsA(
        isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('system account and cannot be deleted'),
        ),
      ),
    );
  });

  test('CT-028 cannot delete bank account linked to transactions, but unused can be deleted', () async {
    final bank = await accounts.createBankAccount(
      label: 'Operations A/C',
      bankName: 'Habib Bank Limited',
      accountNumber: '1234567890',
      iban: 'PK54HABB0000000101010101',
    );

    // Unused account can be deleted cleanly
    final tempBank = await accounts.createBankAccount(
      label: 'Temp A/C',
      bankName: 'MCB Bank',
      accountNumber: '99887766',
      iban: 'PK69MCIB0000000101010101',
    );
    await accounts.deleteAccount(tempBank.id);
    final remaining = await accounts.watchAccounts().first;
    expect(remaining.any((a) => a.id == tempBank.id), isFalse);

    // Link bank to payment voucher
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: 'party-v1',
            dealerId: 'dealer-1',
            name: 'Target Party',
            normalizedName: 'target party',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
    await db
        .into(db.paymentVouchers)
        .insert(
          PaymentVouchersCompanion.insert(
            id: 'voucher-1',
            operationId: 'op-1',
            dealerId: 'dealer-1',
            partyId: const Value('party-v1'),
            accountId: bank.id.value,
            voucherType: 'PAYMENT',
            amountPaisa: 500000,
            paymentDate: '2026-10-27',
            createdAt: DateTime.now(),
          ),
        );

    // Deletion must be strictly prevented
    expect(
      () => accounts.deleteAccount(bank.id),
      throwsA(
        isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('linked to transactions'),
        ),
      ),
    );
  });
}
