import { translate } from './translation.mjs';
export { FreeBudget } from './quota.mjs';
const encoder = new TextEncoder();
const headers = { 'Cache-Control': 'no-store, private', 'Content-Type': 'application/json; charset=utf-8',
  'X-Content-Type-Options': 'nosniff', 'Strict-Transport-Security': 'max-age=31536000', 'Referrer-Policy': 'no-referrer' };
function reply(data, status = 200, extra = {}) { return Response.json(data, { status, headers: { ...headers, ...extra } }); }
async function authenticated(request, expected) {
  const value = request.headers.get('Authorization') ?? '';
  if (!/^[a-f0-9]{64}$/.test(expected ?? '') || !/^Bearer [\x21-\x7e]{24,128}$/.test(value)) return false;
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', encoder.encode(value.slice(7))));
  let different = 0;
  for (let i = 0; i < 32; i++) different |= digest[i] ^ parseInt(expected.slice(i * 2, i * 2 + 2), 16);
  return different === 0;
}
async function boundedJSON(request) {
  if (!request.body) throw new Error('Empty body');
  const reader = request.body.getReader(); const chunks = []; let length = 0;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      length += value.byteLength;
      if (length > 4096) { await reader.cancel(); throw new Error('Oversized'); }
      chunks.push(value);
    }
  } finally { reader.releaseLock(); }
  const bytes = new Uint8Array(length); let offset = 0;
  for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.length; }
  return JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(bytes));
}
export default {
  async fetch(request, env) {
    let denied;
    try {
      const url = new URL(request.url);
      if (url.protocol !== 'https:') return reply({ error: 'HTTPS required' }, 400);
      if (!await authenticated(request, env.MASRI_TOKEN_SHA256)) return reply({ error: 'Unauthorized' }, 401);
      if (env.FREE_ONLY !== 'true' || env.ENABLED !== 'true') return reply({ error: 'Free service disabled' }, 503);
      if (url.search || !['/translate', '/health'].includes(url.pathname)) return reply({ error: 'Not found' }, 404);
      if (url.pathname === '/health' && request.method === 'GET') return reply({ status: 'ready', protocol: 1 });
      if (url.pathname !== '/translate' || request.method !== 'POST') return reply({ error: 'Method not allowed' }, 405);
      if (request.headers.get('Content-Type')?.split(';')[0].trim() !== 'application/json') return reply({ error: 'JSON required' }, 415);
      let data;
      try { data = await boundedJSON(request); } catch { return reply({ error: 'Invalid or oversized request' }, 422); }
      if (!data || typeof data !== 'object' || Array.isArray(data) || Object.keys(data).some(k => !['text', 'direction'].includes(k)) ||
          typeof data.text !== 'string' || !data.text.trim() || [...data.text].length > 600 ||
          !['en-arz', 'arz-en'].includes(data.direction) || /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f]/u.test(data.text)) {
        return reply({ error: 'Invalid request' }, 422);
      }
      const output = await translate(env.AI, data.text, data.direction, undefined, async cost => {
        const object = env.FREE_BUDGET.get(env.FREE_BUDGET.idFromName('masri-free-budget-v1'));
        const response = await object.fetch(`https://budget/reserve?cost=${cost}`, { method: 'POST' });
        if (!response.ok) {
          denied = reply({ error: response.status === 429 ? 'Free quota or rate limit reached' : 'Budget unavailable' },
            response.status === 429 ? 429 : 503, { 'Retry-After': response.headers.get('Retry-After') ?? '60' });
          throw new Error('Budget denied');
        }
        const { ticket } = await response.json();
        if (ticket) return async actual => {
          const settled = await object.fetch(`https://budget/settle?ticket=${encodeURIComponent(ticket)}&actual=${actual}`, { method: 'POST' });
          if (!settled.ok) throw new Error('Settlement failed');
        };
      });
      return reply({ text: output });
    } catch { return denied ?? reply({ error: 'Translation unavailable; free limit may be reached' }, 503); }
  }
};
