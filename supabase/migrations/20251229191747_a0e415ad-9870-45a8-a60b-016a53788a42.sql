-- Allow unverified / non-authenticated users to add KOLs and submit reviews.
-- NOTE: Reviews from non-verified users still won't affect rating due to the existing rating trigger logic.

-- KOL creation
DROP POLICY IF EXISTS "Authenticated users can insert kols" ON public.kols;
CREATE POLICY "Anyone can insert kols"
ON public.kols
FOR INSERT
WITH CHECK (true);

-- Review/comment creation
DROP POLICY IF EXISTS "Authenticated users can insert comments" ON public.kol_comments;
CREATE POLICY "Anyone can insert comments"
ON public.kol_comments
FOR INSERT
WITH CHECK (true);
