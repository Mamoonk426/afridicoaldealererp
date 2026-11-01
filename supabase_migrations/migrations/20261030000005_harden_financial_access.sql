-- CT-009 / CT-018 / CT-042: clients read posted events and journals but
-- financial writes must pass through the guarded server transaction.
REVOKE INSERT, UPDATE, DELETE ON public.journal_entries,
    public.journal_lines, public.sync_events, public.inbox_dedup
    FROM anon, authenticated;

REVOKE ALL ON FUNCTION public.commit_financial_operation(
    TEXT, TEXT, TEXT, TEXT, DATE, JSONB, TEXT, UUID, JSONB
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.commit_financial_operation(
    TEXT, TEXT, TEXT, TEXT, DATE, JSONB, TEXT, UUID, JSONB
) TO authenticated;

REVOKE ALL ON FUNCTION public.provision_device_prefix(TEXT, TEXT)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.provision_device_prefix(TEXT, TEXT)
    TO authenticated;

ALTER FUNCTION public.reject_posted_journal_mutation()
    SET search_path = public, pg_temp;
REVOKE ALL ON FUNCTION public.reject_posted_journal_mutation()
    FROM PUBLIC, anon, authenticated;
