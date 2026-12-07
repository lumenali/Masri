// Only the authored synthetic corpus is ever written by this tool.
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import path from 'node:path';
import { api, accountID, inspectPlan, ROOT } from './api.mjs';
import { MODELS, prepare, options, finish, reservation } from '../src/translation.mjs';
const target = path.join(ROOT, 'benchmarks/results.json');
const cases = JSON.parse(readFileSync(path.join(ROOT, '../benchmarks/cases.json'), 'utf8'));
const plan = await inspectPlan();
mkdirSync(path.dirname(target), { recursive: true });
const report = existsSync(target) ? JSON.parse(readFileSync(target, 'utf8')) : {
  date: new Date().toISOString(), plan_verification: plan,
  method: '20 authored synthetic pairs, both directions; same production JSON prompt/emoji wrapper; temperature 0; max output 512; one reference; no native-speaker ratings; one call per sample; failed outputs count as empty in metrics',
  systems: {}, debit_neurons: 0
};
const day = new Date().toISOString().slice(0, 10);
if (report.budget_day !== day) { report.budget_day = day; report.debit_neurons = 0; }
const choices = process.argv.slice(2);
const models = choices.length ? choices : [...Object.keys(MODELS), 'm2m100'];
for (const key of models) {
  const model = key === 'm2m100' ? { id: '@cf/meta/m2m100-1.2b', input: 31050, output: 31050 } : MODELS[key];
  if (!model) throw new Error('Model not in free candidate allowlist');
  report.systems[key] ??= { model: model.id, directions: {} };
  for (const direction of ['en-arz', 'arz-en']) {
    const rows = report.systems[key].directions[direction] ??= [];
    for (let index = rows.length; index < cases.length; index++) {
      const item = cases[index]; const source = item[direction === 'en-arz' ? 'en' : 'arz'];
      const prepared = prepare(source, direction);
      const worst = key === 'm2m100' ? 150 : reservation(prepared, model);
      if (report.debit_neurons + worst > 8500) throw new Error('Synthetic benchmark free-budget guard reached; resume after UTC reset');
      const start = performance.now(); let output = ''; let error = null; let usage;
      try {
        const params = key === 'm2m100' ? { text: source, source_lang: direction === 'en-arz' ? 'en' : 'ar', target_lang: direction === 'en-arz' ? 'ar' : 'en' } : options(prepared, model);
        const result = await api(`/accounts/${accountID()}/ai/run/${model.id}`, { method: 'POST', body: JSON.stringify(params) });
        usage = result.usage;
        output = key === 'm2m100' ? result.translated_text : finish(prepared, result);
        if (typeof output !== 'string' || !output) throw new Error('Empty output');
      } catch (e) { error = e.message.startsWith('Cloudflare HTTP') ? e.message : 'Invalid model output'; }
      const observed = usage && Number.isFinite(usage.prompt_tokens) && Number.isFinite(usage.completion_tokens)
        ? (usage.prompt_tokens * model.input + usage.completion_tokens * model.output) / 1e6 : worst;
      report.debit_neurons += observed;
      rows.push({ source, reference: item[direction === 'en-arz' ? 'arz' : 'en'], tag: item.tag,
        output: output ?? '', seconds: Number(((performance.now() - start) / 1000).toFixed(3)), error, usage });
      writeFileSync(target, JSON.stringify(report, null, 2) + '\n');
      console.log(`${key} ${direction} ${index + 1}/${cases.length}: ${error ? 'FAILED ' + error : 'ok'} (${rows.at(-1).seconds}s)`);
      // An unavailable model is recorded once, rather than repeatedly hitting it.
      if (error?.startsWith('Cloudflare HTTP')) break;
    }
  }
}
console.log('Synthetic benchmark saved. No user conversations were used.');
