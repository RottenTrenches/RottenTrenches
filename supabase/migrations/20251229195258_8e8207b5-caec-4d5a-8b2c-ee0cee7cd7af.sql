-- Fix user_profiles UPDATE policy to properly restrict to profile owners only
-- The current policy has auth.uid() = auth_user_id which is correct,
-- but we need to ensure it's properly enforced

-- Drop and recreate with explicit ownership check
DROP POLICY IF EXISTS "Authenticated users can update own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Users can update their own profile" ON public.user_profiles;

-- Create secure UPDATE policy that requires matching auth_user_id
CREATE POLICY "Users can update their own profile"
ON public.user_profiles
FOR UPDATE
USING (auth.uid() IS NOT NULL AND auth.uid() = auth_user_id)
WITH CHECK (auth.uid() IS NOT NULL AND auth.uid() = auth_user_id);

-- Also ensure INSERT policy is correct
DROP POLICY IF EXISTS "Authenticated users can insert own profile" ON public.user_profiles;

CREATE POLICY "Authenticated users can insert own profile"
ON public.user_profiles
FOR INSERT
WITH CHECK (auth.uid() IS NOT NULL AND auth.uid() = auth_user_id);