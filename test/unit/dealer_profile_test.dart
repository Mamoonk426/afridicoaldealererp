import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';
import 'package:afridicoaldealererp/features/settings/services/dealer_profile_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DealerProfileService (CT-021)', () {
    late AppDatabase db;
    late DealerProfileService service;
    final uuidService = const UuidService();

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = DealerProfileService(database: db, uuidService: uuidService);
    });

    tearDown(() async {
      await db.close();
    });

    test('getProfile creates default baseline profile on first run', () async {
      final profile = await service.getProfile();

      expect(profile.businessName, equals('Afridi Coal Traders'));
      expect(profile.currency, equals('PKR'));
      expect(profile.weightUnit, equals('MT'));
      expect(profile.contactPhone, equals('+92 300 1234567'));
      expect(profile.address, contains('Peshawar'));

      // Verify row in SQLite
      final rows = await db.select(db.dealerProfiles).get();
      expect(rows.length, equals(1));
      expect(rows.first.businessName, equals('Afridi Coal Traders'));
      expect(rows.first.currency, equals('PKR'));
      expect(rows.first.weightUnit, equals('MT'));
    });

    test('updateProfile updates business name, phone, and address', () async {
      await service.getProfile();

      final updated = await service.updateProfile(
        businessName: 'Khyber Coal Syndicate',
        contactPhone: '+92 345 9876543',
        address: 'Plot 42, Phase 3, Industrial Estate, Peshawar',
      );

      expect(updated.businessName, equals('Khyber Coal Syndicate'));
      expect(updated.contactPhone, equals('+92 345 9876543'));
      expect(
        updated.address,
        equals('Plot 42, Phase 3, Industrial Estate, Peshawar'),
      );
      expect(updated.currency, equals('PKR'));
      expect(updated.weightUnit, equals('MT'));

      final rows = await db.select(db.dealerProfiles).get();
      expect(rows.first.businessName, equals('Khyber Coal Syndicate'));
      expect(rows.first.contactPhone, equals('+92 345 9876543'));
    });

    test('updateProfile rejects empty or whitespace business name', () async {
      await service.getProfile();

      expect(
        () => service.updateProfile(businessName: ''),
        throwsArgumentError,
      );
      expect(
        () => service.updateProfile(businessName: '   '),
        throwsArgumentError,
      );
    });

    test(
      'DealerProfile model enforces fixed PKR currency and MT weight unit',
      () {
        final now = DateTime.now();

        expect(
          () => DealerProfile(
            id: 'test-id',
            businessName: 'Test Dealer',
            currency: 'USD',
            weightUnit: 'MT',
            createdAt: now,
            updatedAt: now,
          ).validate(),
          throwsArgumentError,
        );

        expect(
          () => DealerProfile(
            id: 'test-id',
            businessName: 'Test Dealer',
            currency: 'PKR',
            weightUnit: 'KG',
            createdAt: now,
            updatedAt: now,
          ).validate(),
          throwsArgumentError,
        );

        expect(
          () => DealerProfile(
            id: 'test-id',
            businessName: '',
            currency: 'PKR',
            weightUnit: 'MT',
            createdAt: now,
            updatedAt: now,
          ).validate(),
          throwsArgumentError,
        );
      },
    );

    test('CT-021 Acceptance: Profile updates do not post or modify historical financial entries', () async {
      // 1. Initial state
      final profile = await service.getProfile();
      expect(profile, isNotNull);

      // Verify financial tables are completely empty
      final initialJournals = await db.select(db.journalEntries).get();
      final initialLines = await db.select(db.journalLines).get();
      final initialDeals = await db.select(db.deals).get();
      final initialPurchases = await db.select(db.purchases).get();
      final initialSales = await db.select(db.sales).get();
      final initialVouchers = await db.select(db.paymentVouchers).get();

      expect(initialJournals, isEmpty);
      expect(initialLines, isEmpty);
      expect(initialDeals, isEmpty);
      expect(initialPurchases, isEmpty);
      expect(initialSales, isEmpty);
      expect(initialVouchers, isEmpty);

      // 2. Perform profile update
      await service.updateProfile(
        businessName: 'Afridi Global Mining & Coal Trading',
        contactPhone: '+92 312 9998877',
        address: 'Quetta Yard, Sariab Road, Quetta, Balochistan',
      );

      // 3. Verify financial tables remain completely untouched
      final afterJournals = await db.select(db.journalEntries).get();
      final afterLines = await db.select(db.journalLines).get();
      final afterDeals = await db.select(db.deals).get();
      final afterPurchases = await db.select(db.purchases).get();
      final afterSales = await db.select(db.sales).get();
      final afterVouchers = await db.select(db.paymentVouchers).get();

      expect(afterJournals, isEmpty);
      expect(afterLines, isEmpty);
      expect(afterDeals, isEmpty);
      expect(afterPurchases, isEmpty);
      expect(afterSales, isEmpty);
      expect(afterVouchers, isEmpty);
    });
  });
}
