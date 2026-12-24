-- ============================================================================
-- Enrich customer, supplier, and admin payment status notifications
-- Includes formatted amount, currency, and payment provider name
-- ============================================================================

CREATE OR REPLACE FUNCTION private.notify_on_order_payment_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_provider_label TEXT;
    v_amount_label TEXT;
BEGIN
    IF NEW.payment_status IS DISTINCT FROM OLD.payment_status THEN
        v_provider_label := CASE NEW.payment_provider::text
            WHEN 'mtn_momo' THEN 'MTN Mobile Money'
            WHEN 'airtel_money' THEN 'Airtel Money'
            ELSE 'Mobile Money'
        END;
        v_amount_label := NEW.currency || ' ' || TRIM(to_char(NEW.total_amount, 'FM999,999,999,990'));

        IF NEW.payment_status = 'successful'::public.payment_status THEN
            -- Notify admins
            PERFORM private.notify_admins(
                'payment_successful',
                'Payment Completed',
                v_provider_label || ' payment for order ' || NEW.order_number || ' (' || v_amount_label || ') was completed.',
                'order',
                NEW.id
            );

            -- Notify each supplier involved in this order
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            SELECT
                sp.user_id,
                'payment_successful',
                'Payment Received for Order',
                v_provider_label || ' payment completed for sub-order ' || so.sub_order_number || ' (' || NEW.currency || ' ' || TRIM(to_char(so.subtotal, 'FM999,999,999,990')) || ').',
                'sub_order',
                so.id
            FROM public.sub_orders so
            JOIN public.supplier_profiles sp ON sp.id = so.supplier_id
            WHERE so.order_id = NEW.id;

            -- Notify customer
            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                NEW.customer_id,
                'payment_successful',
                'Payment Confirmed',
                'Your ' || v_provider_label || ' payment of ' || v_amount_label || ' for order ' || NEW.order_number || ' was successful.',
                'order',
                NEW.id
            );
        ELSIF NEW.payment_status IN ('failed'::public.payment_status, 'refunded'::public.payment_status) THEN
            PERFORM private.notify_admins(
                'payment_' || NEW.payment_status::text,
                CASE WHEN NEW.payment_status = 'failed'::public.payment_status THEN 'Payment Failed' ELSE 'Payment Refunded' END,
                'Order ' || NEW.order_number || ' (' || v_amount_label || ') ' || v_provider_label || ' payment status changed to ' || NEW.payment_status::text || '.',
                'order',
                NEW.id
            );

            INSERT INTO public.notifications (user_id, type, title, message, reference_type, reference_id)
            VALUES (
                NEW.customer_id,
                'payment_' || NEW.payment_status::text,
                CASE WHEN NEW.payment_status = 'failed'::public.payment_status THEN 'Payment Failed' ELSE 'Payment Refunded' END,
                CASE
                    WHEN NEW.payment_status = 'failed'::public.payment_status THEN
                        'Your ' || v_provider_label || ' payment of ' || v_amount_label || ' for order ' || NEW.order_number || ' failed. Please try again.'
                    ELSE
                        'Your ' || v_provider_label || ' payment of ' || v_amount_label || ' for order ' || NEW.order_number || ' has been refunded.'
                END,
                'order',
                NEW.id
            );
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;

