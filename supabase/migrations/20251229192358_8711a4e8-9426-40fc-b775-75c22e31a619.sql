-- Fix friend_messages INSERT policy to allow authenticated users to send messages to friends
DROP POLICY IF EXISTS "Users can send messages to friends" ON public.friend_messages;

CREATE POLICY "Users can send messages to friends"
ON public.friend_messages
FOR INSERT
WITH CHECK (
  -- Must be friends (check both directions since friendship is bidirectional)
  EXISTS (
    SELECT 1 FROM public.user_friends
    WHERE user_wallet = friend_messages.sender_wallet
      AND friend_wallet = friend_messages.receiver_wallet
  )
);