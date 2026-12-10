-- 20261208000012_on_account_direct_expenses.sql
-- Support on-account ("pay later") mode for direct deal expenses and service provider payees.

-- 1. Parties: add is_service_provider flag (RLS policies on public.parties are row-level and unchanged)
ALTER TABLE public.parties
    ADD COLUMN IF NOT EXISTS is_service_provider BOOLEAN NOT NULL DEFAULT FALSE;

-- 2. Expense Vouchers: allow nullable account_id, add settlement_mode and payee_party_id
--    Existing rows default to settlement_mode = 'paid' and payee_party_id = NULL.
ALTER TABLE public.expense_vouchers
    ALTER COLUMN account_id DROP NOT NULL;

ALTER TABLE public.expense_vouchers
    ADD COLUMN IF NOT EXISTS settlement_mode TEXT NOT NULL DEFAULT 'paid';

ALTER TABLE public.expense_vouchers
    ADD COLUMN IF NOT EXISTS payee_party_id UUID REFERENCES public.parties(id);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'expense_vouchers_settlement_mode_check'
    ) THEN
        ALTER TABLE public.expense_vouchers
            ADD CONSTRAINT expense_vouchers_settlement_mode_check
            CHECK (settlement_mode IN ('paid', 'on_account'));
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'expense_vouchers_settlement_target_check'
    ) THEN
        ALTER TABLE public.expense_vouchers
            ADD CONSTRAINT expense_vouchers_settlement_target_check
            CHECK (
                (settlement_mode = 'paid' AND account_id IS NOT NULL AND payee_party_id IS NULL) OR
                (settlement_mode = 'on_account' AND payee_party_id IS NOT NULL AND account_id IS NULL)
            );
    END IF;
END $$;

-- 3. Update commit_mutable_record to persist is_service_provider for PARTY records
CREATE OR REPLACE FUNCTION public.commit_mutable_record(
    p_operation_id TEXT,
    p_entity_type TEXT,
    p_entity_id UUID,
    p_base_revision BIGINT,
    p_deleted BOOLEAN,
    p_record JSONB
) RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth, pg_temp
AS $$
DECLARE
    v_dealer_id UUID := auth.uid();
    v_current_revision BIGINT := 0;
    v_current_deleted BOOLEAN := FALSE;
    v_record JSONB := COALESCE(p_record, '{}'::jsonb);
    v_revision BIGINT;
BEGIN
    IF v_dealer_id IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.dealer_profiles WHERE id = v_dealer_id
    ) THEN
        RAISE EXCEPTION 'Authenticated dealer profile required' USING ERRCODE = '42501';
    END IF;
    IF p_entity_type IS NULL OR p_entity_type NOT IN (
        'PARTY', 'TRUCK', 'DRIVER', 'BANK_ACCOUNT', 'DEALER_PROFILE', 'DRAFT_DEAL'
    ) OR p_entity_id IS NULL OR p_operation_id IS NULL OR length(p_operation_id) < 16
      OR p_base_revision IS NULL OR p_base_revision < 0 OR p_deleted IS NULL THEN
        RAISE EXCEPTION 'Invalid mutable record operation' USING ERRCODE = '22023';
    END IF;
    IF EXISTS (SELECT 1 FROM public.sync_events
               WHERE operation_id = p_operation_id AND dealer_id = v_dealer_id) THEN
        RETURN jsonb_build_object('status', 'duplicate', 'operation_id', p_operation_id);
    END IF;
    IF NOT p_deleted AND (
        jsonb_typeof(v_record) <> 'object' OR
        (p_entity_type = 'DRAFT_DEAL' AND
            (v_record->'deal'->>'id' IS DISTINCT FROM p_entity_id::text OR
             v_record->'deal'->>'dealerId' IS DISTINCT FROM v_dealer_id::text OR
             v_record->'deal'->>'status' IS DISTINCT FROM 'draft' OR
             (jsonb_typeof(v_record->'purchase') IS NOT NULL AND
              jsonb_typeof(v_record->'purchase') NOT IN ('object','null')) OR
             (jsonb_typeof(v_record->'sale') IS NOT NULL AND
              jsonb_typeof(v_record->'sale') NOT IN ('object','null')) OR
             (jsonb_typeof(v_record->'purchase') = 'object' AND
                (v_record->'purchase'->>'dealId' IS DISTINCT FROM p_entity_id::text OR
                 v_record->'purchase'->>'status' IS DISTINCT FROM 'draft')) OR
             (jsonb_typeof(v_record->'sale') = 'object' AND
                (v_record->'sale'->>'dealId' IS DISTINCT FROM p_entity_id::text OR
                 v_record->'sale'->>'status' IS DISTINCT FROM 'draft')))) OR
        (p_entity_type <> 'DRAFT_DEAL' AND
            v_record->>'id' IS DISTINCT FROM p_entity_id::text)
    ) THEN
        RAISE EXCEPTION 'Mutable record identity or status mismatch' USING ERRCODE = '22023';
    END IF;
    IF p_entity_type IN ('PARTY', 'BANK_ACCOUNT', 'DEALER_PROFILE')
       AND NOT p_deleted AND p_entity_type <> 'DEALER_PROFILE'
       AND v_record->>'dealerId' IS DISTINCT FROM v_dealer_id::text THEN
        RAISE EXCEPTION 'Mutable record dealer mismatch' USING ERRCODE = '42501';
    END IF;
    IF p_entity_type = 'DEALER_PROFILE' AND p_entity_id <> v_dealer_id THEN
        RAISE EXCEPTION 'Profile owner mismatch' USING ERRCODE = '42501';
    END IF;
    IF p_entity_type = 'DRAFT_DEAL' AND NOT p_deleted AND (
      (jsonb_typeof(v_record->'purchase') = 'object' AND NOT EXISTS (
        SELECT 1 FROM public.parties WHERE dealer_id=v_dealer_id
          AND id=(v_record->'purchase'->>'supplierPartyId')::UUID
      )) OR
      (jsonb_typeof(v_record->'sale') = 'object' AND NOT EXISTS (
        SELECT 1 FROM public.parties WHERE dealer_id=v_dealer_id
          AND id=(v_record->'sale'->>'customerPartyId')::UUID
      ))
    ) THEN
      RAISE EXCEPTION 'Draft party reference is missing or belongs to another dealer'
          USING ERRCODE = '42501';
    END IF;
    IF (p_entity_type = 'PARTY' AND EXISTS
          (SELECT 1 FROM public.parties WHERE id=p_entity_id AND dealer_id<>v_dealer_id))
       OR (p_entity_type = 'TRUCK' AND EXISTS
          (SELECT 1 FROM public.trucks WHERE id=p_entity_id AND dealer_id<>v_dealer_id))
       OR (p_entity_type = 'DRIVER' AND EXISTS
          (SELECT 1 FROM public.drivers WHERE id=p_entity_id AND dealer_id<>v_dealer_id))
       OR (p_entity_type = 'BANK_ACCOUNT' AND EXISTS
          (SELECT 1 FROM public.bank_accounts WHERE id=p_entity_id AND dealer_id<>v_dealer_id))
       OR (p_entity_type = 'DRAFT_DEAL' AND EXISTS
          (SELECT 1 FROM public.deals WHERE id=p_entity_id AND dealer_id<>v_dealer_id))
    THEN
        RAISE EXCEPTION 'Record belongs to another dealer' USING ERRCODE = '42501';
    END IF;
    IF p_entity_type = 'DRAFT_DEAL' AND EXISTS (
        SELECT 1 FROM public.sync_events
        WHERE dealer_id = v_dealer_id AND aggregate_id = p_entity_id::text
          AND event_type IN ('PURCHASE_CONFIRMED', 'SALE_FINALIZED')
    ) THEN
        RETURN jsonb_build_object('status', 'conflict', 'operation_id', p_operation_id,
            'message', 'Deal has already been posted');
    END IF;

    -- One transaction-level lock per record serializes first edits too.
    PERFORM pg_advisory_xact_lock(hashtextextended(
        v_dealer_id::text || ':' || p_entity_type || ':' || p_entity_id::text, 0));
    IF EXISTS (SELECT 1 FROM public.sync_events
               WHERE operation_id = p_operation_id AND dealer_id = v_dealer_id) THEN
        RETURN jsonb_build_object('status', 'duplicate', 'operation_id', p_operation_id);
    END IF;
    SELECT revision, deleted INTO v_current_revision, v_current_deleted
      FROM public.mutable_records
      WHERE dealer_id = v_dealer_id AND entity_type = p_entity_type
        AND entity_id = p_entity_id FOR UPDATE;
    v_current_revision := COALESCE(v_current_revision, 0);
    IF v_current_revision <> p_base_revision THEN
        RETURN jsonb_build_object('status', 'conflict', 'operation_id', p_operation_id,
            'current_revision', v_current_revision,
            'message', 'Record changed on another device');
    END IF;
    IF v_current_deleted AND NOT p_deleted THEN
        RETURN jsonb_build_object('status', 'conflict', 'operation_id', p_operation_id,
            'message', 'Record was deleted on another device');
    END IF;
    IF p_entity_type = 'DEALER_PROFILE' AND p_deleted THEN
        RAISE EXCEPTION 'Dealer profile cannot be deleted' USING ERRCODE = '22023';
    END IF;

    v_revision := v_current_revision + 1;
    INSERT INTO public.mutable_records
        (dealer_id, entity_type, entity_id, revision, deleted, record_json)
    VALUES (v_dealer_id, p_entity_type, p_entity_id, v_revision, p_deleted, v_record)
    ON CONFLICT (dealer_id, entity_type, entity_id) DO UPDATE SET
        revision = EXCLUDED.revision, deleted = EXCLUDED.deleted,
        record_json = EXCLUDED.record_json, updated_at = NOW();

    -- Existing normalized tables remain available to financial reference checks
    -- and fresh-device bootstrap. Only whitelisted mutable fields are written.
    IF p_entity_type = 'PARTY' THEN
        IF p_deleted THEN
            UPDATE public.parties SET archived_at = NOW(), updated_at = NOW()
              WHERE id = p_entity_id AND dealer_id = v_dealer_id;
        ELSE
            INSERT INTO public.parties
                (id, dealer_id, name, normalized_name, phone, email, address, notes,
                 is_supplier, is_customer, is_transporter, is_miner, is_service_provider, archived_at)
            VALUES (p_entity_id, v_dealer_id, v_record->>'name', v_record->>'normalizedName',
                    v_record->>'phone', v_record->>'email', v_record->>'address', v_record->>'notes',
                    COALESCE((v_record->>'isSupplier')::boolean,FALSE),
                    COALESCE((v_record->>'isCustomer')::boolean,FALSE),
                    COALESCE((v_record->>'isTransporter')::boolean,FALSE),
                    COALESCE((v_record->>'isMiner')::boolean,FALSE),
                    COALESCE((v_record->>'isServiceProvider')::boolean,FALSE),
                    CASE WHEN v_record->>'archivedAt' IS NULL THEN NULL ELSE NOW() END)
            ON CONFLICT (id) DO UPDATE SET
                name=EXCLUDED.name, normalized_name=EXCLUDED.normalized_name,
                phone=EXCLUDED.phone, email=EXCLUDED.email, address=EXCLUDED.address,
                notes=EXCLUDED.notes, is_supplier=EXCLUDED.is_supplier,
                is_customer=EXCLUDED.is_customer, is_transporter=EXCLUDED.is_transporter,
                is_miner=EXCLUDED.is_miner, is_service_provider=EXCLUDED.is_service_provider,
                archived_at=EXCLUDED.archived_at,
                updated_at=NOW()
            WHERE parties.dealer_id = v_dealer_id;
        END IF;
    ELSIF p_entity_type = 'TRUCK' THEN
        IF p_deleted THEN
            UPDATE public.trucks SET archived_at=NOW()
              WHERE id=p_entity_id AND dealer_id=v_dealer_id;
        ELSE
            INSERT INTO public.trucks(id,dealer_id,plate_number,notes,archived_at)
            VALUES(p_entity_id,v_dealer_id,v_record->>'plateNumber',v_record->>'notes',
                CASE WHEN v_record->>'archivedAt' IS NULL THEN NULL ELSE NOW() END)
            ON CONFLICT (id) DO UPDATE SET plate_number=EXCLUDED.plate_number,
                notes=EXCLUDED.notes,archived_at=EXCLUDED.archived_at
            WHERE trucks.dealer_id=v_dealer_id;
        END IF;
    ELSIF p_entity_type = 'DRIVER' THEN
        IF p_deleted THEN
            UPDATE public.drivers SET archived_at=NOW()
              WHERE id=p_entity_id AND dealer_id=v_dealer_id;
        ELSE
            INSERT INTO public.drivers(id,dealer_id,name,phone,cnic,notes,archived_at)
            VALUES(p_entity_id,v_dealer_id,v_record->>'name',v_record->>'phone',
                v_record->>'cnic',v_record->>'notes',
                CASE WHEN v_record->>'archivedAt' IS NULL THEN NULL ELSE NOW() END)
            ON CONFLICT (id) DO UPDATE SET name=EXCLUDED.name,phone=EXCLUDED.phone,
                cnic=EXCLUDED.cnic,notes=EXCLUDED.notes,archived_at=EXCLUDED.archived_at
            WHERE drivers.dealer_id=v_dealer_id;
        END IF;
    ELSIF p_entity_type = 'BANK_ACCOUNT' THEN
        IF p_deleted THEN
            UPDATE public.bank_accounts SET archived_at=NOW()
              WHERE id=p_entity_id AND dealer_id=v_dealer_id AND NOT is_system_cash;
        ELSE
            INSERT INTO public.bank_accounts
                (id,dealer_id,account_type,account_label,bank_name,account_number,iban,
                 branch_name,is_system_cash,archived_at)
            VALUES(p_entity_id,v_dealer_id,v_record->>'accountType',v_record->>'accountLabel',
                v_record->>'bankName',v_record->>'accountNumber',v_record->>'iban',
                v_record->>'branchName',COALESCE((v_record->>'isSystemCash')::boolean,FALSE),
                CASE WHEN v_record->>'archivedAt' IS NULL THEN NULL ELSE NOW() END)
            ON CONFLICT (id) DO UPDATE SET account_label=EXCLUDED.account_label,
                bank_name=EXCLUDED.bank_name, account_number=EXCLUDED.account_number,
                iban=EXCLUDED.iban, branch_name=EXCLUDED.branch_name,
                archived_at=EXCLUDED.archived_at
            WHERE bank_accounts.dealer_id=v_dealer_id;
        END IF;
    ELSIF p_entity_type = 'DEALER_PROFILE' THEN
        UPDATE public.dealer_profiles SET
            business_name=v_record->>'businessName',
            contact_phone=v_record->>'contactPhone',
            address=v_record->>'address',updated_at=NOW()
          WHERE id=v_dealer_id;
    END IF;

    INSERT INTO public.sync_events
        (operation_id,dealer_id,aggregate_type,aggregate_id,event_type,payload_json,status)
    VALUES(p_operation_id,v_dealer_id,p_entity_type,p_entity_id::text,
           'MUTABLE_RECORD_CHANGED',
           jsonb_build_object('entity_type',p_entity_type,'entity_id',p_entity_id,
               'base_revision',p_base_revision,'revision',v_revision,
               'deleted',p_deleted,'record',v_record), 'applied');
    INSERT INTO public.inbox_dedup(operation_id,dealer_id)
    VALUES(p_operation_id,v_dealer_id);
    RETURN jsonb_build_object('status','applied','operation_id',p_operation_id,
        'revision',v_revision);
END;
$$;

REVOKE ALL ON FUNCTION public.commit_mutable_record(TEXT,TEXT,UUID,BIGINT,BOOLEAN,JSONB)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.commit_mutable_record(TEXT,TEXT,UUID,BIGINT,BOOLEAN,JSONB)
    TO authenticated;
