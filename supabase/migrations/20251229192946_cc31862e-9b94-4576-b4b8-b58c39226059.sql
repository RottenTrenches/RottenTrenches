-- Fix friend_messages INSERT policy so either side of a friendship can send messages,
-- while ensuring the sender is authenticated as that wallet.

DROP POLICY IF EXISTS "Users can send messages to friends" ON public.friend_messages;

CREATE POLICY "Users can send messages to friends"
ON public.friend_messages
FOR INSERT
WITH CHECK (
  -- sender_wallet must belong to the authenticated user
  EXISTS (
    SELECT 1
    FROM public.user_profiles up
    WHERE up.auth_user_id = auth.uid()
      AND up.wallet_address = friend_messages.sender_wallet
  )
  AND
  -- friendship can be recorded in either direction
  (
    EXISTS (
      SELECT 1
      FROM public.user_friends uf
      WHERE uf.user_wallet = friend_messages.sender_wallet
        AND uf.friend_wallet = friend_messages.receiver_wallet
    )
    OR
    EXISTS (
      SELECT 1
      FROM public.user_friends uf
      WHERE uf.user_wallet = friend_messages.receiver_wallet
        AND uf.friend_wallet = friend_messages.sender_wallet
    )
  )
);
