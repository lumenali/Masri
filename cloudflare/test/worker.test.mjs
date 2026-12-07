import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import worker from '../src/worker.mjs';
import { FreeBudget, takeQuota, settleQuota, DAILY_NEURONS } from '../src/quota.mjs';
import { prepare, finish, translate, MODELS, reservation } from '../src/translation.mjs';
import { readFileSync } from 'node:fs';
const token = 'test-token-only-'.repeat(4);
const hash = createHash('sha256').update(token).digest('hex');
function environment() {
  const calls = []; const reservations = [];
  return { calls, reservations, MASRI_TOKEN_SHA256: hash, FREE_ONLY: 'true', ENABLED: 'true',
    AI: { async run(model, params) {
      calls.push({ model, params });
      const spans = JSON.parse(params.messages[1].content);
      return { response: JSON.stringify({ translations: spans.map(() => 'ازيك') }) };
    } },
    FREE_BUDGET: { idFromName: name => name, get: () => ({ async fetch(url) {
      reservations.push(url); return Response.json({ ok: true });
    } }) }
  };
}
function request(data = { text: 'Hi', direction: 'en-arz' }, extra = {}) {
  return new Request('https://masri.example/translate', { method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(data), ...extra });
}
test('authenticated translation uses fixed model and protocol, no cache or CORS', async () => {
  const env = environment(); const response = await worker.fetch(request(), env);
  assert.equal(response.status, 200); assert.deepEqual(await response.json(), { text: 'ازيك' });
  assert.match(response.headers.get('Cache-Control'), /no-store/);
  assert.equal(response.headers.get('Access-Control-Allow-Origin'), null);
  assert.equal(env.calls.length, 1); assert.equal(env.reservations.length, 1);
  assert.equal(env.calls[0].params.max_tokens, 512);
  assert.equal(env.calls[0].params.temperature, 0);
});
test('invalid token never enters quota or inference, error does not echo input', async () => {
  const env = environment();
  const response = await worker.fetch(request(undefined, { headers: { Authorization: 'Bearer wrong' } }), env);
  assert.equal(response.status, 401); assert.equal(env.calls.length, 0);
  assert.equal(env.reservations.length, 0); assert.equal(await response.text(), '{"error":"Unauthorized"}');
});
test('service fails closed unless Free-only deployment is enabled', async () => {
  for (const key of ['FREE_ONLY', 'ENABLED', 'MASRI_TOKEN_SHA256']) {
    const env = environment(); delete env[key];
    assert.notEqual((await worker.fetch(request(), env)).status, 200);
    assert.equal(env.calls.length, 0);
  }
});
test('validation, unsupported routes and body limit reject before AI', async () => {
  const env = environment();
  for (const data of [{ text: '', direction: 'en-arz' }, { text: 'x'.repeat(601), direction: 'arz-en' },
    { text: 'x', direction: 'en-fr' }, { text: 'x', direction: 'en-arz', model: 'paid' },
    { text: 'x\u0000', direction: 'arz-en' }, null]) {
    const response = await worker.fetch(request(data), env); assert.equal(response.status, 422);
  }
  assert.equal((await worker.fetch(request(undefined, { body: '{'.repeat(5000) }), env)).status, 422);
  assert.equal((await worker.fetch(new Request('https://masri.example/translate?text=secret', {
    headers: { Authorization: `Bearer ${token}` } }), env)).status, 404);
  assert.equal((await worker.fetch(new Request('http://masri.example/translate'), env)).status, 400);
  assert.equal(env.calls.length, 0);
});
test('streamed body cannot bypass byte limit', async () => {
  const env = environment(); const stream = new ReadableStream({ start(controller) {
    controller.enqueue(new Uint8Array(3000)); controller.enqueue(new Uint8Array(3000)); controller.close();
  } });
  assert.equal((await worker.fetch(request(undefined, { body: stream, duplex: 'half' }), env)).status, 422);
  assert.equal(env.calls.length, 0);
});
test('quota failure prevents inference and sends retry information', async () => {
  const env = environment(); env.FREE_BUDGET.get = () => ({ fetch: async () =>
    Response.json({ error: 'Quota' }, { status: 429, headers: { 'Retry-After': '600' } }) });
  const response = await worker.fetch(request(), env);
  assert.equal(response.status, 429); assert.equal(response.headers.get('Retry-After'), '600');
  assert.equal(env.calls.length, 0);
});
test('upstream failure is redacted without retry or paid fallback', async () => {
  const env = environment(); let count = 0;
  env.AI.run = async () => { count++; throw new Error('private source text'); };
  const response = await worker.fetch(request(), env);
  assert.equal(response.status, 503); assert.equal(count, 1);
  assert.doesNotMatch(await response.text(), /private source text/);
});
test('wrapper preserves exact emoji graphemes, skin tones, newlines and edge whitespace', async () => {
  const env = environment();
  const source = ' Hi 👨‍👩‍👧‍👦 👍🏽\nHello ❤️  ';
  assert.equal(await translate(env.AI, source, 'en-arz'), ' ازيك 👨‍👩‍👧‍👦 👍🏽\nازيك ❤️  ');
  assert.equal(await translate(env.AI, '😂 ❤️', 'arz-en'), '😂 ❤️');
  assert.equal(env.calls.length, 1);
});
test('strict output schema rejects prose, missing spans, extra keys, control text and truncation', () => {
  const prepared = prepare('Hi', 'en-arz');
  for (const response of ['Here is a translation', '{"translations":[]}',
    '{"translations":["x"],"extra":1}', '{"translations":["x\\n"]}', '{"translations":[123]}']) {
    assert.throws(() => finish(prepared, { response }));
  }
  assert.throws(() => finish(prepared, { response: '{"translations":["x"]}', finish_reason: 'length' }));
  assert.equal(finish(prepared, { response: '{"translations":["اهلا 👨‍👩‍👧‍👦"]}' }), 'اهلا 👨‍👩‍👧‍👦');
  assert.equal(finish(prepared, { response: { translations: ['ازيك؟'] } }), 'ازيك؟');
});
test('daily quota reserves before AI, resets at UTC midnight and burst limits', () => {
  let previous; let ok = 0; const now = Date.parse('2026-12-06T23:00:00Z');
  while (true) {
    const result = takeQuota(previous, 1000, now + ok * 61000);
    if (!result.ok) { assert.match(result.reason, /Daily/); break; }
    previous = result.row; ok++;
  }
  assert.equal(ok, DAILY_NEURONS / 1000);
  assert.equal(takeQuota(previous, 1000, Date.parse('2026-12-07T00:00:00Z')).ok, true);
  previous = undefined;
  for (let i = 0; i < 20; i++) previous = takeQuota(previous, 1, now).row;
  assert.equal(takeQuota(previous, 1, now).ok, false);
  assert.throws(() => takeQuota(undefined, NaN));
  assert.ok(reservation(prepare('Hello', 'en-arz'), MODELS.llama70) > 100);
});
test('Durable Object transactions persist a numeric-only budget across instances', async () => {
  const values = new Map(); let tail = Promise.resolve();
  const state = { storage: { transaction(fn) {
    const operation = tail.then(() => fn({ get: async k => values.get(k), put: async (k, v) => values.set(k, v) }));
    tail = operation.catch(() => {}); return operation;
  } } };
  const responses = await Promise.all(Array.from({ length: 12 }, () =>
    new FreeBudget(state).fetch(new Request('https://budget/reserve?cost=1000', { method: 'POST' }))));
  assert.equal(responses.filter(r => r.status === 200).length, 8);
  assert.equal(values.get('quota').used, 8000);
  assert.deepEqual(Object.keys(values.get('quota')).sort(), ['burst', 'count', 'day', 'minute', 'pending', 'used']);
});
test('settlements refund only an existing reservation once, never another day or request count', () => {
  const now = Date.parse('2026-12-06T23:00:00Z');
  const reserved = takeQuota(undefined, 1000, now);
  const settled = settleQuota(reserved.row, reserved.ticket, 12, now);
  assert.equal(settled.used, 12); assert.equal(settled.count, 1);
  assert.equal(Object.keys(settled.pending).length, 0);
  assert.equal(settleQuota(settled, reserved.ticket, 0, now).used, 12);
  assert.equal(settleQuota(reserved.row, reserved.ticket, 0, now + 86400000).used, 1000);
});
test('deployed config explicitly disables logs, traces, preview URLs and metrics; SQLite only', () => {
  const config = JSON.parse(readFileSync(new URL('../wrangler.json', import.meta.url)));
  assert.equal(config.observability.enabled, false); assert.equal(config.observability.logs.enabled, false);
  assert.equal(config.observability.logs.invocation_logs, false); assert.equal(config.observability.traces.enabled, false);
  assert.equal(config.logpush, false); assert.equal(config.preview_urls, false);
  assert.equal(config.send_metrics, false); assert.equal(config.vars.ENABLED, 'false');
  assert.deepEqual(config.migrations[0].new_sqlite_classes, ['FreeBudget']);
  assert.equal(config.ai.gateway, undefined);
});
