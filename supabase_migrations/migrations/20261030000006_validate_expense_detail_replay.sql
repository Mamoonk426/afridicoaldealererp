-- CT-080: Historical itemized expense details are supplemental metadata.
-- Their upload must never create a second expense or journal entry.
CREATE UNIQUE INDEX sync_events_one_expense_lines_snapshot
    ON public.sync_events (dealer_id, (payload_json->>'voucher_id'))
    WHERE event_type = 'EXPENSE_LINES_SNAPSHOT';

CREATE FUNCTION public.validate_expense_lines_snapshot()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
    original public.sync_events%ROWTYPE;
    line jsonb;
    line_total bigint := 0;
BEGIN
    IF NEW.event_type <> 'EXPENSE_LINES_SNAPSHOT' THEN
        RETURN NEW;
    END IF;
    IF jsonb_typeof(NEW.payload_json->'lines') <> 'array'
       OR jsonb_array_length(NEW.payload_json->'lines') = 0
       OR NEW.payload_json->>'voucher_id' IS NULL
       OR NEW.payload_json->>'source_operation_id' IS NULL THEN
        RAISE EXCEPTION 'Invalid expense detail snapshot payload'
            USING ERRCODE = '22023';
    END IF;
    SELECT * INTO original FROM public.sync_events
    WHERE operation_id = NEW.payload_json->>'source_operation_id'
      AND dealer_id = NEW.dealer_id
      AND aggregate_type = 'expense_voucher'
      AND payload_json->>'voucher_id' = NEW.payload_json->>'voucher_id';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Original expense operation is missing'
            USING ERRCODE = '23503';
    END IF;
    FOR line IN SELECT value FROM jsonb_array_elements(NEW.payload_json->'lines') LOOP
        IF line->>'id' IS NULL OR line->>'category' IS NULL
           OR (line->>'amount_paisa')::bigint <= 0 THEN
            RAISE EXCEPTION 'Invalid expense line in snapshot'
                USING ERRCODE = '22023';
        END IF;
        line_total := line_total + (line->>'amount_paisa')::bigint;
    END LOOP;
    IF line_total <> (original.payload_json->>'total_amount_paisa')::bigint
       OR line_total <> (NEW.payload_json->>'total_amount_paisa')::bigint THEN
        RAISE EXCEPTION 'Expense detail total differs from posted voucher'
            USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER validate_expense_lines_snapshot_insert
    BEFORE INSERT ON public.sync_events
    FOR EACH ROW EXECUTE FUNCTION public.validate_expense_lines_snapshot();

REVOKE ALL ON FUNCTION public.validate_expense_lines_snapshot()
    FROM PUBLIC, anon, authenticated;
