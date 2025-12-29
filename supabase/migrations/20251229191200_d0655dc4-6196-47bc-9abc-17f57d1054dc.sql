-- Fix kols INSERT policy - currently requires auth.uid() but app uses wallet auth
DROP POLICY IF EXISTS "Authenticated users can insert kols" ON public.kols;

CREATE POLICY "Authenticated users can insert kols"
ON public.kols
FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1 FROM user_profiles
    WHERE user_profiles.auth_user_id = auth.uid()
  )
);

-- Fix kol_comments INSERT policy - allow any authenticated user to insert comments
-- The trigger will handle whether the rating counts based on verification status
DROP POLICY IF EXISTS "Authenticated users can insert comments" ON public.kol_comments;

CREATE POLICY "Authenticated users can insert comments"
ON public.kol_comments
FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1 FROM user_profiles
    WHERE user_profiles.wallet_address = kol_comments.wallet_address
    AND user_profiles.auth_user_id = auth.uid()
  )
);