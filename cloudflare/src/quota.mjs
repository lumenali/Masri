export const DAILY_NEURONS = 8000;
export const DAILY_REQUESTS = 500;
export function takeQuota(previous, cost, now = Date.now()) {
  if (!Number.isSafeInteger(cost) || cost < 1 || cost > DAILY_NEURONS) throw new Error('Invalid reservation');
  const day = new Date(now).toISOString().slice(0, 10);
  const minute = Math.floor(now / 60000);
  const row = previous?.day === day ? structuredClone(previous) : { day, used: 0, count: 0, minute, burst: 0, pending: {} };
  if (row.minute !== minute) { row.minute = minute; row.burst = 0; }
  if (row.used + cost > DAILY_NEURONS || row.count >= DAILY_REQUESTS) {
    return { ok: false, reason: 'Daily free budget reached', retry: Math.ceil((Date.parse(day + 'T00:00:00Z') + 86400000 - now) / 1000) };
  }
  if (row.burst >= 20) return { ok: false, reason: 'Too many requests', retry: 60 - Math.floor(now / 1000) % 60 };
  const ticket = crypto.randomUUID();
  row.pending[ticket] = cost;
  row.used += cost; row.count++; row.burst++;
  return { ok: true, row, ticket };
}

export function settleQuota(previous, ticket, actual, now = Date.now()) {
  if (!Number.isSafeInteger(actual) || actual < 0 || !/^[a-f0-9-]{36}$/.test(ticket ?? '')) throw new Error('Invalid settlement');
  if (previous?.day !== new Date(now).toISOString().slice(0, 10) || previous?.pending?.[ticket] === undefined) return previous;
  const row = structuredClone(previous); const reserved = row.pending[ticket];
  row.used -= Math.max(0, reserved - actual); delete row.pending[ticket];
  return row;
}

// SQLite-backed Durable Object, available on Workers Free. Only a numerical quota
// counters and random reservation IDs are stored. Message text, prompts,
// responses, tokens and IPs never enter it.
export class FreeBudget {
  constructor(state) { this.state = state; }
  async fetch(request) {
    try {
      const url = new URL(request.url);
      if (url.pathname === '/settle') {
        await this.state.storage.transaction(async txn => {
          const previous = await txn.get('quota');
          const next = settleQuota(previous, url.searchParams.get('ticket'), Number(url.searchParams.get('actual')));
          if (next) await txn.put('quota', next);
        });
        return Response.json({ ok: true });
      }
      const cost = Number(url.searchParams.get('cost'));
      const result = await this.state.storage.transaction(async txn => {
        const next = takeQuota(await txn.get('quota'), cost);
        if (next.ok) await txn.put('quota', next.row);
        return next;
      });
      return Response.json(result.ok ? { ok: true, ticket: result.ticket } : { error: result.reason }, {
        status: result.ok ? 200 : 429,
        headers: result.ok ? {} : { 'Retry-After': String(result.retry) }
      });
    } catch { return Response.json({ error: 'Budget unavailable' }, { status: 503 }); }
  }
}
