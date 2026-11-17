import 'dart:io';

import 'package:afridicoaldealererp/core/supabase_client/client/supabase_environment.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CT-006 Supabase Environment & Schema Bootstrap Tests', () {
    test(
      '.env.example does not contain sensitive secrets or service_role key',
      () {
        final exampleFile = File('.env.example');
        expect(exampleFile.existsSync(), isTrue);

        final contents = exampleFile.readAsStringSync();
        expect(contents, isNot(contains('service_role')));
        expect(contents, isNot(contains('SERVICE_ROLE')));
        expect(contents, isNot(contains('secret')));
      },
    );

    test('SupabaseEnvironment throws SecurityException if service_role key is present', () {
      dotenv.testLoad(
        fileInput: '''
SUPABASE_URL=https://test.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_pub_123
SUPABASE_SERVICE_ROLE_KEY=sb_secret_service_role_key
''',
      );

      expect(
        () => SupabaseEnvironment.validateSecurityInvariants(),
        throwsA(isA<SecurityException>()),
      );
    });

    test(
      'SupabaseEnvironment successfully loads valid configuration',
      () async {
        dotenv.testLoad(
          fileInput: '''
SUPABASE_URL=https://test.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_pub_test_key
''',
        );

        expect(SupabaseEnvironment.url, 'https://test.supabase.co');
        expect(SupabaseEnvironment.publishableKey, 'sb_pub_test_key');
        expect(SupabaseEnvironment.anonKey, 'sb_pub_test_key');
        expect(SupabaseEnvironment.isConfigured, isTrue);
      },
    );

    test('SQL migration files exist and define schema and RLS policies', () {
      final migrationsDir = Directory('supabase_migrations/migrations');
      expect(migrationsDir.existsSync(), isTrue);

      final files = migrationsDir.listSync().whereType<File>().toList();
      expect(files.length, greaterThanOrEqualTo(2));

      final schemaFile = File(
        'supabase_migrations/migrations/20261027000001_create_schema.sql',
      );
      expect(schemaFile.existsSync(), isTrue);
      final schemaSql = schemaFile.readAsStringSync();
      expect(
        schemaSql,
        contains('CREATE TABLE IF NOT EXISTS public.dealer_profiles'),
      );
      expect(schemaSql, contains('CREATE TABLE IF NOT EXISTS public.deals'));
      expect(
        schemaSql,
        contains('CREATE TABLE IF NOT EXISTS public.purchases'),
      );
      expect(schemaSql, contains('CREATE TABLE IF NOT EXISTS public.sales'));
      expect(schemaSql, contains('CREATE TABLE IF NOT EXISTS public.parties'));
      expect(
        schemaSql,
        contains('CREATE TABLE IF NOT EXISTS public.bank_accounts'),
      );
      expect(
        schemaSql,
        contains('CREATE TABLE IF NOT EXISTS public.payment_vouchers'),
      );
      expect(
        schemaSql,
        contains('CREATE TABLE IF NOT EXISTS public.journal_entries'),
      );
      expect(
        schemaSql,
        contains('CREATE TABLE IF NOT EXISTS public.sync_events'),
      );

      final rlsFile = File(
        'supabase_migrations/migrations/20261027000002_enable_rls.sql',
      );
      expect(rlsFile.existsSync(), isTrue);
      final rlsSql = rlsFile.readAsStringSync();
      expect(
        rlsSql,
        contains(
          'ALTER TABLE public.dealer_profiles ENABLE ROW LEVEL SECURITY',
        ),
      );
      expect(
        rlsSql,
        contains('ALTER TABLE public.deals ENABLE ROW LEVEL SECURITY'),
      );
      expect(rlsSql, contains('CREATE POLICY "Dealers access own profile"'));
      expect(rlsSql, contains('auth.uid()'));

      final backupStorageFile = File(
        'supabase_migrations/migrations/20261117000010_create_dealer_backups_storage.sql',
      );
      expect(backupStorageFile.existsSync(), isTrue);
      final backupStorageSql = backupStorageFile.readAsStringSync();
      expect(
        backupStorageSql,
        contains("VALUES ('dealer-backups', 'dealer-backups', false)"),
      );
      expect(backupStorageSql, contains("bucket_id = 'dealer-backups'"));
      expect(backupStorageSql, contains('(storage.foldername(name))[1]'));
      expect(backupStorageSql, contains('auth.uid()::text'));
      expect(
        RegExp(r'ON storage\.objects').allMatches(backupStorageSql).length,
        equals(4),
        reason: 'Backup objects require select, insert, update, and delete policies.',
      );
    });
  });
}
