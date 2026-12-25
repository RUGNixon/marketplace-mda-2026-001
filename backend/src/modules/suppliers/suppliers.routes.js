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

// Public list of approved suppliers / partner kitchens
router.get('/', async (_req, res, next) => {
  try {
    const { rows } = await db.query(
      `SELECT id, business_name, business_description, business_phone,
              business_email, logo_url, business_address, status, created_at
       FROM public.supplier_profiles
       WHERE status = 'approved'
       ORDER BY business_name ASC`
    );
    return res.json({ suppliers: rows });
  } catch (err) {
    return next(err);
  }
});

// Public storefront endpoint: approved supplier profile, aggregate product rating & approved products
router.get('/:id', async (req, res, next) => {
  try {
    const supRes = await db.query(
      `SELECT id, business_name, business_description, business_phone,
              business_email, logo_url, business_address, status, created_at
       FROM public.supplier_profiles
       WHERE id = $1 AND status = 'approved'
       LIMIT 1`,
      [req.params.id]
    );
    const supplier = supRes.rows[0];
    if (!supplier) {
      return res.status(404).json({ error: 'Supplier not found' });
    }

    const prodRes = await db.query(
      `SELECT p.*, sp.business_name AS supplier_name, sp.business_address AS supplier_address,
              c.name AS category_name,
              COALESCE(
                (SELECT json_agg(pi ORDER BY pi.is_primary DESC, pi.sort_order ASC)
                 FROM public.product_images pi WHERE pi.product_id = p.id),
                '[]'::json
              ) AS images
       FROM public.products p
       JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
       LEFT JOIN public.categories c ON c.id = p.category_id
       WHERE p.supplier_id = $1 AND p.status = 'approved' AND p.is_active = TRUE
       ORDER BY p.created_at DESC`,
      [supplier.id]
    );
    const products = prodRes.rows;

    let n1 = 0;
    let n2 = 0;
    let n3 = 0;
    let n4 = 0;
    let n5 = 0;
    for (const p of products) {
      n1 += Number(p.rating_1_count) || 0;
      n2 += Number(p.rating_2_count) || 0;
      n3 += Number(p.rating_3_count) || 0;
      n4 += Number(p.rating_4_count) || 0;
      n5 += Number(p.rating_5_count) || 0;
    }
    const totalRatings = n1 + n2 + n3 + n4 + n5;
    const ratingAvg =
      totalRatings > 0
        ? Math.round(((5 * n5 + 4 * n4 + 3 * n3 + 2 * n2 + n1) / totalRatings) * 100) / 100
        : 0;

    return res.json({
      supplier,
      rating_summary: {
        rating_avg: ratingAvg,
        rating_count: totalRatings,
        rating_1_count: n1,
        rating_2_count: n2,
        rating_3_count: n3,
        rating_4_count: n4,
        rating_5_count: n5,
      },
      products,
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;

