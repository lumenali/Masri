import assert from 'node:assert/strict';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import { ROOT, inspectPlan } from './api.mjs';
await inspectPlan();
const { endpoint, token } = JSON.parse(readFileSync(path.join(ROOT, 'connection.local.json'), 'utf8'));
async function call(route, body, authorized = true) {
  return fetch(endpoint + route, { method: body === undefined ? 'GET' : 'POST',
    headers: { 'Content-Type': 'application/json', ...(authorized ? { Authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(25000), redirect: 'error' });
}
const record = { tested_at: new Date().toISOString(), endpoint, synthetic_only: true, rows: [], checks: [] };
assert.equal((await call('/health', undefined, false)).status, 401); record.checks.push('unauthenticated requests rejected');
const health = await call('/health'); assert.equal(health.status, 200); record.checks.push('authenticated HTTPS health ready');
for (const [text, direction] of [['Where are you now? 😂', 'en-arz'], ['وحشتني اوي ❤️', 'arz-en'], ['Hi 👨‍👩‍👧‍👦 👍🏽\nHow are you?', 'en-arz']]) {
  const started = performance.now(); const response = await call('/translate', { text, direction });
  assert.equal(response.status, 200); assert.match(response.headers.get('Cache-Control'), /no-store/);
  const data = await response.json(); assert.ok(data.text);
  for (const preserved of ['😂', '❤️', '👨‍👩‍👧‍👦', '👍🏽', '\n'].filter(item => text.includes(item))) assert.ok(data.text.includes(preserved));
  record.rows.push({ text, direction, output: data.text, seconds: Number(((performance.now() - started) / 1000).toFixed(3)) });
}
const invalid = await call('/translate', { text: 'SYNTHETIC_INVALID_MARKER', direction: 'unknown' });
assert.equal(invalid.status, 422); assert.ok(!(await invalid.text()).includes('SYNTHETIC_INVALID_MARKER'));
record.checks.push('both real directions, exact emoji and line breaks, no HTTP caching, invalid-input redaction');
mkdirSync(path.join(ROOT, 'benchmarks'), { recursive: true });
writeFileSync(path.join(ROOT, 'benchmarks/http-smoke-results.json'), JSON.stringify(record, null, 2) + '\n');
console.log('Live HTTPS smoke passed. Synthetic results saved; endpoint token was not printed.');
