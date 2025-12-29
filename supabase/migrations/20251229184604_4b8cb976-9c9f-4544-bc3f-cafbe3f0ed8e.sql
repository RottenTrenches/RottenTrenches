-- Update the rating calculation function to only count ratings from verified users
CREATE OR REPLACE FUNCTION public.update_kol_rating_from_comment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_avg_rating numeric;
BEGIN
  -- Calculate average rating only from verified users' comments
  -- A user is verified if they have a user_profile with is_verified = true
  SELECT AVG(c.rating)::numeric INTO v_avg_rating
  FROM public.kol_comments c
  INNER JOIN public.user_profiles up ON up.wallet_address = c.wallet_address
  WHERE c.kol_id = NEW.kol_id 
    AND c.rating IS NOT NULL 
    AND c.rating > 0
    AND up.is_verified = true;
  
  -- Update KOL rating if we have valid ratings from verified users
  IF v_avg_rating IS NOT NULL THEN
    UPDATE public.kols
    SET rating = ROUND(v_avg_rating, 1)
    WHERE id = NEW.kol_id;
  END IF;
  
  RETURN NEW;
END;
$$;