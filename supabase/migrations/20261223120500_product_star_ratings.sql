-- ============================================================================
-- Product Star Rating System (1-to-5 Verified Purchase Ratings & Frequency Summary)
-- Formula (Method A - Frequency Arithmetic Mean):
--   rating_avg = (5*n5 + 4*n4 + 3*n3 + 2*n2 + 1*n1) / (n5 + n4 + n3 + n2 + n1)
-- ============================================================================

-- 1. Denormalized frequency & summary columns on public.products for O(1) reads
ALTER TABLE public.products
    ADD COLUMN IF NOT EXISTS rating_avg NUMERIC(3, 2) NOT NULL DEFAULT 0.00 CHECK (rating_avg >= 0 AND rating_avg <= 5),
    ADD COLUMN IF NOT EXISTS rating_count INTEGER NOT NULL DEFAULT 0 CHECK (rating_count >= 0),
    ADD COLUMN IF NOT EXISTS rating_1_count INTEGER NOT NULL DEFAULT 0 CHECK (rating_1_count >= 0),
    ADD COLUMN IF NOT EXISTS rating_2_count INTEGER NOT NULL DEFAULT 0 CHECK (rating_2_count >= 0),
    ADD COLUMN IF NOT EXISTS rating_3_count INTEGER NOT NULL DEFAULT 0 CHECK (rating_3_count >= 0),
    ADD COLUMN IF NOT EXISTS rating_4_count INTEGER NOT NULL DEFAULT 0 CHECK (rating_4_count >= 0),
    ADD COLUMN IF NOT EXISTS rating_5_count INTEGER NOT NULL DEFAULT 0 CHECK (rating_5_count >= 0);

CREATE INDEX IF NOT EXISTS idx_products_rating_avg
    ON public.products (rating_avg DESC, rating_count DESC)
    WHERE status = 'approved'::public.product_status AND is_active = TRUE;

-- 2. Individual 1-to-5 votes table (1 vote per customer per product)
CREATE TABLE IF NOT EXISTS public.product_ratings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
    customer_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    reviewer_name VARCHAR(150) NOT NULL DEFAULT 'Verified Buyer',
    rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_text TEXT CHECK (review_text IS NULL OR char_length(review_text) <= 1000),
    is_verified_purchase BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (product_id, customer_id)
);

CREATE INDEX IF NOT EXISTS idx_product_ratings_product_created
    ON public.product_ratings (product_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_product_ratings_customer
    ON public.product_ratings (customer_id);

-- 3. Private helper checking Verified Purchase (paid or delivered non-cancelled order)
CREATE OR REPLACE FUNCTION private.has_verified_product_purchase(
    p_customer_id UUID,
    p_product_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.order_items oi
        JOIN public.sub_orders so ON so.id = oi.sub_order_id
        JOIN public.orders o ON o.id = so.order_id
        WHERE o.customer_id = p_customer_id
          AND oi.product_id = p_product_id
          AND so.status <> 'cancelled'::public.order_status
          AND (
              o.payment_status = 'successful'::public.payment_status
              OR so.status = 'delivered'::public.order_status
          )
    );
$$;

REVOKE ALL ON FUNCTION private.has_verified_product_purchase(UUID, UUID) FROM PUBLIC, anon, authenticated;

-- 4. Guard rating summary columns on public.products from direct client/supplier tampering
CREATE OR REPLACE FUNCTION private.guard_product_moderation_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
BEGIN
    -- Protect computed rating summary columns unless updated by the rating summary trigger
    IF current_setting('app.trusted_rpc', true) IS DISTINCT FROM 'recompute_product_rating_summary' THEN
        IF TG_OP = 'INSERT' THEN
            NEW.rating_avg := 0.00;
            NEW.rating_count := 0;
            NEW.rating_1_count := 0;
            NEW.rating_2_count := 0;
            NEW.rating_3_count := 0;
            NEW.rating_4_count := 0;
            NEW.rating_5_count := 0;
        ELSIF NEW.rating_avg IS DISTINCT FROM OLD.rating_avg
           OR NEW.rating_count IS DISTINCT FROM OLD.rating_count
           OR NEW.rating_1_count IS DISTINCT FROM OLD.rating_1_count
           OR NEW.rating_2_count IS DISTINCT FROM OLD.rating_2_count
           OR NEW.rating_3_count IS DISTINCT FROM OLD.rating_3_count
           OR NEW.rating_4_count IS DISTINCT FROM OLD.rating_4_count
           OR NEW.rating_5_count IS DISTINCT FROM OLD.rating_5_count THEN
            RAISE EXCEPTION 'Product rating summary columns are computed automatically and cannot be modified directly';
        END IF;
    END IF;

    IF private.is_privileged_db_session() OR private.is_admin() THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'pending'::public.product_status
           OR NEW.reviewed_by IS NOT NULL
           OR NEW.reviewed_at IS NOT NULL
           OR NEW.rejection_reason IS NOT NULL THEN
            RAISE EXCEPTION 'New products must be submitted with pending moderation status';
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF NOT (OLD.status = 'rejected'::public.product_status AND NEW.status = 'pending'::public.product_status)
           AND NOT (NEW.status = 'archived'::public.product_status) THEN
            RAISE EXCEPTION 'Only administrators may approve or reject products';
        END IF;
    END IF;

    IF NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by
       OR NEW.reviewed_at IS DISTINCT FROM OLD.reviewed_at
       OR NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason
       OR NEW.supplier_id IS DISTINCT FROM OLD.supplier_id THEN
        RAISE EXCEPTION 'Only administrators may modify product review metadata';
    END IF;

    RETURN NEW;
END;
$$;

-- 5. BEFORE INSERT OR UPDATE trigger on product_ratings: enforce Verified Purchase & snapshot reviewer_name
CREATE OR REPLACE FUNCTION private.validate_and_enrich_product_rating()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
DECLARE
    v_full_name VARCHAR(150);
    v_is_own_product BOOLEAN;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.product_id IS DISTINCT FROM OLD.product_id
           OR NEW.customer_id IS DISTINCT FROM OLD.customer_id THEN
            RAISE EXCEPTION 'Cannot reassign product_id or customer_id of an existing rating';
        END IF;
        NEW.created_at := OLD.created_at;
        NEW.updated_at := NOW();
    ELSE
        NEW.created_at := COALESCE(NEW.created_at, NOW());
        NEW.updated_at := NOW();
    END IF;

    IF NEW.rating < 1 OR NEW.rating > 5 THEN
        RAISE EXCEPTION 'Rating must be an integer between 1 and 5';
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.products p
        JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
        WHERE p.id = NEW.product_id
          AND sp.user_id = NEW.customer_id
    ) INTO v_is_own_product;

    IF v_is_own_product THEN
        RAISE EXCEPTION 'Suppliers cannot rate their own products';
    END IF;

    IF NOT private.has_verified_product_purchase(NEW.customer_id, NEW.product_id) THEN
        RAISE EXCEPTION 'Verified Purchase required: you can only rate products you have purchased and paid for (or received)';
    END IF;

    SELECT full_name INTO v_full_name
    FROM public.users
    WHERE id = NEW.customer_id;

    NEW.reviewer_name := LEFT(COALESCE(NULLIF(TRIM(v_full_name), ''), 'Verified Buyer'), 150);
    NEW.review_text := NULLIF(TRIM(COALESCE(NEW.review_text, '')), '');
    NEW.is_verified_purchase := TRUE;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.validate_and_enrich_product_rating() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_product_ratings_validate ON public.product_ratings;
CREATE TRIGGER trg_product_ratings_validate
BEFORE INSERT OR UPDATE ON public.product_ratings
FOR EACH ROW EXECUTE FUNCTION private.validate_and_enrich_product_rating();

-- 6. AFTER INSERT OR UPDATE OR DELETE trigger: recompute (5*n5 + 4*n4 + 3*n3 + 2*n2 + 1*n1) / total
CREATE OR REPLACE FUNCTION private.recompute_product_rating_summary()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
DECLARE
    v_product_id UUID := COALESCE(NEW.product_id, OLD.product_id);
    v_n1 INTEGER := 0;
    v_n2 INTEGER := 0;
    v_n3 INTEGER := 0;
    v_n4 INTEGER := 0;
    v_n5 INTEGER := 0;
    v_total INTEGER := 0;
    v_avg NUMERIC(3, 2) := 0.00;
BEGIN
    SELECT
        COUNT(*) FILTER (WHERE rating = 1)::INTEGER,
        COUNT(*) FILTER (WHERE rating = 2)::INTEGER,
        COUNT(*) FILTER (WHERE rating = 3)::INTEGER,
        COUNT(*) FILTER (WHERE rating = 4)::INTEGER,
        COUNT(*) FILTER (WHERE rating = 5)::INTEGER
    INTO v_n1, v_n2, v_n3, v_n4, v_n5
    FROM public.product_ratings
    WHERE product_id = v_product_id;

    v_total := v_n1 + v_n2 + v_n3 + v_n4 + v_n5;

    IF v_total > 0 THEN
        v_avg := ROUND(
            ((5 * v_n5 + 4 * v_n4 + 3 * v_n3 + 2 * v_n2 + 1 * v_n1)::NUMERIC / v_total),
            2
        );
    ELSE
        v_avg := 0.00;
    END IF;

    PERFORM set_config('app.trusted_rpc', 'recompute_product_rating_summary', true);

    UPDATE public.products
    SET rating_avg = v_avg,
        rating_count = v_total,
        rating_1_count = v_n1,
        rating_2_count = v_n2,
        rating_3_count = v_n3,
        rating_4_count = v_n4,
        rating_5_count = v_n5
    WHERE id = v_product_id;

    PERFORM set_config('app.trusted_rpc', '', true);

    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION private.recompute_product_rating_summary() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_product_ratings_recompute_summary ON public.product_ratings;
CREATE TRIGGER trg_product_ratings_recompute_summary
AFTER INSERT OR UPDATE OR DELETE ON public.product_ratings
FOR EACH ROW EXECUTE FUNCTION private.recompute_product_rating_summary();

-- 7. Row Level Security on public.product_ratings (visible to customers, product's supplier, and admins)
ALTER TABLE public.product_ratings ENABLE ROW LEVEL SECURITY;

GRANT SELECT ON TABLE public.product_ratings TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.product_ratings TO authenticated;

DROP POLICY IF EXISTS product_ratings_anon_read ON public.product_ratings;
CREATE POLICY product_ratings_anon_read ON public.product_ratings
FOR SELECT TO anon
USING (
    EXISTS (
        SELECT 1
        FROM public.products p
        JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
        WHERE p.id = product_ratings.product_id
          AND p.status = 'approved'::public.product_status
          AND p.is_active = TRUE
          AND sp.status = 'approved'::public.supplier_status
    )
);

DROP POLICY IF EXISTS product_ratings_authenticated_read ON public.product_ratings;
CREATE POLICY product_ratings_authenticated_read ON public.product_ratings
FOR SELECT TO authenticated
USING (
    customer_id = (SELECT private.current_app_user_id())
    OR (SELECT private.is_admin())
    OR EXISTS (
        SELECT 1
        FROM public.products p
        LEFT JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
        WHERE p.id = product_ratings.product_id
          AND (
              p.supplier_id = (SELECT private.current_supplier_id())
              OR (
                  p.status = 'approved'::public.product_status
                  AND p.is_active = TRUE
                  AND sp.status = 'approved'::public.supplier_status
              )
          )
    )
);

DROP POLICY IF EXISTS product_ratings_customer_insert ON public.product_ratings;
CREATE POLICY product_ratings_customer_insert ON public.product_ratings
FOR INSERT TO authenticated
WITH CHECK (
    customer_id = (SELECT private.current_app_user_id())
);

DROP POLICY IF EXISTS product_ratings_customer_update ON public.product_ratings;
CREATE POLICY product_ratings_customer_update ON public.product_ratings
FOR UPDATE TO authenticated
USING (
    customer_id = (SELECT private.current_app_user_id())
)
WITH CHECK (
    customer_id = (SELECT private.current_app_user_id())
);

DROP POLICY IF EXISTS product_ratings_customer_or_admin_delete ON public.product_ratings;
CREATE POLICY product_ratings_customer_or_admin_delete ON public.product_ratings
FOR DELETE TO authenticated
USING (
    customer_id = (SELECT private.current_app_user_id())
    OR (SELECT private.is_admin())
);

-- 8. SECURITY INVOKER RPCs for checking Verified Purchase eligibility & upserting a customer's 1..5 vote
CREATE OR REPLACE FUNCTION public.get_my_product_rating_eligibility(p_product_id UUID)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $$
DECLARE
    v_user_id UUID;
    v_is_own_product BOOLEAN := FALSE;
    v_has_purchased BOOLEAN := FALSE;
    v_existing RECORD;
BEGIN
    v_user_id := private.current_app_user_id();
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object(
            'authenticated', FALSE,
            'can_rate', FALSE,
            'has_verified_purchase', FALSE,
            'is_own_product', FALSE,
            'my_rating', NULL
        );
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.products p
        WHERE p.id = p_product_id
          AND p.supplier_id = private.current_supplier_id()
    ) INTO v_is_own_product;

    SELECT EXISTS (
        SELECT 1
        FROM public.order_items oi
        JOIN public.sub_orders so ON so.id = oi.sub_order_id
        JOIN public.orders o ON o.id = so.order_id
        WHERE o.customer_id = v_user_id
          AND oi.product_id = p_product_id
          AND so.status <> 'cancelled'::public.order_status
          AND (
              o.payment_status = 'successful'::public.payment_status
              OR so.status = 'delivered'::public.order_status
          )
    ) INTO v_has_purchased;

    SELECT id, rating, review_text, created_at, updated_at
    INTO v_existing
    FROM public.product_ratings
    WHERE product_id = p_product_id AND customer_id = v_user_id
    LIMIT 1;

    RETURN jsonb_build_object(
        'authenticated', TRUE,
        'can_rate', (v_has_purchased AND NOT v_is_own_product),
        'has_verified_purchase', v_has_purchased,
        'is_own_product', v_is_own_product,
        'my_rating', CASE
            WHEN v_existing.id IS NOT NULL THEN jsonb_build_object(
                'id', v_existing.id,
                'rating', v_existing.rating,
                'review_text', v_existing.review_text,
                'created_at', v_existing.created_at,
                'updated_at', v_existing.updated_at
            )
            ELSE NULL
        END
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_my_product_rating_eligibility(UUID) TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.upsert_product_rating(
    p_product_id UUID,
    p_rating INTEGER,
    p_review_text TEXT DEFAULT NULL
)
RETURNS public.product_ratings
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO ''
AS $$
DECLARE
    v_user_id UUID;
    v_saved public.product_ratings;
BEGIN
    v_user_id := private.current_app_user_id();
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required to submit a rating';
    END IF;

    IF p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5 stars';
    END IF;

    INSERT INTO public.product_ratings (product_id, customer_id, rating, review_text)
    VALUES (p_product_id, v_user_id, p_rating::SMALLINT, p_review_text)
    ON CONFLICT (product_id, customer_id)
    DO UPDATE SET
        rating = EXCLUDED.rating,
        review_text = EXCLUDED.review_text,
        updated_at = NOW()
    RETURNING * INTO v_saved;

    RETURN v_saved;
END;
$$;

GRANT EXECUTE ON FUNCTION public.upsert_product_rating(UUID, INTEGER, TEXT) TO authenticated;

