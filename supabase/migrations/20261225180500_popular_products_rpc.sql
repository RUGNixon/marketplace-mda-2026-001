-- Public, privacy-safe RPC returning the most ordered approved products
-- without exposing any customer order rows to unauthenticated callers.

CREATE OR REPLACE FUNCTION public.get_popular_products(p_limit INTEGER DEFAULT 10)
RETURNS TABLE (
  product_id UUID,
  total_ordered BIGINT
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT
    oi.product_id,
    SUM(oi.quantity)::BIGINT AS total_ordered
  FROM public.order_items oi
  JOIN public.sub_orders so ON so.id = oi.sub_order_id
  JOIN public.products p ON p.id = oi.product_id
  JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
  WHERE oi.product_id IS NOT NULL
    AND so.status <> 'cancelled'
    AND p.status = 'approved'
    AND p.is_active = TRUE
    AND sp.status = 'approved'
  GROUP BY oi.product_id
  ORDER BY total_ordered DESC, MAX(so.created_at) DESC
  LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 10), 50));
$$;

REVOKE ALL ON FUNCTION public.get_popular_products(INTEGER) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_popular_products(INTEGER) TO anon, authenticated;

