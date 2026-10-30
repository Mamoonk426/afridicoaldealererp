import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CT-007 Identity & UUID Invariant Tests', () {
    late UuidService uuidService;
    late AppDatabase db;
    late OperationDedupService dedupService;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      uuidService = const UuidService();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      dedupService = OperationDedupService(db);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'UuidService generates valid RFC 4122 v4 UUIDs without collisions',
      () {
        final generatedSet = <String>{};
        const iterations = 1000;

        for (var i = 0; i < iterations; i++) {
          final id = uuidService.generate();
          expect(uuidService.isValid(id), isTrue);
          expect(id, equals(id.toLowerCase()));
          expect(id.length, 36);
          expect(generatedSet.contains(id), isFalse);
          generatedSet.add(id);
        }

        expect(generatedSet.length, iterations);
      },
    );

    test('Strongly typed identifiers enforce valid UUID structure and reject malformed inputs', () {
      final validUuid = uuidService.generate();

      final opId = OperationId(validUuid);
      final dealId = DealId(validUuid);
      final partyId = PartyId(validUuid);
      final accountId = AccountId(validUuid);

      expect(opId.value, validUuid);
      expect(dealId.value, validUuid);
      expect(partyId.value, validUuid);
      expect(accountId.value, validUuid);

      // Rejects empty string
      expect(() => OperationId(''), throwsArgumentError);
      expect(() => DealId('   '), throwsArgumentError);

      // Rejects non-UUID strings
      expect(() => PartyId('not-a-uuid'), throwsArgumentError);
      expect(() => AccountId('12345'), throwsArgumentError);
      expect(
        () => OperationId('g349e548-289b-4e89-8d54-1b0336214811'),
        throwsArgumentError,
      ); // 'g' is non-hex
    });

    test('DealNumber formats and parses D-<prefix>-<sequence> correctly', () {
      final dealNo1 = DealNumber.fromSequence(prefix: 'DSK', sequence: 1);
      expect(dealNo1.formatted, 'D-DSK-000001');
      expect(dealNo1.devicePrefix, 'DSK');
      expect(dealNo1.sequence, 1);
      expect(dealNo1.toString(), 'D-DSK-000001');

      final dealNoMobile = DealNumber.fromSequence(
        prefix: 'MOB-01',
        sequence: 42,
      );
      expect(dealNoMobile.formatted, 'D-MOB-01-000042');
      expect(dealNoMobile.devicePrefix, 'MOB-01');
      expect(dealNoMobile.sequence, 42);

      // Parsing
      final parsed = DealNumber.parse('D-DSK-000001');
      expect(parsed, equals(dealNo1));
      expect(parsed.devicePrefix, 'DSK');
      expect(parsed.sequence, 1);

      // TryParse
      expect(DealNumber.tryParse('D-DSK-000001'), isNotNull);
      expect(DealNumber.tryParse('invalid-deal-no'), isNull);

      // Comparison and sorting
      final dealNo2 = DealNumber.fromSequence(prefix: 'DSK', sequence: 2);
      expect(dealNo1.compareTo(dealNo2), isNegative);
    });

    test('DealNumber rejects invalid prefixes and sequences < 1', () {
      expect(
        () => DealNumber.fromSequence(prefix: '', sequence: 1),
        throwsArgumentError,
      );
      expect(
        () => DealNumber.fromSequence(prefix: 'DSK@!', sequence: 1),
        throwsArgumentError,
      );
      expect(
        () => DealNumber.fromSequence(prefix: 'DSK', sequence: 0),
        throwsArgumentError,
      );
      expect(
        () => DealNumber.fromSequence(prefix: 'DSK', sequence: -5),
        throwsArgumentError,
      );

      // Rejects invalid format patterns
      expect(() => DealNumber.parse('D1'), throwsFormatException);
      expect(() => DealNumber.parse('D-DSK'), throwsFormatException);
      expect(() => DealNumber.parse('DSK-000001'), throwsFormatException);
      expect(
        () => DealNumber.parse('D-DSK-123'),
        throwsFormatException,
      ); // less than 6 digits
    });

    test('OperationDedupService identifies duplicate operations across outbox, journal and inbox', () async {
      final opId = uuidService.generateOperationId();

      // Initially not processed
      expect(await dedupService.isOperationProcessed(opId), isFalse);
      await expectLater(dedupService.ensureNotProcessed(opId), completes);

      // 1. Check deduction via inboxDedup table
      await dedupService.recordProcessedOperation(opId);
      expect(await dedupService.isOperationProcessed(opId), isTrue);

      expect(
        () => dedupService.ensureNotProcessed(opId),
        throwsA(isA<DuplicateOperationException>()),
      );

      // 2. Check deduction via syncOutbox table
      final outboxOpId = uuidService.generateOperationId();
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: uuidService.generate(),
              operationId: outboxOpId.value,
              aggregateType: 'DEAL',
              aggregateId: uuidService.generate(),
              eventType: 'DEAL_CREATED',
              payloadJson: '{}',
              createdAt: DateTime.now(),
            ),
          );
      expect(await dedupService.isOperationProcessed(outboxOpId), isTrue);
      expect(
        () => dedupService.ensureNotProcessed(outboxOpId),
        throwsA(isA<DuplicateOperationException>()),
      );

      // 3. Check deduction via journalEntries table
      final journalOpId = uuidService.generateOperationId();
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: uuidService.generate(),
              operationId: journalOpId.value,
              accountingDate: '2026-10-27',
              createdAt: DateTime.now(),
            ),
          );
      expect(await dedupService.isOperationProcessed(journalOpId), isTrue);
      expect(
        () => dedupService.ensureNotProcessed(journalOpId),
        throwsA(isA<DuplicateOperationException>()),
      );
    });
  });
}
