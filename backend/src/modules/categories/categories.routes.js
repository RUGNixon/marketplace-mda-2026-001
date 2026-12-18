const express = require('express');
const db = require('../../config/db');
const { authenticate, requireRole } = require('../../middleware/auth');

const router = express.Router();

router.get('/', async (_req, res, next) => {
  try {
    const { rows } = await db.query(
      'SELECT * FROM public.categories WHERE is_active = TRUE ORDER BY sort_order ASC, name ASC'
    );
    return res.json({ categories: rows });
  } catch (err) {
    return next(err);
  }
});

router.post('/', authenticate, requireRole('admin'), async (req, res, next) => {
  try {
    const { name, slug, description, parent_id, image_url, sort_order = 0, is_active = true } = req.body;
    if (!name || !slug) {
      return res.status(400).json({ error: 'name and slug are required' });
    }
    const { rows } = await db.query(
      `INSERT INTO public.categories (name, slug, description, parent_id, image_url, sort_order, is_active)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING *`,
      [name.trim(), slug.trim(), description || null, parent_id || null, image_url || null, sort_order, is_active]
    );
    return res.status(201).json({ category: rows[0] });
  } catch (err) {
    return next(err);
  }
});

router.patch('/:id', authenticate, requireRole('admin'), async (req, res, next) => {
  try {
    const { name, slug, description, parent_id, image_url, sort_order, is_active } = req.body;
    const { rows } = await db.query(
      `UPDATE public.categories
       SET name = COALESCE($1, name),
           slug = COALESCE($2, slug),
           description = COALESCE($3, description),
           parent_id = $4,
           image_url = COALESCE($5, image_url),
           sort_order = COALESCE($6, sort_order),
           is_active = COALESCE($7, is_active)
       WHERE id = $8
       RETURNING *`,
      [name?.trim() || null, slug?.trim() || null, description ?? null, parent_id ?? null, image_url ?? null, sort_order ?? null, is_active ?? null, req.params.id]
    );
    if (!rows[0]) return res.status(404).json({ error: 'Category not found' });
    return res.json({ category: rows[0] });
  } catch (err) {
    return next(err);
  }
});

router.delete('/:id', authenticate, requireRole('admin'), async (req, res, next) => {
  try {
    const { rowCount } = await db.query('DELETE FROM public.categories WHERE id = $1', [req.params.id]);
    if (rowCount === 0) return res.status(404).json({ error: 'Category not found' });
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
});

module.exports = router;

