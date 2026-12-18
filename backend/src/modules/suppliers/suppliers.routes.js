const express = require('express');
const db = require('../../config/db');
const { authenticate, requireRole, attachSupplierProfile } = require('../../middleware/auth');

const router = express.Router();

// Supplier self-service routes (isolated to req.user.id / req.supplier.id)
router.get('/me', authenticate, requireRole('supplier'), attachSupplierProfile, (req, res) => {
  res.json({ supplier: req.supplier });
});

router.patch('/me', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  try {
    const {
      business_name,
      business_description,
      business_phone,
      business_email,
      business_address,
      logo_url,
    } = req.body;

    const { rows } = await db.query(
      `UPDATE public.supplier_profiles
       SET business_name = COALESCE($1, business_name),
           business_description = COALESCE($2, business_description),
           business_phone = COALESCE($3, business_phone),
           business_email = COALESCE($4, business_email),
           business_address = COALESCE($5, business_address),
           logo_url = COALESCE($6, logo_url)
       WHERE id = $7
       RETURNING *`,
      [
        business_name?.trim() || null,
        business_description ?? null,
        business_phone ?? null,
        business_email ?? null,
        business_address ?? null,
        logo_url ?? null,
        req.supplier.id,
      ]
    );
    return res.json({ supplier: rows[0] });
  } catch (err) {
    return next(err);
  }
});

router.get('/me/summary', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  try {
    const [prodStats, orderStats] = await Promise.all([
      db.query(
        `SELECT
           COUNT(*)::int AS total_products,
           COUNT(*) FILTER (WHERE status = 'approved')::int AS approved_products,
           COUNT(*) FILTER (WHERE status = 'pending')::int AS pending_products,
           COUNT(*) FILTER (WHERE stock_quantity <= 5 AND status <> 'archived')::int AS low_stock_products
         FROM public.products
         WHERE supplier_id = $1`,
        [req.supplier.id]
      ),
      db.query(
        `SELECT
           COUNT(*)::int AS total_orders,
           COUNT(*) FILTER (WHERE so.status IN ('pending','confirmed','processing','shipped'))::int AS incoming_orders,
           COALESCE(SUM(so.subtotal) FILTER (WHERE so.status <> 'cancelled' AND o.payment_status = 'successful'), 0) AS paid_sales
         FROM public.sub_orders so
         JOIN public.orders o ON o.id = so.order_id
         WHERE so.supplier_id = $1`,
        [req.supplier.id]
      ),
    ]);

    return res.json({
      supplier_status: req.supplier.status,
      products: prodStats.rows[0],
      orders: orderStats.rows[0],
    });
  } catch (err) {
    return next(err);
  }
});

// Admin supplier management routes
router.get('/admin', authenticate, requireRole('admin'), async (req, res, next) => {
  try {
    const { status } = req.query;
    const params = [];
    let where = '';
    if (status && status !== 'all') {
      params.push(status);
      where = 'WHERE sp.status = $1::public.supplier_status';
    }

    const { rows } = await db.query(
      `SELECT sp.*, u.full_name AS owner_name, u.email AS owner_email, u.phone_number AS owner_phone
       FROM public.supplier_profiles sp
       JOIN public.users u ON u.id = sp.user_id
       ${where}
       ORDER BY sp.created_at DESC`,
      params
    );
    return res.json({ suppliers: rows });
  } catch (err) {
    return next(err);
  }
});

router.patch('/admin/:id/status', authenticate, requireRole('admin'), async (req, res, next) => {
  try {
    const { status, reason } = req.body;
    if (!['approved', 'rejected', 'suspended'].includes(status)) {
      return res.status(400).json({ error: 'status must be approved, rejected, or suspended' });
    }
    if ((status === 'rejected' || status === 'suspended') && !reason?.trim()) {
      return res.status(400).json({ error: 'reason is required when rejecting or suspending a supplier' });
    }

    const { rows } = await db.query(
      `UPDATE public.supplier_profiles
       SET status = $1::public.supplier_status,
           reviewed_by = $2,
           reviewed_at = NOW(),
           rejection_reason = CASE WHEN $1 = 'rejected' THEN $3 WHEN $1 = 'approved' THEN NULL ELSE rejection_reason END,
           suspension_reason = CASE WHEN $1 = 'suspended' THEN $3 WHEN $1 = 'approved' THEN NULL ELSE suspension_reason END
       WHERE id = $4
       RETURNING *`,
      [status, req.user.id, reason?.trim() || null, req.params.id]
    );

    if (!rows[0]) {
      return res.status(404).json({ error: 'Supplier profile not found' });
    }
    return res.json({ supplier: rows[0] });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;

