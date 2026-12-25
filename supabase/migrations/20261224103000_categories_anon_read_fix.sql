-- Split categories_public_read so unauthenticated (anon) callers never evaluate
-- private.is_admin() (whose EXECUTE privilege is revoked from anon).
-- Allows Home, Browse, Search, Product Detail, and Supplier Storefront pages
-- to load categories and products with no JWT.

DROP POLICY IF EXISTS categories_public_read ON public.categories;
DROP POLICY IF EXISTS categories_anon_read ON public.categories;
DROP POLICY IF EXISTS categories_authenticated_read ON public.categories;

CREATE POLICY categories_anon_read ON public.categories
  FOR SELECT TO anon
  USING (is_active = TRUE);

CREATE POLICY categories_authenticated_read ON public.categories
  FOR SELECT TO authenticated
  USING (is_active = TRUE OR (SELECT private.is_admin()));

