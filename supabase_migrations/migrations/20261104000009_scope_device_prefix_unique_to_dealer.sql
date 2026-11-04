-- Migration: 20261104000009_scope_device_prefix_unique_to_dealer.sql
-- Fixes CT-020 / CT-030: device prefix uniqueness should be scoped per dealer (dealer_id, device_prefix),
-- allowing multiple distinct dealers to each allocate their own device prefixes (e.g., MOB, DSK) without collisions.

ALTER TABLE public.devices DROP CONSTRAINT IF EXISTS devices_device_prefix_key;
ALTER TABLE public.devices ADD CONSTRAINT devices_dealer_device_prefix_key UNIQUE (dealer_id, device_prefix);

