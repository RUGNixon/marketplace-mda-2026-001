const crypto = require('crypto');
const {
  httpError,
  getCustomerOrder,
  getLatestOrderPayment,
  isWithinInitiateCooldown,
  verifyGatewayAmountAndCurrency,
  savePaymentAndSyncOrder,
  buildSandboxResponse,
} = require('./paymentSandbox.helpers');

function getMomoConfig() {
  const targetEnv = (process.env.MOMO_TARGET_ENVIRONMENT || 'sandbox').trim().toLowerCase();
  const isProd = (process.env.NODE_ENV || '').trim().toLowerCase() === 'production';
  const baseUrl = (process.env.MOMO_BASE_URL || 'https://sandbox.momodeveloper.mtn.com').replace(/\/+$/, '');
  const subscriptionKey = (process.env.MOMO_SUBSCRIPTION_KEY || '').trim();
  const apiUser = (process.env.MOMO_API_USER || '').trim();
  const apiKey = (process.env.MOMO_API_KEY || '').trim();
  const callbackUrl = (process.env.MOMO_CALLBACK_URL || '').trim();
  const hasLiveSandboxCredentials = Boolean(subscriptionKey && apiUser && apiKey);

  // Strictly opt-in (`=== 'true'`) and automatically disabled if live credentials exist or in production
  const allowSimulation =
    !hasLiveSandboxCredentials &&
    !isProd &&
    targetEnv === 'sandbox' &&
    String(process.env.MOMO_ALLOW_SANDBOX_SIMULATION || 'false').trim().toLowerCase() === 'true';

  return {
    targetEnv,
    allowSimulation,
    baseUrl,
    subscriptionKey,
    apiUser,
    apiKey,
    callbackUrl,
    hasLiveSandboxCredentials,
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

function formatChargeAmount(totalAmount) {
  const numericAmount = Number(totalAmount);
  return Number.isInteger(numericAmount) ? numericAmount : Number(numericAmount.toFixed(2));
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
    throw httpError(502, `MTN MoMo authentication failed (${res.status}).`);
  }
  const data = await res.json();
  if (!data.access_token) {
    throw httpError(502, 'MTN MoMo auth did not return an access token.');
  }
  return data.access_token;
}

async function callMomoRequestToPay(cfg, token, { referenceId, order, payerPhone }) {
  const gatewayCurrency = cfg.targetEnv === 'sandbox' ? 'EUR' : order.currency;
  const amount = formatChargeAmount(order.total_amount);

  const headers = {
    Authorization: `Bearer ${token}`,
    'X-Reference-Id': referenceId,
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
      amount: String(amount),
      currency: gatewayCurrency,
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
    throw httpError(502, `MTN MoMo request-to-pay rejected (${res.status}).`);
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
    throw httpError(502, `MTN MoMo status check failed (${res.status}).`);
  }
  return res.json();
}

function mapMtnStatusToInternal(rawStatus) {
  const upper = String(rawStatus || '').toUpperCase();
  if (upper === 'SUCCESSFUL') return 'successful';
  if (['FAILED', 'REJECTED', 'EXPIRED', 'TIMEOUT'].includes(upper)) return 'failed';
  return 'waiting_for_approval';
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
    return buildSandboxResponse({
      provider: 'mtn_momo',
      mode,
      status: 'successful',
      order,
      payerPhone: existingPayment.payer_phone || normalizedPhone,
      internalReference: existingPayment.internal_reference,
      externalReference: existingPayment.external_reference,
      message: 'This order is already paid.',
    });
  }

  if (isWithinInitiateCooldown(existingPayment, 'mtn_momo', normalizedPhone)) {
    const mode = existingPayment.raw_webhook_payload?.mode || (cfg.hasLiveSandboxCredentials ? 'mtn_sandbox' : 'sandbox_simulator');
    return buildSandboxResponse({
      provider: 'mtn_momo',
      mode,
      status: 'waiting_for_approval',
      order,
      payerPhone: existingPayment.payer_phone,
      internalReference: existingPayment.internal_reference,
      externalReference: existingPayment.external_reference,
      message: `Payment prompt already active for ${normalizedPhone}. Please approve or check status.`,
    });
  }

  if (!cfg.hasLiveSandboxCredentials && !cfg.allowSimulation) {
    throw httpError(503, 'MTN MoMo API credentials are not configured and sandbox simulation is disabled.');
  }

  const referenceId = crypto.randomUUID();
  const internalReference =
    existingPayment?.internal_reference || `MOMO-${order.order_number}-${referenceId.slice(0, 8)}`;
  const mode = cfg.hasLiveSandboxCredentials ? 'mtn_sandbox' : 'sandbox_simulator';

  if (mode === 'mtn_sandbox') {
    const token = await fetchMomoAccessToken(cfg);
    await callMomoRequestToPay(cfg, token, {
      referenceId,
      order,
      payerPhone: normalizedPhone,
    });
  }

  await savePaymentAndSyncOrder({
    provider: 'mtn_momo',
    order,
    payerPhone: normalizedPhone,
    status: 'waiting_for_approval',
    internalReference,
    externalReference: referenceId,
    payload: {
      provider: 'mtn_momo',
      mode,
      environment: cfg.targetEnv,
      initiated_at: new Date().toISOString(),
      msisdn: normalizedPhone,
    },
  });

  const message =
    mode === 'mtn_sandbox'
      ? `MTN MoMo prompt sent for ${normalizedPhone}. Approve on device or tap Check Status.`
      : `Sandbox MoMo prompt ready for ${normalizedPhone}. Use Check Status or Approve/Decline in the sandbox widget.`;

  return buildSandboxResponse({
    provider: 'mtn_momo',
    mode,
    status: 'waiting_for_approval',
    order,
    payerPhone: normalizedPhone,
    internalReference,
    externalReference: referenceId,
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
      ? 'Payment confirmed via MTN MoMo.'
      : nextStatus === 'failed'
        ? 'MTN MoMo payment was declined or failed.'
        : 'Waiting for customer approval on MTN MoMo.';

  if (
    nextStatus === 'waiting_for_approval' &&
    mode === 'mtn_sandbox' &&
    cfg.hasLiveSandboxCredentials &&
    payment.external_reference
  ) {
    const token = await fetchMomoAccessToken(cfg);
    const remote = await callMomoPaymentStatus(cfg, token, payment.external_reference);
    nextStatus = mapMtnStatusToInternal(remote.status);

    if (nextStatus === 'successful') {
      verifyGatewayAmountAndCurrency({
        remoteAmount: remote.amount,
        remoteCurrency: remote.currency,
        expectedAmount: formatChargeAmount(order.total_amount),
        expectedCurrency: cfg.targetEnv === 'sandbox' ? 'EUR' : order.currency,
      });
    }

    externalReference = remote.financialTransactionId || externalReference;

    if (nextStatus !== payment.status || externalReference !== payment.external_reference) {
      await savePaymentAndSyncOrder({
        provider: 'mtn_momo',
        order,
        payerPhone: payment.payer_phone || order.delivery_phone,
        status: nextStatus,
        internalReference: payment.internal_reference,
        externalReference,
        payload: {
          ...(payment.raw_webhook_payload || {}),
          provider: 'mtn_momo',
          mode,
          last_polled_at: new Date().toISOString(),
          mtn_response: remote,
        },
      });
    }

    if (nextStatus === 'successful') {
      message = 'Payment approved by MTN MoMo.';
    } else if (nextStatus === 'failed') {
      message = `MTN MoMo reported failure${remote.reason ? `: ${remote.reason}` : '.'}`;
    } else {
      message = 'MTN MoMo still reports PENDING approval.';
    }
  } else if (nextStatus === 'waiting_for_approval' && mode !== 'mtn_sandbox') {
    mode = 'sandbox_simulator';
  }

  return buildSandboxResponse({
    provider: 'mtn_momo',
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
  if (!cfg.allowSimulation) {
    throw httpError(403, 'Sandbox payment simulation is disabled.');
  }
  if (outcome !== 'successful' && outcome !== 'failed') {
    throw httpError(400, "outcome must be 'successful' or 'failed'.");
  }

  const order = await getCustomerOrder(orderId, userId);
  const payment = await getLatestOrderPayment(order.id);
  if (!payment) {
    throw httpError(404, 'Initiate an MTN MoMo payment before simulating an outcome.');
  }
  if (payment.raw_webhook_payload?.mode === 'mtn_sandbox') {
    throw httpError(403, 'Cannot simulate outcome for a live gateway payment request.');
  }

  if (order.payment_status === 'successful') {
    if (outcome === 'failed') {
      throw httpError(409, 'Completed payments cannot be reverted to failed.');
    }
    return buildSandboxResponse({
      provider: 'mtn_momo',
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
    provider: 'mtn_momo',
    order,
    payerPhone: payment.payer_phone || order.delivery_phone,
    status: outcome,
    internalReference: payment.internal_reference,
    externalReference,
    payload: {
      ...(payment.raw_webhook_payload || {}),
      provider: 'mtn_momo',
      mode: 'sandbox_simulator',
      simulated_outcome: outcome,
      simulated_at: new Date().toISOString(),
    },
  });

  return buildSandboxResponse({
    provider: 'mtn_momo',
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
