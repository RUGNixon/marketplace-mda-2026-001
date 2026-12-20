const crypto = require('crypto');
const db = require('../../config/db');

function httpError(status, message) {
  const err = new Error(message);
  err.status = status;
  return err;
}

function getMomoConfig() {
  const targetEnv = (process.env.MOMO_TARGET_ENVIRONMENT || 'sandbox').trim().toLowerCase();
  const allowSimulation =
    targetEnv === 'sandbox' &&
    String(process.env.MOMO_ALLOW_SANDBOX_SIMULATION || 'true').toLowerCase() !== 'false';
  const baseUrl = (process.env.MOMO_BASE_URL || 'https://sandbox.momodeveloper.mtn.com').replace(/\/+$/, '');
  const subscriptionKey = (process.env.MOMO_SUBSCRIPTION_KEY || '').trim();
  const apiUser = (process.env.MOMO_API_USER || '').trim();
  const apiKey = (process.env.MOMO_API_KEY || '').trim();
  const callbackUrl = (process.env.MOMO_CALLBACK_URL || '').trim();

  return {
    targetEnv,
    allowSimulation,
    baseUrl,
    subscriptionKey,
    apiUser,
    apiKey,
    callbackUrl,
    hasLiveSandboxCredentials: Boolean(subscriptionKey && apiUser && apiKey),
  };
}

function normalizeMsisdn(rawPhone) {
  const digits = String(rawPhone || '').replace(/\D/g, '');
  let normalized = digits;
  if (digits.length === 10 && digits.startsWith('07')) {
    normalized = `250${digits.slice(1)}`;
  } else if (digits.length === 9 && digits.startsWith('7')) {
    normalized = `250${digits}`;
  }
  if (normalized.length < 8 || normalized.length > 15) {
    throw httpError(400, 'Please enter a valid MTN Mobile Money phone number (8-15 digits).');
  }
  return normalized;
}

async function fetchMomoAccessToken(cfg) {
  const auth = Buffer.from(`${cfg.apiUser}:${cfg.apiKey}`).toString('base64');
  const res = await fetch(`${cfg.baseUrl}/collection/token/`, {
    method: 'POST',
    headers: {
      Authorization: `Basic ${auth}`,
      'Ocp-Apim-Subscription-Key': cfg.subscriptionKey,
    },
  });

  if (!res.ok) {
    const body = await res.text();
    throw httpError(502, `MTN MoMo auth failed (${res.status}): ${body || 'upstream error'}`);
  }
  const data = await res.json();
  if (!data.access_token) {
    throw httpError(502, 'MTN MoMo auth did not return an access token.');
  }
  return data.access_token;
}

async function callMomoRequestToPay(cfg, token, { internalReference, order, payerPhone }) {
  const sandboxCurrency = cfg.targetEnv === 'sandbox' ? 'EUR' : order.currency;
  const numericAmount = Number(order.total_amount);
  const formattedAmount = Number.isInteger(numericAmount)
    ? String(numericAmount)
    : numericAmount.toFixed(2);

  const headers = {
    Authorization: `Bearer ${token}`,
    'X-Reference-Id': internalReference,
    'X-Target-Environment': cfg.targetEnv,
    'Ocp-Apim-Subscription-Key': cfg.subscriptionKey,
    'Content-Type': 'application/json',
  };
  if (cfg.callbackUrl) {
    headers['X-Callback-Url'] = cfg.callbackUrl;
  }

  const res = await fetch(`${cfg.baseUrl}/collection/v1_0/requesttopay`, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      amount: formattedAmount,
      currency: sandboxCurrency,
      externalId: order.order_number,
      payer: {
        partyIdType: 'MSISDN',
        partyId: payerPhone,
      },
      payerMessage: `Payment for order ${order.order_number}`,
      payeeNote: `Marketplace order ${order.order_number}`,
    }),
  });

  if (res.status !== 202 && !res.ok) {
    const body = await res.text();
    throw httpError(502, `MTN MoMo request-to-pay failed (${res.status}): ${body || 'upstream error'}`);
  }
}

async function callMomoPaymentStatus(cfg, token, referenceId) {
  const res = await fetch(`${cfg.baseUrl}/collection/v1_0/requesttopay/${referenceId}`, {
    method: 'GET',
    headers: {
      Authorization: `Bearer ${token}`,
      'X-Target-Environment': cfg.targetEnv,
      'Ocp-Apim-Subscription-Key': cfg.subscriptionKey,
    },
  });

  if (!res.ok) {
    const body = await res.text();
    throw httpError(502, `MTN MoMo status check failed (${res.status}): ${body || 'upstream error'}`);
  }
  return res.json();
}

function mapMtnStatusToInternal(rawStatus) {
  const upper = String(rawStatus || '').toUpperCase();
  if (upper === 'SUCCESSFUL') return 'successful';
  if (['FAILED', 'REJECTED', 'EXPIRED', 'TIMEOUT'].includes(upper)) return 'failed';
  return 'waiting_for_approval';
}

async function savePaymentAndSyncOrder({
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

    const existing = await client.query(
      'SELECT id FROM public.payments WHERE order_id = $1 ORDER BY created_at DESC LIMIT 1',
      [order.id]
    );

    if (existing.rows[0]) {
      await client.query(
        `UPDATE public.payments
         SET internal_reference = $1,
             external_reference = COALESCE($2, external_reference),
             provider = 'mtn_momo'::public.payment_provider,
             payer_phone = $3,
             amount = $4,
             currency = $5,
             status = $6::public.payment_status,
             raw_webhook_payload = $7::jsonb,
             updated_at = NOW()
         WHERE id = $8`,
        [
          internalReference,
          externalReference || null,
          payerPhone,
          order.total_amount,
          order.currency,
          status,
          JSON.stringify(payload || {}),
          existing.rows[0].id,
        ]
      );
    } else {
      await client.query(
        `INSERT INTO public.payments (
           order_id, internal_reference, external_reference, provider,
           payer_phone, amount, currency, status, raw_webhook_payload
         ) VALUES ($1, $2, $3, 'mtn_momo'::public.payment_provider, $4, $5, $6, $7::public.payment_status, $8::jsonb)`,
        [
          order.id,
          internalReference,
          externalReference || null,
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
       SET payment_provider = 'mtn_momo'::public.payment_provider,
           payment_status = $1::public.payment_status,
           updated_at = NOW()
       WHERE id = $2`,
      [status, order.id]
    );

    await client.query('COMMIT');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

function buildResponse({ mode, status, order, payerPhone, internalReference, externalReference, message }) {
  return {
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

async function getCustomerOrder(orderId, userId) {
  const { rows } = await db.query(
    'SELECT * FROM public.orders WHERE id = $1 AND customer_id = $2 LIMIT 1',
    [orderId, userId]
  );
  if (!rows[0]) {
    throw httpError(404, 'Order not found for this customer account.');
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

async function initiateMomoSandbox({ userId, orderId, payerPhone }) {
  const cfg = getMomoConfig();
  const normalizedPhone = normalizeMsisdn(payerPhone);
  const order = await getCustomerOrder(orderId, userId);

  if (order.payment_status === 'refunded') {
    throw httpError(409, 'This order has already been refunded.');
  }

  const existingPayment = await getLatestOrderPayment(order.id);
  if (order.payment_status === 'successful' && existingPayment) {
    const mode = existingPayment.raw_webhook_payload?.mode || (cfg.hasLiveSandboxCredentials ? 'mtn_sandbox' : 'sandbox_simulator');
    return buildResponse({
      mode,
      status: 'successful',
      order,
      payerPhone: existingPayment.payer_phone || normalizedPhone,
      internalReference: existingPayment.internal_reference,
      externalReference: existingPayment.external_reference,
      message: 'This order is already paid.',
    });
  }

  if (!cfg.hasLiveSandboxCredentials && !cfg.allowSimulation) {
    throw httpError(503, 'MTN MoMo API credentials are not configured and sandbox simulation is disabled.');
  }

  const internalReference = crypto.randomUUID();
  const mode = cfg.hasLiveSandboxCredentials ? 'mtn_sandbox' : 'sandbox_simulator';

  if (mode === 'mtn_sandbox') {
    const token = await fetchMomoAccessToken(cfg);
    await callMomoRequestToPay(cfg, token, {
      internalReference,
      order,
      payerPhone: normalizedPhone,
    });
  }

  await savePaymentAndSyncOrder({
    order,
    payerPhone: normalizedPhone,
    status: 'waiting_for_approval',
    internalReference,
    externalReference: null,
    payload: {
      mode,
      environment: cfg.targetEnv,
      initiated_at: new Date().toISOString(),
      msisdn: normalizedPhone,
    },
  });

  const message =
    mode === 'mtn_sandbox'
      ? `MTN MoMo sandbox prompt sent for ${normalizedPhone}. Approve on sandbox or tap Check Status.`
      : `Sandbox MoMo prompt ready for ${normalizedPhone}. Use Check Status or Approve/Decline in the sandbox widget.`;

  return buildResponse({
    mode,
    status: 'waiting_for_approval',
    order,
    payerPhone: normalizedPhone,
    internalReference,
    externalReference: null,
    message,
  });
}

async function checkMomoSandboxStatus({ userId, orderId }) {
  const cfg = getMomoConfig();
  const order = await getCustomerOrder(orderId, userId);
  const payment = await getLatestOrderPayment(order.id);

  if (!payment) {
    throw httpError(404, 'No MTN MoMo payment request found for this order yet.');
  }

  const storedMode = payment.raw_webhook_payload?.mode;
  let mode = storedMode || (cfg.hasLiveSandboxCredentials ? 'mtn_sandbox' : 'sandbox_simulator');
  let nextStatus = payment.status;
  let externalReference = payment.external_reference;
  let message =
    nextStatus === 'successful'
      ? 'Payment confirmed via MTN MoMo Sandbox.'
      : nextStatus === 'failed'
        ? 'MTN MoMo payment was declined or failed.'
        : 'Waiting for customer approval on MTN MoMo.';

  if (nextStatus === 'waiting_for_approval' && mode === 'mtn_sandbox' && cfg.hasLiveSandboxCredentials) {
    const token = await fetchMomoAccessToken(cfg);
    const remote = await callMomoPaymentStatus(cfg, token, payment.internal_reference);
    nextStatus = mapMtnStatusToInternal(remote.status);
    externalReference = remote.financialTransactionId || externalReference;

    if (nextStatus !== payment.status || externalReference !== payment.external_reference) {
      await savePaymentAndSyncOrder({
        order,
        payerPhone: payment.payer_phone || order.delivery_phone,
        status: nextStatus,
        internalReference: payment.internal_reference,
        externalReference,
        payload: {
          ...(payment.raw_webhook_payload || {}),
          mode,
          last_polled_at: new Date().toISOString(),
          mtn_response: remote,
        },
      });
    }

    if (nextStatus === 'successful') {
      message = 'Payment approved by MTN MoMo Sandbox.';
    } else if (nextStatus === 'failed') {
      message = `MTN MoMo Sandbox reported failure${remote.reason ? `: ${remote.reason}` : '.'}`;
    } else {
      message = 'MTN MoMo Sandbox still reports PENDING approval.';
    }
  } else if (nextStatus === 'waiting_for_approval' && mode !== 'mtn_sandbox') {
    mode = 'sandbox_simulator';
  }

  return buildResponse({
    mode,
    status: nextStatus,
    order,
    payerPhone: payment.payer_phone || order.delivery_phone,
    internalReference: payment.internal_reference,
    externalReference,
    message,
  });
}

async function simulateMomoSandboxConfirm({ userId, orderId, outcome }) {
  const cfg = getMomoConfig();
  if (cfg.targetEnv !== 'sandbox' || !cfg.allowSimulation) {
    throw httpError(403, 'Sandbox payment simulation is disabled outside sandbox mode.');
  }
  if (outcome !== 'successful' && outcome !== 'failed') {
    throw httpError(400, "outcome must be 'successful' or 'failed'.");
  }

  const order = await getCustomerOrder(orderId, userId);
  const payment = await getLatestOrderPayment(order.id);
  if (!payment) {
    throw httpError(404, 'Initiate an MTN MoMo payment before simulating an outcome.');
  }

  if (order.payment_status === 'successful') {
    if (outcome === 'failed') {
      throw httpError(409, 'Completed payments cannot be reverted to failed.');
    }
    return buildResponse({
      mode: 'sandbox_simulator',
      status: 'successful',
      order,
      payerPhone: payment.payer_phone || order.delivery_phone,
      internalReference: payment.internal_reference,
      externalReference: payment.external_reference,
      message: 'Payment is already confirmed.',
    });
  }

  const externalReference =
    outcome === 'successful'
      ? payment.external_reference || `MOMO-SBX-${Date.now()}`
      : payment.external_reference;

  await savePaymentAndSyncOrder({
    order,
    payerPhone: payment.payer_phone || order.delivery_phone,
    status: outcome,
    internalReference: payment.internal_reference,
    externalReference,
    payload: {
      ...(payment.raw_webhook_payload || {}),
      mode: 'sandbox_simulator',
      simulated_outcome: outcome,
      simulated_at: new Date().toISOString(),
    },
  });

  return buildResponse({
    mode: 'sandbox_simulator',
    status: outcome,
    order,
    payerPhone: payment.payer_phone || order.delivery_phone,
    internalReference: payment.internal_reference,
    externalReference,
    message:
      outcome === 'successful'
        ? 'Sandbox MoMo payment approved and order marked paid.'
        : 'Sandbox MoMo payment declined. You can retry checkout payment.',
  });
}

module.exports = {
  initiateMomoSandbox,
  checkMomoSandboxStatus,
  simulateMomoSandboxConfirm,
};

