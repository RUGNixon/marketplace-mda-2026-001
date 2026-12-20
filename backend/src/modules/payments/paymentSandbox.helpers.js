const db = require('../../config/db');

const INITIATE_COOLDOWN_MS = 45_000;

function httpError(status, message) {
  const err = new Error(message);
  err.status = status;
  return err;
}

async function getCustomerOrder(orderId, userId) {
  const { rows } = await db.query(
    'SELECT * FROM public.orders WHERE id = $1 AND customer_id = $2 LIMIT 1',
    [orderId, userId]
  );
  if (!rows[0]) {
    throw httpError(404, 'Order not found for this customer account.');
  }
  if (rows[0].overall_status === 'cancelled') {
    throw httpError(400, 'Cannot pay for a cancelled order.');
  }
  return rows[0];
}

async function getLatestOrderPayment(orderId) {
  const { rows } = await db.query(
    'SELECT * FROM public.payments WHERE order_id = $1 ORDER BY created_at DESC LIMIT 1',
    [orderId]
  );
  return rows[0] || null;
}

function isWithinInitiateCooldown(existingPayment, provider, payerPhone) {
  if (!existingPayment) return false;
  if (existingPayment.provider !== provider) return false;
  if (existingPayment.status !== 'waiting_for_approval') return false;
  if (existingPayment.payer_phone !== payerPhone) return false;
  if (!existingPayment.updated_at) return false;
  return Date.now() - new Date(existingPayment.updated_at).getTime() < INITIATE_COOLDOWN_MS;
}

function verifyGatewayAmountAndCurrency({
  remoteAmount,
  remoteCurrency,
  expectedAmount,
  expectedCurrency,
}) {
  if (remoteAmount !== undefined && remoteAmount !== null && remoteAmount !== '') {
    const parsed = Number(remoteAmount);
    if (!Number.isFinite(parsed) || Math.abs(parsed - Number(expectedAmount)) >= 0.01) {
      throw httpError(502, 'Payment verification failed: gateway amount mismatch.');
    }
  }
  if (remoteCurrency !== undefined && remoteCurrency !== null && remoteCurrency !== '') {
    if (String(remoteCurrency).toUpperCase() !== String(expectedCurrency).toUpperCase()) {
      throw httpError(502, 'Payment verification failed: gateway currency mismatch.');
    }
  }
}

async function savePaymentAndSyncOrder({
  provider,
  order,
  payerPhone,
  status,
  internalReference,
  externalReference,
  payload,
}) {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');

    // Lock the order row so concurrent requests serialize cleanly
    const lockedOrderRes = await client.query(
      'SELECT id, payment_status FROM public.orders WHERE id = $1 FOR UPDATE',
      [order.id]
    );
    const lockedOrder = lockedOrderRes.rows[0];
    if (lockedOrder && lockedOrder.payment_status === 'successful' && status !== 'successful') {
      await client.query('ROLLBACK');
      throw httpError(409, 'Order payment is already completed.');
    }

    const existing = await client.query(
      'SELECT id, status FROM public.payments WHERE order_id = $1 ORDER BY created_at DESC LIMIT 1 FOR UPDATE',
      [order.id]
    );

    if (existing.rows[0]) {
      if (existing.rows[0].status !== 'successful') {
        await client.query(
          `UPDATE public.payments
           SET internal_reference = $1,
               external_reference = COALESCE($2, external_reference),
               provider = $3::public.payment_provider,
               payer_phone = $4,
               amount = $5,
               currency = $6,
               status = $7::public.payment_status,
               raw_webhook_payload = $8::jsonb,
               updated_at = NOW()
           WHERE id = $9 AND status <> 'successful'::public.payment_status`,
          [
            internalReference,
            externalReference || null,
            provider,
            payerPhone,
            order.total_amount,
            order.currency,
            status,
            JSON.stringify(payload || {}),
            existing.rows[0].id,
          ]
        );
      }
    } else {
      await client.query(
        `INSERT INTO public.payments (
           order_id, internal_reference, external_reference, provider,
           payer_phone, amount, currency, status, raw_webhook_payload
         ) VALUES ($1, $2, $3, $4::public.payment_provider, $5, $6, $7, $8::public.payment_status, $9::jsonb)`,
        [
          order.id,
          internalReference,
          externalReference || null,
          provider,
          payerPhone,
          order.total_amount,
          order.currency,
          status,
          JSON.stringify(payload || {}),
        ]
      );
    }

    await client.query(
      `UPDATE public.orders
       SET payment_provider = $1::public.payment_provider,
           payment_status = $2::public.payment_status,
           updated_at = NOW()
       WHERE id = $3 AND payment_status <> 'successful'::public.payment_status`,
      [provider, status, order.id]
    );

    await client.query('COMMIT');
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

function buildSandboxResponse({
  provider,
  mode,
  status,
  order,
  payerPhone,
  internalReference,
  externalReference,
  message,
}) {
  return {
    provider,
    mode,
    status,
    order_id: order.id,
    order_number: order.order_number,
    amount: Number(order.total_amount),
    currency: order.currency,
    payer_phone: payerPhone,
    internal_reference: internalReference,
    external_reference: externalReference || null,
    message,
  };
}

module.exports = {
  httpError,
  getCustomerOrder,
  getLatestOrderPayment,
  isWithinInitiateCooldown,
  verifyGatewayAmountAndCurrency,
  savePaymentAndSyncOrder,
  buildSandboxResponse,
};
