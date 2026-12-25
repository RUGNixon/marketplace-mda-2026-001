-- Grant column-level SELECT and UPDATE on the newly added avatar_url column
-- (public.users uses column-level grants for authenticated so password_hash stays hidden).

GRANT SELECT (avatar_url) ON public.users TO authenticated;
GRANT UPDATE (avatar_url) ON public.users TO authenticated;

