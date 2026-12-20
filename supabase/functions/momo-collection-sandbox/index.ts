import 'jsr:@supabase/functions-js/edge-runtime.d.ts';
import { createClient } from 'jsr:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function normalizeMsisdn(raw: string): string | null {
  const digits = raw.replace(/\D/g, '');
  if (digits.length < 8 || digits.length > 15) return null;
  if (digits.startsWith('07') && digits.length === 10) {
    return `250${digits.slice(1)}`;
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

async function getMtnSandboxAccessToken(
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
    const text = await res.text();
    throw new Error(`MTN token request failed (${res.status}): ${text}`);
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
  referenceId: string;
  amount: number;
  orderNumber: string;
  msisdn: string;
  callbackUrl?: string;
}) {
  const headers: Record<string, string> = {
    Authorization: `Bearer ${params.accessToken}`,
    'X-Reference-Id': params.referenceId,
    'X-Target-Environment': 'sandbox',
    'Ocp-Apim-Subscription-Key': params.subscriptionKey,
    'Content-Type': 'application/json',
  };

  if (params.callbackUrl) {
    headers['X-Callback-Url'] = params.callbackUrl;
  }

  // MTN Sandbox mandates EUR as the test currency
  const payload = {
    amount: String(Math.max(1, Math.round(params.amount))),
    currency: 'EUR',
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
    const text = await res.text();
    throw new Error(`MTN requesttopay failed (${res.status}): ${text}`);
  }
}

async function fetchMtnRequestToPayStatus(params: {
  baseUrl: string;
  subscriptionKey: string;
  accessToken: string;
  referenceId: string;
}) {
  const res = await fetch(
    `${params.baseUrl}/collection/v1_0/requesttopay/${params.referenceId}`,
    {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${params.accessToken}`,
        'X-Target-Environment': 'sandbox',
        'Ocp-Apim-Subscription-Key': params.subscriptionKey,
      },
    }
  );

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`MTN status check failed (${res.status}): ${text}`);
  }
  return await res.json();
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

    const authHeader = req.headers.get('Authorization') ?? '';
    if (!authHeader.startsWith('Bearer ')) {
      return jsonResponse({ error: 'Missing Authorization header' }, 401);
    }

    // 1. Verify caller JWT
    const authClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: authData, error: authErr } = await authClient.auth.getUser();
    if (authErr || !authData?.user) {
      return jsonResponse({ error: 'Invalid or expired session' }, 401);
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    // Resolve public.users id
    const { data: appUser, error: userErr } = await adminClient
      .from('users')
      .select('id, is_active')
      .or(`auth_user_id.eq.${authData.user.id},id.eq.${authData.user.id}`)
      .maybeSingle();

    if (userErr || !appUser || !appUser.is_active) {
      return jsonResponse({ error: 'Active user profile not found' }, 403);
    }

    const body = await req.json();
    const action = String(body?.action ?? 'initiate');
    const orderId = String(body?.order_id ?? '');

    if (!orderId) {
      return jsonResponse({ error: 'order_id is required' }, 400);
    }

    // 2. Fetch authoritative order from Postgres & enforce ownership
    const { data: order, error: orderErr } = await adminClient
      .from('orders')
      .select('id, order_number, customer_id, total_amount, currency, delivery_phone, overall_status, payment_status')
      .eq('id', orderId)
      .maybeSingle();

    if (orderErr || !order) {
      return jsonResponse({ error: 'Order not found' }, 404);
    }
    if (order.customer_id !== appUser.id) {
      return jsonResponse({ error: 'Forbidden: you do not own this order' }, 403);
    }
    if (order.overall_status === 'cancelled') {
      return jsonResponse({ error: 'Cannot pay for a cancelled order' }, 400);
    }

    // Load latest payment row for this order
    const { data: existingPayment } = await adminClient
      .from('payments')
      .select('*')
      .eq('order_id', order.id)
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle();

    const momoSubKey = Deno.env.get('MOMO_SUBSCRIPTION_KEY') ?? '';
    const momoApiUser = Deno.env.get('MOMO_API_USER') ?? '';
    const momoApiKey = Deno.env.get('MOMO_API_KEY') ?? '';
    const momoBaseUrl = Deno.env.get('MOMO_BASE_URL') ?? 'https://sandbox.momodeveloper.mtn.com';
    const momoEnv = Deno.env.get('MOMO_TARGET_ENVIRONMENT') ?? 'sandbox';
    const momoCallbackUrl = Deno.env.get('MOMO_CALLBACK_URL') ?? '';
    const hasLiveMomoSandbox = Boolean(momoSubKey && momoApiUser && momoApiKey);
    const allowSimulation =
      momoEnv === 'sandbox' && Deno.env.get('MOMO_ALLOW_SANDBOX_SIMULATION') !== 'false';

    if (action === 'initiate') {
      if (order.payment_status === 'successful') {
        return jsonResponse({
          mode: hasLiveMomoSandbox ? 'mtn_sandbox' : 'sandbox_simulator',
          status: 'successful',
          order_number: order.order_number,
          amount: order.total_amount,
          currency: order.currency,
          internal_reference: existingPayment?.internal_reference,
          external_reference: existingPayment?.external_reference,
          message: 'Order is already paid.',
        });
      }

      const msisdn = normalizeMsisdn(String(body?.payer_phone ?? order.delivery_phone ?? ''));
      if (!msisdn) {
        return jsonResponse({ error: 'Enter a valid mobile money phone number (8-15 digits).' }, 400);
      }

      const referenceId = crypto.randomUUID();
      const internalRef =
        existingPayment?.internal_reference ??
        `MOMO-${order.order_number}-${referenceId.slice(0, 8)}`;

      let nextStatus: 'waiting_for_approval' | 'successful' | 'failed' = 'waiting_for_approval';
      let mode: 'mtn_sandbox' | 'sandbox_simulator' = 'sandbox_simulator';
      let message = `Collection prompt sent to ${msisdn}. Confirm in Sandbox to complete.`;
      let rawPayload: Record<string, unknown> = {
        sandbox: true,
        mode: 'sandbox_simulator',
        msisdn,
        initiated_at: new Date().toISOString(),
      };

      if (hasLiveMomoSandbox) {
        mode = 'mtn_sandbox';
        const token = await getMtnSandboxAccessToken(
          momoBaseUrl,
          momoSubKey,
          momoApiUser,
          momoApiKey
        );
        await callMtnRequestToPay({
          baseUrl: momoBaseUrl,
          subscriptionKey: momoSubKey,
          accessToken: token,
          referenceId,
          amount: Number(order.total_amount),
          orderNumber: order.order_number,
          msisdn,
          callbackUrl: momoCallbackUrl || undefined,
        });
        const statusResult = await fetchMtnRequestToPayStatus({
          baseUrl: momoBaseUrl,
          subscriptionKey: momoSubKey,
          accessToken: token,
          referenceId,
        });
        nextStatus = mapMtnStatus(statusResult?.status);
        message = `MTN MoMo Sandbox status: ${statusResult?.status ?? 'PENDING'}`;
        rawPayload = {
          sandbox: true,
          mode: 'mtn_sandbox',
          mtn_response: statusResult,
        };
      } else if (allowSimulation) {
        // Mirror MTN MoMo Sandbox deterministic test MSISDNs
        if (msisdn.endsWith('46733123450')) {
          nextStatus = 'failed';
          message = 'Sandbox test (46733123450): Payer account not found.';
          rawPayload = {
            ...rawPayload,
            reason: 'PAYER_NOT_FOUND',
          };
        } else if (msisdn.endsWith('46733123453')) {
          nextStatus = 'waiting_for_approval';
          message = 'Sandbox test (46733123453): Payment is pending approval.';
          rawPayload = {
            ...rawPayload,
            reason: 'ONGOING_PENDING',
          };
        }
      } else {
        return jsonResponse({ error: 'MTN MoMo credentials are not configured' }, 503);
      }

      if (existingPayment) {
        await adminClient
          .from('payments')
          .update({
            provider: 'mtn_momo',
            payer_phone: msisdn,
            external_reference: referenceId,
            status: nextStatus,
            raw_webhook_payload: rawPayload,
          })
          .eq('id', existingPayment.id);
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
        .eq('id', order.id);

      return jsonResponse({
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
        return jsonResponse({ error: 'No payment record found for this order' }, 404);
      }

      let currentStatus = existingPayment.status;
      let message = `Current payment status: ${currentStatus}`;

      if (
        hasLiveMomoSandbox &&
        existingPayment.external_reference &&
        currentStatus === 'waiting_for_approval'
      ) {
        const token = await getMtnSandboxAccessToken(
          momoBaseUrl,
          momoSubKey,
          momoApiUser,
          momoApiKey
        );
        const statusResult = await fetchMtnRequestToPayStatus({
          baseUrl: momoBaseUrl,
          subscriptionKey: momoSubKey,
          accessToken: token,
          referenceId: existingPayment.external_reference,
        });
        const mapped = mapMtnStatus(statusResult?.status);
        message = `MTN MoMo Sandbox status: ${statusResult?.status ?? 'PENDING'}`;
        if (mapped !== currentStatus) {
          currentStatus = mapped;
          await adminClient
            .from('payments')
            .update({
              status: mapped,
              raw_webhook_payload: {
                sandbox: true,
                mode: 'mtn_sandbox',
                mtn_response: statusResult,
              },
            })
            .eq('id', existingPayment.id);
        }
      }

      return jsonResponse({
        mode: hasLiveMomoSandbox ? 'mtn_sandbox' : 'sandbox_simulator',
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
          { error: 'Sandbox simulation is disabled in this environment' },
          403
        );
      }
      if (!existingPayment) {
        return jsonResponse({ error: 'Initiate payment before confirming in sandbox' }, 400);
      }
      if (order.payment_status === 'successful') {
        return jsonResponse({
          mode: 'sandbox_simulator',
          status: 'successful',
          order_number: order.order_number,
          amount: order.total_amount,
          currency: order.currency,
          internal_reference: existingPayment.internal_reference,
          external_reference: existingPayment.external_reference,
          message: 'Order payment is already confirmed.',
        });
      }

      const outcome = String(body?.outcome ?? '').toLowerCase();
      if (outcome !== 'successful' && outcome !== 'failed') {
        return jsonResponse({ error: 'outcome must be successful or failed' }, 400);
      }

      await adminClient
        .from('payments')
        .update({
          status: outcome,
          raw_webhook_payload: {
            sandbox: true,
            mode: 'sandbox_simulator',
            simulated_outcome: outcome,
            confirmed_at: new Date().toISOString(),
          },
        })
        .eq('id', existingPayment.id);

      return jsonResponse({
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

    return jsonResponse({ error: `Unsupported action "${action}"` }, 400);
  } catch (err) {
    const message = err instanceof Error ? err.message : 'Payment sandbox error';
    return jsonResponse({ error: message }, 500);
  }
});

