import 'jsr:@supabase/functions-js/edge-runtime.d.ts';
import { createClient } from 'jsr:@supabase/supabase-js@2';

const DEFAULT_DEV_ORIGINS = [
  'http://localhost:5173',
  'http://localhost:5174',
  'http://localhost:3000',
];

const INITIATE_COOLDOWN_MS = 45_000;

function buildCorsHeaders(req: Request): Record<string, string> {
  const origin = req.headers.get('Origin') ?? '';
  const configured = (Deno.env.get('ALLOWED_ORIGINS') ?? '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);
  const allowlist = configured.length > 0 ? configured : DEFAULT_DEV_ORIGINS;

  const headers: Record<string, string> = {
    'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    Vary: 'Origin',
  };
  if (origin && allowlist.includes(origin)) {
    headers['Access-Control-Allow-Origin'] = origin;
  }
  return headers;
}

function jsonResponse(req: Request, body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...buildCorsHeaders(req), 'Content-Type': 'application/json' },
  });
}

function normalizeMsisdn(raw: string): string | null {
  const digits = raw.replace(/\D/g, '');
  if (digits.length < 8 || digits.length > 15) return null;
  if (digits.startsWith('07') && digits.length === 10) {
    return `250${digits.slice(1)}`;
  }
  if (digits.startsWith('7') && digits.length === 9) {
    return `250${digits}`;
  }
  return digits;
}

function mapMtnStatus(mtnStatus: string | undefined): 'waiting_for_approval' | 'successful' | 'failed' {
  switch ((mtnStatus ?? '').toUpperCase()) {
    case 'SUCCESSFUL':
      return 'successful';
    case 'FAILED':
    case 'REJECTED':
    case 'TIMEOUT':
    case 'EXPIRED':
      return 'failed';
    default:
      return 'waiting_for_approval';
  }
}

function formatChargeAmount(totalAmount: number): number {
  return Math.max(1, Math.round(totalAmount));
}

function verifyGatewayAmountAndCurrency(params: {
  remoteAmount: unknown;
  remoteCurrency: unknown;
  expectedAmount: number;
  expectedCurrency: string;
}) {
  if (params.remoteAmount !== undefined && params.remoteAmount !== null && params.remoteAmount !== '') {
    const parsed = Number(params.remoteAmount);
    if (!Number.isFinite(parsed) || Math.abs(parsed - params.expectedAmount) >= 0.01) {
      throw new Error('Payment verification failed: gateway amount mismatch');
    }
  }
  if (params.remoteCurrency !== undefined && params.remoteCurrency !== null && params.remoteCurrency !== '') {
    if (String(params.remoteCurrency).toUpperCase() !== params.expectedCurrency.toUpperCase()) {
      throw new Error('Payment verification failed: gateway currency mismatch');
    }
  }
}

async function getMtnAccessToken(
  baseUrl: string,
  subscriptionKey: string,
  apiUser: string,
  apiKey: string
): Promise<string> {
  const credentials = btoa(`${apiUser}:${apiKey}`);
  const res = await fetch(`${baseUrl}/collection/token/`, {
    method: 'POST',
    headers: {
      Authorization: `Basic ${credentials}`,
      'Ocp-Apim-Subscription-Key': subscriptionKey,
      'Content-Type': 'application/json',
    },
  });

  if (!res.ok) {
    throw new Error(`MTN authentication failed (${res.status})`);
  }

  const data = await res.json();
  if (!data?.access_token) {
    throw new Error('MTN token response missing access_token');
  }
  return data.access_token;
}

async function callMtnRequestToPay(params: {
  baseUrl: string;
  subscriptionKey: string;
  accessToken: string;
  targetEnvironment: string;
  referenceId: string;
  amount: number;
  currency: string;
  orderNumber: string;
  msisdn: string;
  callbackUrl?: string;
}) {
  const headers: Record<string, string> = {
    Authorization: `Bearer ${params.accessToken}`,
    'X-Reference-Id': params.referenceId,
    'X-Target-Environment': params.targetEnvironment,
    'Ocp-Apim-Subscription-Key': params.subscriptionKey,
    'Content-Type': 'application/json',
  };

  if (params.callbackUrl) {
    headers['X-Callback-Url'] = params.callbackUrl;
  }

  const payload = {
    amount: String(formatChargeAmount(params.amount)),
    currency: params.currency,
    externalId: params.orderNumber,
    payer: {
      partyIdType: 'MSISDN',
      partyId: params.msisdn,
    },
    payerMessage: `Payment for ${params.orderNumber}`,
    payeeNote: `Marketplace checkout ${params.orderNumber}`,
  };

  const res = await fetch(`${params.baseUrl}/collection/v1_0/requesttopay`, {
    method: 'POST',
    headers,
    body: JSON.stringify(payload),
  });

  if (!res.ok && res.status !== 202) {
    throw new Error(`MTN request-to-pay rejected (${res.status})`);
  }
}

async function fetchMtnRequestToPayStatus(params: {
  baseUrl: string;
  subscriptionKey: string;
  accessToken: string;
  targetEnvironment: string;
  referenceId: string;
}) {
  const res = await fetch(
    `${params.baseUrl}/collection/v1_0/requesttopay/${params.referenceId}`,
    {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${params.accessToken}`,
        'X-Target-Environment': params.targetEnvironment,
        'Ocp-Apim-Subscription-Key': params.subscriptionKey,
      },
    }
  );

  if (!res.ok) {
    throw new Error(`MTN status check failed (${res.status})`);
  }
  return await res.json();
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: buildCorsHeaders(req) });
  }

  if (req.method !== 'POST') {
    return jsonResponse(req, { error: 'Method not allowed' }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

    const authHeader = req.headers.get('Authorization') ?? '';
    if (!authHeader.startsWith('Bearer ')) {
      return jsonResponse(req, { error: 'Missing Authorization header' }, 401);
    }

    const authClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: authData, error: authErr } = await authClient.auth.getUser();
    if (authErr || !authData?.user) {
      return jsonResponse(req, { error: 'Invalid or expired session' }, 401);
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    const { data: appUser, error: userErr } = await adminClient
      .from('users')
      .select('id, is_active')
      .or(`auth_user_id.eq.${authData.user.id},id.eq.${authData.user.id}`)
      .maybeSingle();

    if (userErr || !appUser || !appUser.is_active) {
      return jsonResponse(req, { error: 'Active user profile not found' }, 403);
    }

    const body = await req.json();
    const action = String(body?.action ?? 'initiate');
    const orderId = String(body?.order_id ?? '');

    if (!orderId) {
      return jsonResponse(req, { error: 'order_id is required' }, 400);
    }

    const { data: order, error: orderErr } = await adminClient
      .from('orders')
      .select('id, order_number, customer_id, total_amount, currency, delivery_phone, overall_status, payment_status')
      .eq('id', orderId)
      .maybeSingle();

    if (orderErr || !order) {
      return jsonResponse(req, { error: 'Order not found' }, 404);
    }
    if (order.customer_id !== appUser.id) {
      return jsonResponse(req, { error: 'Forbidden: you do not own this order' }, 403);
    }
    if (order.overall_status === 'cancelled') {
      return jsonResponse(req, { error: 'Cannot pay for a cancelled order' }, 400);
    }
    if (order.payment_status === 'refunded') {
      return jsonResponse(req, { error: 'Order has already been refunded' }, 409);
    }

    const { data: existingPayment } = await adminClient
      .from('payments')
      .select('*')
      .eq('order_id', order.id)
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle();

    const momoSubKey = (Deno.env.get('MOMO_SUBSCRIPTION_KEY') ?? '').trim();
    const momoApiUser = (Deno.env.get('MOMO_API_USER') ?? '').trim();
    const momoApiKey = (Deno.env.get('MOMO_API_KEY') ?? '').trim();
    const momoBaseUrl = (Deno.env.get('MOMO_BASE_URL') ?? 'https://sandbox.momodeveloper.mtn.com').replace(/\/+$/, '');
    const momoEnv = (Deno.env.get('MOMO_TARGET_ENVIRONMENT') ?? 'sandbox').trim().toLowerCase();
    const appEnv = (Deno.env.get('APP_ENV') ?? Deno.env.get('NODE_ENV') ?? '').trim().toLowerCase();
    const momoCallbackUrl = (Deno.env.get('MOMO_CALLBACK_URL') ?? '').trim();
    const hasLiveMomoCredentials = Boolean(momoSubKey && momoApiUser && momoApiKey);
    const gatewayCurrency = momoEnv === 'sandbox' ? 'EUR' : (order.currency || 'RWF');
    const expectedChargeAmount = formatChargeAmount(Number(order.total_amount));

    // Simulation is strictly disabled whenever real credentials exist or in production environments
    const allowSimulation =
      !hasLiveMomoCredentials &&
      momoEnv === 'sandbox' &&
      appEnv !== 'production' &&
      Deno.env.get('MOMO_ALLOW_SANDBOX_SIMULATION') !== 'false';

    if (action === 'initiate') {
      if (order.payment_status === 'successful') {
        return jsonResponse(req, {
          provider: 'mtn_momo',
          mode: hasLiveMomoCredentials ? 'mtn_sandbox' : 'sandbox_simulator',
          status: 'successful',
          order_number: order.order_number,
          amount: order.total_amount,
          currency: order.currency,
          payer_phone: existingPayment?.payer_phone ?? order.delivery_phone,
          internal_reference: existingPayment?.internal_reference,
          external_reference: existingPayment?.external_reference,
          message: 'Order is already paid.',
        });
      }

      const msisdn = normalizeMsisdn(String(body?.payer_phone ?? order.delivery_phone ?? ''));
      if (!msisdn) {
        return jsonResponse(req, { error: 'Enter a valid mobile money phone number (8-15 digits).' }, 400);
      }

      // Idempotency guard: prevent duplicate Request-to-Pay charges on rapid double-clicks
      if (
        existingPayment &&
        existingPayment.provider === 'mtn_momo' &&
        existingPayment.status === 'waiting_for_approval' &&
        existingPayment.payer_phone === msisdn &&
        existingPayment.updated_at &&
        Date.now() - new Date(existingPayment.updated_at).getTime() < INITIATE_COOLDOWN_MS
      ) {
        const storedMode = existingPayment.raw_webhook_payload?.mode ??
          (hasLiveMomoCredentials ? 'mtn_sandbox' : 'sandbox_simulator');
        return jsonResponse(req, {
          provider: 'mtn_momo',
          mode: storedMode,
          status: 'waiting_for_approval',
          order_number: order.order_number,
          amount: order.total_amount,
          currency: order.currency,
          payer_phone: existingPayment.payer_phone,
          internal_reference: existingPayment.internal_reference,
          external_reference: existingPayment.external_reference,
          message: `Payment prompt already active for ${msisdn}. Please approve or check status.`,
        });
      }

      const referenceId = crypto.randomUUID();
      const internalRef =
        existingPayment?.internal_reference ??
        `MOMO-${order.order_number}-${referenceId.slice(0, 8)}`;

      let nextStatus: 'waiting_for_approval' | 'successful' | 'failed' = 'waiting_for_approval';
      let mode: 'mtn_sandbox' | 'sandbox_simulator' = 'sandbox_simulator';
      let message = `Collection prompt sent to ${msisdn}. Confirm in Sandbox to complete.`;
      let rawPayload: Record<string, unknown> = {
        sandbox: momoEnv === 'sandbox',
        provider: 'mtn_momo',
        mode: 'sandbox_simulator',
        msisdn,
        initiated_at: new Date().toISOString(),
      };

      if (hasLiveMomoCredentials) {
        mode = 'mtn_sandbox';
        const token = await getMtnAccessToken(
          momoBaseUrl,
          momoSubKey,
          momoApiUser,
          momoApiKey
        );
        await callMtnRequestToPay({
          baseUrl: momoBaseUrl,
          subscriptionKey: momoSubKey,
          accessToken: token,
          targetEnvironment: momoEnv,
          referenceId,
          amount: Number(order.total_amount),
          currency: gatewayCurrency,
          orderNumber: order.order_number,
          msisdn,
          callbackUrl: momoCallbackUrl || undefined,
        });
        const statusResult = await fetchMtnRequestToPayStatus({
          baseUrl: momoBaseUrl,
          subscriptionKey: momoSubKey,
          accessToken: token,
          targetEnvironment: momoEnv,
          referenceId,
        });
        const mapped = mapMtnStatus(statusResult?.status);
        if (mapped === 'successful') {
          verifyGatewayAmountAndCurrency({
            remoteAmount: statusResult?.amount,
            remoteCurrency: statusResult?.currency,
            expectedAmount: expectedChargeAmount,
            expectedCurrency: gatewayCurrency,
          });
        }
        nextStatus = mapped;
        message = `MTN MoMo status: ${statusResult?.status ?? 'PENDING'}`;
        rawPayload = {
          sandbox: momoEnv === 'sandbox',
          provider: 'mtn_momo',
          mode: 'mtn_sandbox',
          mtn_response: statusResult,
        };
      } else if (allowSimulation) {
        if (msisdn.endsWith('46733123450')) {
          nextStatus = 'failed';
          message = 'Sandbox test (46733123450): Payer account not found.';
          rawPayload = { ...rawPayload, reason: 'PAYER_NOT_FOUND' };
        } else if (msisdn.endsWith('46733123453')) {
          nextStatus = 'waiting_for_approval';
          message = 'Sandbox test (46733123453): Payment is pending approval.';
          rawPayload = { ...rawPayload, reason: 'ONGOING_PENDING' };
        }
      } else {
        return jsonResponse(req, { error: 'MTN MoMo credentials are not configured' }, 503);
      }

      if (existingPayment) {
        await adminClient
          .from('payments')
          .update({
            provider: 'mtn_momo',
            payer_phone: msisdn,
            amount: order.total_amount,
            currency: order.currency,
            external_reference: referenceId,
            status: nextStatus,
            raw_webhook_payload: rawPayload,
          })
          .eq('id', existingPayment.id)
          .neq('status', 'successful');
      } else {
        await adminClient.from('payments').insert({
          order_id: order.id,
          internal_reference: internalRef,
          external_reference: referenceId,
          provider: 'mtn_momo',
          payer_phone: msisdn,
          amount: order.total_amount,
          currency: order.currency,
          status: nextStatus,
          raw_webhook_payload: rawPayload,
        });
      }

      await adminClient
        .from('orders')
        .update({
          payment_provider: 'mtn_momo',
          payment_status: nextStatus,
        })
        .eq('id', order.id)
        .neq('payment_status', 'successful');

      return jsonResponse(req, {
        provider: 'mtn_momo',
        mode,
        status: nextStatus,
        order_number: order.order_number,
        amount: order.total_amount,
        currency: order.currency,
        payer_phone: msisdn,
        internal_reference: internalRef,
        external_reference: referenceId,
        message,
      });
    }

    if (action === 'status') {
      if (!existingPayment) {
        return jsonResponse(req, { error: 'No payment record found for this order' }, 404);
      }

      let currentStatus = existingPayment.status;
      const storedMode = existingPayment.raw_webhook_payload?.mode ??
        (hasLiveMomoCredentials ? 'mtn_sandbox' : 'sandbox_simulator');
      let message = `Current payment status: ${currentStatus}`;

      if (
        hasLiveMomoCredentials &&
        storedMode === 'mtn_sandbox' &&
        existingPayment.external_reference &&
        currentStatus === 'waiting_for_approval'
      ) {
        const token = await getMtnAccessToken(
          momoBaseUrl,
          momoSubKey,
          momoApiUser,
          momoApiKey
        );
        const statusResult = await fetchMtnRequestToPayStatus({
          baseUrl: momoBaseUrl,
          subscriptionKey: momoSubKey,
          accessToken: token,
          targetEnvironment: momoEnv,
          referenceId: existingPayment.external_reference,
        });
        const mapped = mapMtnStatus(statusResult?.status);
        if (mapped === 'successful') {
          verifyGatewayAmountAndCurrency({
            remoteAmount: statusResult?.amount,
            remoteCurrency: statusResult?.currency,
            expectedAmount: expectedChargeAmount,
            expectedCurrency: gatewayCurrency,
          });
        }
        message = `MTN MoMo status: ${statusResult?.status ?? 'PENDING'}`;

        if (mapped !== currentStatus) {
          currentStatus = mapped;
          await adminClient
            .from('payments')
            .update({
              status: mapped,
              raw_webhook_payload: {
                sandbox: momoEnv === 'sandbox',
                provider: 'mtn_momo',
                mode: 'mtn_sandbox',
                mtn_response: statusResult,
              },
            })
            .eq('id', existingPayment.id)
            .neq('status', 'successful');

          await adminClient
            .from('orders')
            .update({ payment_status: mapped })
            .eq('id', order.id)
            .neq('payment_status', 'successful');
        }
      }

      return jsonResponse(req, {
        provider: 'mtn_momo',
        mode: storedMode,
        status: currentStatus,
        order_number: order.order_number,
        amount: order.total_amount,
        currency: order.currency,
        payer_phone: existingPayment.payer_phone,
        internal_reference: existingPayment.internal_reference,
        external_reference: existingPayment.external_reference,
        message,
      });
    }

    if (action === 'simulate_confirm') {
      if (!allowSimulation) {
        return jsonResponse(
          req,
          { error: 'Sandbox simulation is disabled in this environment' },
          403
        );
      }
      if (!existingPayment) {
        return jsonResponse(req, { error: 'Initiate payment before confirming in sandbox' }, 400);
      }
      if (existingPayment.raw_webhook_payload?.mode === 'mtn_sandbox') {
        return jsonResponse(
          req,
          { error: 'Cannot simulate outcome for a live gateway payment request' },
          403
        );
      }

      const outcome = String(body?.outcome ?? '').toLowerCase();
      if (outcome !== 'successful' && outcome !== 'failed') {
        return jsonResponse(req, { error: 'outcome must be successful or failed' }, 400);
      }

      if (order.payment_status === 'successful') {
        if (outcome === 'failed') {
          return jsonResponse(req, { error: 'Completed payments cannot be reverted to failed' }, 409);
        }
        return jsonResponse(req, {
          provider: 'mtn_momo',
          mode: 'sandbox_simulator',
          status: 'successful',
          order_number: order.order_number,
          amount: order.total_amount,
          currency: order.currency,
          payer_phone: existingPayment.payer_phone,
          internal_reference: existingPayment.internal_reference,
          external_reference: existingPayment.external_reference,
          message: 'Order payment is already confirmed.',
        });
      }

      await adminClient
        .from('payments')
        .update({
          provider: 'mtn_momo',
          status: outcome,
          raw_webhook_payload: {
            sandbox: true,
            provider: 'mtn_momo',
            mode: 'sandbox_simulator',
            simulated_outcome: outcome,
            confirmed_at: new Date().toISOString(),
          },
        })
        .eq('id', existingPayment.id)
        .neq('status', 'successful');

      await adminClient
        .from('orders')
        .update({
          payment_provider: 'mtn_momo',
          payment_status: outcome,
        })
        .eq('id', order.id)
        .neq('payment_status', 'successful');

      return jsonResponse(req, {
        provider: 'mtn_momo',
        mode: 'sandbox_simulator',
        status: outcome,
        order_number: order.order_number,
        amount: order.total_amount,
        currency: order.currency,
        payer_phone: existingPayment.payer_phone,
        internal_reference: existingPayment.internal_reference,
        external_reference: existingPayment.external_reference,
        message:
          outcome === 'successful'
            ? 'Sandbox payment approved and order marked as paid.'
            : 'Sandbox payment declined.',
      });
    }

    return jsonResponse(req, { error: `Unsupported action "${action}"` }, 400);
  } catch (err) {
    console.error('[momo-collection-sandbox]', err);
    const safeMsg =
      err instanceof Error && err.message.startsWith('Payment verification failed')
        ? err.message
        : err instanceof Error && err.message.startsWith('MTN ')
          ? err.message
          : 'Payment service error';
    return jsonResponse(req, { error: safeMsg }, 502);
  }
});
