-- Drop the restrictive INSERT policy
DROP POLICY IF EXISTS "Authenticated users can upload kol images" ON storage.objects;

-- Create a more permissive policy that allows anyone to upload to kol-images bucket
CREATE POLICY "Anyone can upload kol images"
ON storage.objects
FOR INSERT
WITH CHECK (bucket_id = 'kol-images');