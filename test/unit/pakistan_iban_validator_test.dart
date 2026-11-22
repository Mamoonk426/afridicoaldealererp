import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/bank_cash/services/owned_account_service.dart';
import 'package:afridicoaldealererp/features/bank_cash/services/pakistan_iban_validator.dart';

void main() {
  group('Pakistan IBAN (ISO 13616 / SWIFT PK2!n4!a16!c)', () {
    final isValid = PakistanIbanValidator.isValid;
    final validate = PakistanIbanValidator.validate;

    test('accepts documented Pakistani IBAN examples', () {
      expect(isValid('PK36SCBL0000001123456702'), isTrue);
      expect(isValid('PK24MUCB0646609971000177'), isTrue);
      expect(validate('pk36 scbl 0000 0011 2345 6702'), isNull);
      expect(
        PakistanIbanValidator.normalize('pk36 scbl 0000 0011 2345 6702'),
        'PK36SCBL0000001123456702',
      );
    });

    test('supports alphanumeric account sections', () {
      // Synthetic checksum-valid specimen, not a real account identifier.
      expect(isValid('PK52SCBLABC1234567890123'), isTrue);
    });

    test('rejects invalid country, length and bank-code characters', () {
      for (final value in [
        '',
        'PK36SCBL000000112345670',
        'PK36SCBL00000011234567021',
        'GB82WEST12345698765432',
        'PK36S3BL0000001123456702',
        'PK36SCB10000001123456702',
        'PK36SCBL000000112345670-',
        'PK36SCBL00000011234567!2',
      ]) {
        expect(isValid(value), isFalse, reason: 'Should reject $value');
        expect(validate(value), isNotNull);
      }
    });

    test('rejects invalid checksums', () {
      expect(validate('PK37SCBL0000001123456702'), contains('check digits'));
      expect(validate('PK36SCBL0000001123456703'), contains('check digits'));
    });

    test('distinguishes required field and checksum errors', () {
      expect(validate('  '), 'IBAN is required.');
      expect(validate('PK00MEZN0001011234567890'), contains('check digits'));
    });
  });

  group('OwnedAccountService Pakistan IBAN validation', () {
    late AppDatabase db;
    late OwnedAccountService service;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = OwnedAccountService(
        database: db,
        uuidService: const UuidService(),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('normalizes a valid IBAN and persists the bank account', () async {
      final account = await service.createBankAccount(
        label: 'Trading Account',
        bankName: 'Standard Chartered Bank',
        accountNumber: '1123456702',
        iban: 'pk36 scbl 0000 0011 2345 6702',
      );
      expect(account.iban, 'PK36SCBL0000001123456702');
      final rows = await db.select(db.bankAccounts).get();
      expect(rows, hasLength(1));
      expect(rows.single.iban, 'PK36SCBL0000001123456702');
    });

    test('rejects invalid IBAN without creating any account', () async {
      await expectLater(
        service.createBankAccount(
          label: 'Trading Account',
          bankName: 'Standard Chartered Bank',
          accountNumber: '1123456702',
          iban: 'PK37SCBL0000001123456702',
        ),
        throwsA(isA<ValidationFailure>()),
      );
      expect(await db.select(db.bankAccounts).get(), isEmpty);
    });
  });
}
