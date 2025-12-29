-- Create messages table for friend-to-friend messaging
CREATE TABLE public.friend_messages (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  sender_wallet TEXT NOT NULL,
  receiver_wallet TEXT NOT NULL,
  content TEXT NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.friend_messages ENABLE ROW LEVEL SECURITY;

-- Users can read messages they sent or received
CREATE POLICY "Users can read their own messages"
ON public.friend_messages
FOR SELECT
USING (
  EXISTS (
    SELECT 1 FROM user_profiles
    WHERE user_profiles.auth_user_id = auth.uid()
    AND (user_profiles.wallet_address = friend_messages.sender_wallet 
         OR user_profiles.wallet_address = friend_messages.receiver_wallet)
  )
);

-- Users can send messages to their friends
CREATE POLICY "Users can send messages to friends"
ON public.friend_messages
FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1 FROM user_profiles
    WHERE user_profiles.wallet_address = friend_messages.sender_wallet
    AND user_profiles.auth_user_id = auth.uid()
  )
  AND EXISTS (
    SELECT 1 FROM user_friends
    WHERE user_friends.user_wallet = friend_messages.sender_wallet
    AND user_friends.friend_wallet = friend_messages.receiver_wallet
  )
);

-- Users can update read status of messages they received
CREATE POLICY "Users can mark messages as read"
ON public.friend_messages
FOR UPDATE
USING (
  EXISTS (
    SELECT 1 FROM user_profiles
    WHERE user_profiles.wallet_address = friend_messages.receiver_wallet
    AND user_profiles.auth_user_id = auth.uid()
  )
);

-- Create index for faster queries
CREATE INDEX idx_friend_messages_sender ON public.friend_messages(sender_wallet);
CREATE INDEX idx_friend_messages_receiver ON public.friend_messages(receiver_wallet);
CREATE INDEX idx_friend_messages_created ON public.friend_messages(created_at DESC);

-- Enable realtime for messages
ALTER PUBLICATION supabase_realtime ADD TABLE public.friend_messages;