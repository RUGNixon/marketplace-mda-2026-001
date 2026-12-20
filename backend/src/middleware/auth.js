const jwt = require('jsonwebtoken');
const db = require('../config/db');

const COMPROMISED_EXAMPLE_SECRET =
  '85aa6f7db7f11a174250aa998029f21669fb229a6ad6d9d4a09b003f8291d424';

function getJwtSecret() {
  const secret = (process.env.JWT_SECRET || '').trim();
  if (!secret) {
    throw new Error('JWT_SECRET environment variable is required');
  }
  if (
    secret.length < 32 ||
    secret.startsWith('replace-with') ||
    secret === COMPROMISED_EXAMPLE_SECRET
  ) {
    throw new Error('JWT_SECRET must be a strong unique secret (at least 32 chars) and not an example value');
  }
  return secret;
}

async function authenticate(req, res, next) {
  try {
    const authHeader = req.headers.authorization || '';
    const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : null;
    if (!token) {
      return res.status(401).json({ error: 'Authentication token required' });
    }

    const decoded = jwt.verify(token, getJwtSecret(), { algorithms: ['HS256'] });
    const { rows } = await db.query(
      'SELECT id, full_name, email, phone_number, role, is_active FROM public.users WHERE id = $1 LIMIT 1',
      [decoded.sub]
    );

    const user = rows[0];
    if (!user || !user.is_active) {
      return res.status(401).json({ error: 'Invalid or inactive user account' });
    }

    req.user = user;
    return next();
  } catch (err) {
    return res.status(401).json({ error: 'Invalid or expired authentication token' });
  }
}

function requireRole(...allowedRoles) {
  return (req, res, next) => {
    if (!req.user || !allowedRoles.includes(req.user.role)) {
      return res.status(403).json({ error: 'Insufficient permissions for this resource' });
    }
    return next();
  };
}

async function attachSupplierProfile(req, res, next) {
  try {
    const { rows } = await db.query(
      'SELECT * FROM public.supplier_profiles WHERE user_id = $1 LIMIT 1',
      [req.user.id]
    );
    if (!rows[0]) {
      return res.status(403).json({ error: 'Supplier profile required' });
    }
    req.supplier = rows[0];
    return next();
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  authenticate,
  requireRole,
  attachSupplierProfile,
  getJwtSecret,
};

