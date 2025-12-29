-- Friend requests: status enum
DO $$ BEGIN
  CREATE TYPE public.friend_request_status AS ENUM ('pending', 'accepted', 'declined');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

-- Friend requests table
CREATE TABLE IF NOT EXISTS public.friend_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_wallet text NOT NULL,
  requested_wallet text NOT NULL,
  status public.friend_request_status NOT NULL DEFAULT 'pending',
  created_at timestamptz NOT NULL DEFAULT now(),
  responded_at timestamptz
);

DO $$ BEGIN
  ALTER TABLE public.friend_requests
    ADD CONSTRAINT friend_requests_unique_pair UNIQUE (requester_wallet, requested_wallet);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE public.friend_requests
    ADD CONSTRAINT friend_requests_not_self CHECK (requester_wallet <> requested_wallet);
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE public.friend_requests ENABLE ROW LEVEL SECURITY;

-- Policies
DROP POLICY IF EXISTS "Users can read their own friend requests" ON public.friend_requests;
CREATE POLICY "Users can read their own friend requests"
ON public.friend_requests
FOR SELECT
USING (
  EXISTS (
    SELECT 1
    FROM public.user_profiles up
    WHERE up.auth_user_id = auth.uid()
      AND (up.wallet_address = friend_requests.requester_wallet OR up.wallet_address = friend_requests.requested_wallet)
  )
);

DROP POLICY IF EXISTS "Users can create friend requests" ON public.friend_requests;
CREATE POLICY "Users can create friend requests"
ON public.friend_requests
FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.user_profiles up
    WHERE up.auth_user_id = auth.uid()
      AND up.wallet_address = friend_requests.requester_wallet
  )
);

DROP POLICY IF EXISTS "Requested user can respond to friend requests" ON public.friend_requests;
CREATE POLICY "Requested user can respond to friend requests"
ON public.friend_requests
FOR UPDATE
USING (
  EXISTS (
    SELECT 1
    FROM public.user_profiles up
    WHERE up.auth_user_id = auth.uid()
      AND up.wallet_address = friend_requests.requested_wallet
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.user_profiles up
    WHERE up.auth_user_id = auth.uid()
      AND up.wallet_address = friend_requests.requested_wallet
  )
);

-- Accept/decline request helpers
CREATE OR REPLACE FUNCTION public.accept_friend_request(p_request_id uuid, p_wallet_address text)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_request record;
  v_is_authed boolean;
BEGIN
  IF p_wallet_address IS NULL OR p_wallet_address = '' THEN
    RETURN json_build_object('success', false, 'error', 'Wallet address required');
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.user_profiles
    WHERE wallet_address = p_wallet_address
      AND auth_user_id = auth.uid()
  ) INTO v_is_authed;

  IF NOT v_is_authed THEN
    RETURN json_build_object('success', false, 'error', 'Not authorized');
  END IF;

  SELECT id, requester_wallet, requested_wallet, status
    INTO v_request
  FROM public.friend_requests
  WHERE id = p_request_id;

  IF v_request.id IS NULL THEN
    RETURN json_build_object('success', false, 'error', 'Request not found');
  END IF;

  IF v_request.requested_wallet <> p_wallet_address THEN
    RETURN json_build_object('success', false, 'error', 'Not authorized');
  END IF;

  IF v_request.status <> 'pending' THEN
    RETURN json_build_object('success', false, 'error', 'Request already processed');
  END IF;

  UPDATE public.friend_requests
  SET status = 'accepted', responded_at = now()
  WHERE id = p_request_id;

  -- Create mutual friendship
  INSERT INTO public.user_friends (user_wallet, friend_wallet)
  VALUES (v_request.requester_wallet, v_request.requested_wallet)
  ON CONFLICT DO NOTHING;

  INSERT INTO public.user_friends (user_wallet, friend_wallet)
  VALUES (v_request.requested_wallet, v_request.requester_wallet)
  ON CONFLICT DO NOTHING;

  RETURN json_build_object('success', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.decline_friend_request(p_request_id uuid, p_wallet_address text)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_request record;
  v_is_authed boolean;
BEGIN
  IF p_wallet_address IS NULL OR p_wallet_address = '' THEN
    RETURN json_build_object('success', false, 'error', 'Wallet address required');
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.user_profiles
    WHERE wallet_address = p_wallet_address
      AND auth_user_id = auth.uid()
  ) INTO v_is_authed;

  IF NOT v_is_authed THEN
    RETURN json_build_object('success', false, 'error', 'Not authorized');
  END IF;

  SELECT id, requester_wallet, requested_wallet, status
    INTO v_request
  FROM public.friend_requests
  WHERE id = p_request_id;

  IF v_request.id IS NULL THEN
    RETURN json_build_object('success', false, 'error', 'Request not found');
  END IF;

  IF v_request.requested_wallet <> p_wallet_address THEN
    RETURN json_build_object('success', false, 'error', 'Not authorized');
  END IF;

  IF v_request.status <> 'pending' THEN
    RETURN json_build_object('success', false, 'error', 'Request already processed');
  END IF;

  UPDATE public.friend_requests
  SET status = 'declined', responded_at = now()
  WHERE id = p_request_id;

  RETURN json_build_object('success', true);
END;
$$;

-- Make remove_friend remove both directions (for symmetric friendships)
CREATE OR REPLACE FUNCTION public.remove_friend(p_user_wallet text, p_friend_wallet text)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_deleted int;
BEGIN
  IF p_user_wallet IS NULL OR p_user_wallet = '' THEN
    RETURN json_build_object('success', false, 'error', 'User wallet address required');
  END IF;

  IF p_friend_wallet IS NULL OR p_friend_wallet = '' THEN
    RETURN json_build_object('success', false, 'error', 'Friend wallet address required');
  END IF;

  DELETE FROM public.user_friends
  WHERE (user_wallet = p_user_wallet AND friend_wallet = p_friend_wallet)
     OR (user_wallet = p_friend_wallet AND friend_wallet = p_user_wallet);

  GET DIAGNOSTICS v_deleted = ROW_COUNT;

  IF v_deleted = 0 THEN
    RETURN json_build_object('success', false, 'error', 'Friendship not found');
  END IF;

  RETURN json_build_object('success', true);
END;
$$;

-- Realtime: ensure full row data on updates and add tables to publication
ALTER TABLE public.friend_requests REPLICA IDENTITY FULL;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.friend_requests;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.user_friends;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.friend_messages;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;