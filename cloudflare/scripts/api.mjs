import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { readFileSync } from 'node:fs';
export const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
export const CLI = path.join(ROOT, 'node_modules/wrangler/bin/wrangler.js');
const childEnv = { ...process.env, WRANGLER_SEND_METRICS: 'false', WRANGLER_LOG: 'error' };
export function wrangler(args, input) {
  return execFileSync(process.execPath, [CLI, ...args], { cwd: ROOT, env: childEnv,
    encoding: 'utf8', input, stdio: ['pipe', 'pipe', 'pipe'], timeout: 120000 });
}
let accessToken;
export function authToken() {
  if (!accessToken) {
    // Supported CLI command, captured in memory. Never print its output or persist it.
    const credentials = JSON.parse(wrangler(['auth', 'token', '--json']));
    if (!credentials.token) throw new Error('Cloudflare login required');
    accessToken = credentials.token;
  }
  return accessToken;
}
export async function api(route, options = {}) {
  const response = await fetch('https://api.cloudflare.com/client/v4' + route, {
    ...options, headers: { Authorization: 'Bearer ' + authToken(), 'Content-Type': 'application/json', ...options.headers },
    signal: AbortSignal.timeout(60000), redirect: 'error'
  });
  const payload = await response.json();
  if (!response.ok || payload.success === false) {
    // Codes only: provider errors can contain request content. Never echo them.
    throw new Error(`Cloudflare HTTP ${response.status}; codes ${(payload.errors ?? []).map(e => e.code).join(',')}`);
  }
  return payload.result;
}
export function accountID() {
  const account = process.env.CLOUDFLARE_ACCOUNT_ID;
  if (!/^[a-f0-9]{32}$/.test(account ?? '')) throw new Error('Set CLOUDFLARE_ACCOUNT_ID to your own Workers Free account ID');
  return account;
}
export async function inspectPlan() {
  const account = accountID();
  let subscriptions;
  try { subscriptions = await api(`/accounts/${account}/subscriptions`); }
  catch {
    // OAuth deliberately lacks billing write permissions. A dated, explicit user
    // check of Workers Free may be used; never infer this from a domain's plan.
    let confirmation;
    try { confirmation = JSON.parse(readFileSync(path.join(ROOT, 'free-plan.local.json'))); } catch {}
    if (confirmation?.account_id !== account || confirmation?.workers_free !== true ||
        confirmation?.source !== 'user-confirmed Workers Free in dashboard' ||
        Date.now() - Date.parse(confirmation.checked_at) > 86400000 ||
        !Number.isFinite(Date.parse(confirmation?.checked_at))) {
      throw new Error('Cannot verify Workers Free: subscription API unavailable. Explicit dashboard confirmation required. No inference or deployment was attempted.');
    }
    return { checked_at: confirmation.checked_at, workers_free: true, method: confirmation.source };
  }
  if (!Array.isArray(subscriptions)) throw new Error('Cannot verify Free plan');
  const paid = subscriptions.filter(s => {
    const plan = JSON.stringify(s.rate_plan ?? {}).toLowerCase();
    return /worker|durable|ai_gateway|workers_ai/.test(plan) &&
      !(/free/.test(plan) && Number(s.price ?? 0) === 0);
  });
  if (paid.length) throw new Error('Refusing inference/deployment: a paid or unrecognized developer subscription exists');
  return { checked_at: new Date().toISOString(), workers_free: true,
    method: 'Successful account subscription listing; no paid developer subscription',
    subscription_count: subscriptions.length };
}
