-- ============================================================
-- Automated Notifications System for Admin, Suppliers & Customers
-- ============================================================

-- Helper to notify all active administrators
CREATE OR REPLACE FUNCTION private.notify_admins(
    p_type VARCHAR(50),
    p_title VARCHAR(150),
    p_message TEXT,
    p_reference_type VARCHAR(50) DEFAULT NULL,
    p_reference_id UUID DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
    SELECT u.id, p_type, p_title, p_message, p_reference_type, p_reference_id
    FROM public.users u
    WHERE u.role = 'admin'::public.user_role
      AND u.is_active = TRUE;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_admins(VARCHAR, VARCHAR, TEXT, VARCHAR, UUID) FROM PUBLIC, anon, authenticated;

-- 1. New registered customer -> notify admins
CREATE OR REPLACE FUNCTION private.notify_on_customer_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NEW.role = 'customer'::public.user_role THEN
        PERFORM private.notify_admins(
            'customer_registered',
            'New Customer Registered',
            NEW.full_name || ' (' || NEW.email || ') registered on the marketplace.',
            'user',
            NEW.id
        );
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_on_customer_insert() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_users_notify_customer_insert
    AFTER INSERT ON public.users
    FOR EACH ROW EXECUTE FUNCTION private.notify_on_customer_insert();

-- 2. New registered supplier + supplier status transitions (approved, rejected, suspended)
CREATE OR REPLACE FUNCTION private.notify_on_supplier_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    PERFORM private.notify_admins(
        'supplier_application',
        'New Supplier Registered',
        NEW.business_name || ' registered as a supplier and awaits approval.',
        'supplier_profile',
        NEW.id
    );
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_on_supplier_insert() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_supplier_profiles_notify_insert
    AFTER INSERT ON public.supplier_profiles
    FOR EACH ROW EXECUTE FUNCTION private.notify_on_supplier_insert();

CREATE OR REPLACE FUNCTION private.notify_on_supplier_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF NEW.status = 'approved'::public.supplier_status THEN
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                NEW.user_id,
                'supplier_approved',
                'Supplier Account Approved',
                'Your supplier store "' || NEW.business_name || '" has been approved and is now active.',
                'supplier_profile',
                NEW.id
            );
        ELSIF NEW.status = 'suspended'::public.supplier_status THEN
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                NEW.user_id,
                'supplier_suspended',
                'Supplier Account Suspended',
                'Your supplier store "' || NEW.business_name || '" has been suspended.' ||
                CASE WHEN COALESCE(NEW.suspension_reason, '') <> '' THEN ' Reason: ' || NEW.suspension_reason ELSE '' END,
                'supplier_profile',
                NEW.id
            );
        ELSIF NEW.status = 'rejected'::public.supplier_status THEN
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                NEW.user_id,
                'supplier_rejected',
                'Supplier Application Rejected',
                'Your supplier application "' || NEW.business_name || '" was rejected.' ||
                CASE WHEN COALESCE(NEW.rejection_reason, '') <> '' THEN ' Reason: ' || NEW.rejection_reason ELSE '' END,
                'supplier_profile',
                NEW.id
            );
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_on_supplier_status_change() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_supplier_profiles_notify_status
    AFTER UPDATE OF status ON public.supplier_profiles
    FOR EACH ROW EXECUTE FUNCTION private.notify_on_supplier_status_change();

-- Avoid duplicate admin notification inside register_supplier_profile (trigger handles it)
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

-- 3. Products: new product, moderation status (approved/rejected/archived), resubmitted, low stock, deleted
CREATE OR REPLACE FUNCTION private.notify_on_product_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_supplier_name VARCHAR(200);
    v_supplier_user_id UUID;
BEGIN
    SELECT business_name, user_id INTO v_supplier_name, v_supplier_user_id
    FROM public.supplier_profiles
    WHERE id = NEW.supplier_id;

    PERFORM private.notify_admins(
        'product_created',
        'New Product Registered',
        '"' || NEW.name || '" was submitted by ' || COALESCE(v_supplier_name, 'a supplier') || '.',
        'product',
        NEW.id
    );

    IF NEW.stock_quantity <= 5 AND NEW.status <> 'archived'::public.product_status THEN
        PERFORM private.notify_admins(
            'low_stock',
            CASE WHEN NEW.stock_quantity = 0 THEN 'Product Out of Stock' ELSE 'Product Nearly Out of Stock' END,
            '"' || NEW.name || '" (' || COALESCE(v_supplier_name, 'Supplier') || ') has ' || NEW.stock_quantity || ' unit(s) left.',
            'product',
            NEW.id
        );
        IF v_supplier_user_id IS NOT NULL THEN
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                v_supplier_user_id,
                'low_stock',
                CASE WHEN NEW.stock_quantity = 0 THEN 'Product Out of Stock' ELSE 'Low Stock Alert' END,
                '"' || NEW.name || '" has ' || NEW.stock_quantity || ' unit(s) remaining.',
                'product',
                NEW.id
            );
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_on_product_insert() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_products_notify_insert
    AFTER INSERT ON public.products
    FOR EACH ROW EXECUTE FUNCTION private.notify_on_product_insert();

CREATE OR REPLACE FUNCTION private.notify_on_product_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_supplier_name VARCHAR(200);
    v_supplier_user_id UUID;
BEGIN
    SELECT business_name, user_id INTO v_supplier_name, v_supplier_user_id
    FROM public.supplier_profiles
    WHERE id = NEW.supplier_id;

    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF OLD.status = 'rejected'::public.product_status AND NEW.status = 'pending'::public.product_status THEN
            PERFORM private.notify_admins(
                'product_resubmitted',
                'Product Resubmitted for Review',
                '"' || NEW.name || '" by ' || COALESCE(v_supplier_name, 'a supplier') || ' was resubmitted for approval.',
                'product',
                NEW.id
            );
        ELSIF v_supplier_user_id IS NOT NULL AND NEW.status IN ('approved'::public.product_status, 'rejected'::public.product_status, 'archived'::public.product_status) THEN
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                v_supplier_user_id,
                'product_' || NEW.status::text,
                CASE
                    WHEN NEW.status = 'approved'::public.product_status THEN 'Product Approved'
                    WHEN NEW.status = 'rejected'::public.product_status THEN 'Product Rejected'
                    ELSE 'Product Archived'
                END,
                CASE
                    WHEN NEW.status = 'approved'::public.product_status THEN
                        'Your product "' || NEW.name || '" has been approved and is live on the marketplace.'
                    WHEN NEW.status = 'rejected'::public.product_status THEN
                        'Your product "' || NEW.name || '" was rejected.' ||
                        CASE WHEN COALESCE(NEW.rejection_reason, '') <> '' THEN ' Reason: ' || NEW.rejection_reason ELSE '' END
                    ELSE
                        'Your product "' || NEW.name || '" was archived by an administrator.'
                END,
                'product',
                NEW.id
            );
        END IF;
    END IF;

    IF NEW.status <> 'archived'::public.product_status
       AND NEW.stock_quantity IS DISTINCT FROM OLD.stock_quantity
       AND (
           (OLD.stock_quantity > 5 AND NEW.stock_quantity <= 5)
           OR (OLD.stock_quantity > 0 AND NEW.stock_quantity = 0)
       ) THEN
        PERFORM private.notify_admins(
            'low_stock',
            CASE WHEN NEW.stock_quantity = 0 THEN 'Product Out of Stock' ELSE 'Product Nearly Out of Stock' END,
            '"' || NEW.name || '" (' || COALESCE(v_supplier_name, 'Supplier') || ') now has ' || NEW.stock_quantity || ' unit(s) remaining.',
            'product',
            NEW.id
        );

        IF v_supplier_user_id IS NOT NULL THEN
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                v_supplier_user_id,
                'low_stock',
                CASE WHEN NEW.stock_quantity = 0 THEN 'Product Out of Stock' ELSE 'Low Stock Alert' END,
                '"' || NEW.name || '" is running low (' || NEW.stock_quantity || ' unit(s) remaining).',
                'product',
                NEW.id
            );
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_on_product_update() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_products_notify_update
    AFTER UPDATE OF status, stock_quantity ON public.products
    FOR EACH ROW EXECUTE FUNCTION private.notify_on_product_update();

CREATE OR REPLACE FUNCTION private.notify_on_product_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_supplier_name VARCHAR(200);
BEGIN
    SELECT business_name INTO v_supplier_name
    FROM public.supplier_profiles
    WHERE id = OLD.supplier_id;

    PERFORM private.notify_admins(
        'product_deleted',
        'Product Deleted',
        '"' || OLD.name || '" was deleted' ||
        CASE WHEN v_supplier_name IS NOT NULL THEN ' by ' || v_supplier_name ELSE '' END || '.',
        'product',
        OLD.id
    );

    RETURN OLD;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_on_product_delete() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_products_notify_delete
    AFTER DELETE ON public.products
    FOR EACH ROW EXECUTE FUNCTION private.notify_on_product_delete();

-- 4. Orders & Payments notifications (Admin, Suppliers & Customer)
CREATE OR REPLACE FUNCTION private.notify_on_order_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    PERFORM private.notify_admins(
        'order_new',
        'New Order Placed',
        'Order ' || NEW.order_number || ' was placed (' || NEW.currency || ' ' || NEW.total_amount || ').',
        'order',
        NEW.id
    );
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_on_order_insert() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_orders_notify_insert
    AFTER INSERT ON public.orders
    FOR EACH ROW EXECUTE FUNCTION private.notify_on_order_insert();

CREATE OR REPLACE FUNCTION private.notify_on_order_payment_status()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NEW.payment_status IS DISTINCT FROM OLD.payment_status THEN
        IF NEW.payment_status = 'successful'::public.payment_status THEN
            PERFORM private.notify_admins(
                'payment_successful',
                'Payment Completed',
                'Payment for order ' || NEW.order_number || ' (' || NEW.currency || ' ' || NEW.total_amount || ') was completed.',
                'order',
                NEW.id
            );

            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            SELECT
                sp.user_id,
                'payment_successful',
                'Payment Received for Order',
                'Payment completed for sub-order ' || so.sub_order_number || ' (' || NEW.currency || ' ' || so.subtotal || ').',
                'sub_order',
                so.id
            FROM public.sub_orders so
            JOIN public.supplier_profiles sp ON sp.id = so.supplier_id
            WHERE so.order_id = NEW.id;

            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                NEW.customer_id,
                'payment_successful',
                'Payment Confirmed',
                'Payment for your order ' || NEW.order_number || ' has been confirmed.',
                'order',
                NEW.id
            );
        ELSIF NEW.payment_status IN ('failed'::public.payment_status, 'refunded'::public.payment_status) THEN
            PERFORM private.notify_admins(
                'payment_' || NEW.payment_status::text,
                CASE WHEN NEW.payment_status = 'failed'::public.payment_status THEN 'Payment Failed' ELSE 'Payment Refunded' END,
                'Order ' || NEW.order_number || ' payment status changed to ' || NEW.payment_status::text || '.',
                'order',
                NEW.id
            );

            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                NEW.customer_id,
                'payment_' || NEW.payment_status::text,
                CASE WHEN NEW.payment_status = 'failed'::public.payment_status THEN 'Payment Failed' ELSE 'Payment Refunded' END,
                'Payment for order ' || NEW.order_number || ' is marked as ' || NEW.payment_status::text || '.',
                'order',
                NEW.id
            );
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_on_order_payment_status() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_orders_notify_payment_status
    AFTER UPDATE OF payment_status ON public.orders
    FOR EACH ROW EXECUTE FUNCTION private.notify_on_order_payment_status();

CREATE OR REPLACE FUNCTION private.sync_order_payment_from_payment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status
       AND NEW.status IN ('successful'::public.payment_status, 'failed'::public.payment_status, 'refunded'::public.payment_status) THEN
        UPDATE public.orders
        SET payment_status = NEW.status
        WHERE id = NEW.order_id
          AND payment_status IS DISTINCT FROM NEW.status;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.sync_order_payment_from_payment() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_payments_sync_order_status
    AFTER UPDATE OF status ON public.payments
    FOR EACH ROW EXECUTE FUNCTION private.sync_order_payment_from_payment();

CREATE OR REPLACE FUNCTION private.notify_admins_on_sub_order_cancel()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NEW.status = 'cancelled'::public.order_status AND OLD.status IS DISTINCT FROM 'cancelled'::public.order_status THEN
        PERFORM private.notify_admins(
            'order_cancelled',
            'Sub-Order Cancelled',
            'Sub-order ' || NEW.sub_order_number || ' was cancelled.' ||
            CASE WHEN COALESCE(NEW.cancellation_reason, '') <> '' THEN ' Reason: ' || NEW.cancellation_reason ELSE '' END,
            'sub_order',
            NEW.id
        );
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.notify_admins_on_sub_order_cancel() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_sub_orders_notify_admins_cancel
    AFTER UPDATE OF status ON public.sub_orders
    FOR EACH ROW EXECUTE FUNCTION private.notify_admins_on_sub_order_cancel();

-- 5. Enable Supabase Realtime on public.notifications
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        IF NOT EXISTS (
            SELECT 1 FROM pg_publication_tables
            WHERE pubname = 'supabase_realtime'
              AND schemaname = 'public'
              AND tablename = 'notifications'
        ) THEN
            ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
        END IF;
    END IF;
END $$;

