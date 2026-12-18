const express = require('express');
const db = require('../../config/db');
const { authenticate, requireRole } = require('../../middleware/auth');

const router = express.Router();

async function getOrCreateCartId(customerId) {
  const existing = await db.query('SELECT id FROM public.carts WHERE customer_id = $1 LIMIT 1', [customerId]);
  if (existing.rows[0]) return existing.rows[0].id;
  const created = await db.query(
    'INSERT INTO public.carts (customer_id) VALUES ($1) RETURNING id',
    [customerId]
  );
  return created.rows[0].id;
}

async function fetchCartPayload(customerId) {
  const cartId = await getOrCreateCartId(customerId);
  const { rows } = await db.query(
    `SELECT
       ci.id, ci.product_id, ci.quantity, ci.added_at,
       p.name AS product_name, p.price, p.currency, p.stock_quantity, p.unit,
       p.status AS product_status, p.is_active AS product_active,
       sp.id AS supplier_id, sp.business_name AS supplier_name, sp.status AS supplier_status,
       (
         SELECT pi.image_url FROM public.product_images pi
         WHERE pi.product_id = p.id
         ORDER BY pi.is_primary DESC, pi.sort_order ASC LIMIT 1
       ) AS image_url
     FROM public.cart_items ci
     JOIN public.products p ON p.id = ci.product_id
     JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
     WHERE ci.cart_id = $1
     ORDER BY ci.added_at DESC`,
    [cartId]
  );
  const subtotal = rows.reduce((sum, item) => sum + Number(item.price) * Number(item.quantity), 0);
  return { cart_id: cartId, items: rows, subtotal, currency: rows[0]?.currency || 'RWF' };
}

router.get('/', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const cart = await fetchCartPayload(req.user.id);
    return res.json(cart);
  } catch (err) {
    return next(err);
  }
});

router.post('/items', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const { product_id, quantity = 1 } = req.body;
    const qty = Number(quantity);
    if (!product_id || !Number.isInteger(qty) || qty <= 0) {
      return res.status(400).json({ error: 'Valid product_id and positive integer quantity are required' });
    }

    const prodRes = await db.query(
      `SELECT p.id, p.stock_quantity, p.status, p.is_active, sp.status AS supplier_status
       FROM public.products p
       JOIN public.supplier_profiles sp ON sp.id = p.supplier_id
       WHERE p.id = $1 LIMIT 1`,
      [product_id]
    );
    const product = prodRes.rows[0];
    if (!product || product.status !== 'approved' || !product.is_active || product.supplier_status !== 'approved') {
      return res.status(404).json({ error: 'Product is not available for purchase' });
    }

    const cartId = await getOrCreateCartId(req.user.id);
    const existingItem = await db.query(
      'SELECT id, quantity FROM public.cart_items WHERE cart_id = $1 AND product_id = $2 LIMIT 1',
      [cartId, product_id]
    );
    const nextQty = (existingItem.rows[0]?.quantity || 0) + qty;
    if (nextQty > product.stock_quantity) {
      return res.status(400).json({ error: `Only ${product.stock_quantity} unit(s) available in stock` });
    }

    if (existingItem.rows[0]) {
      await db.query('UPDATE public.cart_items SET quantity = $1 WHERE id = $2', [nextQty, existingItem.rows[0].id]);
    } else {
      await db.query(
        'INSERT INTO public.cart_items (cart_id, product_id, quantity) VALUES ($1, $2, $3)',
        [cartId, product_id, nextQty]
      );
    }

    const cart = await fetchCartPayload(req.user.id);
    return res.status(201).json(cart);
  } catch (err) {
    return next(err);
  }
});

router.patch('/items/:itemId', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const qty = Number(req.body.quantity);
    if (!Number.isInteger(qty)) {
      return res.status(400).json({ error: 'Integer quantity is required' });
    }

    const cartId = await getOrCreateCartId(req.user.id);
    if (qty <= 0) {
      await db.query('DELETE FROM public.cart_items WHERE id = $1 AND cart_id = $2', [req.params.itemId, cartId]);
      return res.json(await fetchCartPayload(req.user.id));
    }

    const { rows } = await db.query(
      `SELECT ci.id, p.stock_quantity
       FROM public.cart_items ci
       JOIN public.products p ON p.id = ci.product_id
       WHERE ci.id = $1 AND ci.cart_id = $2 LIMIT 1`,
      [req.params.itemId, cartId]
    );
    if (!rows[0]) return res.status(404).json({ error: 'Cart item not found' });
    if (qty > rows[0].stock_quantity) {
      return res.status(400).json({ error: `Only ${rows[0].stock_quantity} unit(s) available in stock` });
    }

    await db.query('UPDATE public.cart_items SET quantity = $1 WHERE id = $2', [qty, req.params.itemId]);
    return res.json(await fetchCartPayload(req.user.id));
  } catch (err) {
    return next(err);
  }
});

router.delete('/items/:itemId', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const cartId = await getOrCreateCartId(req.user.id);
    await db.query('DELETE FROM public.cart_items WHERE id = $1 AND cart_id = $2', [req.params.itemId, cartId]);
    return res.json(await fetchCartPayload(req.user.id));
  } catch (err) {
    return next(err);
  }
});

router.delete('/', authenticate, requireRole('customer'), async (req, res, next) => {
  try {
    const cartId = await getOrCreateCartId(req.user.id);
    await db.query('DELETE FROM public.cart_items WHERE cart_id = $1', [cartId]);
    return res.json(await fetchCartPayload(req.user.id));
  } catch (err) {
    return next(err);
  }
});

module.exports = router;

