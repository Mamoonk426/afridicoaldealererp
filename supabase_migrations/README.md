# Supabase Migrations & Remote Setup

This directory contains reproducible SQL migrations for the remote PostgreSQL database on Supabase.

## Migration Structure
- `20261027000001_create_schema.sql`: Full baseline schema with 22 tables matching the local Drift schema (Identity, Master Data, Deals, Vouchers, Journal Entries, and Sync Outbox).
- `20261027000002_enable_rls.sql`: Row-Level Security (RLS) policies enforcing multi-tenant isolation by dealer identity (`auth.uid() = dealer_id`).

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
