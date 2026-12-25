const express = require('express');
const db = require('../../config/db');
const { authenticate, requireRole, attachSupplierProfile } = require('../../middleware/auth');

const router = express.Router();

// Public marketplace catalog (only approved & active products from approved suppliers)
router.get('/', async (req, res, next) => {
  try {
    const { category_id, q, sort } = req.query;
    const params = [];
    const conditions = [
      "p.status = 'approved'",
      'p.is_active = TRUE',
      "sp.status = 'approved'",
    ];

    if (category_id) {
      params.push(category_id);
      conditions.push(`p.category_id = $${params.length}`);
    }
    if (q?.trim()) {
      params.push(q.trim());
      conditions.push(`p.search_vector @@ plainto_tsquery('english', $${params.length})`);
    }

    const orderClause =
      sort === 'price_asc'
        ? 'p.price ASC, p.created_at DESC'
        : sort === 'price_desc'
          ? 'p.price DESC, p.created_at DESC'
          : sort === 'rating_desc'
            ? 'p.rating_avg DESC, p.rating_count DESC, p.created_at DESC'
            : 'p.created_at DESC';

    const { rows } = await db.query(
      `SELECT p.*, sp.business_name AS supplier_name, c.name AS category_name,
              COALESCE(
                (SELECT json_agg(pi ORDER BY pi.is_primary DESC, pi.sort_order ASC)
                 FROM public.product_images pi WHERE pi.product_id = p.id),
                '[]'::json
              ) AS images
       FROM public.products p
       JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
       LEFT JOIN public.categories c ON c.id = p.category_id
       WHERE ${conditions.join(' AND ')}
       ORDER BY ${orderClause}`,
      params
    );
    return res.json({ products: rows });
  } catch (err) {
    return next(err);
  }
});

// Public most ordered (popular) products
router.get('/popular', async (req, res, next) => {
  try {
    const rawLimit = Number.parseInt(String(req.query.limit || '10'), 10);
    const limit = Number.isFinite(rawLimit) ? Math.min(Math.max(rawLimit, 1), 50) : 10;
    const { rows } = await db.query(
      `SELECT p.*, sp.business_name AS supplier_name, c.name AS category_name,
              pop.total_ordered::int AS total_ordered,
              COALESCE(
                (SELECT json_agg(pi ORDER BY pi.is_primary DESC, pi.sort_order ASC)
                 FROM public.product_images pi WHERE pi.product_id = p.id),
                '[]'::json
              ) AS images
       FROM (
         SELECT oi.product_id, SUM(oi.quantity) AS total_ordered, MAX(so.created_at) AS last_ordered_at
         FROM public.order_items oi
         JOIN public.sub_orders so ON so.id = oi.sub_order_id
         WHERE oi.product_id IS NOT NULL AND so.status <> 'cancelled'
         GROUP BY oi.product_id
       ) pop
       JOIN public.products p ON p.id = pop.product_id
       JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
       LEFT JOIN public.categories c ON c.id = p.category_id
       WHERE p.status = 'approved' AND p.is_active = TRUE AND sp.status = 'approved'
       ORDER BY pop.total_ordered DESC, pop.last_ordered_at DESC
       LIMIT $1`,
      [limit]
    );
    return res.json({ products: rows });
  } catch (err) {
    return next(err);
  }
});

// Public single product detail
router.get('/:id', async (req, res, next) => {
  try {
    const { rows } = await db.query(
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
       WHERE p.id = $1 AND p.status = 'approved' AND p.is_active = TRUE AND sp.status = 'approved'
       LIMIT 1`,
      [req.params.id]
    );
    if (!rows[0]) return res.status(404).json({ error: 'Product not found' });
    return res.json({ product: rows[0] });
  } catch (err) {
    return next(err);
  }
});

// Supplier-isolated products CRUD
router.get('/supplier/me', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  try {
    const { rows } = await db.query(
      `SELECT p.*, c.name AS category_name,
              COALESCE(
                (SELECT json_agg(pi ORDER BY pi.is_primary DESC, pi.sort_order ASC)
                 FROM public.product_images pi WHERE pi.product_id = p.id),
                '[]'::json
              ) AS images
       FROM public.products p
       LEFT JOIN public.categories c ON c.id = p.category_id
       WHERE p.supplier_id = $1
       ORDER BY p.created_at DESC`,
      [req.supplier.id]
    );
    return res.json({ products: rows });
  } catch (err) {
    return next(err);
  }
});

router.post('/supplier/me', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  const client = await db.pool.connect();
  try {
    if (!['pending', 'approved'].includes(req.supplier.status)) {
      return res.status(403).json({ error: 'Suspended or rejected suppliers cannot create products' });
    }

    const {
      category_id,
      name,
      slug,
      sku,
      description,
      unit = 'piece',
      price,
      currency = 'RWF',
      stock_quantity = 0,
      is_active = true,
      images = [],
    } = req.body;

    if (!name || price === undefined || !Number.isFinite(Number(price)) || Number(price) < 0) {
      return res.status(400).json({ error: 'Valid name and non-negative price are required' });
    }

    await client.query('BEGIN');
    const prodRes = await client.query(
      `INSERT INTO public.products
         (supplier_id, category_id, name, slug, sku, description, unit, price, currency, stock_quantity, status, is_active)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 'pending', $11)
       RETURNING *`,
      [
        req.supplier.id,
        category_id || null,
        name.trim(),
        slug?.trim() || null,
        sku?.trim() || null,
        description || null,
        unit,
        Number(price),
        currency,
        Math.max(0, Number(stock_quantity)),
        Boolean(is_active),
      ]
    );
    const product = prodRes.rows[0];

    if (Array.isArray(images) && images.length > 0) {
      const hasPrimary = images.some((i) => i.is_primary);
      for (let i = 0; i < images.length; i++) {
        await client.query(
          `INSERT INTO public.product_images (product_id, image_url, is_primary, sort_order)
           VALUES ($1, $2, $3, $4)`,
          [product.id, images[i].image_url, hasPrimary ? Boolean(images[i].is_primary) : i === 0, i]
        );
      }
    }

    await client.query('COMMIT');
    return res.status(201).json({ product });
  } catch (err) {
    await client.query('ROLLBACK');
    return next(err);
  } finally {
    client.release();
  }
});

router.patch('/supplier/me/:id', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  try {
    if (!['pending', 'approved'].includes(req.supplier.status)) {
      return res.status(403).json({ error: 'Suspended or rejected suppliers cannot edit products' });
    }

    const { category_id, name, slug, sku, description, unit, price, stock_quantity, is_active, resubmit } = req.body;
    if (price !== undefined && (!Number.isFinite(Number(price)) || Number(price) < 0)) {
      return res.status(400).json({ error: 'price must be a non-negative number' });
    }
    if (stock_quantity !== undefined && (!Number.isFinite(Number(stock_quantity)) || Number(stock_quantity) < 0)) {
      return res.status(400).json({ error: 'stock_quantity must be a non-negative number' });
    }
    const { rows } = await db.query(
      `UPDATE public.products
       SET category_id = COALESCE($1, category_id),
           name = COALESCE($2, name),
           slug = COALESCE($3, slug),
           sku = COALESCE($4, sku),
           description = COALESCE($5, description),
           unit = COALESCE($6, unit),
           price = COALESCE($7, price),
           stock_quantity = COALESCE($8, stock_quantity),
           is_active = COALESCE($9, is_active),
           status = CASE WHEN $10 = TRUE AND status = 'rejected' THEN 'pending'::public.product_status ELSE status END
       WHERE id = $11 AND supplier_id = $12
       RETURNING *`,
      [
        category_id ?? null,
        name?.trim() || null,
        slug?.trim() || null,
        sku?.trim() || null,
        description ?? null,
        unit ?? null,
        price !== undefined ? Number(price) : null,
        stock_quantity !== undefined ? Math.max(0, Number(stock_quantity)) : null,
        is_active ?? null,
        Boolean(resubmit),
        req.params.id,
        req.supplier.id,
      ]
    );
    if (!rows[0]) return res.status(404).json({ error: 'Product not found' });
    return res.json({ product: rows[0] });
  } catch (err) {
    return next(err);
  }
});

router.patch('/supplier/me/:id/stock', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  try {
    if (!['pending', 'approved'].includes(req.supplier.status)) {
      return res.status(403).json({ error: 'Suspended or rejected suppliers cannot modify stock' });
    }
    const { stock_quantity } = req.body;
    if (stock_quantity === undefined || !Number.isFinite(Number(stock_quantity)) || Number(stock_quantity) < 0) {
      return res.status(400).json({ error: 'Non-negative stock_quantity is required' });
    }

    const { rows } = await db.query(
      `UPDATE public.products
       SET stock_quantity = $1
       WHERE id = $2 AND supplier_id = $3
       RETURNING id, name, stock_quantity, updated_at`,
      [Number(stock_quantity), req.params.id, req.supplier.id]
    );
    if (!rows[0]) return res.status(404).json({ error: 'Product not found' });
    return res.json({ product: rows[0] });
  } catch (err) {
    return next(err);
  }
});

router.delete('/supplier/me/:id', authenticate, requireRole('supplier'), attachSupplierProfile, async (req, res, next) => {
  try {
    if (!['pending', 'approved'].includes(req.supplier.status)) {
      return res.status(403).json({ error: 'Suspended or rejected suppliers cannot delete products' });
    }
    const { rowCount } = await db.query(
      'DELETE FROM public.products WHERE id = $1 AND supplier_id = $2',
      [req.params.id, req.supplier.id]
    );
    if (rowCount === 0) return res.status(404).json({ error: 'Product not found' });
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
});

// Admin moderation endpoint
router.patch('/admin/:id/moderation', authenticate, requireRole('admin'), async (req, res, next) => {
  try {
    const { status, reason } = req.body;
    if (!['approved', 'rejected', 'archived'].includes(status)) {
      return res.status(400).json({ error: 'status must be approved, rejected, or archived' });
    }
    if (status === 'rejected' && !reason?.trim()) {
      return res.status(400).json({ error: 'reason is required when rejecting a product' });
    }

    const { rows } = await db.query(
      `UPDATE public.products
       SET status = $1::public.product_status,
           reviewed_by = $2,
           reviewed_at = NOW(),
           is_active = CASE WHEN $1 = 'approved' THEN TRUE WHEN $1 = 'archived' THEN FALSE ELSE is_active END,
           rejection_reason = CASE WHEN $1 = 'rejected' THEN $3 WHEN $1 = 'approved' THEN NULL ELSE rejection_reason END
       WHERE id = $4
       RETURNING *`,
      [status, req.user.id, reason?.trim() || null, req.params.id]
    );
    if (!rows[0]) return res.status(404).json({ error: 'Product not found' });
    return res.json({ product: rows[0] });
  } catch (err) {
    return next(err);
  }
});

// Product star ratings & verified purchase reviews
router.get('/:id/ratings', async (req, res, next) => {
  try {
    const { rows } = await db.query(
      `SELECT pr.id, pr.product_id, pr.customer_id, pr.reviewer_name,
              pr.rating, pr.review_text, pr.is_verified_purchase,
              pr.created_at, pr.updated_at
       FROM public.product_ratings pr
       JOIN public.products p ON p.id = pr.product_id
       WHERE pr.product_id = $1
       ORDER BY pr.created_at DESC
       LIMIT 50`,
      [req.params.id]
    );
    return res.json({ ratings: rows });
  } catch (err) {
    return next(err);
  }
});

router.get('/:id/ratings/eligibility', authenticate, async (req, res, next) => {
  try {
    const [ownProdRes, purchaseRes, myRatingRes] = await Promise.all([
      db.query(
        `SELECT 1 FROM public.products p
         JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
         WHERE p.id = $1 AND sp.user_id = $2 LIMIT 1`,
        [req.params.id, req.user.id]
      ),
      db.query(
        `SELECT 1
         FROM public.order_items oi
         JOIN public.sub_orders so ON so.id = oi.sub_order_id
         JOIN public.orders o ON o.id = so.order_id
         WHERE o.customer_id = $1
           AND oi.product_id = $2
           AND so.status <> 'cancelled'
           AND (o.payment_status = 'successful' OR so.status = 'delivered')
         LIMIT 1`,
        [req.user.id, req.params.id]
      ),
      db.query(
        `SELECT id, rating, review_text, created_at, updated_at
         FROM public.product_ratings
         WHERE product_id = $1 AND customer_id = $2
         LIMIT 1`,
        [req.params.id, req.user.id]
      ),
    ]);

    const isOwnProduct = ownProdRes.rowCount > 0;
    const hasVerifiedPurchase = purchaseRes.rowCount > 0;

    return res.json({
      authenticated: true,
      can_rate: hasVerifiedPurchase && !isOwnProduct,
      has_verified_purchase: hasVerifiedPurchase,
      is_own_product: isOwnProduct,
      my_rating: myRatingRes.rows[0] || null,
    });
  } catch (err) {
    return next(err);
  }
});

router.post('/:id/ratings', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const numericRating = Number(req.body?.rating);
    const reviewText =
      req.body?.review_text !== undefined && req.body?.review_text !== null
        ? String(req.body.review_text).trim()
        : null;

    if (!Number.isInteger(numericRating) || numericRating < 1 || numericRating > 5) {
      return res.status(400).json({ error: 'rating must be an integer from 1 to 5' });
    }
    if (reviewText && reviewText.length > 1000) {
      return res.status(400).json({ error: 'review_text cannot exceed 1000 characters' });
    }

    const { rows } = await db.query(
      `INSERT INTO public.product_ratings (product_id, customer_id, rating, review_text)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (product_id, customer_id)
       DO UPDATE SET
         rating = EXCLUDED.rating,
         review_text = EXCLUDED.review_text,
         updated_at = NOW()
       RETURNING *`,
      [req.params.id, req.user.id, numericRating, reviewText || null]
    );

    const summaryRes = await db.query(
      `SELECT rating_avg, rating_count,
              rating_1_count, rating_2_count, rating_3_count, rating_4_count, rating_5_count
       FROM public.products WHERE id = $1 LIMIT 1`,
      [req.params.id]
    );

    return res.status(201).json({
      rating: rows[0],
      summary: summaryRes.rows[0] || null,
    });
  } catch (err) {
    if (
      err.message &&
      (err.message.includes('Verified Purchase required') ||
        err.message.includes('Suppliers cannot rate'))
    ) {
      return res.status(403).json({ error: err.message });
    }
    return next(err);
  }
});

router.delete('/:id/ratings/me', authenticate, async (req, res, next) => {
  try {
    const { rowCount } = await db.query(
      'DELETE FROM public.product_ratings WHERE product_id = $1 AND customer_id = $2',
      [req.params.id, req.user.id]
    );
    if (rowCount === 0) return res.status(404).json({ error: 'Rating not found' });
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
});

module.exports = router;

