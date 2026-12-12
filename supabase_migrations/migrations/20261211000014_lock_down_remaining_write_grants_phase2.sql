-- Applied to the live project (jexnblrssxaojwvkxliz) on 2026-12-11 as
-- "lock_down_remaining_write_grants_phase2". Commit so the repo matches.

-- Phase 2: tables the app never writes directly. Reads stay; writes happen only
-- through SECURITY DEFINER RPCs (commit_financial_operation / commit_mutable_record)
-- or, for accounting periods and settings, not from clients at all.
REVOKE INSERT, UPDATE, DELETE ON
    public.accounting_periods,
    public.audit_logs,
    public.deliveries,
    public.owner_drawings,
    public.virtual_inventory_lots,
    public.weighments,
    public.system_settings,
    public.password_reset_otps
FROM authenticated;

-- TRUNCATE and other non-DML privileges bypass RLS and are never needed by the app.
REVOKE TRUNCATE, REFERENCES, TRIGGER, MAINTAIN ON ALL TABLES IN SCHEMA public FROM authenticated;

-- Event-trigger helper must not be callable through the API.
REVOKE EXECUTE ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;

-- New functions must not be executable by anon by default.
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon;

-- Objects created by supabase_admin (extensions) should not default-grant anon either.
-- NOTE: on the live project this block was skipped (insufficient privilege).
DO $$
BEGIN
    BEGIN
        ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE ALL ON TABLES FROM anon;
        ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon;
        ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon;
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'Could not alter supabase_admin default privileges; skipped.';
    END;
END $$;
