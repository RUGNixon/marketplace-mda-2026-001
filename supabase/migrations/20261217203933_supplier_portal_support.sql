-- Helper to get current supplier status
CREATE OR REPLACE FUNCTION private.current_supplier_status()
RETURNS public.supplier_status
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT sp.status
    FROM public.supplier_profiles sp
    WHERE sp.user_id = private.current_app_user_id()
    LIMIT 1;
$$;

REVOKE ALL ON FUNCTION private.current_supplier_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.current_supplier_status() TO authenticated;

-- 1. Register or fetch supplier profile for an authenticated user and promote role to 'supplier'
CREATE OR REPLACE FUNCTION public.register_supplier_profile(
    p_business_name VARCHAR(200),
    p_business_description TEXT DEFAULT NULL,
    p_business_phone VARCHAR(30) DEFAULT NULL,
    p_business_email VARCHAR(150) DEFAULT NULL,
    p_business_address TEXT DEFAULT NULL
)
RETURNS public.supplier_profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_user_role public.user_role;
    v_profile public.supplier_profiles;
BEGIN
    v_user_id := private.current_app_user_id();
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF NULLIF(TRIM(p_business_name), '') IS NULL THEN
        RAISE EXCEPTION 'Business name is required';
    END IF;

    SELECT role INTO v_user_role FROM public.users WHERE id = v_user_id;
    IF v_user_role = 'admin'::public.user_role THEN
        RAISE EXCEPTION 'Administrator accounts cannot register as suppliers';
    END IF;

    SELECT * INTO v_profile
    FROM public.supplier_profiles
    WHERE user_id = v_user_id;

    IF FOUND THEN
        UPDATE public.users
        SET role = 'supplier'::public.user_role
        WHERE id = v_user_id AND role = 'customer'::public.user_role;
        RETURN v_profile;
    END IF;

    UPDATE public.users
    SET role = 'supplier'::public.user_role
    WHERE id = v_user_id;

    INSERT INTO public.supplier_profiles (
        user_id,
        business_name,
        business_description,
        business_phone,
        business_email,
        business_address,
        status
    )
    VALUES (
        v_user_id,
        TRIM(p_business_name),
        NULLIF(TRIM(p_business_description), ''),
        NULLIF(TRIM(p_business_phone), ''),
        NULLIF(TRIM(p_business_email), ''),
        NULLIF(TRIM(p_business_address), ''),
        'pending'::public.supplier_status
    )
    RETURNING * INTO v_profile;

    INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
    SELECT
        u.id,
        'supplier_application',
        'New Supplier Application',
        TRIM(p_business_name) || ' applied to become a supplier.',
        'supplier_profile',
        v_profile.id
    FROM public.users u
    WHERE u.role = 'admin'::public.user_role AND u.is_active = TRUE;

    RETURN v_profile;
END;
$$;

REVOKE ALL ON FUNCTION public.register_supplier_profile(VARCHAR, TEXT, VARCHAR, VARCHAR, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_supplier_profile(VARCHAR, TEXT, VARCHAR, VARCHAR, TEXT) TO authenticated;

-- 2. Isolated supplier sub-orders feed (hides parent order total_amount and other suppliers' sub-orders)
CREATE OR REPLACE FUNCTION public.get_supplier_sub_orders()
RETURNS TABLE (
    id UUID,
    order_id UUID,
    sub_order_number VARCHAR(40),
    subtotal NUMERIC(12, 2),
    status public.order_status,
    tracking_number VARCHAR(100),
    cancellation_reason TEXT,
    confirmed_at TIMESTAMPTZ,
    shipped_at TIMESTAMPTZ,
    delivered_at TIMESTAMPTZ,
    cancelled_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
    order_number VARCHAR(32),
    currency VARCHAR(3),
    delivery_address TEXT,
    delivery_phone VARCHAR(30),
    payment_status public.payment_status,
    payment_provider public.payment_provider,
    notes TEXT,
    customer_name VARCHAR(150),
    items JSONB
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        so.id,
        so.order_id,
        so.sub_order_number,
        so.subtotal,
        so.status,
        so.tracking_number,
        so.cancellation_reason,
        so.confirmed_at,
        so.shipped_at,
        so.delivered_at,
        so.cancelled_at,
        so.created_at,
        so.updated_at,
        o.order_number,
        o.currency,
        o.delivery_address,
        o.delivery_phone,
        o.payment_status,
        o.payment_provider,
        o.notes,
        u.full_name AS customer_name,
        COALESCE(
            (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'id', oi.id,
                        'product_id', oi.product_id,
                        'product_name_snapshot', oi.product_name_snapshot,
                        'product_image_snapshot', oi.product_image_snapshot,
                        'unit_price', oi.unit_price,
                        'quantity', oi.quantity,
                        'line_total', oi.line_total
                    )
                    ORDER BY oi.id
                )
                FROM public.order_items oi
                WHERE oi.sub_order_id = so.id
            ),
            '[]'::jsonb
        ) AS items
    FROM public.sub_orders so
    JOIN public.orders o ON o.id = so.order_id
    JOIN public.users u ON u.id = o.customer_id
    WHERE (SELECT private.current_supplier_id()) IS NOT NULL
      AND so.supplier_id = (SELECT private.current_supplier_id())
    ORDER BY so.created_at DESC;
$$;

REVOKE ALL ON FUNCTION public.get_supplier_sub_orders() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_supplier_sub_orders() TO authenticated;

-- 3. Notify customer when a supplier updates their sub-order status
CREATE OR REPLACE FUNCTION private.notify_customer_on_sub_order_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_customer_id UUID;
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status THEN
        SELECT o.customer_id INTO v_customer_id
        FROM public.orders o
        WHERE o.id = NEW.order_id;

        IF v_customer_id IS NOT NULL THEN
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                v_customer_id,
                'order_status',
                'Order Status Updated',
                'Items in ' || NEW.sub_order_number || ' are now ' || NEW.status::text || '.',
                'sub_order',
                NEW.id
            );
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_customer_on_sub_order_update() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_sub_orders_notify_customer
    AFTER UPDATE OF status ON public.sub_orders
    FOR EACH ROW EXECUTE FUNCTION private.notify_customer_on_sub_order_update();

-- 4. Eliminate multiple permissive SELECT policies & block suspended suppliers from adding/updating products
DROP POLICY IF EXISTS supplier_profiles_public_read ON public.supplier_profiles;
DROP POLICY IF EXISTS supplier_profiles_own_or_admin_read ON public.supplier_profiles;

CREATE POLICY supplier_profiles_anon_read ON public.supplier_profiles
    FOR SELECT TO anon
    USING (status = 'approved');

CREATE POLICY supplier_profiles_authenticated_read ON public.supplier_profiles
    FOR SELECT TO authenticated
    USING (
        status = 'approved'
        OR user_id = (SELECT private.current_app_user_id())
        OR (SELECT private.is_admin())
    );

DROP POLICY IF EXISTS products_public_read ON public.products;
DROP POLICY IF EXISTS products_supplier_or_admin_read ON public.products;
DROP POLICY IF EXISTS products_supplier_or_admin_insert ON public.products;
DROP POLICY IF EXISTS products_supplier_or_admin_update ON public.products;

CREATE POLICY products_anon_read ON public.products
    FOR SELECT TO anon
    USING (
        status = 'approved'
        AND is_active = TRUE
        AND EXISTS (
            SELECT 1 FROM public.supplier_profiles sp
            WHERE sp.id = supplier_id AND sp.status = 'approved'
        )
    );

CREATE POLICY products_authenticated_read ON public.products
    FOR SELECT TO authenticated
    USING (
        (
            status = 'approved'
            AND is_active = TRUE
            AND EXISTS (
                SELECT 1 FROM public.supplier_profiles sp
                WHERE sp.id = supplier_id AND sp.status = 'approved'
            )
        )
        OR supplier_id = (SELECT private.current_supplier_id())
        OR (SELECT private.is_admin())
    );

CREATE POLICY products_supplier_or_admin_insert ON public.products
    FOR INSERT TO authenticated
    WITH CHECK (
        (
            supplier_id = (SELECT private.current_supplier_id())
            AND (SELECT private.current_supplier_status()) IN ('pending', 'approved')
        )
        OR (SELECT private.is_admin())
    );

CREATE POLICY products_supplier_or_admin_update ON public.products
    FOR UPDATE TO authenticated
    USING (
        (
            supplier_id = (SELECT private.current_supplier_id())
            AND (SELECT private.current_supplier_status()) IN ('pending', 'approved')
        )
        OR (SELECT private.is_admin())
    )
    WITH CHECK (
        (
            supplier_id = (SELECT private.current_supplier_id())
            AND (SELECT private.current_supplier_status()) IN ('pending', 'approved')
        )
        OR (SELECT private.is_admin())
    );

DROP POLICY IF EXISTS product_images_public_read ON public.product_images;
DROP POLICY IF EXISTS product_images_supplier_or_admin_write ON public.product_images;

CREATE POLICY product_images_anon_read ON public.product_images
    FOR SELECT TO anon
    USING (
        EXISTS (
            SELECT 1 FROM public.products p
            WHERE p.id = product_id AND p.status = 'approved' AND p.is_active = TRUE
        )
    );

CREATE POLICY product_images_authenticated_read ON public.product_images
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.products p
            WHERE p.id = product_id
              AND (
                  (p.status = 'approved' AND p.is_active = TRUE)
                  OR p.supplier_id = (SELECT private.current_supplier_id())
                  OR (SELECT private.is_admin())
              )
        )
    );

CREATE POLICY product_images_supplier_or_admin_insert ON public.product_images
    FOR INSERT TO authenticated
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.products p
            WHERE p.id = product_id
              AND (p.supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()))
        )
    );

CREATE POLICY product_images_supplier_or_admin_update ON public.product_images
    FOR UPDATE TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.products p
            WHERE p.id = product_id
              AND (p.supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()))
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.products p
            WHERE p.id = product_id
              AND (p.supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()))
        )
    );

CREATE POLICY product_images_supplier_or_admin_delete ON public.product_images
    FOR DELETE TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.products p
            WHERE p.id = product_id
              AND (p.supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()))
        )
    );

