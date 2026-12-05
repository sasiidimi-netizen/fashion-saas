import type { FastifyReply, FastifyRequest } from 'fastify';

// Spec 10.1 / line 2685: rate limiting for OTP, login, checkout, coupon redemption,
// public order lookup and sensitive actions. Fixed-window, in-memory. The free-tier
// deployment is a single process, so a process-local map is exact; the spec allows
// PostgreSQL-backed mechanisms initially and Redis only when justified (line 2456).
// OTP endpoints are provider-blocked (no SMS provider), so login and the public
// checkout/lookup flows carry the limits.

type Bucket = { count: number; reset: number };

export class RateLimiter {
  private buckets = new Map<string, Bucket>();
  constructor(private maxKeys = 10000) {}

  hit(key: string, limit: number, windowMs: number, now = Date.now()): { allowed: boolean; retryAfterSec: number } {
    let b = this.buckets.get(key);
    if (!b || b.reset <= now) {
      if (this.buckets.size >= this.maxKeys) {
        for (const [k, v] of this.buckets) if (v.reset <= now) this.buckets.delete(k);
        if (this.buckets.size >= this.maxKeys) this.buckets.delete(this.buckets.keys().next().value as string);
      }
      b = { count: 0, reset: now + windowMs };
      this.buckets.set(key, b);
    }
    b.count += 1;
    return { allowed: b.count <= limit, retryAfterSec: Math.max(1, Math.ceil((b.reset - now) / 1000)) };
  }
}

export type RateRule = { name: string; method: string; match: RegExp; limit: number; windowMs: number };

export const defaultRules: RateRule[] = [
  { name: 'auth.login', method: 'POST', match: /^\/v1\/auth\/login$/, limit: 10, windowMs: 5 * 60_000 },
  { name: 'auth.register', method: 'POST', match: /^\/v1\/auth\/register$/, limit: 10, windowMs: 5 * 60_000 },
  { name: 'auth.refresh', method: 'POST', match: /^\/v1\/auth\/refresh$/, limit: 30, windowMs: 5 * 60_000 },
  // checkout and quote (coupon redemption runs inside quote)
  { name: 'checkout.order', method: 'POST', match: /^\/public\/[a-z0-9-]+\/orders$/, limit: 10, windowMs: 60_000 },
  { name: 'checkout.quote', method: 'POST', match: /^\/public\/[a-z0-9-]+\/quote$/, limit: 30, windowMs: 60_000 },
  { name: 'lite.order', method: 'POST', match: /^\/public\/[a-z0-9-]+\/lite-orders$/, limit: 15, windowMs: 60_000 },
  // public order/return lookup is an enumeration surface (phone + order id)
  { name: 'returns.lookup', method: 'POST', match: /^\/public\/[a-z0-9-]+\/returns\/lookup$/, limit: 10, windowMs: 60_000 },
  { name: 'returns.create', method: 'POST', match: /^\/public\/[a-z0-9-]+\/returns$/, limit: 10, windowMs: 60_000 },
  { name: 'returns.timeline', method: 'GET', match: /^\/public\/[a-z0-9-]+\/returns\/[A-Za-z0-9_-]+$/, limit: 20, windowMs: 60_000 },
];

export function rateLimitHook(limiter: RateLimiter, rules: RateRule[]) {
  return async (req: FastifyRequest, reply: FastifyReply) => {
    const url = req.url.split('?')[0];
    for (const r of rules) {
      if (r.method !== req.method || !r.match.test(url)) continue;
      const key = `${r.name}:${req.ip || 'unknown'}`;
      const res = limiter.hit(key, r.limit, r.windowMs);
      if (!res.allowed) {
        reply.header('retry-after', String(res.retryAfterSec));
        return reply.code(429).send({ error: 'rate_limited', message: 'Too many attempts. Please wait a moment and try again.' });
      }
      return; // first matching rule wins
    }
  };
}
