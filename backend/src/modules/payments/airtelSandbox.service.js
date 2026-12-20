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

function getAirtelConfig() {
  const targetEnv = (process.env.AIRTEL_ENV || 'sandbox').trim().toLowerCase();
  const isProd = (process.env.NODE_ENV || '').trim().toLowerCase() === 'production';
  const baseUrl = (process.env.AIRTEL_BASE_URL || 'https://openapiuat.airtel.africa').replace(/\/+$/, '');
  const clientId = (process.env.AIRTEL_CLIENT_ID || '').trim();
  const clientSecret = (process.env.AIRTEL_CLIENT_SECRET || '').trim();
  const country = (process.env.AIRTEL_COUNTRY || 'RW').trim().toUpperCase();
  const currency = (process.env.AIRTEL_CURRENCY || '').trim().toUpperCase();
  const hasLiveCredentials = Boolean(clientId && clientSecret);

  // Strictly opt-in (`=== 'true'`) and automatically disabled if live credentials exist or in production
  const allowSimulation =
    !hasLiveCredentials &&
    !isProd &&
    targetEnv === 'sandbox' &&
    String(process.env.AIRTEL_ALLOW_SANDBOX_SIMULATION || 'false').trim().toLowerCase() === 'true';

  return {
    targetEnv,
    allowSimulation,
    baseUrl,
    clientId,
    clientSecret,
    country,
    currency,
    hasLiveCredentials,
  };
}

function normalizeAirtelPhone(rawPhone) {
  const digits = String(rawPhone || '').replace(/\D/g, '');
  if (digits.length < 8 || digits.length > 15) {
    throw httpError(400, 'Please enter a valid Airtel Money phone number (8-15 digits).');
  }
  if (digits.startsWith('250') && digits.length === 12) {
    return { display: digits, localMsisdn: digits.slice(3) };
  }
  if (digits.startsWith('0') && digits.length === 10) {
    return { display: `250${digits.slice(1)}`, localMsisdn: digits.slice(1) };
  }
  if (digits.length === 9 && digits.startsWith('7')) {
    return { display: `250${digits}`, localMsisdn: digits };
  }
  return { display: digits, localMsisdn: digits };
}

function mapAirtelStatus(rawCode) {
  const code = String(rawCode || '').toUpperCase();
  if (code === 'TS' || code === 'SUCCESS' || code === 'SUCCESSFUL') return 'successful';
  if (['TF', 'TE', 'FAILED', 'EXPIRED'].includes(code)) return 'failed';
  return 'waiting_for_approval';
}

function formatChargeAmount(totalAmount) {
  return Math.max(1, Math.round(Number(totalAmount)));
}

async function fetchAirtelAccessToken(cfg) {
  const res = await fetch(`${cfg.baseUrl}/auth/oauth2/token`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: '*/*',
    },
    body: JSON.stringify({
      client_id: cfg.clientId,
      client_secret: cfg.clientSecret,
      grant_type: 'client_credentials',
    }),
  });

  if (!res.ok) {
    throw httpError(502, `Airtel authentication failed (${res.status}).`);
  }
  const data = await res.json();
  if (!data.access_token) {
    throw httpError(502, 'Airtel auth did not return an access token.');
  }
  return data.access_token;
}

async function callAirtelCollection(cfg, token, { order, localMsisdn, transactionId }) {
  const currency = cfg.currency || order.currency || 'RWF';
  const amount = formatChargeAmount(order.total_amount);

  const res = await fetch(`${cfg.baseUrl}/merchant/v1/payments/`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: '*/*',
      Authorization: `Bearer ${token}`,
      'X-Country': cfg.country,
      'X-Currency': currency,
    },
    body: JSON.stringify({
      reference: order.order_number,
      subscriber: {
        country: cfg.country,
        currency,
        msisdn: localMsisdn,
      },
      transaction: {
        amount,
        country: cfg.country,
        currency,
        id: transactionId,
      },
    }),
  });

  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw httpError(502, `Airtel collection failed (${res.status}).`);
  }
  return data;
}

async function callAirtelStatus(cfg, token, { order, transactionId }) {
  const currency = cfg.currency || order.currency || 'RWF';
  const res = await fetch(`${cfg.baseUrl}/standard/v1/payments/${transactionId}`, {
    method: 'GET',
    headers: {
      Accept: '*/*',
      Authorization: `Bearer ${token}`,
      'X-Country': cfg.country,
      'X-Currency': currency,
    },
  });

  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw httpError(502, `Airtel status check failed (${res.status}).`);
  }
  return data;
}

async function initiateAirtelSandbox({ userId, orderId, payerPhone }) {
  const cfg = getAirtelConfig();
  const parsedPhone = normalizeAirtelPhone(payerPhone);
  const order = await getCustomerOrder(orderId, userId);

  if (order.payment_status === 'refunded') {
    throw httpError(409, 'This order has already been refunded.');
  }

  const existingPayment = await getLatestOrderPayment(order.id);
  if (order.payment_status === 'successful' && existingPayment) {
    const mode =
      existingPayment.raw_webhook_payload?.mode ||
      (cfg.hasLiveCredentials ? 'airtel_sandbox' : 'sandbox_simulator');
    return buildSandboxResponse({
      provider: 'airtel_money',
      mode,
      status: 'successful',
      order,
      payerPhone: existingPayment.payer_phone || parsedPhone.display,
      internalReference: existingPayment.internal_reference,
      externalReference: existingPayment.external_reference,
      message: 'This order is already paid.',
    });
  }

  if (isWithinInitiateCooldown(existingPayment, 'airtel_money', parsedPhone.display)) {
    const mode =
      existingPayment.raw_webhook_payload?.mode ||
      (cfg.hasLiveCredentials ? 'airtel_sandbox' : 'sandbox_simulator');
    return buildSandboxResponse({
      provider: 'airtel_money',
      mode,
      status: 'waiting_for_approval',
      order,
      payerPhone: existingPayment.payer_phone,
      internalReference: existingPayment.internal_reference,
      externalReference: existingPayment.external_reference,
      message: `Payment prompt already active for ${parsedPhone.display}. Please approve or check status.`,
    });
  }

  if (!cfg.hasLiveCredentials && !cfg.allowSimulation) {
    throw httpError(503, 'Airtel Money credentials are not configured and sandbox simulation is disabled.');
  }

  const txId = crypto.randomUUID().replace(/-/g, '').slice(0, 24);
  const internalReference =
    existingPayment?.internal_reference || `AIRTEL-${order.order_number}-${txId.slice(0, 8)}`;

  let nextStatus = 'waiting_for_approval';
  const mode = cfg.hasLiveCredentials ? 'airtel_sandbox' : 'sandbox_simulator';
  const expectedCurrency = cfg.currency || order.currency || 'RWF';
  let message = `Airtel Money sandbox prompt ready for ${parsedPhone.display}. Use Check Status or Approve/Decline.`;
  let payload = {
    sandbox: cfg.targetEnv === 'sandbox',
    provider: 'airtel_money',
    mode,
    msisdn: parsedPhone.display,
    local_msisdn: parsedPhone.localMsisdn,
    initiated_at: new Date().toISOString(),
  };

  if (mode === 'airtel_sandbox') {
    const token = await fetchAirtelAccessToken(cfg);
    const remote = await callAirtelCollection(cfg, token, {
      order,
      localMsisdn: parsedPhone.localMsisdn,
      transactionId: txId,
    });
    nextStatus = mapAirtelStatus(remote?.data?.transaction?.status);
    if (nextStatus === 'successful') {
      verifyGatewayAmountAndCurrency({
        remoteAmount: remote?.data?.transaction?.amount,
        remoteCurrency: remote?.data?.transaction?.currency,
        expectedAmount: formatChargeAmount(order.total_amount),
        expectedCurrency,
      });
    }
    message = remote?.status?.message
      ? `Airtel: ${remote.status.message}`
      : `Airtel USSD prompt sent for ${parsedPhone.display}.`;
    payload = {
      sandbox: cfg.targetEnv === 'sandbox',
      provider: 'airtel_money',
      mode,
      airtel_response: remote,
    };
  } else if (parsedPhone.display.endsWith('0000')) {
    nextStatus = 'failed';
    message = 'Sandbox test failure: Simulated Airtel wallet declined or unavailable.';
    payload = { ...payload, reason: 'SIMULATED_DECLINE' };
  }

  await savePaymentAndSyncOrder({
    provider: 'airtel_money',
    order,
    payerPhone: parsedPhone.display,
    status: nextStatus,
    internalReference,
    externalReference: txId,
    payload,
  });

  return buildSandboxResponse({
    provider: 'airtel_money',
    mode,
    status: nextStatus,
    order,
    payerPhone: parsedPhone.display,
    internalReference,
    externalReference: txId,
    message,
  });
}

async function checkAirtelSandboxStatus({ userId, orderId }) {
  const cfg = getAirtelConfig();
  const order = await getCustomerOrder(orderId, userId);
  const payment = await getLatestOrderPayment(order.id);
  if (!payment) {
    throw httpError(404, 'No Airtel Money payment request found for this order yet.');
  }

  const storedMode = payment.raw_webhook_payload?.mode;
  let mode = storedMode || (cfg.hasLiveCredentials ? 'airtel_sandbox' : 'sandbox_simulator');
  let nextStatus = payment.status;
  const expectedCurrency = cfg.currency || order.currency || 'RWF';
  let message =
    nextStatus === 'successful'
      ? 'Payment confirmed via Airtel Money.'
      : nextStatus === 'failed'
        ? 'Airtel Money payment was declined or failed.'
        : 'Waiting for customer approval on Airtel Money.';

  if (
    nextStatus === 'waiting_for_approval' &&
    mode === 'airtel_sandbox' &&
    cfg.hasLiveCredentials &&
    payment.external_reference
  ) {
    const token = await fetchAirtelAccessToken(cfg);
    const remote = await callAirtelStatus(cfg, token, {
      order,
      transactionId: payment.external_reference,
    });
    const txCode = remote?.data?.transaction?.status;
    nextStatus = mapAirtelStatus(txCode);
    if (nextStatus === 'successful') {
      verifyGatewayAmountAndCurrency({
        remoteAmount: remote?.data?.transaction?.amount,
        remoteCurrency: remote?.data?.transaction?.currency,
        expectedAmount: formatChargeAmount(order.total_amount),
        expectedCurrency,
      });
    }
    message = `Airtel status: ${txCode || 'TIP'}`;

    if (nextStatus !== payment.status) {
      await savePaymentAndSyncOrder({
        provider: 'airtel_money',
        order,
        payerPhone: payment.payer_phone || order.delivery_phone,
        status: nextStatus,
        internalReference: payment.internal_reference,
        externalReference: payment.external_reference,
        payload: {
          ...(payment.raw_webhook_payload || {}),
          provider: 'airtel_money',
          mode,
          airtel_response: remote,
        },
      });
    }
  } else if (nextStatus === 'waiting_for_approval' && mode !== 'airtel_sandbox') {
    mode = 'sandbox_simulator';
  }

  return buildSandboxResponse({
    provider: 'airtel_money',
    mode,
    status: nextStatus,
    order,
    payerPhone: payment.payer_phone || order.delivery_phone,
    internalReference: payment.internal_reference,
    externalReference: payment.external_reference,
    message,
  });
}

async function simulateAirtelSandboxConfirm({ userId, orderId, outcome }) {
  const cfg = getAirtelConfig();
  if (!cfg.allowSimulation) {
    throw httpError(403, 'Sandbox payment simulation is disabled.');
  }
  if (outcome !== 'successful' && outcome !== 'failed') {
    throw httpError(400, "outcome must be 'successful' or 'failed'.");
  }

  const order = await getCustomerOrder(orderId, userId);
  const payment = await getLatestOrderPayment(order.id);
  if (!payment) {
    throw httpError(404, 'Initiate an Airtel Money payment before simulating an outcome.');
  }
  if (payment.raw_webhook_payload?.mode === 'airtel_sandbox') {
    throw httpError(403, 'Cannot simulate outcome for a live gateway payment request.');
  }

  if (order.payment_status === 'successful') {
    if (outcome === 'failed') {
      throw httpError(409, 'Completed payments cannot be reverted to failed.');
    }
    return buildSandboxResponse({
      provider: 'airtel_money',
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
      ? payment.external_reference || `AIRTEL-SBX-${Date.now()}`
      : payment.external_reference;

  await savePaymentAndSyncOrder({
    provider: 'airtel_money',
    order,
    payerPhone: payment.payer_phone || order.delivery_phone,
    status: outcome,
    internalReference: payment.internal_reference,
    externalReference,
    payload: {
      ...(payment.raw_webhook_payload || {}),
      provider: 'airtel_money',
      mode: 'sandbox_simulator',
      simulated_outcome: outcome,
      simulated_at: new Date().toISOString(),
    },
  });

  return buildSandboxResponse({
    provider: 'airtel_money',
    mode: 'sandbox_simulator',
    status: outcome,
    order,
    payerPhone: payment.payer_phone || order.delivery_phone,
    internalReference: payment.internal_reference,
    externalReference,
    message:
      outcome === 'successful'
        ? 'Sandbox Airtel Money payment approved and order marked paid.'
        : 'Sandbox Airtel Money payment declined. You can retry checkout payment.',
  });
}

module.exports = {
  initiateAirtelSandbox,
  checkAirtelSandboxStatus,
  simulateAirtelSandboxConfirm,
};
