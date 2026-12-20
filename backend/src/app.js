const express = require('express');
const cors = require('cors');

const { securityHeaders, buildCorsOptions, createRateLimiter } = require('./middleware/security');
const authRoutes = require('./modules/auth/auth.routes');
const suppliersRoutes = require('./modules/suppliers/suppliers.routes');
const categoriesRoutes = require('./modules/categories/categories.routes');
const productsRoutes = require('./modules/products/products.routes');
const cartRoutes = require('./modules/cart/cart.routes');
const ordersRoutes = require('./modules/orders/orders.routes');
const notificationsRoutes = require('./modules/notifications/notifications.routes');

const app = express();
app.disable('x-powered-by');

app.use(securityHeaders);
app.use(cors(buildCorsOptions()));
app.use(express.json({ limit: '1mb' }));

const authLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 25,
  keyPrefix: 'auth',
  message: 'Too many authentication attempts. Please wait 15 minutes and try again.',
});

const paymentLimiter = createRateLimiter({
  windowMs: 5 * 60 * 1000,
  max: 20,
  keyPrefix: 'pay',
  message: 'Too many payment requests. Please wait a few minutes before retrying.',
});

app.get('/api/health', (_req, res) => {
  res.json({ status: 'ok', service: 'marketplace-backend' });
});

app.use('/api/auth/login', authLimiter);
app.use('/api/auth/register', authLimiter);
app.use('/api/orders/me/:orderId/pay', paymentLimiter);

app.use('/api/auth', authRoutes);
app.use('/api/suppliers', suppliersRoutes);
app.use('/api/categories', categoriesRoutes);
app.use('/api/products', productsRoutes);
app.use('/api/cart', cartRoutes);
app.use('/api/orders', ordersRoutes);
app.use('/api/notifications', notificationsRoutes);

app.use((err, _req, res, _next) => {
  const status = Number.isInteger(err.status) ? err.status : 500;
  if (status >= 500) {
    console.error('[express-error]', err);
  }
  res.status(status).json({
    error: status >= 500 ? 'Internal server error' : err.message || 'Request failed',
  });
});

module.exports = app;
