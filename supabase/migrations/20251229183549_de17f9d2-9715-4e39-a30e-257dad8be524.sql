-- Create app_settings table for storing configuration like token CA
CREATE TABLE public.app_settings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  key text NOT NULL UNIQUE,
  value text NOT NULL,
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_by text
);

-- Enable RLS
ALTER TABLE public.app_settings ENABLE ROW LEVEL SECURITY;

-- Anyone can read settings
CREATE POLICY "Anyone can read app settings"
ON public.app_settings
FOR SELECT
USING (true);

-- Only admins can insert settings
CREATE POLICY "Only admins can insert app settings"
ON public.app_settings
FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE wallet_address = ((current_setting('request.jwt.claims'::text, true))::json ->> 'wallet_address'::text)
      AND role = 'admin'
  )
);

-- Only admins can update settings
CREATE POLICY "Only admins can update app settings"
ON public.app_settings
FOR UPDATE
USING (
  EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE wallet_address = ((current_setting('request.jwt.claims'::text, true))::json ->> 'wallet_address'::text)
      AND role = 'admin'
  )
);

-- Add cancelled and refund_pending status handling for bounties
-- Update bounty status to include cancelled and refund_pending states
-- No schema change needed, just using different status values

-- Create function to update app_settings timestamp
CREATE OR REPLACE FUNCTION public.update_app_settings_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- Create trigger for automatic timestamp updates
CREATE TRIGGER update_app_settings_updated_at
BEFORE UPDATE ON public.app_settings
FOR EACH ROW
EXECUTE FUNCTION public.update_app_settings_updated_at();