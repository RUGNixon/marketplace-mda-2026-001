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

function normalizeAirtelPhone(raw: string): { display: string; localMsisdn: string } | null {
  const digits = raw.replace(/\D/g, '');
  if (digits.length < 8 || digits.length > 15) return null;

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

function mapAirtelStatus(
  rawCode: string | undefined
): 'waiting_for_approval' | 'successful' | 'failed' {
  switch ((rawCode ?? '').toUpperCase()) {
    case 'TS':
    case 'SUCCESS':
    case 'SUCCESSFUL':
      return 'successful';
    case 'TF':
    case 'TE':
    case 'FAILED':
    case 'EXPIRED':
      return 'failed';
    case 'TIP':
    case 'TA':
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

async function fetchWithOptionalProxy(
  url: string,
  init: RequestInit,
  proxyUrl: string
): Promise<Response> {
  const denoAny = Deno as unknown as {
    createHttpClient?: (opts: Record<string, unknown>) => unknown;
  };
  if (proxyUrl && typeof denoAny.createHttpClient === 'function') {
    const parsed = new URL(proxyUrl);
    const client = denoAny.createHttpClient({
      proxy: {
        url: `${parsed.protocol}//${parsed.host}`,
        ...(parsed.username
          ? {
            basicAuth: {
              username: decodeURIComponent(parsed.username),
              password: decodeURIComponent(parsed.password),
            },
          }
          : {}),
      },
    });
    return fetch(url, {
      ...init,
      client,
    } as RequestInit & { client?: unknown });
  }
  return fetch(url, init);
}

async function getAirtelAccessToken(
  baseUrl: string,
  clientId: string,
  clientSecret: string,
  proxyUrl: string
): Promise<string> {
  const res = await fetchWithOptionalProxy(
    `${baseUrl}/auth/oauth2/token`,
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Accept: '*/*',
      },
      body: JSON.stringify({
        client_id: clientId,
        client_secret: clientSecret,
        grant_type: 'client_credentials',
      }),
    },
    proxyUrl
  );

  if (!res.ok) {
    throw new Error(`Airtel authentication failed (${res.status})`);
  }
  const data = await res.json();
  if (!data?.access_token) {
    throw new Error('Airtel auth response missing access_token');
  }
  return data.access_token;
}

async function callAirtelCollectionPayment(params: {
  baseUrl: string;
  accessToken: string;
  country: string;
  currency: string;
  orderNumber: string;
  transactionId: string;
  localMsisdn: string;
  amount: number;
  proxyUrl: string;
}) {
  const numericAmount = formatChargeAmount(params.amount);
  const res = await fetchWithOptionalProxy(
    `${params.baseUrl}/merchant/v1/payments/`,
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Accept: '*/*',
        Authorization: `Bearer ${params.accessToken}`,
        'X-Country': params.country,
        'X-Currency': params.currency,
      },
      body: JSON.stringify({
        reference: params.orderNumber,
        subscriber: {
          country: params.country,
          currency: params.currency,
          msisdn: params.localMsisdn,
        },
        transaction: {
          amount: numericAmount,
          country: params.country,
          currency: params.currency,
          id: params.transactionId,
        },
      }),
    },
    params.proxyUrl
  );

  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(`Airtel collection failed (${res.status})`);
  }
  return data;
}

async function fetchAirtelTransactionStatus(params: {
  baseUrl: string;
  accessToken: string;
  country: string;
  currency: string;
  transactionId: string;
  proxyUrl: string;
}) {
  const res = await fetchWithOptionalProxy(
    `${params.baseUrl}/standard/v1/payments/${params.transactionId}`,
    {
      method: 'GET',
      headers: {
        Accept: '*/*',
        Authorization: `Bearer ${params.accessToken}`,
        'X-Country': params.country,
        'X-Currency': params.currency,
      },
    },
    params.proxyUrl
  );

  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(`Airtel status check failed (${res.status})`);
  }
  return data;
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

    const airtelClientId = (Deno.env.get('AIRTEL_CLIENT_ID') ?? '').trim();
    const airtelClientSecret = (Deno.env.get('AIRTEL_CLIENT_SECRET') ?? '').trim();
    const airtelBaseUrl = (Deno.env.get('AIRTEL_BASE_URL') ?? 'https://openapiuat.airtel.africa').replace(/\/+$/, '');
    const airtelEnv = (Deno.env.get('AIRTEL_ENV') ?? 'sandbox').trim().toLowerCase();
    const appEnv = (Deno.env.get('APP_ENV') ?? Deno.env.get('NODE_ENV') ?? '').trim().toLowerCase();
    const airtelCountry = (Deno.env.get('AIRTEL_COUNTRY') ?? 'RW').trim().toUpperCase();
    const airtelCurrency = ((Deno.env.get('AIRTEL_CURRENCY') ?? '').trim() || order.currency || 'RWF').toUpperCase();
    const proxyUrl = Deno.env.get('AIRTEL_PROXY_URL') ?? Deno.env.get('OUTBOUND_PROXY_URL') ?? '';
    const hasLiveAirtelCredentials = Boolean(airtelClientId && airtelClientSecret);
    const expectedChargeAmount = formatChargeAmount(Number(order.total_amount));

    // Simulation is strictly disabled whenever real credentials exist or in production environments
    const allowSimulation =
      !hasLiveAirtelCredentials &&
      airtelEnv === 'sandbox' &&
      appEnv !== 'production' &&
      Deno.env.get('AIRTEL_ALLOW_SANDBOX_SIMULATION') !== 'false';

    if (action === 'initiate') {
      if (order.payment_status === 'successful') {
        return jsonResponse(req, {
          provider: 'airtel_money',
          mode: hasLiveAirtelCredentials ? 'airtel_sandbox' : 'sandbox_simulator',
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

      const parsedPhone = normalizeAirtelPhone(String(body?.payer_phone ?? order.delivery_phone ?? ''));
      if (!parsedPhone) {
        return jsonResponse(req, { error: 'Enter a valid Airtel Money phone number (8-15 digits).' }, 400);
      }

      // Idempotency guard: prevent duplicate collection charges on rapid double-clicks
      if (
        existingPayment &&
        existingPayment.provider === 'airtel_money' &&
        existingPayment.status === 'waiting_for_approval' &&
        existingPayment.payer_phone === parsedPhone.display &&
        existingPayment.updated_at &&
        Date.now() - new Date(existingPayment.updated_at).getTime() < INITIATE_COOLDOWN_MS
      ) {
        const storedMode = existingPayment.raw_webhook_payload?.mode ??
          (hasLiveAirtelCredentials ? 'airtel_sandbox' : 'sandbox_simulator');
        return jsonResponse(req, {
          provider: 'airtel_money',
          mode: storedMode,
          status: 'waiting_for_approval',
          order_number: order.order_number,
          amount: order.total_amount,
          currency: order.currency,
          payer_phone: existingPayment.payer_phone,
          internal_reference: existingPayment.internal_reference,
          external_reference: existingPayment.external_reference,
          message: `Payment prompt already active for ${parsedPhone.display}. Please approve or check status.`,
        });
      }

      const txId = crypto.randomUUID().replace(/-/g, '').slice(0, 24);
      const internalRef = existingPayment?.internal_reference ?? `AIRTEL-${order.order_number}-${txId.slice(0, 8)}`;

      let nextStatus: 'waiting_for_approval' | 'successful' | 'failed' = 'waiting_for_approval';
      let mode: 'airtel_sandbox' | 'sandbox_simulator' = 'sandbox_simulator';
      let message = `Airtel Money sandbox prompt ready for ${parsedPhone.display}. Use Check Status or Approve/Decline.`;
      let rawPayload: Record<string, unknown> = {
        sandbox: airtelEnv === 'sandbox',
        provider: 'airtel_money',
        mode: 'sandbox_simulator',
        msisdn: parsedPhone.display,
        local_msisdn: parsedPhone.localMsisdn,
        initiated_at: new Date().toISOString(),
      };

      if (hasLiveAirtelCredentials) {
        mode = 'airtel_sandbox';
        const token = await getAirtelAccessToken(
          airtelBaseUrl,
          airtelClientId,
          airtelClientSecret,
          proxyUrl
        );
        const remote = await callAirtelCollectionPayment({
          baseUrl: airtelBaseUrl,
          accessToken: token,
          country: airtelCountry,
          currency: airtelCurrency,
          orderNumber: order.order_number,
          transactionId: txId,
          localMsisdn: parsedPhone.localMsisdn,
          amount: Number(order.total_amount),
          proxyUrl,
        });
        const txStatus = remote?.data?.transaction?.status;
        const mapped = mapAirtelStatus(txStatus);
        if (mapped === 'successful') {
          verifyGatewayAmountAndCurrency({
            remoteAmount: remote?.data?.transaction?.amount,
            remoteCurrency: remote?.data?.transaction?.currency,
            expectedAmount: expectedChargeAmount,
            expectedCurrency: airtelCurrency,
          });
        }
        nextStatus = mapped;
        message = remote?.status?.message
          ? `Airtel: ${remote.status.message}`
          : `Airtel USSD prompt sent for ${parsedPhone.display}.`;
        rawPayload = {
          sandbox: airtelEnv === 'sandbox',
          provider: 'airtel_money',
          mode: 'airtel_sandbox',
          airtel_response: remote,
        };
      } else if (allowSimulation) {
        if (parsedPhone.display.endsWith('0000')) {
          nextStatus = 'failed';
          message = 'Sandbox test failure: Simulated Airtel wallet declined or unavailable.';
          rawPayload = { ...rawPayload, reason: 'SIMULATED_DECLINE' };
        }
      } else {
        return jsonResponse(req, { error: 'Airtel Money credentials are not configured' }, 503);
      }

      if (existingPayment) {
        await adminClient
          .from('payments')
          .update({
            provider: 'airtel_money',
            payer_phone: parsedPhone.display,
            amount: order.total_amount,
            currency: order.currency,
            external_reference: txId,
            status: nextStatus,
            raw_webhook_payload: rawPayload,
          })
          .eq('id', existingPayment.id)
          .neq('status', 'successful');
      } else {
        await adminClient.from('payments').insert({
          order_id: order.id,
          internal_reference: internalRef,
          external_reference: txId,
          provider: 'airtel_money',
          payer_phone: parsedPhone.display,
          amount: order.total_amount,
          currency: order.currency,
          status: nextStatus,
          raw_webhook_payload: rawPayload,
        });
      }

      await adminClient
        .from('orders')
        .update({
          payment_provider: 'airtel_money',
          payment_status: nextStatus,
        })
        .eq('id', order.id)
        .neq('payment_status', 'successful');

      return jsonResponse(req, {
        provider: 'airtel_money',
        mode,
        status: nextStatus,
        order_number: order.order_number,
        amount: order.total_amount,
        currency: order.currency,
        payer_phone: parsedPhone.display,
        internal_reference: internalRef,
        external_reference: txId,
        message,
      });
    }

    if (action === 'status') {
      if (!existingPayment) {
        return jsonResponse(req, { error: 'No payment record found for this order' }, 404);
      }

      let currentStatus = existingPayment.status;
      const storedMode = existingPayment.raw_webhook_payload?.mode ??
        (hasLiveAirtelCredentials ? 'airtel_sandbox' : 'sandbox_simulator');
      let message = `Current payment status: ${currentStatus}`;

      if (
        hasLiveAirtelCredentials &&
        storedMode === 'airtel_sandbox' &&
        existingPayment.external_reference &&
        currentStatus === 'waiting_for_approval'
      ) {
        const token = await getAirtelAccessToken(
          airtelBaseUrl,
          airtelClientId,
          airtelClientSecret,
          proxyUrl
        );
        const statusResult = await fetchAirtelTransactionStatus({
          baseUrl: airtelBaseUrl,
          accessToken: token,
          country: airtelCountry,
          currency: airtelCurrency,
          transactionId: existingPayment.external_reference,
          proxyUrl,
        });
        const txCode = statusResult?.data?.transaction?.status;
        const mapped = mapAirtelStatus(txCode);
        if (mapped === 'successful') {
          verifyGatewayAmountAndCurrency({
            remoteAmount: statusResult?.data?.transaction?.amount,
            remoteCurrency: statusResult?.data?.transaction?.currency,
            expectedAmount: expectedChargeAmount,
            expectedCurrency: airtelCurrency,
          });
        }
        message = `Airtel status: ${txCode ?? 'TIP'}`;

        if (mapped !== currentStatus) {
          currentStatus = mapped;
          await adminClient
            .from('payments')
            .update({
              status: mapped,
              raw_webhook_payload: {
                sandbox: airtelEnv === 'sandbox',
                provider: 'airtel_money',
                mode: 'airtel_sandbox',
                airtel_response: statusResult,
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
        provider: 'airtel_money',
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
        return jsonResponse(req, { error: 'Sandbox simulation is disabled in this environment' }, 403);
      }
      if (!existingPayment) {
        return jsonResponse(req, { error: 'Initiate payment first before simulating approval' }, 404);
      }
      if (existingPayment.raw_webhook_payload?.mode === 'airtel_sandbox') {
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
          provider: 'airtel_money',
          mode: 'sandbox_simulator',
          status: 'successful',
          order_number: order.order_number,
          amount: order.total_amount,
          currency: order.currency,
          payer_phone: existingPayment.payer_phone,
          internal_reference: existingPayment.internal_reference,
          external_reference: existingPayment.external_reference,
          message: 'Order payment is already marked successful.',
        });
      }

      const externalRef =
        existingPayment.external_reference || `AIRTEL-SBX-${Date.now()}`;

      await adminClient
        .from('payments')
        .update({
          provider: 'airtel_money',
          status: outcome,
          external_reference: externalRef,
          raw_webhook_payload: {
            sandbox: true,
            provider: 'airtel_money',
            mode: 'sandbox_simulator',
            simulated_outcome: outcome,
            simulated_at: new Date().toISOString(),
          },
        })
        .eq('id', existingPayment.id)
        .neq('status', 'successful');

      await adminClient
        .from('orders')
        .update({
          payment_provider: 'airtel_money',
          payment_status: outcome,
        })
        .eq('id', order.id)
        .neq('payment_status', 'successful');

      return jsonResponse(req, {
        provider: 'airtel_money',
        mode: 'sandbox_simulator',
        status: outcome,
        order_number: order.order_number,
        amount: order.total_amount,
        currency: order.currency,
        payer_phone: existingPayment.payer_phone,
        internal_reference: existingPayment.internal_reference,
        external_reference: externalRef,
        message:
          outcome === 'successful'
            ? 'Sandbox Airtel Money payment approved and order marked paid.'
            : 'Sandbox Airtel Money payment declined. You can retry checkout payment.',
      });
    }

    return jsonResponse(req, { error: `Unsupported action: ${action}` }, 400);
  } catch (err) {
    console.error('[airtel-collection-sandbox]', err);
    const safeMsg =
      err instanceof Error && err.message.startsWith('Payment verification failed')
        ? err.message
        : err instanceof Error && err.message.startsWith('Airtel ')
          ? err.message
          : 'Payment service error';
    return jsonResponse(req, { error: safeMsg }, 502);
  }
});
