-- Enable realtime for friend_messages table
ALTER TABLE public.friend_messages REPLICA IDENTITY FULL;

-- Enable realtime for friend_requests table  
ALTER TABLE public.friend_requests REPLICA IDENTITY FULL;