const express = require('express');
const db = require('../../config/db');
const { authenticate, requireRole, attachSupplierProfile } = require('../../middleware/auth');
const momoSandbox = require('../payments/momoSandbox.service');
const airtelSandbox = require('../payments/airtelSandbox.service');
const { getCustomerOrder, getLatestOrderPayment } = require('../payments/paymentSandbox.helpers');

const VALID_SUB_ORDER_TRANSITIONS = {
  pending: ['confirmed', 'processing', 'cancelled'],
  confirmed: ['processing', 'shipped', 'cancelled'],
  processing: ['shipped', 'delivered', 'cancelled'],
  shipped: ['delivered'],
  delivered: [],
  cancelled: [],
};

const router = express.Router();

// Customer atomic checkout (splits cart into per-supplier sub_orders)
router.post('/checkout', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const { delivery_address, delivery_phone, payment_provider = 'mock', notes, shipping_address_id } = req.body;
    if (!delivery_address || !delivery_phone) {
      return res.status(400).json({ error: 'delivery_address and delivery_phone are required' });
    }

    const { rows } = await db.query(
      `SELECT public.checkout_from_cart($1, $2, $3, $4::public.payment_provider, $5, $6) AS result`,
      [req.user.id, delivery_address, delivery_phone, payment_provider, notes || null, shipping_address_id || null]
    );
    return res.status(201).json(rows[0].result);
  } catch (err) {
    return next(err);
  }
});

// Customer order history
router.get('/me', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const { rows } = await db.query(
      `SELECT o.*,
              COALESCE(
                (SELECT json_agg(
                  json_build_object(
                    'id', so.id,
                    'sub_order_number', so.sub_order_number,
                    'supplier_id', so.supplier_id,
                    'supplier_name', sp.business_name,
                    'subtotal', so.subtotal,
                    'status', so.status,
                    'tracking_number', so.tracking_number,
                    'items', COALESCE(
                      (SELECT json_agg(oi ORDER BY oi.id) FROM public.order_items oi WHERE oi.sub_order_id = so.id),
                      '[]'::json
                    )
                  ) ORDER BY so.created_at ASC
                )
                FROM public.sub_orders so
                JOIN public.supplier_profiles sp ON sp.id = so.supplier_id
                WHERE so.order_id = o.id),
                '[]'::json
              ) AS sub_orders
       FROM public.orders o
       WHERE o.customer_id = $1
       ORDER BY o.created_at DESC`,
      [req.user.id]
    );
    return res.json({ orders: rows });
  } catch (err) {
    return next(err);
  }
});

// Payment handoff: MTN MoMo and Airtel Money both use Collection Sandboxes; Mock remains placeholder
router.post('/me/:orderId/pay', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const { provider, payer_phone } = req.body;
    if (!['mtn_momo', 'airtel_money', 'mock'].includes(provider)) {
      return res.status(400).json({ error: 'provider must be mtn_momo, airtel_money, or mock' });
    }

    if (provider === 'mtn_momo') {
      const result = await momoSandbox.initiateMomoSandbox({
        userId: req.user.id,
        orderId: req.params.orderId,
        payerPhone: payer_phone,
      });
      return res.json(result);
    }

    if (provider === 'airtel_money') {
      const result = await airtelSandbox.initiateAirtelSandbox({
        userId: req.user.id,
        orderId: req.params.orderId,
        payerPhone: payer_phone,
      });
      return res.json(result);
    }

    const orderRes = await db.query(
      'SELECT * FROM public.orders WHERE id = $1 AND customer_id = $2 LIMIT 1',
      [req.params.orderId, req.user.id]
    );
    const order = orderRes.rows[0];
    if (!order) return res.status(404).json({ error: 'Order not found' });

    await db.query(
      `UPDATE public.orders
       SET payment_provider = $1::public.payment_provider,
           payment_status = 'waiting_for_approval'
       WHERE id = $2`,
      [provider, order.id]
    );

    const payRes = await db.query(
      `UPDATE public.payments
       SET provider = $1::public.payment_provider,
           payer_phone = COALESCE($2, payer_phone),
           status = 'waiting_for_approval'
       WHERE order_id = $3
       RETURNING *`,
      [provider, payer_phone || order.delivery_phone, order.id]
    );

    return res.json({
      message: `Payment request recorded for ${provider}. Provider gateway integration pending.`,
      payment: payRes.rows[0] || null,
    });
  } catch (err) {
    return next(err);
  }
});

// Poll MTN MoMo or Airtel Money Collection Sandbox status for a customer's order
router.get('/me/:orderId/pay/status', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    await getCustomerOrder(req.params.orderId, req.user.id);
    const requestedProvider = req.query.provider;
    const latest = requestedProvider
      ? null
      : await getLatestOrderPayment(req.params.orderId);
    const activeProvider = requestedProvider || latest?.provider || 'mtn_momo';

    const result =
      activeProvider === 'airtel_money'
        ? await airtelSandbox.checkAirtelSandboxStatus({
            userId: req.user.id,
            orderId: req.params.orderId,
          })
        : await momoSandbox.checkMomoSandboxStatus({
            userId: req.user.id,
            orderId: req.params.orderId,
          });
    return res.json(result);
  } catch (err) {
    return next(err);
  }
});

// Sandbox-only helper to approve or decline an initiated mobile money test payment
router.post('/me/:orderId/pay/simulate', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    await getCustomerOrder(req.params.orderId, req.user.id);
    const { outcome, provider: requestedProvider } = req.body || {};
    const latest = requestedProvider
      ? null
      : await getLatestOrderPayment(req.params.orderId);
    const activeProvider = requestedProvider || latest?.provider || 'mtn_momo';

    const result =
      activeProvider === 'airtel_money'
        ? await airtelSandbox.simulateAirtelSandboxConfirm({
            userId: req.user.id,
            orderId: req.params.orderId,
            outcome,
          })
        : await momoSandbox.simulateMomoSandboxConfirm({
            userId: req.user.id,
            orderId: req.params.orderId,
            outcome,
          });
    return res.json(result);
  } catch (err) {
    return next(err);
  }
});

// Supplier-isolated order feed (only this supplier's sub_orders and items)
router.get('/supplier/me', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  try {
    const { rows } = await db.query(
      `SELECT
         so.id, so.order_id, so.sub_order_number, so.subtotal, so.status,
         so.tracking_number, so.cancellation_reason, so.confirmed_at, so.shipped_at,
         so.delivered_at, so.cancelled_at, so.created_at, so.updated_at,
         o.order_number, o.currency, o.delivery_address, o.delivery_phone,
         o.payment_status, o.payment_provider, o.notes,
         u.full_name AS customer_name,
         COALESCE(
           (SELECT json_agg(oi ORDER BY oi.id)
            FROM public.order_items oi WHERE oi.sub_order_id = so.id),
           '[]'::json
         ) AS items
       FROM public.sub_orders so
       JOIN public.orders o ON o.id = so.order_id
       JOIN public.users u ON u.id = o.customer_id
       WHERE so.supplier_id = $1
       ORDER BY so.created_at DESC`,
      [req.supplier.id]
    );
    return res.json({ orders: rows });
  } catch (err) {
    return next(err);
  }
});

// Supplier updates only their own sub_order
router.patch('/supplier/me/:subOrderId/status', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  try {
    if (req.supplier.status !== 'approved') {
      return res.status(403).json({ error: 'Only approved active suppliers can update order fulfillment status' });
    }
    const { status, tracking_number, cancellation_reason } = req.body;
    const allowed = ['pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled'];
    if (!allowed.includes(status)) {
      return res.status(400).json({ error: 'Invalid order status' });
    }
    if (status === 'cancelled' && !cancellation_reason?.trim()) {
      return res.status(400).json({ error: 'cancellation_reason is required when cancelling an order' });
    }

    const existingRes = await db.query(
      'SELECT id, status FROM public.sub_orders WHERE id = $1 AND supplier_id = $2 LIMIT 1',
      [req.params.subOrderId, req.supplier.id]
    );
    const current = existingRes.rows[0];
    if (!current) return res.status(404).json({ error: 'Sub-order not found' });

    if (current.status !== status) {
      const nextStates = VALID_SUB_ORDER_TRANSITIONS[current.status] || [];
      if (!nextStates.includes(status)) {
        return res.status(409).json({
          error: `Invalid order status transition from "${current.status}" to "${status}"`,
        });
      }
    }

    const { rows } = await db.query(
      `UPDATE public.sub_orders
       SET status = $1::public.order_status,
           tracking_number = COALESCE($2, tracking_number),
           cancellation_reason = CASE WHEN $1 = 'cancelled' THEN $3 ELSE cancellation_reason END
       WHERE id = $4 AND supplier_id = $5
       RETURNING *`,
      [status, tracking_number?.trim() || null, cancellation_reason?.trim() || null, req.params.subOrderId, req.supplier.id]
    );

    if (!rows[0]) return res.status(404).json({ error: 'Sub-order not found' });
    return res.json({ sub_order: rows[0] });
  } catch (err) {
    return next(err);
  }
});

// Admin marketplace-wide orders
router.get('/admin', authenticate, requireRole('admin'), async (_req, res, next) => {
  try {
    const { rows } = await db.query(
      `SELECT o.*, u.full_name AS customer_name, u.email AS customer_email,
              COALESCE(
                (SELECT json_agg(so ORDER BY so.created_at ASC)
                 FROM public.sub_orders so WHERE so.order_id = o.id),
                '[]'::json
              ) AS sub_orders
       FROM public.orders o
       JOIN public.users u ON u.id = o.customer_id
       ORDER BY o.created_at DESC`
    );
    return res.json({ orders: rows });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;

