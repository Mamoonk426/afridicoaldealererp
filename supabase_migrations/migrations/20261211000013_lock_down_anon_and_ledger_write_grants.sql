-- Applied to the live project (jexnblrssxaojwvkxliz) on 2026-12-11 as
-- "lock_down_anon_and_ledger_write_grants". Commit this file so the repo matches.

-- The app never uses the anon role for table access (all access is authenticated).
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon;

-- Phase 1: block direct client writes to the six core document tables only.
-- They are written by the SECURITY DEFINER RPCs (commit_financial_operation /
-- commit_mutable_record). Clients keep read access. Other tables are handled in
-- 20261211000014 (phase 2).
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON
    public.deals,
    public.purchases,
    public.sales,
    public.payment_vouchers,
    public.expense_vouchers,
    public.expense_lines
FROM authenticated;
