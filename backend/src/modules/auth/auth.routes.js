const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const db = require('../../config/db');
const { authenticate, getJwtSecret } = require('../../middleware/auth');

const router = express.Router();

function signToken(user) {
  return jwt.sign({ sub: user.id, role: user.role }, getJwtSecret(), {
    algorithm: 'HS256',
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  });
}

router.post('/register', async (req, res, next) => {
  const client = await db.pool.connect();
  try {
    const {
      full_name,
      email,
      phone_number,
      password,
      role = 'customer',
      business_name,
      business_description,
      business_phone,
      business_email,
      business_address,
    } = req.body;

    if (!full_name || !email || !password) {
      return res.status(400).json({ error: 'full_name, email, and password are required' });
    }
    if (typeof email !== 'string' || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())) {
      return res.status(400).json({ error: 'A valid email address is required' });
    }
    if (typeof password !== 'string' || password.length < 8 || password.length > 128) {
      return res.status(400).json({ error: 'Password must be between 8 and 128 characters' });
    }
    if (!['customer', 'supplier'].includes(role)) {
      return res.status(400).json({ error: 'Self-registration is only allowed for customer or supplier' });
    }
    if (role === 'supplier' && !business_name) {
      return res.status(400).json({ error: 'business_name is required for supplier registration' });
    }

    const passwordHash = await bcrypt.hash(password, 12);

    await client.query('BEGIN');
    const userRes = await client.query(
      `INSERT INTO public.users (full_name, email, phone_number, password_hash, role)
       VALUES ($1, $2, $3, $4, $5::public.user_role)
       RETURNING id, full_name, email, phone_number, role, is_active, created_at`,
      [full_name.trim(), email.trim().toLowerCase(), phone_number || null, passwordHash, role]
    );
    const user = userRes.rows[0];

    let supplierProfile = null;
    if (role === 'supplier') {
      const supRes = await client.query(
        `INSERT INTO public.supplier_profiles
          (user_id, business_name, business_description, business_phone, business_email, business_address, status)
         VALUES ($1, $2, $3, $4, $5, $6, 'pending')
         RETURNING *`,
        [
          user.id,
          business_name.trim(),
          business_description || null,
          business_phone || phone_number || null,
          business_email || email.trim().toLowerCase(),
          business_address || null,
        ]
      );
      supplierProfile = supRes.rows[0];
    }

    await client.query('COMMIT');
    const token = signToken(user);
    return res.status(201).json({ token, user, supplier_profile: supplierProfile });
  } catch (err) {
    await client.query('ROLLBACK');
    if (err.code === '23505') {
      return res.status(409).json({ error: 'Email or phone number is already registered' });
    }
    return next(err);
  } finally {
    client.release();
  }
});

router.post('/login', async (req, res, next) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) {
      return res.status(400).json({ error: 'email and password are required' });
    }

    const { rows } = await db.query(
      `SELECT id, full_name, email, phone_number, password_hash, role, is_active
       FROM public.users WHERE email = $1 LIMIT 1`,
      [email.trim().toLowerCase()]
    );
    const user = rows[0];
    if (!user || !user.password_hash) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }
    if (!user.is_active) {
      return res.status(403).json({ error: 'Account is deactivated' });
    }

    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    let supplierProfile = null;
    if (user.role === 'supplier') {
      const supRes = await db.query(
        'SELECT * FROM public.supplier_profiles WHERE user_id = $1 LIMIT 1',
        [user.id]
      );
      supplierProfile = supRes.rows[0] || null;
    }

    const { password_hash: _ignored, ...safeUser } = user;
    return res.json({
      token: signToken(safeUser),
      user: safeUser,
      supplier_profile: supplierProfile,
    });
  } catch (err) {
    return next(err);
  }
});

router.get('/me', authenticate, async (req, res, next) => {
  try {
    let supplierProfile = null;
    if (req.user.role === 'supplier') {
      const { rows } = await db.query(
        'SELECT * FROM public.supplier_profiles WHERE user_id = $1 LIMIT 1',
        [req.user.id]
      );
      supplierProfile = rows[0] || null;
    }
    return res.json({ user: req.user, supplier_profile: supplierProfile });
  } catch (err) {
    return next(err);
  }
});

router.patch('/me', authenticate, async (req, res, next) => {
  try {
    const { full_name, phone_number, avatar_url } = req.body;
    const { rows } = await db.query(
      `UPDATE public.users
       SET full_name = COALESCE($1, full_name),
           phone_number = COALESCE($2, phone_number),
           avatar_url = COALESCE($3, avatar_url)
       WHERE id = $4
       RETURNING id, full_name, email, phone_number, avatar_url, role, is_active, updated_at`,
      [
        full_name?.trim() || null,
        phone_number?.trim() || null,
        avatar_url?.trim() || null,
        req.user.id,
      ]
    );
    return res.json({ user: rows[0] });
  } catch (err) {
    return next(err);
  }
});

router.post('/change-password', authenticate, async (req, res, next) => {
  try {
    const { new_password } = req.body;
    if (typeof new_password !== 'string' || new_password.length < 8 || new_password.length > 128) {
      return res.status(400).json({ error: 'Password must be between 8 and 128 characters' });
    }
    const passwordHash = await bcrypt.hash(new_password, 12);
    await db.query('UPDATE public.users SET password_hash = $1 WHERE id = $2', [
      passwordHash,
      req.user.id,
    ]);
    return res.json({ success: true });
  } catch (err) {
    return next(err);
  }
});

router.get('/addresses', authenticate, async (req, res, next) => {
  try {
    const { rows } = await db.query(
      'SELECT * FROM public.customer_addresses WHERE customer_id = $1 ORDER BY is_default DESC, created_at DESC',
      [req.user.id]
    );
    return res.json({ addresses: rows });
  } catch (err) {
    return next(err);
  }
});

router.post('/addresses', authenticate, async (req, res, next) => {
  try {
    const { label = 'Home', recipient_name, phone_number, address_line, city, district, delivery_notes, is_default = false } = req.body;
    if (!recipient_name || !phone_number || !address_line) {
      return res.status(400).json({ error: 'recipient_name, phone_number, and address_line are required' });
    }
    if (is_default) {
      await db.query('UPDATE public.customer_addresses SET is_default = FALSE WHERE customer_id = $1', [req.user.id]);
    }
    const { rows } = await db.query(
      `INSERT INTO public.customer_addresses (customer_id, label, recipient_name, phone_number, address_line, city, district, delivery_notes, is_default)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       RETURNING *`,
      [req.user.id, label, recipient_name, phone_number, address_line, city || null, district || null, delivery_notes || null, Boolean(is_default)]
    );
    return res.status(201).json({ address: rows[0] });
  } catch (err) {
    return next(err);
  }
});

router.patch('/addresses/:id', authenticate, async (req, res, next) => {
  try {
    const {
      label,
      recipient_name,
      phone_number,
      address_line,
      city,
      district,
      delivery_notes,
      is_default,
    } = req.body;

    if (recipient_name !== undefined && !String(recipient_name).trim()) {
      return res.status(400).json({ error: 'recipient_name cannot be empty' });
    }
    if (phone_number !== undefined && !String(phone_number).trim()) {
      return res.status(400).json({ error: 'phone_number cannot be empty' });
    }
    if (address_line !== undefined && !String(address_line).trim()) {
      return res.status(400).json({ error: 'address_line cannot be empty' });
    }

    if (is_default === true) {
      await db.query(
        'UPDATE public.customer_addresses SET is_default = FALSE WHERE customer_id = $1 AND id <> $2',
        [req.user.id, req.params.id]
      );
    }

    const { rows } = await db.query(
      `UPDATE public.customer_addresses
       SET label = COALESCE($1, label),
           recipient_name = COALESCE($2, recipient_name),
           phone_number = COALESCE($3, phone_number),
           address_line = COALESCE($4, address_line),
           city = CASE WHEN $5::boolean THEN $6 ELSE city END,
           district = CASE WHEN $7::boolean THEN $8 ELSE district END,
           delivery_notes = CASE WHEN $9::boolean THEN $10 ELSE delivery_notes END,
           is_default = COALESCE($11, is_default)
       WHERE id = $12 AND customer_id = $13
       RETURNING *`,
      [
        label !== undefined ? String(label).trim() || 'Home' : null,
        recipient_name !== undefined ? String(recipient_name).trim() : null,
        phone_number !== undefined ? String(phone_number).trim() : null,
        address_line !== undefined ? String(address_line).trim() : null,
        city !== undefined,
        city !== undefined ? (String(city).trim() || null) : null,
        district !== undefined,
        district !== undefined ? (String(district).trim() || null) : null,
        delivery_notes !== undefined,
        delivery_notes !== undefined ? (String(delivery_notes).trim() || null) : null,
        typeof is_default === 'boolean' ? is_default : null,
        req.params.id,
        req.user.id,
      ]
    );
    if (!rows[0]) {
      return res.status(404).json({ error: 'Address not found' });
    }
    return res.json({ address: rows[0] });
  } catch (err) {
    return next(err);
  }
});

router.delete('/addresses/:id', authenticate, async (req, res, next) => {
  try {
    await db.query('DELETE FROM public.customer_addresses WHERE id = $1 AND customer_id = $2', [req.params.id, req.user.id]);
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
});

module.exports = router;

