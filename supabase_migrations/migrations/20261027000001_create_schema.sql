-- 20261027000001_create_schema.sql
-- Coal Trading ERP baseline PostgreSQL schema for Supabase

-- 1. Dealer profiles (bound to Supabase auth.users)
CREATE TABLE IF NOT EXISTS public.dealer_profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    business_name TEXT NOT NULL,
    contact_phone TEXT,
    address TEXT,
    currency TEXT NOT NULL DEFAULT 'PKR',
    weight_unit TEXT NOT NULL DEFAULT 'MT',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Registered devices
CREATE TABLE IF NOT EXISTS public.devices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    device_uuid TEXT NOT NULL UNIQUE,
    device_prefix TEXT NOT NULL UNIQUE,
    next_deal_seq INT NOT NULL DEFAULT 1,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. System settings
CREATE TABLE IF NOT EXISTS public.system_settings (
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    key TEXT NOT NULL,
    value TEXT NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (dealer_id, key)
);

-- 4. Accounting periods
CREATE TABLE IF NOT EXISTS public.accounting_periods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    period_name TEXT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_closed BOOLEAN NOT NULL DEFAULT FALSE,
    closed_at TIMESTAMPTZ,
    closed_by TEXT
);

-- 5. Parties (Suppliers, Customers, Transporters, Miners)
CREATE TABLE IF NOT EXISTS public.parties (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    normalized_name TEXT NOT NULL,
    phone TEXT,
    email TEXT,
    address TEXT,
    notes TEXT,
    is_supplier BOOLEAN NOT NULL DEFAULT FALSE,
    is_customer BOOLEAN NOT NULL DEFAULT FALSE,
    is_transporter BOOLEAN NOT NULL DEFAULT FALSE,
    is_miner BOOLEAN NOT NULL DEFAULT FALSE,
    archived_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. Trucks directory
CREATE TABLE IF NOT EXISTS public.trucks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    plate_number TEXT NOT NULL,
    notes TEXT,
    archived_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (dealer_id, plate_number)
);

-- 7. Drivers directory
CREATE TABLE IF NOT EXISTS public.drivers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    phone TEXT,
    cnic TEXT,
    notes TEXT,
    archived_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 8. Owned financial accounts (Cash in Hand singleton + Bank accounts)
CREATE TABLE IF NOT EXISTS public.bank_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    account_type TEXT NOT NULL CHECK (account_type IN ('CASH', 'BANK')),
    account_label TEXT NOT NULL,
    bank_name TEXT,
    account_number TEXT,
    iban TEXT,
    branch_name TEXT,
    is_system_cash BOOLEAN NOT NULL DEFAULT FALSE,
    archived_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 9. Deal aggregate root
CREATE TABLE IF NOT EXISTS public.deals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    deal_number TEXT NOT NULL UNIQUE,
    device_prefix TEXT NOT NULL,
    local_sequence INT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('draft', 'pending_sale', 'completed', 'reversed')),
    is_reversed BOOLEAN NOT NULL DEFAULT FALSE,
    reversal_reason TEXT,
    reversal_deal_id UUID REFERENCES public.deals(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    closed_at TIMESTAMPTZ
);

-- 10. Purchases (one recorded per deal)
CREATE TABLE IF NOT EXISTS public.purchases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    deal_id UUID NOT NULL UNIQUE REFERENCES public.deals(id) ON DELETE CASCADE,
    supplier_party_id UUID NOT NULL REFERENCES public.parties(id),
    truck_id UUID REFERENCES public.trucks(id),
    driver_id UUID REFERENCES public.drivers(id),
    purchase_date DATE NOT NULL,
    purchased_weight_kg BIGINT NOT NULL CHECK (purchased_weight_kg >= 0),
    rate_paisa_per_mt BIGINT NOT NULL CHECK (rate_paisa_per_mt >= 0),
    total_amount_paisa BIGINT NOT NULL CHECK (total_amount_paisa >= 0),
    mine_name TEXT,
    status TEXT NOT NULL CHECK (status IN ('draft', 'posted', 'reversed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 11. Sales (at most one finalized per deal)
CREATE TABLE IF NOT EXISTS public.sales (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    deal_id UUID NOT NULL UNIQUE REFERENCES public.deals(id) ON DELETE CASCADE,
    customer_party_id UUID NOT NULL REFERENCES public.parties(id),
    sale_date DATE NOT NULL,
    sold_weight_kg BIGINT NOT NULL CHECK (sold_weight_kg >= 0),
    rate_paisa_per_mt BIGINT NOT NULL CHECK (rate_paisa_per_mt >= 0),
    total_amount_paisa BIGINT NOT NULL CHECK (total_amount_paisa >= 0),
    mine_no TEXT,
    status TEXT NOT NULL CHECK (status IN ('draft', 'finalized', 'reversed')),
    payment_status TEXT NOT NULL CHECK (payment_status IN ('unpaid', 'partial', 'paid')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 12. Weighments
CREATE TABLE IF NOT EXISTS public.weighments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    deal_id UUID NOT NULL REFERENCES public.deals(id) ON DELETE CASCADE,
    gross_weight_kg BIGINT,
    tare_weight_kg BIGINT,
    net_weight_kg BIGINT NOT NULL,
    shortage_kg BIGINT NOT NULL DEFAULT 0,
    weighment_date DATE NOT NULL,
    scale_name TEXT,
    slip_number TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 13. Virtual Inventory Lots
CREATE TABLE IF NOT EXISTS public.virtual_inventory_lots (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    deal_id UUID NOT NULL UNIQUE REFERENCES public.deals(id) ON DELETE CASCADE,
    weight_kg BIGINT NOT NULL,
    cost_basis_paisa BIGINT NOT NULL,
    is_released BOOLEAN NOT NULL DEFAULT FALSE,
    released_at TIMESTAMPTZ,
    cogs_amount_paisa BIGINT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 14. Payment Vouchers
CREATE TABLE IF NOT EXISTS public.payment_vouchers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    operation_id TEXT NOT NULL UNIQUE,
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    voucher_type TEXT NOT NULL CHECK (voucher_type IN ('party_payment_made', 'party_receipt_received', 'internal_transfer')),
    account_id UUID NOT NULL REFERENCES public.bank_accounts(id),
    destination_account_id UUID REFERENCES public.bank_accounts(id),
    party_id UUID REFERENCES public.parties(id),
    deal_id UUID REFERENCES public.deals(id),
    amount_paisa BIGINT NOT NULL CHECK (amount_paisa > 0),
    payment_date DATE NOT NULL,
    notes TEXT,
    is_reversed BOOLEAN NOT NULL DEFAULT FALSE,
    reversal_of_id UUID REFERENCES public.payment_vouchers(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 15. Expense Vouchers
CREATE TABLE IF NOT EXISTS public.expense_vouchers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    operation_id TEXT NOT NULL UNIQUE,
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    account_id UUID NOT NULL REFERENCES public.bank_accounts(id),
    total_amount_paisa BIGINT NOT NULL CHECK (total_amount_paisa > 0),
    expense_date DATE NOT NULL,
    description TEXT,
    is_reversed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 16. Expense Lines
CREATE TABLE IF NOT EXISTS public.expense_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_voucher_id UUID NOT NULL REFERENCES public.expense_vouchers(id) ON DELETE CASCADE,
    category TEXT NOT NULL,
    deal_id UUID REFERENCES public.deals(id),
    amount_paisa BIGINT NOT NULL CHECK (amount_paisa > 0),
    notes TEXT
);

-- 17. Owner Drawings
CREATE TABLE IF NOT EXISTS public.owner_drawings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    operation_id TEXT NOT NULL UNIQUE,
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    account_id UUID NOT NULL REFERENCES public.bank_accounts(id),
    amount_paisa BIGINT NOT NULL CHECK (amount_paisa > 0),
    drawing_date DATE NOT NULL,
    notes TEXT,
    is_reversed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 18. Journal Entries
CREATE TABLE IF NOT EXISTS public.journal_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    operation_id TEXT NOT NULL UNIQUE,
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    accounting_date DATE NOT NULL,
    memo TEXT,
    reversal_of_entry_id UUID REFERENCES public.journal_entries(id),
    is_reversed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 19. Journal Lines
CREATE TABLE IF NOT EXISTS public.journal_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    entry_id UUID NOT NULL REFERENCES public.journal_entries(id) ON DELETE CASCADE,
    account_id UUID REFERENCES public.bank_accounts(id),
    party_id UUID REFERENCES public.parties(id),
    account_type TEXT NOT NULL CHECK (account_type IN ('asset', 'liability', 'equity', 'revenue', 'expense')),
    debit_paisa BIGINT NOT NULL DEFAULT 0 CHECK (debit_paisa >= 0),
    credit_paisa BIGINT NOT NULL DEFAULT 0 CHECK (credit_paisa >= 0),
    memo TEXT
);

-- CT-042: posted journals are append-only. Corrections use linked reversals.
CREATE OR REPLACE FUNCTION public.reject_posted_journal_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'Posted journal rows are immutable; post a linked reversal.'
        USING ERRCODE = '55000';
END;
$$;

CREATE TRIGGER journal_entries_immutable_update
    BEFORE UPDATE ON public.journal_entries
    FOR EACH ROW EXECUTE FUNCTION public.reject_posted_journal_mutation();

CREATE TRIGGER journal_entries_immutable_delete
    BEFORE DELETE ON public.journal_entries
    FOR EACH ROW EXECUTE FUNCTION public.reject_posted_journal_mutation();

CREATE TRIGGER journal_lines_immutable_update
    BEFORE UPDATE ON public.journal_lines
    FOR EACH ROW EXECUTE FUNCTION public.reject_posted_journal_mutation();

CREATE TRIGGER journal_lines_immutable_delete
    BEFORE DELETE ON public.journal_lines
    FOR EACH ROW EXECUTE FUNCTION public.reject_posted_journal_mutation();

-- 20. Sync Events Outbox
CREATE TABLE IF NOT EXISTS public.sync_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    operation_id TEXT NOT NULL UNIQUE,
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    aggregate_type TEXT NOT NULL,
    aggregate_id TEXT NOT NULL,
    event_type TEXT NOT NULL,
    payload_json JSONB NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending',
    retry_count INT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 21. Inbox Deduplication
CREATE TABLE IF NOT EXISTS public.inbox_dedup (
    operation_id TEXT PRIMARY KEY,
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 22. Audit Logs
CREATE TABLE IF NOT EXISTS public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    operation_id TEXT,
    dealer_id UUID NOT NULL REFERENCES public.dealer_profiles(id) ON DELETE CASCADE,
    actor_uid UUID NOT NULL,
    device_id TEXT,
    action TEXT NOT NULL,
    entity_type TEXT NOT NULL,
    entity_id TEXT NOT NULL,
    reason TEXT,
    metadata_json JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
