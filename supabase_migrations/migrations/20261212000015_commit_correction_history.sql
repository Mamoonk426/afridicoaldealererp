-- CT correction hardening: durable, journal-less correction history sync.

CREATE UNIQUE INDEX IF NOT EXISTS sync_events_one_correction_history
    ON public.sync_events (
        dealer_id,
        (payload_json->>'correction_id')
    )
    WHERE event_type = 'TRANSACTION_CORRECTION_RECORDED';

CREATE OR REPLACE FUNCTION public.commit_correction_history(
    p_operation_id TEXT,
    p_correction_id TEXT,
    p_payload JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
    v_dealer_id UUID;
    v_existing_dedup RECORD;
    v_existing_event RECORD;
    v_transaction_type TEXT;
    v_status TEXT;
    v_original_op TEXT;
    v_reversal_op TEXT;
    v_replacement_op TEXT;
    v_previous_correction_id TEXT;
BEGIN
    v_dealer_id := auth.uid();
    IF v_dealer_id IS NULL THEN
        RAISE EXCEPTION 'Unauthorized: Caller is not authenticated.'
            USING ERRCODE = '42501';
    END IF;

    BEGIN
        PERFORM p_operation_id::UUID;
    EXCEPTION WHEN invalid_text_representation THEN
        RAISE EXCEPTION 'Invalid correction operation ID.'
            USING ERRCODE = '22023';
    END;

    PERFORM pg_advisory_xact_lock(
        ('x' || substr(md5('dealer:' || v_dealer_id::TEXT), 1, 16))::bit(64)::bigint
    );

    SELECT * INTO v_existing_dedup
    FROM public.inbox_dedup
    WHERE operation_id = p_operation_id
      AND dealer_id = v_dealer_id;
    IF FOUND THEN
        -- Same operation ID already recorded: identical payload is a true
        -- duplicate; a different payload is a replay conflict, never a silent
        -- duplicate and never a Last-Write-Wins overwrite.
        SELECT * INTO v_existing_event
        FROM public.sync_events
        WHERE operation_id = p_operation_id
          AND dealer_id = v_dealer_id
          AND event_type = 'TRANSACTION_CORRECTION_RECORDED';
        IF FOUND
           AND v_existing_event.payload_json = p_payload
           AND v_existing_event.payload_json->>'correction_id' = p_correction_id THEN
            RETURN jsonb_build_object(
                'status', 'duplicate',
                'operation_id', p_operation_id,
                'journal_entry_id', NULL,
                'message', 'Correction history has already been committed.',
                'processed_at', v_existing_dedup.processed_at
            );
        END IF;
        RAISE EXCEPTION 'Operation ID already committed with different data.'
            USING ERRCODE = '23505';
    END IF;

    IF p_correction_id IS NULL
       OR btrim(p_correction_id) = ''
       OR p_payload IS NULL
       OR jsonb_typeof(p_payload) <> 'object'
       OR p_payload->>'correction_id' IS DISTINCT FROM p_correction_id THEN
        RAISE EXCEPTION 'Invalid correction history payload.'
            USING ERRCODE = '22023';
    END IF;

    IF p_payload->>'dealer_id' IS NOT NULL
       AND lower(p_payload->>'dealer_id') <> lower(v_dealer_id::TEXT) THEN
        RAISE EXCEPTION 'Correction history dealer does not match caller.'
            USING ERRCODE = '42501';
    END IF;

    v_transaction_type := p_payload->>'transaction_type';
    IF v_transaction_type IS NULL OR v_transaction_type NOT IN (
        'purchase',
        'sale',
        'customer_receipt',
        'supplier_payment',
        'internal_transfer',
        'owner_drawing',
        'direct_expense',
        'general_expense',
        'shortage',
        'journal_entry',
        'payment_voucher'
    ) THEN
        RAISE EXCEPTION 'Invalid correction transaction type.'
            USING ERRCODE = '22023';
    END IF;

    v_status := COALESCE(p_payload->>'status', '');
    IF v_status <> 'completed'
       OR p_payload->>'original_transaction_id' IS NULL
       OR btrim(p_payload->>'original_transaction_id') = ''
       OR p_payload->>'reason' IS NULL
       OR char_length(btrim(p_payload->>'reason')) < 5
       OR p_payload->>'posting_date' IS NULL THEN
        RAISE EXCEPTION 'Incomplete correction history payload.'
            USING ERRCODE = '22023';
    END IF;

    BEGIN
        PERFORM (p_payload->>'posting_date')::DATE;
    EXCEPTION WHEN invalid_datetime_format OR datetime_field_overflow THEN
        RAISE EXCEPTION 'Invalid correction posting date.'
            USING ERRCODE = '22023';
    END;

    v_original_op := lower(COALESCE(p_payload->>'original_operation_id', ''));
    v_reversal_op := lower(COALESCE(p_payload->>'reversal_operation_id', ''));
    v_replacement_op := lower(COALESCE(p_payload->>'replacement_operation_id', ''));
    IF v_original_op = '' OR v_reversal_op = '' THEN
        RAISE EXCEPTION 'Correction journal links are required.'
            USING ERRCODE = '22023';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.journal_entries
        WHERE dealer_id = v_dealer_id
          AND operation_id = v_original_op
          AND reversal_of_entry_id IS NULL
    ) THEN
        RAISE EXCEPTION 'Original correction journal entry is missing.'
            USING ERRCODE = '23503';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.journal_entries
        WHERE dealer_id = v_dealer_id
          AND operation_id = v_reversal_op
          AND reversal_of_entry_id IS NOT NULL
    ) THEN
        RAISE EXCEPTION 'Correction reversal journal entry is missing.'
            USING ERRCODE = '23503';
    END IF;

    IF v_replacement_op <> ''
       AND v_replacement_op <> v_reversal_op
       AND NOT EXISTS (
           SELECT 1 FROM public.journal_entries
           WHERE dealer_id = v_dealer_id
             AND operation_id = v_replacement_op
             AND reversal_of_entry_id IS NULL
       ) THEN
        RAISE EXCEPTION 'Correction replacement journal entry is missing.'
            USING ERRCODE = '23503';
    END IF;

    v_previous_correction_id := p_payload->>'previous_correction_id';
    IF v_previous_correction_id IS NOT NULL
       AND btrim(v_previous_correction_id) <> '' THEN
        IF v_previous_correction_id = p_correction_id THEN
            RAISE EXCEPTION 'Correction history cannot reference itself.'
                USING ERRCODE = '22023';
        END IF;
        IF NOT EXISTS (
            SELECT 1 FROM public.sync_events
            WHERE dealer_id = v_dealer_id
              AND event_type = 'TRANSACTION_CORRECTION_RECORDED'
              AND payload_json->>'correction_id' = v_previous_correction_id
        ) THEN
            RAISE EXCEPTION 'Previous correction history event is missing.'
                USING ERRCODE = '23503';
        END IF;
    END IF;

    SELECT * INTO v_existing_event
    FROM public.sync_events
    WHERE dealer_id = v_dealer_id
      AND event_type = 'TRANSACTION_CORRECTION_RECORDED'
      AND payload_json->>'correction_id' = p_correction_id;
    IF FOUND THEN
        IF v_existing_event.operation_id = p_operation_id
           AND v_existing_event.payload_json = p_payload THEN
            INSERT INTO public.inbox_dedup (operation_id, dealer_id, processed_at)
            VALUES (p_operation_id, v_dealer_id, NOW())
            ON CONFLICT (operation_id) DO NOTHING;
            RETURN jsonb_build_object(
                'status', 'duplicate',
                'operation_id', p_operation_id,
                'journal_entry_id', NULL,
                'message', 'Correction history has already been committed.',
                'processed_at', NOW()
            );
        END IF;
        RAISE EXCEPTION 'Correction history conflicts with an existing event.'
            USING ERRCODE = '23505';
    END IF;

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
        'transaction_correction',
        p_correction_id,
        'TRANSACTION_CORRECTION_RECORDED',
        p_payload,
        'applied',
        0,
        NOW()
    );

    INSERT INTO public.inbox_dedup (operation_id, dealer_id, processed_at)
    VALUES (p_operation_id, v_dealer_id, NOW());

    RETURN jsonb_build_object(
        'status', 'applied',
        'operation_id', p_operation_id,
        'journal_entry_id', NULL,
        'committed_at', NOW()
    );

EXCEPTION
    WHEN unique_violation THEN
        SELECT * INTO v_existing_dedup
        FROM public.inbox_dedup
        WHERE operation_id = p_operation_id
          AND dealer_id = v_dealer_id;
        IF FOUND THEN
            SELECT * INTO v_existing_event
            FROM public.sync_events
            WHERE operation_id = p_operation_id
              AND dealer_id = v_dealer_id
              AND event_type = 'TRANSACTION_CORRECTION_RECORDED';
            IF FOUND
               AND v_existing_event.payload_json = p_payload
               AND v_existing_event.payload_json->>'correction_id' = p_correction_id THEN
                RETURN jsonb_build_object(
                    'status', 'duplicate',
                    'operation_id', p_operation_id,
                    'journal_entry_id', NULL,
                    'message', 'Correction history has already been committed.',
                    'processed_at', v_existing_dedup.processed_at
                );
            END IF;
            RAISE EXCEPTION 'Operation ID already committed with different data.'
                USING ERRCODE = '23505';
        END IF;

        SELECT * INTO v_existing_event
        FROM public.sync_events
        WHERE dealer_id = v_dealer_id
          AND event_type = 'TRANSACTION_CORRECTION_RECORDED'
          AND payload_json->>'correction_id' = p_correction_id;
        IF FOUND THEN
            IF v_existing_event.operation_id = p_operation_id
               AND v_existing_event.payload_json = p_payload THEN
                RETURN jsonb_build_object(
                    'status', 'duplicate',
                    'operation_id', p_operation_id,
                    'journal_entry_id', NULL,
                    'message', 'Correction history has already been committed.',
                    'processed_at', NOW()
                );
            END IF;
            RAISE EXCEPTION 'Correction history conflicts with an existing event.'
                USING ERRCODE = '23505';
        END IF;
        RAISE;
END;
$$;

REVOKE ALL ON FUNCTION public.commit_correction_history(TEXT, TEXT, JSONB)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.commit_correction_history(TEXT, TEXT, JSONB)
    TO authenticated;
