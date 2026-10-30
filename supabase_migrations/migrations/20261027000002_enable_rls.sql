-- 20261027000002_enable_rls.sql
-- Row Level Security (RLS) policies for Coal Trading ERP

-- Enable RLS on every dealer-owned table
ALTER TABLE public.dealer_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.accounting_periods ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.parties ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trucks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bank_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.deals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weighments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.virtual_inventory_lots ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_vouchers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expense_vouchers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expense_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.owner_drawings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journal_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sync_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inbox_dedup ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- 1. Dealer Profiles Policy
CREATE POLICY "Dealers access own profile"
    ON public.dealer_profiles
    FOR ALL
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

-- 2. Direct dealer-owned tables policies
CREATE POLICY "Dealers access own devices"
    ON public.devices FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own system_settings"
    ON public.system_settings FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own accounting_periods"
    ON public.accounting_periods FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own parties"
    ON public.parties FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own trucks"
    ON public.trucks FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own drivers"
    ON public.drivers FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own bank_accounts"
    ON public.bank_accounts FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own deals"
    ON public.deals FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own payment_vouchers"
    ON public.payment_vouchers FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own expense_vouchers"
    ON public.expense_vouchers FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own owner_drawings"
    ON public.owner_drawings FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own journal_entries"
    ON public.journal_entries FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own sync_events"
    ON public.sync_events FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own inbox_dedup"
    ON public.inbox_dedup FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

CREATE POLICY "Dealers access own audit_logs"
    ON public.audit_logs FOR ALL
    USING (auth.uid() = dealer_id)
    WITH CHECK (auth.uid() = dealer_id);

-- 3. Dependent Child tables policies (joined to parent aggregate owner)
CREATE POLICY "Dealers access own purchases"
    ON public.purchases FOR ALL
    USING (EXISTS (SELECT 1 FROM public.deals WHERE deals.id = purchases.deal_id AND deals.dealer_id = auth.uid()))
    WITH CHECK (EXISTS (SELECT 1 FROM public.deals WHERE deals.id = purchases.deal_id AND deals.dealer_id = auth.uid()));

CREATE POLICY "Dealers access own sales"
    ON public.sales FOR ALL
    USING (EXISTS (SELECT 1 FROM public.deals WHERE deals.id = sales.deal_id AND deals.dealer_id = auth.uid()))
    WITH CHECK (EXISTS (SELECT 1 FROM public.deals WHERE deals.id = sales.deal_id AND deals.dealer_id = auth.uid()));

CREATE POLICY "Dealers access own weighments"
    ON public.weighments FOR ALL
    USING (EXISTS (SELECT 1 FROM public.deals WHERE deals.id = weighments.deal_id AND deals.dealer_id = auth.uid()))
    WITH CHECK (EXISTS (SELECT 1 FROM public.deals WHERE deals.id = weighments.deal_id AND deals.dealer_id = auth.uid()));

CREATE POLICY "Dealers access own virtual_inventory_lots"
    ON public.virtual_inventory_lots FOR ALL
    USING (EXISTS (SELECT 1 FROM public.deals WHERE deals.id = virtual_inventory_lots.deal_id AND deals.dealer_id = auth.uid()))
    WITH CHECK (EXISTS (SELECT 1 FROM public.deals WHERE deals.id = virtual_inventory_lots.deal_id AND deals.dealer_id = auth.uid()));

CREATE POLICY "Dealers access own expense_lines"
    ON public.expense_lines FOR ALL
    USING (EXISTS (SELECT 1 FROM public.expense_vouchers WHERE expense_vouchers.id = expense_lines.expense_voucher_id AND expense_vouchers.dealer_id = auth.uid()))
    WITH CHECK (EXISTS (SELECT 1 FROM public.expense_vouchers WHERE expense_vouchers.id = expense_lines.expense_voucher_id AND expense_vouchers.dealer_id = auth.uid()));

CREATE POLICY "Dealers access own journal_lines"
    ON public.journal_lines FOR ALL
    USING (EXISTS (SELECT 1 FROM public.journal_entries WHERE journal_entries.id = journal_lines.entry_id AND journal_entries.dealer_id = auth.uid()))
    WITH CHECK (EXISTS (SELECT 1 FROM public.journal_entries WHERE journal_entries.id = journal_lines.entry_id AND journal_entries.dealer_id = auth.uid()));
