-- CT-062: Store actual destination delivery confirmations separately from
-- purchases, finalized sales, and weighbridge readings.
CREATE TABLE public.deliveries (
    id UUID PRIMARY KEY,
    deal_id UUID NOT NULL REFERENCES public.deals(id),
    delivered_weight_kg BIGINT NOT NULL CHECK (delivered_weight_kg >= 0),
    shortage_kg BIGINT NOT NULL DEFAULT 0 CHECK (shortage_kg >= 0),
    delivery_date DATE NOT NULL,
    status TEXT NOT NULL CHECK (status IN (
        'confirmed', 'delivered_with_shortage', 'partial', 'rejected'
    )),
    receiver_name TEXT,
    destination_location TEXT,
    receiving_slip_number TEXT,
    notes TEXT,
    confirmed_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX deliveries_deal_date_idx
    ON public.deliveries (deal_id, delivery_date);

ALTER TABLE public.deliveries ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Dealers access own deliveries"
    ON public.deliveries FOR ALL
    USING (EXISTS (
        SELECT 1 FROM public.deals
        WHERE deals.id = deliveries.deal_id
          AND deals.dealer_id = auth.uid()
    ))
    WITH CHECK (EXISTS (
        SELECT 1 FROM public.deals
        WHERE deals.id = deliveries.deal_id
          AND deals.dealer_id = auth.uid()
    ));
