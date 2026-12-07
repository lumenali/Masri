import { randomBytes, createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { api, accountID, inspectPlan, wrangler, ROOT } from './api.mjs';
import { MODELS, SELECTED } from '../src/translation.mjs';
async function main() {
  const command = process.argv[2];
  if (command === 'confirm-free' && process.argv.includes('--i-checked-workers-free')) {
    writeFileSync(path.join(ROOT, 'free-plan.local.json'), JSON.stringify({ account_id: accountID(), workers_free: true,
      checked_at: new Date().toISOString(), source: 'user-confirmed Workers Free in dashboard' }, null, 2) + '\n');
    console.log('Recorded your explicit Workers Free confirmation for 24 hours. This does not change any plan.'); return;
  }
  if (command === 'check-plan') { console.log(JSON.stringify(await inspectPlan(), null, 2)); return; }
  if (command !== 'deploy') throw new Error('Use check-plan or deploy');
  const plan = await inspectPlan();
  const benchmark = JSON.parse(readFileSync(path.join(ROOT, 'benchmarks/results.json'), 'utf8'));
  for (const [direction, model] of Object.entries(SELECTED)) {
    const rows = benchmark.systems?.[model]?.directions?.[direction];
    if (rows?.length !== 20 || rows.some(r => r.error)) throw new Error('Selected model must pass all 20 live benchmark samples per direction before deployment');
  }
  const catalog = await api(`/accounts/${accountID()}/ai/models/search`);
  for (const key of new Set(Object.values(SELECTED))) {
    const entry = catalog.find(m => m.name === MODELS[key]?.id);
    if (!entry || entry.properties?.some(p => p.property_id === 'require_workers_paid' && String(p.value) === 'true')) {
      throw new Error('Selected model is absent or requires Workers Paid; refusing deployment');
    }
  }
  let connection;
  try { connection = JSON.parse(readFileSync(path.join(ROOT, 'connection.local.json'), 'utf8')); } catch {}
  const subdomain = (await api(`/accounts/${accountID()}/workers/subdomain`)).subdomain;
  const endpoint = `https://masri-translator.${subdomain}.workers.dev`;
  if (!connection || connection.endpoint !== endpoint || !/^[a-f0-9]{64}$/.test(connection.token ?? '')) {
    connection = { endpoint, token: randomBytes(32).toString('hex') };
    writeFileSync(path.join(ROOT, 'connection.local.json'), JSON.stringify(connection, null, 2) + '\n', { mode: 0o600 });
  }
  // First deployment is disabled even if the configuration is accidentally reused.
  wrangler(['deploy', '--var', 'ENABLED:false', '--var', 'FREE_ONLY:true']);
  const digest = createHash('sha256').update(connection.token).digest('hex');
  wrangler(['secret', 'put', 'MASRI_TOKEN_SHA256'], digest + '\n');
  await inspectPlan();
  wrangler(['deploy', '--var', 'ENABLED:true', '--var', 'FREE_ONLY:true']);
  const settings = await api(`/accounts/${accountID()}/workers/scripts/masri-translator/settings`);
  const scriptSettings = await api(`/accounts/${accountID()}/workers/scripts/masri-translator/script-settings`);
  // Cloudflare normalizes disabled observability to null in script-settings.
  const logsDisabled = Object.hasOwn(scriptSettings, 'observability') &&
    (scriptSettings.observability === null || scriptSettings.observability?.enabled === false);
  const safe = logsDisabled && settings.logpush !== true &&
    !(settings.tail_consumers?.length) && !settings.bindings?.some(b => b.type === 'ai' && b.gateway);
  if (!safe) {
    wrangler(['deploy', '--var', 'ENABLED:false', '--var', 'FREE_ONLY:true']);
    throw new Error('Deployment privacy verification failed; service disabled');
  }
  const record = { endpoint, deployed_at: new Date().toISOString(), plan_verification: plan,
    models: SELECTED, observability: scriptSettings.observability, logs_disabled_verified: logsDisabled, logpush: settings.logpush ?? false,
    tail_consumers: settings.tail_consumers ?? [], token_in_app_or_repository: false,
    paid_fallback: false, ai_gateway: false, storage: 'Quota totals and random pending-reservation IDs only, SQLite Durable Object' };
  writeFileSync(path.join(ROOT, 'deployment.local.json'), JSON.stringify(record, null, 2) + '\n');
  console.log(`Deployed ${endpoint}. Logging disabled. Private connection settings saved locally; token was not printed.`);
}
main().catch(e => { console.error(e.stdout || e.stderr ? 'Wrangler operation failed; inspect locally without sharing credentials.' : e.message); process.exitCode = 1; });
