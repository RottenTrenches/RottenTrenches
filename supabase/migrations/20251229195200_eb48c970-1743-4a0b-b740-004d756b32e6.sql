-- Fix critical security issues: prevent direct manipulation of KOL ratings and PNL data
-- While keeping anonymous read access and RPC-based writes

-- 1. Restrict kols UPDATE to only automated/admin operations
DROP POLICY IF EXISTS "Anyone can update kols rating" ON public.kols;

CREATE POLICY "Only admins can update kols directly"
ON public.kols
FOR UPDATE
USING (
  EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE wallet_address = ((current_setting('request.jwt.claims'::text, true))::json ->> 'wallet_address')
    AND role = 'admin'
  )
);

-- 2. Restrict kol_pnl_snapshots INSERT/UPDATE to service role only (edge function)
DROP POLICY IF EXISTS "Anyone can insert PNL snapshots" ON public.kol_pnl_snapshots;
DROP POLICY IF EXISTS "Anyone can update PNL snapshots" ON public.kol_pnl_snapshots;

-- PNL snapshots should only be written by the edge function using service role
-- No direct INSERT/UPDATE policies for regular users
CREATE POLICY "Service role can insert PNL snapshots"
ON public.kol_pnl_snapshots
FOR INSERT
WITH CHECK (
  (current_setting('role', true) = 'service_role')
  OR 
  EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE wallet_address = ((current_setting('request.jwt.claims'::text, true))::json ->> 'wallet_address')
    AND role = 'admin'
  )
);

CREATE POLICY "Service role can update PNL snapshots"
ON public.kol_pnl_snapshots
FOR UPDATE
USING (
  (current_setting('role', true) = 'service_role')
  OR 
  EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE wallet_address = ((current_setting('request.jwt.claims'::text, true))::json ->> 'wallet_address')
    AND role = 'admin'
  )
);