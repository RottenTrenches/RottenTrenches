-- Create comment_votes table
CREATE TABLE public.comment_votes (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  comment_id UUID NOT NULL REFERENCES public.kol_comments(id) ON DELETE CASCADE,
  wallet_address TEXT NOT NULL,
  vote_type TEXT NOT NULL CHECK (vote_type IN ('like', 'dislike')),
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  UNIQUE(comment_id, wallet_address)
);

-- Add indexes for performance
CREATE INDEX idx_comment_votes_comment_id ON public.comment_votes(comment_id);
CREATE INDEX idx_comment_votes_wallet ON public.comment_votes(wallet_address);

-- Enable RLS
ALTER TABLE public.comment_votes ENABLE ROW LEVEL SECURITY;

-- RLS policies
CREATE POLICY "Anyone can read comment votes"
ON public.comment_votes FOR SELECT
USING (true);

CREATE POLICY "Authenticated users can vote on comments"
ON public.comment_votes FOR INSERT
WITH CHECK (EXISTS (
  SELECT 1 FROM user_profiles
  WHERE user_profiles.wallet_address = comment_votes.wallet_address
  AND user_profiles.auth_user_id = auth.uid()
));

CREATE POLICY "Users can update their own votes"
ON public.comment_votes FOR UPDATE
USING (EXISTS (
  SELECT 1 FROM user_profiles
  WHERE user_profiles.wallet_address = comment_votes.wallet_address
  AND user_profiles.auth_user_id = auth.uid()
));

CREATE POLICY "Users can delete their own votes"
ON public.comment_votes FOR DELETE
USING (EXISTS (
  SELECT 1 FROM user_profiles
  WHERE user_profiles.wallet_address = comment_votes.wallet_address
  AND user_profiles.auth_user_id = auth.uid()
));