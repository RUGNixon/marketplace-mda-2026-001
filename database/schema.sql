-- Canonical schema reference (synced with supabase/migrations/20261217201051_initial_schema.sql)
-- ==========================================
-- Multi-Vendor E-Commerce Marketplace Schema
-- Target: Supabase PostgreSQL 17
-- ==========================================

-- Enable useful extensions
CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA extensions;

-- Private schema for internal RLS/auth helpers (not exposed via PostgREST)
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO authenticated;

-- ==========================================
-- 1. ENUMS (Controlled States)
-- ==========================================
CREATE TYPE public.user_role AS ENUM ('customer', 'supplier', 'admin');
CREATE TYPE public.supplier_status AS ENUM ('pending', 'approved', 'rejected', 'suspended');
CREATE TYPE public.product_status AS ENUM ('pending', 'approved', 'rejected', 'archived');
CREATE TYPE public.order_status AS ENUM ('pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled');
CREATE TYPE public.payment_status AS ENUM ('pending', 'waiting_for_approval', 'successful', 'failed', 'refunded');
CREATE TYPE public.payment_provider AS ENUM ('mtn_momo', 'airtel_money', 'mock');

-- ==========================================
-- 2. USERS & SUPPLIERS
-- ==========================================
CREATE TABLE public.users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    auth_user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL,
    full_name VARCHAR(150) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    phone_number VARCHAR(30) UNIQUE,
    password_hash TEXT, -- Optional when authenticating via Supabase Auth
    role public.user_role NOT NULL DEFAULT 'customer',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.supplier_profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL UNIQUE REFERENCES public.users(id) ON DELETE CASCADE,
    business_name VARCHAR(200) NOT NULL,
    business_description TEXT,
    business_phone VARCHAR(30),
    business_email VARCHAR(150),
    logo_url TEXT,
    business_address TEXT,
    status public.supplier_status NOT NULL DEFAULT 'pending',
    rejection_reason TEXT,
    suspension_reason TEXT,
    reviewed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ==========================================
-- 3. CATEGORIES & PRODUCTS
-- ==========================================
CREATE TABLE public.categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(120) UNIQUE NOT NULL,
    slug VARCHAR(140) UNIQUE NOT NULL,
    description TEXT,
    parent_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
    image_url TEXT,
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    supplier_id UUID NOT NULL REFERENCES public.supplier_profiles(id) ON DELETE CASCADE,
    category_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
    name VARCHAR(200) NOT NULL,
    slug VARCHAR(220),
    sku VARCHAR(80),
    description TEXT,
    unit VARCHAR(40) NOT NULL DEFAULT 'piece',
    price NUMERIC(12, 2) NOT NULL CHECK (price >= 0),
    currency VARCHAR(3) NOT NULL DEFAULT 'RWF',
    stock_quantity INTEGER NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    status public.product_status NOT NULL DEFAULT 'pending',
    rejection_reason TEXT,
    reviewed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    search_vector TSVECTOR GENERATED ALWAYS AS (
        to_tsvector('english', coalesce(name, '') || ' ' || coalesce(description, ''))
    ) STORED,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.product_images (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
    image_url TEXT NOT NULL,
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ==========================================
-- 4. CUSTOMER ADDRESSES & SHOPPING CART
-- ==========================================
CREATE TABLE public.customer_addresses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    label VARCHAR(60) NOT NULL DEFAULT 'Home',
    recipient_name VARCHAR(150) NOT NULL,
    phone_number VARCHAR(30) NOT NULL,
    address_line TEXT NOT NULL,
    city VARCHAR(100),
    district VARCHAR(100),
    delivery_notes TEXT,
    latitude NUMERIC(9, 6),
    longitude NUMERIC(9, 6),
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.carts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_id UUID NOT NULL UNIQUE REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.cart_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cart_id UUID NOT NULL REFERENCES public.carts(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    added_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (cart_id, product_id)
);

-- ==========================================
-- 5. ORDERS & SUPPLIER SUB-ORDERS
-- ==========================================
CREATE SEQUENCE public.order_number_seq START WITH 1 INCREMENT BY 1;

CREATE TABLE public.orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_number VARCHAR(32) UNIQUE NOT NULL, -- e.g. ORD-2026-000001
    customer_id UUID NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
    shipping_address_id UUID REFERENCES public.customer_addresses(id) ON DELETE SET NULL,
    total_amount NUMERIC(12, 2) NOT NULL CHECK (total_amount >= 0),
    currency VARCHAR(3) NOT NULL DEFAULT 'RWF',
    delivery_address TEXT NOT NULL,
    delivery_phone VARCHAR(30) NOT NULL,
    overall_status public.order_status NOT NULL DEFAULT 'pending',
    payment_status public.payment_status NOT NULL DEFAULT 'pending',
    payment_provider public.payment_provider,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Supplier-specific order split for data isolation
CREATE TABLE public.sub_orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
    supplier_id UUID NOT NULL REFERENCES public.supplier_profiles(id) ON DELETE RESTRICT,
    sub_order_number VARCHAR(40) UNIQUE NOT NULL, -- e.g. ORD-2026-000001-S1
    subtotal NUMERIC(12, 2) NOT NULL CHECK (subtotal >= 0),
    status public.order_status NOT NULL DEFAULT 'pending',
    tracking_number VARCHAR(100),
    cancellation_reason TEXT,
    confirmed_at TIMESTAMPTZ,
    shipped_at TIMESTAMPTZ,
    delivered_at TIMESTAMPTZ,
    cancelled_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (order_id, supplier_id)
);

CREATE TABLE public.order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sub_order_id UUID NOT NULL REFERENCES public.sub_orders(id) ON DELETE CASCADE,
    product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
    product_name_snapshot VARCHAR(200) NOT NULL,
    product_image_snapshot TEXT,
    unit_price NUMERIC(12, 2) NOT NULL CHECK (unit_price >= 0),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    line_total NUMERIC(12, 2) NOT NULL CHECK (line_total >= 0)
);

-- ==========================================
-- 6. PAYMENTS (MoMo / Airtel / Mock Ready)
-- ==========================================
CREATE TABLE public.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE RESTRICT,
    internal_reference VARCHAR(100) UNIQUE NOT NULL, -- sent to gateway / MoMo
    external_reference VARCHAR(150),                 -- returned by provider
    provider public.payment_provider NOT NULL,
    payer_phone VARCHAR(30),
    amount NUMERIC(12, 2) NOT NULL CHECK (amount >= 0),
    currency VARCHAR(3) NOT NULL DEFAULT 'RWF',
    status public.payment_status NOT NULL DEFAULT 'pending',
    raw_webhook_payload JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ==========================================
-- 7. NOTIFICATIONS & PUSH TOKENS
-- ==========================================
CREATE TABLE public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    type VARCHAR(50) NOT NULL DEFAULT 'general',
    title VARCHAR(150) NOT NULL,
    message TEXT NOT NULL,
    reference_type VARCHAR(50),
    reference_id UUID,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    read_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.device_tokens (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    token TEXT NOT NULL,
    platform VARCHAR(20) NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, token)
);

-- ==========================================
-- 8. INDEXES FOR PERFORMANCE & INTEGRITY
-- ==========================================
CREATE INDEX idx_users_role ON public.users(role);
CREATE INDEX idx_supplier_profiles_status ON public.supplier_profiles(status);
CREATE INDEX idx_supplier_profiles_reviewed_by ON public.supplier_profiles(reviewed_by);
CREATE INDEX idx_categories_parent ON public.categories(parent_id);
CREATE INDEX idx_products_supplier ON public.products(supplier_id);
CREATE INDEX idx_products_category ON public.products(category_id);
CREATE INDEX idx_products_status ON public.products(status);
CREATE INDEX idx_products_reviewed_by ON public.products(reviewed_by);
CREATE INDEX idx_products_search ON public.products USING GIN (search_vector);
CREATE UNIQUE INDEX idx_products_supplier_sku ON public.products(supplier_id, sku) WHERE sku IS NOT NULL;
CREATE UNIQUE INDEX idx_products_supplier_slug ON public.products(supplier_id, slug) WHERE slug IS NOT NULL;
CREATE INDEX idx_product_images_product ON public.product_images(product_id);
CREATE UNIQUE INDEX idx_product_images_one_primary ON public.product_images(product_id) WHERE is_primary = TRUE;
CREATE INDEX idx_customer_addresses_customer ON public.customer_addresses(customer_id);
CREATE UNIQUE INDEX idx_customer_addresses_one_default ON public.customer_addresses(customer_id) WHERE is_default = TRUE;
CREATE INDEX idx_cart_items_cart ON public.cart_items(cart_id);
CREATE INDEX idx_cart_items_product ON public.cart_items(product_id);
CREATE INDEX idx_orders_customer ON public.orders(customer_id);
CREATE INDEX idx_orders_shipping_address ON public.orders(shipping_address_id);
CREATE INDEX idx_orders_payment_status ON public.orders(payment_status);
CREATE INDEX idx_orders_overall_status ON public.orders(overall_status);
CREATE INDEX idx_sub_orders_supplier ON public.sub_orders(supplier_id);
CREATE INDEX idx_sub_orders_order ON public.sub_orders(order_id);
CREATE INDEX idx_sub_orders_status ON public.sub_orders(status);
CREATE INDEX idx_order_items_sub_order ON public.order_items(sub_order_id);
CREATE INDEX idx_order_items_product ON public.order_items(product_id);
CREATE INDEX idx_payments_order ON public.payments(order_id);
CREATE INDEX idx_payments_status ON public.payments(status);
CREATE INDEX idx_notifications_user_unread ON public.notifications(user_id, is_read);
CREATE INDEX idx_notifications_user_created ON public.notifications(user_id, created_at DESC);
CREATE INDEX idx_device_tokens_user ON public.device_tokens(user_id);

-- ==========================================
-- 9. PRIVATE AUTH / RLS HELPER FUNCTIONS
-- ==========================================
CREATE OR REPLACE FUNCTION private.current_app_user_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT u.id
    FROM public.users u
    WHERE (SELECT auth.uid()) IS NOT NULL
      AND (u.auth_user_id = (SELECT auth.uid()) OR u.id = (SELECT auth.uid()))
      AND u.is_active = TRUE
    LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION private.current_user_role()
RETURNS public.user_role
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT u.role
    FROM public.users u
    WHERE (SELECT auth.uid()) IS NOT NULL
      AND (u.auth_user_id = (SELECT auth.uid()) OR u.id = (SELECT auth.uid()))
      AND u.is_active = TRUE
    LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION private.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT COALESCE(private.current_user_role() = 'admin'::public.user_role, FALSE);
$$;

CREATE OR REPLACE FUNCTION private.current_supplier_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT sp.id
    FROM public.supplier_profiles sp
    WHERE sp.user_id = private.current_app_user_id()
    LIMIT 1;
$$;

REVOKE ALL ON FUNCTION private.current_app_user_id() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.current_user_role() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.is_admin() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.current_supplier_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.current_app_user_id() TO authenticated;
GRANT EXECUTE ON FUNCTION private.current_user_role() TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION private.current_supplier_id() TO authenticated;

-- ==========================================
-- 10. TRIGGERS & BUSINESS LOGIC FUNCTIONS
-- ==========================================

-- Auto-update updated_at column
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_users_updated_at
    BEFORE UPDATE ON public.users
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_supplier_profiles_updated_at
    BEFORE UPDATE ON public.supplier_profiles
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_categories_updated_at
    BEFORE UPDATE ON public.categories
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_products_updated_at
    BEFORE UPDATE ON public.products
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_customer_addresses_updated_at
    BEFORE UPDATE ON public.customer_addresses
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_carts_updated_at
    BEFORE UPDATE ON public.carts
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_orders_updated_at
    BEFORE UPDATE ON public.orders
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_sub_orders_updated_at
    BEFORE UPDATE ON public.sub_orders
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_payments_updated_at
    BEFORE UPDATE ON public.payments
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_device_tokens_updated_at
    BEFORE UPDATE ON public.device_tokens
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Sync Supabase Auth signups into public.users (role always defaults to 'customer')
CREATE OR REPLACE FUNCTION private.handle_new_auth_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_full_name VARCHAR(150);
BEGIN
    v_full_name := LEFT(
        COALESCE(
            NULLIF(TRIM(NEW.raw_user_meta_data->>'full_name'), ''),
            NULLIF(split_part(COALESCE(NEW.email, ''), '@', 1), ''),
            'Marketplace User'
        ),
        150
    );

    INSERT INTO public.users (id, auth_user_id, full_name, email, phone_number, role)
    VALUES (
        NEW.id,
        NEW.id,
        v_full_name,
        COALESCE(NEW.email, NEW.id::text || '@placeholder.local'),
        NULLIF(NEW.phone, ''),
        'customer'::public.user_role
    )
    ON CONFLICT (email) DO UPDATE
        SET auth_user_id = EXCLUDED.auth_user_id,
            updated_at = NOW();

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.handle_new_auth_user() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION private.handle_new_auth_user();

-- Reliable helper to detect true backend/service_role sessions even inside SECURITY DEFINER functions
CREATE OR REPLACE FUNCTION private.is_privileged_db_session()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SET search_path = ''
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

-- Guard privileged columns against non-admin/non-service updates via Data API
CREATE OR REPLACE FUNCTION private.guard_user_privileged_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF private.is_privileged_db_session() OR private.is_admin() THEN
        RETURN NEW;
    END IF;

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

REVOKE ALL ON FUNCTION private.guard_user_privileged_columns() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_users_guard_privileged
    BEFORE UPDATE ON public.users
    FOR EACH ROW EXECUTE FUNCTION private.guard_user_privileged_columns();

CREATE OR REPLACE FUNCTION private.guard_supplier_moderation_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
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

REVOKE ALL ON FUNCTION private.guard_supplier_moderation_columns() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_supplier_profiles_guard_moderation
    BEFORE INSERT OR UPDATE ON public.supplier_profiles
    FOR EACH ROW EXECUTE FUNCTION private.guard_supplier_moderation_columns();

CREATE OR REPLACE FUNCTION private.guard_product_moderation_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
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

    -- Suppliers may resubmit a rejected product back to 'pending', or archive, but cannot self-approve
    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF NOT (OLD.status = 'rejected' AND NEW.status = 'pending')
           AND NOT (NEW.status = 'archived') THEN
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

REVOKE ALL ON FUNCTION private.guard_product_moderation_columns() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_products_guard_moderation
    BEFORE INSERT OR UPDATE ON public.products
    FOR EACH ROW EXECUTE FUNCTION private.guard_product_moderation_columns();

CREATE OR REPLACE FUNCTION private.handle_sub_order_lifecycle()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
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
            IF OLD.status IN ('delivered', 'cancelled') THEN
                RAISE EXCEPTION 'Cannot change status of a completed or cancelled sub-order';
            END IF;
            IF (OLD.status = 'shipped' AND NEW.status <> 'delivered')
               OR (OLD.status = 'processing' AND NEW.status IN ('pending', 'confirmed'))
               OR (OLD.status = 'confirmed' AND NEW.status = 'pending') THEN
                RAISE EXCEPTION 'Invalid sub-order status transition from % to %', OLD.status, NEW.status;
            END IF;
        END IF;
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF NEW.status = 'confirmed' AND NEW.confirmed_at IS NULL THEN
            NEW.confirmed_at = NOW();
        ELSIF NEW.status = 'shipped' AND NEW.shipped_at IS NULL THEN
            NEW.shipped_at = NOW();
        ELSIF NEW.status = 'delivered' AND NEW.delivered_at IS NULL THEN
            NEW.delivered_at = NOW();
        ELSIF NEW.status = 'cancelled' AND OLD.status <> 'cancelled' THEN
            NEW.cancelled_at = COALESCE(NEW.cancelled_at, NOW());
            -- Restore product stock atomically on cancellation
            UPDATE public.products p
            SET stock_quantity = p.stock_quantity + oi.quantity
            FROM public.order_items oi
            WHERE oi.sub_order_id = NEW.id
              AND oi.product_id = p.id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.handle_sub_order_lifecycle() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_sub_orders_lifecycle
    BEFORE UPDATE ON public.sub_orders
    FOR EACH ROW EXECUTE FUNCTION private.handle_sub_order_lifecycle();

-- Roll up sub_order statuses into orders.overall_status
CREATE OR REPLACE FUNCTION private.sync_parent_order_status()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_order_id UUID;
    v_total INTEGER;
    v_cancelled INTEGER;
    v_delivered INTEGER;
    v_shipped INTEGER;
    v_processing INTEGER;
    v_confirmed INTEGER;
    v_next_status public.order_status;
BEGIN
    v_order_id := COALESCE(NEW.order_id, OLD.order_id);

    SELECT
        COUNT(*),
        COUNT(*) FILTER (WHERE status = 'cancelled'),
        COUNT(*) FILTER (WHERE status = 'delivered'),
        COUNT(*) FILTER (WHERE status = 'shipped'),
        COUNT(*) FILTER (WHERE status = 'processing'),
        COUNT(*) FILTER (WHERE status = 'confirmed')
    INTO v_total, v_cancelled, v_delivered, v_shipped, v_processing, v_confirmed
    FROM public.sub_orders
    WHERE order_id = v_order_id;

    IF v_total = 0 THEN
        RETURN COALESCE(NEW, OLD);
    ELSIF v_cancelled = v_total THEN
        v_next_status := 'cancelled';
    ELSIF (v_delivered + v_cancelled) = v_total THEN
        v_next_status := 'delivered';
    ELSIF v_shipped > 0 THEN
        v_next_status := 'shipped';
    ELSIF v_processing > 0 THEN
        v_next_status := 'processing';
    ELSIF v_confirmed > 0 THEN
        v_next_status := 'confirmed';
    ELSE
        v_next_status := 'pending';
    END IF;

    UPDATE public.orders
    SET overall_status = v_next_status
    WHERE id = v_order_id
      AND overall_status IS DISTINCT FROM v_next_status;

    RETURN COALESCE(NEW, OLD);
END;
$$;

REVOKE ALL ON FUNCTION private.sync_parent_order_status() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_sub_orders_sync_parent
    AFTER INSERT OR UPDATE OF status OR DELETE ON public.sub_orders
    FOR EACH ROW EXECUTE FUNCTION private.sync_parent_order_status();

-- Atomic checkout RPC: validates stock, locks products in ID order, splits by supplier, clears cart
CREATE OR REPLACE FUNCTION public.checkout_from_cart(
    p_customer_id UUID,
    p_delivery_address TEXT,
    p_delivery_phone VARCHAR(30),
    p_payment_provider public.payment_provider DEFAULT 'mock',
    p_notes TEXT DEFAULT NULL,
    p_shipping_address_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_caller_id UUID;
    v_cart_id UUID;
    v_order_id UUID;
    v_order_number VARCHAR(32);
    v_total_amount NUMERIC(12, 2) := 0;
    v_item_count INTEGER := 0;
    v_currency VARCHAR(3) := 'RWF';
    v_item RECORD;
    v_supplier RECORD;
    v_sub_order_id UUID;
    v_sub_idx INTEGER := 0;
    v_internal_ref VARCHAR(100);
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

    SELECT id INTO v_cart_id
    FROM public.carts
    WHERE customer_id = p_customer_id
    FOR UPDATE;

    IF v_cart_id IS NULL THEN
        RAISE EXCEPTION 'Shopping cart is empty';
    END IF;

    -- Lock product rows in deterministic order to prevent deadlocks
    FOR v_item IN
        SELECT
            ci.id AS cart_item_id,
            ci.quantity,
            p.id AS product_id,
            p.name AS product_name,
            p.price,
            p.currency,
            p.stock_quantity,
            p.status AS product_status,
            p.is_active AS product_active,
            p.supplier_id,
            sp.status AS supplier_status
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
            RAISE EXCEPTION 'Insufficient stock for "%": requested %, available %',
                v_item.product_name, v_item.quantity, v_item.stock_quantity;
        END IF;

        v_item_count := v_item_count + 1;
        v_total_amount := v_total_amount + (v_item.price * v_item.quantity);
        v_currency := v_item.currency;
    END LOOP;

    IF v_item_count = 0 THEN
        RAISE EXCEPTION 'Shopping cart is empty';
    END IF;

    v_order_number := 'ORD-' || to_char(NOW(), 'YYYY') || '-' || lpad(nextval('public.order_number_seq')::text, 6, '0');

    INSERT INTO public.orders (
        order_number, customer_id, shipping_address_id,
        total_amount, currency, delivery_address, delivery_phone,
        payment_status, payment_provider, notes
    )
    VALUES (
        v_order_number, p_customer_id, p_shipping_address_id,
        v_total_amount, v_currency, TRIM(p_delivery_address), TRIM(p_delivery_phone),
        'pending', p_payment_provider, p_notes
    )
    RETURNING id INTO v_order_id;

    -- Create one sub-order per supplier
    FOR v_supplier IN
        SELECT
            p.supplier_id,
            sp.user_id AS supplier_user_id,
            SUM(p.price * ci.quantity) AS subtotal
        FROM public.cart_items ci
        JOIN public.products p ON p.id = ci.product_id
        JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
        WHERE ci.cart_id = v_cart_id
        GROUP BY p.supplier_id, sp.user_id
        ORDER BY p.supplier_id
    LOOP
        v_sub_idx := v_sub_idx + 1;

        INSERT INTO public.sub_orders (
            order_id, supplier_id, sub_order_number, subtotal, status
        )
        VALUES (
            v_order_id,
            v_supplier.supplier_id,
            v_order_number || '-S' || v_sub_idx,
            v_supplier.subtotal,
            'pending'
        )
        RETURNING id INTO v_sub_order_id;

        INSERT INTO public.order_items (
            sub_order_id, product_id, product_name_snapshot,
            product_image_snapshot, unit_price, quantity, line_total
        )
        SELECT
            v_sub_order_id,
            p.id,
            p.name,
            (
                SELECT pi.image_url
                FROM public.product_images pi
                WHERE pi.product_id = p.id
                ORDER BY pi.is_primary DESC, pi.sort_order ASC
                LIMIT 1
            ),
            p.price,
            ci.quantity,
            p.price * ci.quantity
        FROM public.cart_items ci
        JOIN public.products p ON p.id = ci.product_id
        WHERE ci.cart_id = v_cart_id
          AND p.supplier_id = v_supplier.supplier_id;

        INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
        VALUES (
            v_supplier.supplier_user_id,
            'order_new',
            'New Order Received',
            'Sub-order ' || v_order_number || '-S' || v_sub_idx || ' has been placed.',
            'sub_order',
            v_sub_order_id
        );
    END LOOP;

    -- Deduct stock atomically
    UPDATE public.products p
    SET stock_quantity = p.stock_quantity - ci.quantity
    FROM public.cart_items ci
    WHERE ci.cart_id = v_cart_id
      AND ci.product_id = p.id;

    -- Create initial payment record
    v_internal_ref := 'PAY-' || v_order_number || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);
    INSERT INTO public.payments (
        order_id, internal_reference, provider, payer_phone, amount, currency, status
    )
    VALUES (
        v_order_id, v_internal_ref, p_payment_provider, TRIM(p_delivery_phone),
        v_total_amount, v_currency, 'pending'
    );

    -- Notify customer & clear cart
    INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
    VALUES (
        p_customer_id,
        'order_placed',
        'Order Placed',
        'Your order ' || v_order_number || ' has been received.',
        'order',
        v_order_id
    );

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

REVOKE ALL ON FUNCTION public.checkout_from_cart(UUID, TEXT, VARCHAR, public.payment_provider, TEXT, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.checkout_from_cart(UUID, TEXT, VARCHAR, public.payment_provider, TEXT, UUID) TO authenticated, service_role;

-- ==========================================
-- 11. ROW LEVEL SECURITY & COLUMN PRIVILEGES
-- ==========================================
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.supplier_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_images ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.carts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cart_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sub_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.device_tokens ENABLE ROW LEVEL SECURITY;

-- Protect users.password_hash from Data API exposure
REVOKE ALL ON TABLE public.users FROM anon, authenticated;
GRANT SELECT (id, auth_user_id, full_name, email, phone_number, role, is_active, created_at, updated_at)
    ON TABLE public.users TO authenticated;
GRANT UPDATE (full_name, phone_number, role, is_active)
    ON TABLE public.users TO authenticated;

-- USERS policies
CREATE POLICY users_select_own_or_admin ON public.users
    FOR SELECT TO authenticated
    USING (id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

CREATE POLICY users_update_own_or_admin ON public.users
    FOR UPDATE TO authenticated
    USING (id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()))
    WITH CHECK (id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

-- SUPPLIER_PROFILES policies
CREATE POLICY supplier_profiles_public_read ON public.supplier_profiles
    FOR SELECT TO anon, authenticated
    USING (status = 'approved');

CREATE POLICY supplier_profiles_own_or_admin_read ON public.supplier_profiles
    FOR SELECT TO authenticated
    USING (user_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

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

CREATE POLICY supplier_profiles_update_own_or_admin ON public.supplier_profiles
    FOR UPDATE TO authenticated
    USING (user_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()))
    WITH CHECK (user_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

-- CATEGORIES policies
CREATE POLICY categories_anon_read ON public.categories
    FOR SELECT TO anon
    USING (is_active = TRUE);

CREATE POLICY categories_authenticated_read ON public.categories
    FOR SELECT TO authenticated
    USING (is_active = TRUE OR (SELECT private.is_admin()));

CREATE POLICY categories_admin_insert ON public.categories
    FOR INSERT TO authenticated
    WITH CHECK ((SELECT private.is_admin()));

CREATE POLICY categories_admin_update ON public.categories
    FOR UPDATE TO authenticated
    USING ((SELECT private.is_admin()))
    WITH CHECK ((SELECT private.is_admin()));

CREATE POLICY categories_admin_delete ON public.categories
    FOR DELETE TO authenticated
    USING ((SELECT private.is_admin()));

-- PRODUCTS policies
CREATE POLICY products_public_read ON public.products
    FOR SELECT TO anon, authenticated
    USING (
        status = 'approved'
        AND is_active = TRUE
        AND EXISTS (
            SELECT 1 FROM public.supplier_profiles sp
            WHERE sp.id = supplier_id AND sp.status = 'approved'
        )
    );

CREATE POLICY products_supplier_or_admin_read ON public.products
    FOR SELECT TO authenticated
    USING (supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()));

CREATE POLICY products_supplier_or_admin_insert ON public.products
    FOR INSERT TO authenticated
    WITH CHECK (
        (
            supplier_id = (SELECT private.current_supplier_id())
            AND status = 'pending'::public.product_status
            AND reviewed_by IS NULL
            AND reviewed_at IS NULL
            AND rejection_reason IS NULL
        )
        OR (SELECT private.is_admin())
    );

CREATE POLICY products_supplier_or_admin_update ON public.products
    FOR UPDATE TO authenticated
    USING (supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()))
    WITH CHECK (supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()));

CREATE POLICY products_supplier_or_admin_delete ON public.products
    FOR DELETE TO authenticated
    USING (supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()));

-- PRODUCT_IMAGES policies
CREATE POLICY product_images_public_read ON public.product_images
    FOR SELECT TO anon, authenticated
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

CREATE POLICY product_images_supplier_or_admin_write ON public.product_images
    FOR ALL TO authenticated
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

-- CUSTOMER_ADDRESSES policies
CREATE POLICY customer_addresses_own_all ON public.customer_addresses
    FOR ALL TO authenticated
    USING (customer_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()))
    WITH CHECK (customer_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

-- CARTS & CART_ITEMS policies
CREATE POLICY carts_own_all ON public.carts
    FOR ALL TO authenticated
    USING (customer_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()))
    WITH CHECK (customer_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

CREATE POLICY cart_items_own_all ON public.cart_items
    FOR ALL TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.carts c
            WHERE c.id = cart_id
              AND (c.customer_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()))
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.carts c
            WHERE c.id = cart_id
              AND (c.customer_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()))
        )
    );

-- ORDERS policies (creation handled via checkout_from_cart RPC or backend service_role)
CREATE POLICY orders_customer_or_admin_read ON public.orders
    FOR SELECT TO authenticated
    USING (customer_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

CREATE POLICY orders_admin_update ON public.orders
    FOR UPDATE TO authenticated
    USING ((SELECT private.is_admin()))
    WITH CHECK ((SELECT private.is_admin()));

-- SUB_ORDERS policies
CREATE POLICY sub_orders_participant_read ON public.sub_orders
    FOR SELECT TO authenticated
    USING (
        supplier_id = (SELECT private.current_supplier_id())
        OR (SELECT private.is_admin())
        OR EXISTS (
            SELECT 1 FROM public.orders o
            WHERE o.id = order_id AND o.customer_id = (SELECT private.current_app_user_id())
        )
    );

CREATE POLICY sub_orders_supplier_or_admin_update ON public.sub_orders
    FOR UPDATE TO authenticated
    USING (supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()))
    WITH CHECK (supplier_id = (SELECT private.current_supplier_id()) OR (SELECT private.is_admin()));

-- ORDER_ITEMS policies
CREATE POLICY order_items_participant_read ON public.order_items
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1
            FROM public.sub_orders so
            JOIN public.orders o ON o.id = so.order_id
            WHERE so.id = sub_order_id
              AND (
                  o.customer_id = (SELECT private.current_app_user_id())
                  OR so.supplier_id = (SELECT private.current_supplier_id())
                  OR (SELECT private.is_admin())
              )
        )
    );

-- PAYMENTS policies (writes restricted to backend service_role / checkout RPC)
CREATE POLICY payments_customer_or_admin_read ON public.payments
    FOR SELECT TO authenticated
    USING (
        (SELECT private.is_admin())
        OR EXISTS (
            SELECT 1 FROM public.orders o
            WHERE o.id = order_id AND o.customer_id = (SELECT private.current_app_user_id())
        )
    );

-- NOTIFICATIONS policies
CREATE POLICY notifications_own_read ON public.notifications
    FOR SELECT TO authenticated
    USING (user_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

CREATE POLICY notifications_own_update ON public.notifications
    FOR UPDATE TO authenticated
    USING (user_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()))
    WITH CHECK (user_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

-- DEVICE_TOKENS policies
CREATE POLICY device_tokens_own_all ON public.device_tokens
    FOR ALL TO authenticated
    USING (user_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()))
    WITH CHECK (user_id = (SELECT private.current_app_user_id()) OR (SELECT private.is_admin()));

-- ==========================================
-- 12. SUPABASE STORAGE BUCKETS & POLICIES
-- ==========================================
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
    ('product-images', 'product-images', TRUE, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp']),
    ('supplier-logos', 'supplier-logos', TRUE, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp']),
    ('category-images', 'category-images', TRUE, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO UPDATE
SET file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Public read for catalog/storefront assets
CREATE POLICY storage_marketplace_public_read ON storage.objects
    FOR SELECT TO anon, authenticated
    USING (bucket_id IN ('product-images', 'supplier-logos', 'category-images'));

-- Suppliers manage assets inside <supplier_id>/...; admins manage all
CREATE POLICY storage_supplier_assets_insert ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (
        bucket_id IN ('product-images', 'supplier-logos')
        AND (
            (storage.foldername(name))[1] = (SELECT private.current_supplier_id())::text
            OR (SELECT private.is_admin())
        )
    );

CREATE POLICY storage_supplier_assets_update ON storage.objects
    FOR UPDATE TO authenticated
    USING (
        bucket_id IN ('product-images', 'supplier-logos')
        AND (
            (storage.foldername(name))[1] = (SELECT private.current_supplier_id())::text
            OR (SELECT private.is_admin())
        )
    )
    WITH CHECK (
        bucket_id IN ('product-images', 'supplier-logos')
        AND (
            (storage.foldername(name))[1] = (SELECT private.current_supplier_id())::text
            OR (SELECT private.is_admin())
        )
    );

CREATE POLICY storage_supplier_assets_delete ON storage.objects
    FOR DELETE TO authenticated
    USING (
        bucket_id IN ('product-images', 'supplier-logos')
        AND (
            (storage.foldername(name))[1] = (SELECT private.current_supplier_id())::text
            OR (SELECT private.is_admin())
        )
    );

-- Admins manage category images
CREATE POLICY storage_category_images_admin_insert ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'category-images' AND (SELECT private.is_admin()));

CREATE POLICY storage_category_images_admin_update ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'category-images' AND (SELECT private.is_admin()))
    WITH CHECK (bucket_id = 'category-images' AND (SELECT private.is_admin()));

CREATE POLICY storage_category_images_admin_delete ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'category-images' AND (SELECT private.is_admin()));


-- ==========================================
-- 13. PRODUCT STAR RATINGS (See migration 20261223120500_product_star_ratings.sql)
-- ==========================================
-- Adds rating_avg, rating_count, rating_1_count..rating_5_count on public.products,
-- public.product_ratings table (1-to-5 integer votes, UNIQUE(product_id, customer_id),
-- Verified Purchase trigger check), frequency-average recompute trigger,
-- and public.get_my_product_rating_eligibility / public.upsert_product_rating RPCs.
