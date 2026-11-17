# Supabase Migrations & Remote Setup

This directory contains reproducible SQL migrations for the remote PostgreSQL database on Supabase.

## Migration Structure
- `20261027000001_create_schema.sql`: Baseline remote schema with 22 tables (Identity, Master Data, Deals, Vouchers, Journal Entries, and the shared sync event stream).
- `20261027000002_enable_rls.sql`: Row-Level Security (RLS) policies enforcing multi-tenant isolation by dealer identity (`auth.uid() = dealer_id`).
- `20261027000003_financial_operation_rpc.sql`: Transactional financial operation and device prefix RPCs.
- `20261030000004_create_deliveries.sql`: Physical delivery confirmations, with deal-owner RLS. Device-local outbox, watermarks, conflicts, and dependency queues remain in Drift.
- `20261030000005_harden_financial_access.sql`: Restrict posted journal/event writes to server-side code and authenticated access to the app RPCs.
- `20261030000006_validate_expense_detail_replay.sql`: Guard one-time historical expense-line replay without any additional financial posting.
- `20261101000007_mutable_record_sync.sql`: Revision-checked, idempotent sync for editable master records and unposted draft snapshots. Requires deployment before clients send `MUTABLE_RECORD_CHANGED` operations.
- `20261117000010_create_dealer_backups_storage.sql`: Private `dealer-backups` Storage bucket with authenticated owner-folder policies for CT-086 snapshots.

## Deployment Instructions
1. Install Supabase CLI:
   ```bash
   brew install supabase/tap/supabase
   ```
2. Link project:
   ```bash
   supabase link --project-ref <your-project-ref>
   ```
3. Push migrations:
   ```bash
   supabase db push
   ```

## Security Invariants
- The Flutter client strictly uses the public anon/publishable key (`SUPABASE_PUBLISHABLE_KEY`).
- Standard clients must **never** possess or ship `service_role` or database superuser credentials in application source or compiled assets.
- All dealer-owned rows are protected by PostgreSQL RLS policies.
