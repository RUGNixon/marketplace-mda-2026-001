-- ============================================================================
-- Security Audit Hardening Migration
-- Fixes:
--   1.1 SECURITY DEFINER + current_user bypass across guard triggers & checkout RPC
--   1.2 Missing INSERT moderation checks on supplier_profiles and products
--   1.3 Storage bucket file size limits, MIME allowlist & active supplier checks
--   1.4 Suspended supplier delete/sub-order policies & sub-order state transitions
-- ============================================================================

-- 1. Reliable helper to detect true backend/service_role sessions even inside SECURITY DEFINER functions
CREATE OR REPLACE FUNCTION private.is_privileged_db_session()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SET search_path TO ''
AS $$
  SELECT COALESCE((SELECT auth.role()), '') = 'service_role'
      OR COALESCE(current_setting('role', true), '') = 'service_role'
      OR (
        COALESCE((SELECT auth.role()), '') NOT IN ('authenticated', 'anon')
        AND COALESCE(current_setting('role', true), 'none') NOT IN ('authenticated', 'anon')
        AND session_user IN ('postgres', 'supabase_admin')
      );
$$;

REVOKE ALL ON FUNCTION private.is_privileged_db_session() FROM PUBLIC, anon, authenticated;

-- 2. Fix users privileged column guard (blocks self-escalation to admin)
CREATE OR REPLACE FUNCTION private.guard_user_privileged_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
BEGIN
    IF private.is_privileged_db_session() OR private.is_admin() THEN
        RETURN NEW;
    END IF;

    -- Allow strictly customer -> supplier promotion ONLY when invoked through register_supplier_profile RPC
    IF current_setting('app.trusted_rpc', true) = 'register_supplier_profile'
       AND OLD.role = 'customer'::public.user_role
       AND NEW.role = 'supplier'::public.user_role
       AND NEW.is_active IS NOT DISTINCT FROM OLD.is_active
       AND NEW.auth_user_id IS NOT DISTINCT FROM OLD.auth_user_id THEN
        RETURN NEW;
    END IF;

    IF NEW.role IS DISTINCT FROM OLD.role
       OR NEW.is_active IS DISTINCT FROM OLD.is_active
       OR NEW.auth_user_id IS DISTINCT FROM OLD.auth_user_id THEN
        RAISE EXCEPTION 'Only administrators may modify role, is_active, or auth_user_id';
    END IF;

    RETURN NEW;
END;
$$;

-- Update register_supplier_profile to signal the scoped customer -> supplier promotion
CREATE OR REPLACE FUNCTION public.register_supplier_profile(
    p_business_name character varying,
    p_business_description text DEFAULT NULL::text,
    p_business_phone character varying DEFAULT NULL::character varying,
    p_business_email character varying DEFAULT NULL::character varying,
    p_business_address text DEFAULT NULL::text
)
RETURNS public.supplier_profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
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
        PERFORM set_config('app.trusted_rpc', 'register_supplier_profile', true);
        UPDATE public.users
        SET role = 'supplier'::public.user_role
        WHERE id = v_user_id AND role = 'customer'::public.user_role;
        PERFORM set_config('app.trusted_rpc', '', true);
        RETURN v_profile;
    END IF;

    PERFORM set_config('app.trusted_rpc', 'register_supplier_profile', true);
    UPDATE public.users
    SET role = 'supplier'::public.user_role
    WHERE id = v_user_id AND role = 'customer'::public.user_role;
    PERFORM set_config('app.trusted_rpc', '', true);

    INSERT INTO public.supplier_profiles (
        user_id, business_name, business_description,
        business_phone, business_email, business_address, status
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

    RETURN v_profile;
END;
$$;

-- 3. Fix supplier_profiles moderation guard (INSERT + UPDATE)
CREATE OR REPLACE FUNCTION private.guard_supplier_moderation_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
BEGIN
    IF private.is_privileged_db_session() OR private.is_admin() THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'pending'::public.supplier_status
           OR NEW.reviewed_by IS NOT NULL
           OR NEW.reviewed_at IS NOT NULL
           OR NEW.rejection_reason IS NOT NULL
           OR NEW.suspension_reason IS NOT NULL THEN
            RAISE EXCEPTION 'New supplier profiles must start in pending status';
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status
       OR NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by
       OR NEW.reviewed_at IS DISTINCT FROM OLD.reviewed_at
       OR NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason
       OR NEW.suspension_reason IS DISTINCT FROM OLD.suspension_reason
       OR NEW.user_id IS DISTINCT FROM OLD.user_id THEN
        RAISE EXCEPTION 'Only administrators may modify supplier moderation status';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_supplier_profiles_guard_moderation ON public.supplier_profiles;
CREATE TRIGGER trg_supplier_profiles_guard_moderation
BEFORE INSERT OR UPDATE ON public.supplier_profiles
FOR EACH ROW EXECUTE FUNCTION private.guard_supplier_moderation_columns();

-- 4. Fix products moderation guard (INSERT + UPDATE)
CREATE OR REPLACE FUNCTION private.guard_product_moderation_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
BEGIN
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

DROP TRIGGER IF EXISTS trg_products_guard_moderation ON public.products;
CREATE TRIGGER trg_products_guard_moderation
BEFORE INSERT OR UPDATE ON public.products
FOR EACH ROW EXECUTE FUNCTION private.guard_product_moderation_columns();

-- 5. Fix sub_orders lifecycle guard & prevent stock-inflation / invalid transitions
CREATE OR REPLACE FUNCTION private.handle_sub_order_lifecycle()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
BEGIN
    IF NOT (private.is_privileged_db_session() OR private.is_admin()) THEN
        IF NEW.order_id IS DISTINCT FROM OLD.order_id
           OR NEW.supplier_id IS DISTINCT FROM OLD.supplier_id
           OR NEW.sub_order_number IS DISTINCT FROM OLD.sub_order_number
           OR NEW.subtotal IS DISTINCT FROM OLD.subtotal
           OR NEW.confirmed_at IS DISTINCT FROM OLD.confirmed_at
           OR NEW.shipped_at IS DISTINCT FROM OLD.shipped_at
           OR NEW.delivered_at IS DISTINCT FROM OLD.delivered_at
           OR NEW.cancelled_at IS DISTINCT FROM OLD.cancelled_at THEN
            RAISE EXCEPTION 'Immutable sub-order fields cannot be modified';
        END IF;

        IF NEW.status IS DISTINCT FROM OLD.status THEN
            IF OLD.status IN ('delivered'::public.order_status, 'cancelled'::public.order_status) THEN
                RAISE EXCEPTION 'Cannot change status of a completed or cancelled sub-order';
            END IF;
            IF (OLD.status = 'shipped'::public.order_status AND NEW.status <> 'delivered'::public.order_status)
               OR (OLD.status = 'processing'::public.order_status AND NEW.status IN ('pending'::public.order_status, 'confirmed'::public.order_status))
               OR (OLD.status = 'confirmed'::public.order_status AND NEW.status = 'pending'::public.order_status) THEN
                RAISE EXCEPTION 'Invalid sub-order status transition from % to %', OLD.status, NEW.status;
            END IF;
        END IF;
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF NEW.status = 'confirmed'::public.order_status AND NEW.confirmed_at IS NULL THEN
            NEW.confirmed_at = NOW();
        ELSIF NEW.status = 'shipped'::public.order_status AND NEW.shipped_at IS NULL THEN
            NEW.shipped_at = NOW();
        ELSIF NEW.status = 'delivered'::public.order_status AND NEW.delivered_at IS NULL THEN
            NEW.delivered_at = NOW();
        ELSIF NEW.status = 'cancelled'::public.order_status AND OLD.status <> 'cancelled'::public.order_status THEN
            NEW.cancelled_at = COALESCE(NEW.cancelled_at, NOW());
            UPDATE public.products p
            SET stock_quantity = p.stock_quantity + oi.quantity
            FROM public.order_items oi
            WHERE oi.sub_order_id = NEW.id AND oi.product_id = p.id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- 6. Fix checkout_from_cart caller authorization (blocks cross-customer IDOR)
CREATE OR REPLACE FUNCTION public.checkout_from_cart(
    p_customer_id uuid,
    p_delivery_address text,
    p_delivery_phone character varying,
    p_payment_provider public.payment_provider DEFAULT 'mock'::public.payment_provider,
    p_notes text DEFAULT NULL::text,
    p_shipping_address_id uuid DEFAULT NULL::uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
DECLARE
    v_caller_id UUID; v_cart_id UUID; v_order_id UUID; v_order_number VARCHAR(32);
    v_total_amount NUMERIC(12, 2) := 0; v_item_count INTEGER := 0; v_currency VARCHAR(3) := 'RWF';
    v_item RECORD; v_supplier RECORD; v_sub_order_id UUID; v_sub_idx INTEGER := 0; v_internal_ref VARCHAR(100);
BEGIN
    IF NOT private.is_privileged_db_session() THEN
        v_caller_id := private.current_app_user_id();
        IF v_caller_id IS NULL OR v_caller_id <> p_customer_id THEN
            RAISE EXCEPTION 'Unauthorized checkout attempt';
        END IF;
    END IF;

    IF NULLIF(TRIM(p_delivery_address), '') IS NULL OR NULLIF(TRIM(p_delivery_phone), '') IS NULL THEN
        RAISE EXCEPTION 'Delivery address and phone are required';
    END IF;

    IF p_shipping_address_id IS NOT NULL THEN
        PERFORM 1 FROM public.customer_addresses
        WHERE id = p_shipping_address_id AND customer_id = p_customer_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Invalid shipping address for customer';
        END IF;
    END IF;

    SELECT id INTO v_cart_id FROM public.carts WHERE customer_id = p_customer_id FOR UPDATE;
    IF v_cart_id IS NULL THEN RAISE EXCEPTION 'Shopping cart is empty'; END IF;

    FOR v_item IN
        SELECT ci.id AS cart_item_id, ci.quantity, p.id AS product_id, p.name AS product_name, p.price, p.currency, p.stock_quantity, p.status AS product_status, p.is_active AS product_active, p.supplier_id, sp.status AS supplier_status
        FROM public.cart_items ci
        JOIN public.products p ON p.id = ci.product_id
        JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
        WHERE ci.cart_id = v_cart_id
        ORDER BY p.id
        FOR UPDATE OF p
    LOOP
        IF v_item.product_status <> 'approved' OR NOT v_item.product_active THEN
            RAISE EXCEPTION 'Product "%" is not available for purchase', v_item.product_name;
        END IF;
        IF v_item.supplier_status <> 'approved' THEN
            RAISE EXCEPTION 'Supplier for "%" is not currently active', v_item.product_name;
        END IF;
        IF v_item.stock_quantity < v_item.quantity THEN
            RAISE EXCEPTION 'Insufficient stock for "%": requested %, available %', v_item.product_name, v_item.quantity, v_item.stock_quantity;
        END IF;
        v_item_count := v_item_count + 1;
        v_total_amount := v_total_amount + (v_item.price * v_item.quantity);
        v_currency := v_item.currency;
    END LOOP;

    IF v_item_count = 0 THEN RAISE EXCEPTION 'Shopping cart is empty'; END IF;

    v_order_number := 'ORD-' || to_char(NOW(), 'YYYY') || '-' || lpad(nextval('public.order_number_seq')::text, 6, '0');
    INSERT INTO public.orders (order_number, customer_id, shipping_address_id, total_amount, currency, delivery_address, delivery_phone, payment_status, payment_provider, notes)
    VALUES (v_order_number, p_customer_id, p_shipping_address_id, v_total_amount, v_currency, TRIM(p_delivery_address), TRIM(p_delivery_phone), 'pending', p_payment_provider, p_notes)
    RETURNING id INTO v_order_id;

    FOR v_supplier IN
        SELECT p.supplier_id, sp.user_id AS supplier_user_id, SUM(p.price * ci.quantity) AS subtotal
        FROM public.cart_items ci
        JOIN public.products p ON p.id = ci.product_id
        JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
        WHERE ci.cart_id = v_cart_id
        GROUP BY p.supplier_id, sp.user_id
        ORDER BY p.supplier_id
    LOOP
        v_sub_idx := v_sub_idx + 1;
        INSERT INTO public.sub_orders (order_id, supplier_id, sub_order_number, subtotal, status)
        VALUES (v_order_id, v_supplier.supplier_id, v_order_number || '-S' || v_sub_idx, v_supplier.subtotal, 'pending')
        RETURNING id INTO v_sub_order_id;

        INSERT INTO public.order_items (sub_order_id, product_id, product_name_snapshot, product_image_snapshot, unit_price, quantity, line_total)
        SELECT v_sub_order_id, p.id, p.name,
               (SELECT pi.image_url FROM public.product_images pi WHERE pi.product_id = p.id ORDER BY pi.is_primary DESC, pi.sort_order ASC LIMIT 1),
               p.price, ci.quantity, p.price * ci.quantity
        FROM public.cart_items ci
        JOIN public.products p ON p.id = ci.product_id
        WHERE ci.cart_id = v_cart_id AND p.supplier_id = v_supplier.supplier_id;

        INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
        VALUES (v_supplier.supplier_user_id, 'order_new', 'New Order Received', 'Sub-order ' || v_order_number || '-S' || v_sub_idx || ' has been placed.', 'sub_order', v_sub_order_id);
    END LOOP;

    UPDATE public.products p
    SET stock_quantity = p.stock_quantity - ci.quantity
    FROM public.cart_items ci
    WHERE ci.cart_id = v_cart_id AND ci.product_id = p.id;

    v_internal_ref := 'PAY-' || v_order_number || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);
    INSERT INTO public.payments (order_id, internal_reference, provider, payer_phone, amount, currency, status)
    VALUES (v_order_id, v_internal_ref, p_payment_provider, TRIM(p_delivery_phone), v_total_amount, v_currency, 'pending');

    INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
    VALUES (p_customer_id, 'order_placed', 'Order Placed', 'Your order ' || v_order_number || ' has been received.', 'order', v_order_id);

    DELETE FROM public.cart_items WHERE cart_id = v_cart_id;

    RETURN jsonb_build_object(
        'order_id', v_order_id,
        'order_number', v_order_number,
        'payment_reference', v_internal_ref,
        'total_amount', v_total_amount,
        'currency', v_currency
    );
END;
$$;

-- 7. Tighten RLS policies on supplier_profiles, products, sub_orders & product_images
DROP POLICY IF EXISTS supplier_profiles_insert_own ON public.supplier_profiles;
CREATE POLICY supplier_profiles_insert_own ON public.supplier_profiles
FOR INSERT TO authenticated
WITH CHECK (
    (
        user_id = (SELECT private.current_app_user_id())
        AND status = 'pending'::public.supplier_status
        AND reviewed_by IS NULL
        AND reviewed_at IS NULL
        AND rejection_reason IS NULL
        AND suspension_reason IS NULL
    )
    OR (SELECT private.is_admin())
);

DROP POLICY IF EXISTS products_supplier_or_admin_insert ON public.products;
CREATE POLICY products_supplier_or_admin_insert ON public.products
FOR INSERT TO authenticated
WITH CHECK (
    (
        supplier_id = (SELECT private.current_supplier_id())
        AND (SELECT private.current_supplier_status()) IN ('pending'::public.supplier_status, 'approved'::public.supplier_status)
        AND status = 'pending'::public.product_status
        AND reviewed_by IS NULL
        AND reviewed_at IS NULL
        AND rejection_reason IS NULL
    )
    OR (SELECT private.is_admin())
);

DROP POLICY IF EXISTS products_supplier_or_admin_delete ON public.products;
CREATE POLICY products_supplier_or_admin_delete ON public.products
FOR DELETE TO authenticated
USING (
    (
        supplier_id = (SELECT private.current_supplier_id())
        AND (SELECT private.current_supplier_status()) IN ('pending'::public.supplier_status, 'approved'::public.supplier_status)
    )
    OR (SELECT private.is_admin())
);

DROP POLICY IF EXISTS sub_orders_supplier_or_admin_update ON public.sub_orders;
CREATE POLICY sub_orders_supplier_or_admin_update ON public.sub_orders
FOR UPDATE TO authenticated
USING (
    (
        supplier_id = (SELECT private.current_supplier_id())
        AND (SELECT private.current_supplier_status()) = 'approved'::public.supplier_status
    )
    OR (SELECT private.is_admin())
)
WITH CHECK (
    (
        supplier_id = (SELECT private.current_supplier_id())
        AND (SELECT private.current_supplier_status()) = 'approved'::public.supplier_status
    )
    OR (SELECT private.is_admin())
);

-- 8. Harden Storage Buckets (5 MB max, strict image MIME allowlist, active supplier check)
UPDATE storage.buckets
SET file_size_limit = 5242880,
    allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp']
WHERE id IN ('product-images', 'supplier-logos', 'category-images');

DROP POLICY IF EXISTS storage_supplier_assets_insert ON storage.objects;
CREATE POLICY storage_supplier_assets_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
    bucket_id IN ('product-images', 'supplier-logos')
    AND (
        (
            (storage.foldername(name))[1] = ((SELECT private.current_supplier_id()))::text
            AND (SELECT private.current_supplier_status()) IN ('pending'::public.supplier_status, 'approved'::public.supplier_status)
        )
        OR (SELECT private.is_admin())
    )
);

DROP POLICY IF EXISTS storage_supplier_assets_update ON storage.objects;
CREATE POLICY storage_supplier_assets_update ON storage.objects
FOR UPDATE TO authenticated
USING (
    bucket_id IN ('product-images', 'supplier-logos')
    AND (
        (
            (storage.foldername(name))[1] = ((SELECT private.current_supplier_id()))::text
            AND (SELECT private.current_supplier_status()) IN ('pending'::public.supplier_status, 'approved'::public.supplier_status)
        )
        OR (SELECT private.is_admin())
    )
)
WITH CHECK (
    bucket_id IN ('product-images', 'supplier-logos')
    AND (
        (
            (storage.foldername(name))[1] = ((SELECT private.current_supplier_id()))::text
            AND (SELECT private.current_supplier_status()) IN ('pending'::public.supplier_status, 'approved'::public.supplier_status)
        )
        OR (SELECT private.is_admin())
    )
);

DROP POLICY IF EXISTS storage_supplier_assets_delete ON storage.objects;
CREATE POLICY storage_supplier_assets_delete ON storage.objects
FOR DELETE TO authenticated
USING (
    bucket_id IN ('product-images', 'supplier-logos')
    AND (
        (
            (storage.foldername(name))[1] = ((SELECT private.current_supplier_id()))::text
            AND (SELECT private.current_supplier_status()) IN ('pending'::public.supplier_status, 'approved'::public.supplier_status)
        )
        OR (SELECT private.is_admin())
    )
);

