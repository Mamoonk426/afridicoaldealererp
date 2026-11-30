-- 20261130000011_harden_financial_rpc_and_backup_bucket.sql
-- Harden commit_financial_operation concurrency/idempotency and constrain dealer-backups Storage bucket.

-- 1. Harden commit_financial_operation (preserving 20261103000008 logic + 20261030000005 privileges)
CREATE OR REPLACE FUNCTION public.commit_financial_operation(
    p_operation_id TEXT,
    p_aggregate_type TEXT,
    p_aggregate_id TEXT,
    p_event_type TEXT,
    p_accounting_date DATE,
    p_payload JSONB,
    p_journal_memo TEXT DEFAULT NULL,
    p_reversal_of_entry_id UUID DEFAULT NULL,
    p_journal_lines JSONB DEFAULT '[]'::JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
    v_dealer_id UUID;
    v_existing_dedup RECORD;
    v_period_closed BOOLEAN;
    v_journal_entry_id UUID;
    v_resolved_reversal_id UUID := NULL;
    v_line JSONB;
    v_total_debits BIGINT := 0;
    v_total_credits BIGINT := 0;
    v_line_debit BIGINT;
    v_line_credit BIGINT;
    v_account_type TEXT;
    v_account_id UUID;
    v_party_id UUID;
    v_line_memo TEXT;
    v_lines_count INT := 0;
    v_current_balance BIGINT := 0;
BEGIN
    -- 1. Identify and authenticate caller
    v_dealer_id := auth.uid();
    IF v_dealer_id IS NULL THEN
        RAISE EXCEPTION 'Unauthorized: Caller is not authenticated.'
            USING ERRCODE = '42501';
    END IF;

    -- 1b. Serialize concurrent financial operations for the same dealer
    PERFORM pg_advisory_xact_lock(
        ('x' || substr(md5('dealer:' || v_dealer_id::TEXT), 1, 16))::bit(64)::bigint
    );

    -- 2. Idempotency & Deduplication check
    SELECT * INTO v_existing_dedup
    FROM public.inbox_dedup
    WHERE operation_id = p_operation_id AND dealer_id = v_dealer_id;

    IF FOUND THEN
        -- Return prior idempotent success result without re-executing
        RETURN jsonb_build_object(
            'status', 'duplicate',
            'operation_id', p_operation_id,
            'message', 'Operation has already been committed.',
            'processed_at', v_existing_dedup.processed_at
        );
    END IF;

    -- 3. Accounting period check (cannot post into a closed accounting period)
    SELECT is_closed INTO v_period_closed
    FROM public.accounting_periods
    WHERE dealer_id = v_dealer_id
      AND start_date <= p_accounting_date
      AND end_date >= p_accounting_date;

    IF v_period_closed IS TRUE THEN
        RAISE EXCEPTION 'LockedPeriodException: Accounting period for date % is closed.', p_accounting_date
            USING ERRCODE = 'P0001';
    END IF;

    -- 4. Validate double-entry journal lines if supplied
    IF jsonb_array_length(p_journal_lines) > 0 THEN
        v_lines_count := jsonb_array_length(p_journal_lines);
        IF v_lines_count < 2 THEN
            RAISE EXCEPTION 'UnbalancedJournalException: Journal entry must have at least 2 lines.'
                USING ERRCODE = '22023';
        END IF;

        -- Sum and validate all line legs
        FOR v_line IN SELECT * FROM jsonb_array_elements(p_journal_lines) LOOP
            v_line_debit := COALESCE((v_line->>'debit_paisa')::BIGINT, 0);
            v_line_credit := COALESCE((v_line->>'credit_paisa')::BIGINT, 0);
            v_account_type := v_line->>'account_type';

            IF v_line_debit < 0 OR v_line_credit < 0 THEN
                RAISE EXCEPTION 'InvalidJournalLineException: Debit and credit amounts cannot be negative.'
                    USING ERRCODE = '22003';
            END IF;

            IF v_line_debit > 0 AND v_line_credit > 0 THEN
                RAISE EXCEPTION 'InvalidJournalLineException: A single journal line cannot have both debit and credit > 0.'
                    USING ERRCODE = '22023';
            END IF;

            IF v_line_debit = 0 AND v_line_credit = 0 THEN
                RAISE EXCEPTION 'InvalidJournalLineException: Journal line must have debit or credit > 0.'
                    USING ERRCODE = '22023';
            END IF;

            IF v_account_type NOT IN ('asset', 'liability', 'equity', 'revenue', 'expense') THEN
                RAISE EXCEPTION 'InvalidJournalLineException: Invalid account type %.', v_account_type
                    USING ERRCODE = '22023';
            END IF;

            v_total_debits := v_total_debits + v_line_debit;
            v_total_credits := v_total_credits + v_line_credit;
        END LOOP;

        IF v_total_debits = 0 OR v_total_debits != v_total_credits THEN
            RAISE EXCEPTION 'UnbalancedJournalException: Total debits (%) must equal total credits (%).',
                v_total_debits, v_total_credits
                USING ERRCODE = '22023';
        END IF;

        -- Resolve reversal target entry ID if supplied
        IF p_reversal_of_entry_id IS NOT NULL THEN
            -- A. Direct match by journal_entry id
            SELECT id INTO v_resolved_reversal_id
            FROM public.journal_entries
            WHERE id = p_reversal_of_entry_id AND dealer_id = v_dealer_id;

            -- B. Match by operation_id (in case client passed the original operation ID)
            IF v_resolved_reversal_id IS NULL THEN
                SELECT id INTO v_resolved_reversal_id
                FROM public.journal_entries
                WHERE operation_id = p_reversal_of_entry_id::TEXT AND dealer_id = v_dealer_id;
            END IF;

            -- C. Match by original_operation_id from payload
            IF v_resolved_reversal_id IS NULL AND (p_payload->>'original_operation_id') IS NOT NULL THEN
                SELECT id INTO v_resolved_reversal_id
                FROM public.journal_entries
                WHERE operation_id = (p_payload->>'original_operation_id')::TEXT AND dealer_id = v_dealer_id;
            END IF;

            -- D. Match by original_entry_id from payload if it matches an operation_id
            IF v_resolved_reversal_id IS NULL AND (p_payload->>'original_entry_id') IS NOT NULL THEN
                SELECT id INTO v_resolved_reversal_id
                FROM public.journal_entries
                WHERE operation_id = (p_payload->>'original_entry_id')::TEXT AND dealer_id = v_dealer_id;
            END IF;
        END IF;

        -- Create Journal Entry header
        v_journal_entry_id := gen_random_uuid();
        INSERT INTO public.journal_entries (
            id,
            operation_id,
            dealer_id,
            accounting_date,
            memo,
            reversal_of_entry_id,
            is_reversed,
            created_at
        ) VALUES (
            v_journal_entry_id,
            p_operation_id,
            v_dealer_id,
            p_accounting_date,
            p_journal_memo,
            v_resolved_reversal_id,
            FALSE,
            NOW()
        );

        -- Insert each journal line leg
        FOR v_line IN SELECT * FROM jsonb_array_elements(p_journal_lines) LOOP
            v_account_id := NULL;
            IF (v_line->>'account_id') IS NOT NULL AND (v_line->>'account_id') <> '' THEN
                v_account_id := (v_line->>'account_id')::UUID;
            END IF;

            v_party_id := NULL;
            IF (v_line->>'party_id') IS NOT NULL AND (v_line->>'party_id') <> '' THEN
                v_party_id := (v_line->>'party_id')::UUID;
            END IF;

            v_line_debit := COALESCE((v_line->>'debit_paisa')::BIGINT, 0);
            v_line_credit := COALESCE((v_line->>'credit_paisa')::BIGINT, 0);
            v_account_type := v_line->>'account_type';
            v_line_memo := v_line->>'memo';

            -- CT-009 / Security Invariant: Validate account ownership & available funds
            IF v_account_id IS NOT NULL THEN
                IF NOT EXISTS (
                    SELECT 1 FROM public.bank_accounts
                    WHERE id = v_account_id AND dealer_id = v_dealer_id
                ) THEN
                    RAISE EXCEPTION 'ReferenceOwnershipException: Bank account % does not belong to dealer %.',
                        v_account_id, v_dealer_id
                        USING ERRCODE = '42501';
                END IF;

                -- If drawing funds out of owned bank account (credit to asset), lock per account and verify sufficient funds
                IF v_account_type = 'asset' AND v_line_credit > 0 THEN
                    PERFORM pg_advisory_xact_lock(
                        ('x' || substr(md5('account:' || v_dealer_id::TEXT || ':' || v_account_id::TEXT), 1, 16))::bit(64)::bigint
                    );

                    SELECT COALESCE(SUM(jl.debit_paisa - jl.credit_paisa), 0) INTO v_current_balance
                    FROM public.journal_lines jl
                    JOIN public.journal_entries je ON je.id = jl.entry_id
                    WHERE jl.account_id = v_account_id
                      AND je.dealer_id = v_dealer_id
                      AND je.is_reversed = FALSE;

                    IF v_current_balance < v_line_credit THEN
                        RAISE EXCEPTION 'InsufficientFundsException: Bank account % has insufficient funds (Available: %, Required: %).',
                            v_account_id, v_current_balance, v_line_credit
                            USING ERRCODE = '23514';
                    END IF;
                END IF;
            END IF;

            -- CT-009 / Security Invariant: Validate party ownership
            IF v_party_id IS NOT NULL THEN
                IF NOT EXISTS (
                    SELECT 1 FROM public.parties
                    WHERE id = v_party_id AND dealer_id = v_dealer_id
                ) THEN
                    RAISE EXCEPTION 'ReferenceOwnershipException: Party % does not belong to dealer %.',
                        v_party_id, v_dealer_id
                        USING ERRCODE = '42501';
                END IF;
            END IF;

            INSERT INTO public.journal_lines (
                id,
                entry_id,
                account_id,
                party_id,
                account_type,
                debit_paisa,
                credit_paisa,
                memo
            ) VALUES (
                gen_random_uuid(),
                v_journal_entry_id,
                v_account_id,
                v_party_id,
                v_account_type,
                v_line_debit,
                v_line_credit,
                v_line_memo
            );
        END LOOP;
    END IF;

    -- 5. Record domain event in sync_events
    INSERT INTO public.sync_events (
        id,
        operation_id,
        dealer_id,
        aggregate_type,
        aggregate_id,
        event_type,
        payload_json,
        status,
        retry_count,
        created_at
    ) VALUES (
        gen_random_uuid(),
        p_operation_id,
        v_dealer_id,
        p_aggregate_type,
        p_aggregate_id,
        p_event_type,
        p_payload,
        'applied',
        0,
        NOW()
    );

    -- 6. Record operation in inbox_dedup
    INSERT INTO public.inbox_dedup (
        operation_id,
        dealer_id,
        processed_at
    ) VALUES (
        p_operation_id,
        v_dealer_id,
        NOW()
    );

    -- 7. Return atomic success response
    RETURN jsonb_build_object(
        'status', 'applied',
        'operation_id', p_operation_id,
        'journal_entry_id', v_journal_entry_id,
        'committed_at', NOW()
    );

EXCEPTION
    WHEN unique_violation THEN
        SELECT * INTO v_existing_dedup
        FROM public.inbox_dedup
        WHERE operation_id = p_operation_id AND dealer_id = v_dealer_id;

        IF FOUND THEN
            RETURN jsonb_build_object(
                'status', 'duplicate',
                'operation_id', p_operation_id,
                'message', 'Operation has already been committed.',
                'processed_at', v_existing_dedup.processed_at
            );
        END IF;

        IF EXISTS (
            SELECT 1 FROM public.sync_events
            WHERE operation_id = p_operation_id AND dealer_id = v_dealer_id
        ) OR EXISTS (
            SELECT 1 FROM public.journal_entries
            WHERE operation_id = p_operation_id AND dealer_id = v_dealer_id
        ) THEN
            RETURN jsonb_build_object(
                'status', 'duplicate',
                'operation_id', p_operation_id,
                'message', 'Operation has already been committed.',
                'processed_at', NOW()
            );
        END IF;

        RAISE;
END;
$$;

REVOKE ALL ON FUNCTION public.commit_financial_operation(
    TEXT, TEXT, TEXT, TEXT, DATE, JSONB, TEXT, UUID, JSONB
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.commit_financial_operation(
    TEXT, TEXT, TEXT, TEXT, DATE, JSONB, TEXT, UUID, JSONB
) TO authenticated;

-- 2. Restrict dealer-backups Storage bucket to canonical JSON backup snapshots <= 50 MiB
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('dealer-backups', 'dealer-backups', false, 52428800, ARRAY['application/json'])
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = 52428800,
    allowed_mime_types = ARRAY['application/json'];
