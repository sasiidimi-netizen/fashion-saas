import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';

test('public API allows cross-origin buyer storefronts (surge.sh snapshots)', async () => {
  const { app } = await seed();
  const pre = await app.inject({ method: 'OPTIONS', url: '/public/some-slug/lite-orders', headers: { origin: 'https://zzprobe.surge.sh', 'access-control-request-method': 'POST', 'access-control-request-headers': 'content-type,idempotency-key' } });
  assert.equal(pre.statusCode, 204);
  assert.equal(pre.headers['access-control-allow-origin'], '*');
  assert.match(String(pre.headers['access-control-allow-headers']), /idempotency-key/);
  const miss = await app.inject({ method: 'GET', url: '/public/no-such-slug/lite-store', headers: { origin: 'https://zzprobe.surge.sh' } });
  assert.equal(miss.statusCode, 404);
  assert.equal(miss.headers['access-control-allow-origin'], '*');
  const priv = await app.inject({ method: 'GET', url: '/v1/auth/me', headers: { origin: 'https://zzprobe.surge.sh' } });
  assert.equal(priv.headers['access-control-allow-origin'], undefined);
  await app.close();
});
