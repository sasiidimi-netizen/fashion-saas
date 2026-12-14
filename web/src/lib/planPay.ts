import { ApiError, api } from './api';

/**
 * Paying for the plan, by card through the worker's Cashfree checkout.
 *
 * The page asks the server to start a payment, the server answers with an address it made itself, and the
 * tab goes there. No key ever reaches the browser, no third-party script is loaded, and nothing here decides
 * that a payment happened: only the provider's webhook moves a plan, and the site reads the result back from
 * /lite.
 */

type Start = { checkout_url?: string; gateway?: string; mode?: string; existing?: boolean };

/** A checkout address that is safe to send the tab to, or '' when the server did not give one. */
export function checkoutTarget(url?: string): string {
  const u = (url ?? '').trim();
  if (/^https:\/\//i.test(u)) return u;
  // The worker answers relative to its own origin; this app reaches the worker under /api.
  if (u.startsWith('/')) return '/api' + u;
  return '';
}

export type PayResult =
  | { kind: 'go'; url: string }
  | { kind: 'said'; message: string };

/**
 * Every way this can end, said in a sentence a seller can act on. The status code and the server's own name
 * for the problem never reach the screen.
 */
export function paySentence(e: unknown): string {
  const err = e as ApiError;
  const code = err?.code ?? '';
  switch (code) {
    // 409: there is nothing to pay for, which is good news, not a failure.
    case 'already_subscribed':
      return 'Your plan is already running, so there is nothing to pay right now.';
    case 'payments_not_configured':
      return 'Card payments are not switched on for this shop yet. Nothing was charged.';
    case 'store_phone_required':
      return 'Add a phone number to your shop, then come back to pay.';
    case 'gateway_error':
      return 'The payment provider did not answer. Nothing was charged. Try again in a moment.';
    case 'not_found':
      return 'This shop has no plan to pay for.';
    case 'forbidden':
      return 'Only the shop owner can pay for the plan.';
    default:
      break;
  }
  if (err?.status === 0) return 'You are offline. Nothing was charged; try again when you are back.';
  return 'The payment could not start. Nothing was charged. Try again.';
}

export async function startPlanPayment(storeId: string): Promise<PayResult> {
  try {
    const r = await api<Start>('POST', `/v1/stores/${storeId}/billing/subscribe`, {});
    const url = checkoutTarget(r?.checkout_url);
    // A checkout that already exists is the same checkout: go there rather than start a second one.
    if (url) return { kind: 'go', url };
    return { kind: 'said', message: 'The payment could not start. Nothing was charged. Try again.' };
  } catch (e) {
    return { kind: 'said', message: paySentence(e) };
  }
}
