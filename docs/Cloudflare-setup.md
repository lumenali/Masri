# Cloudflare Free setup

The translator is deployed at **https://masri-translator.imalikassem.workers.dev**. Your PC can be off after installation and connection setup. The phone needs internet and keyboard Full Access.

## Connect the delivered IPA

1. Sign/install the new `Masri-unsigned.ipa`, keeping the keyboard extension. Follow [iPhone installation](iPhone-install.md).
2. Find your private `Masri-Cloudflare-setup.local.json` delivered alongside the IPA. It contains the HTTPS endpoint and random bearer token. This file is deliberately excluded from GitHub and the source ZIP. Keep it private.
3. In the Masri app, enter its endpoint and token, then tap **Test translation**. Tap **Save & copy keyboard setup**.
4. Switch to the Masri keyboard, then **⚙ → Paste setup** within two minutes. Existing LAN settings must be replaced.
5. Type in Masri mode and pause; copy an Egyptian message and use **Read copy**. Confirm the field changes only for your outgoing draft. The original English, cursor arrows, Keep and English toggle work as before.

Alternatively, transfer the private JSON to your own iPhone, copy its complete text, then use **⚙ → Paste setup** directly. Do not paste this configuration into a conversation, a public issue, this public repository, or an online JSON viewer. Anyone with its token can use your limited endpoint.

Free Apple provisioning still needs renewal, normally every seven days. That signing requirement is separate from Cloudflare hosting. Your Windows PC is not the translation server anymore.

## Free-plan boundary

The no-charge boundary is **Workers Free at the Cloudflare account level**. Cloudflare documents 10,000 AI neurons per day, resetting at 00:00 UTC; requests above that allowance fail. Workers Free also limits Worker requests and SQLite Durable Object usage. None of these limits automatically activates a paid subscription.

The account's Workers & Pages dashboard screenshot showed its matching account ID, 0 / 100,000 daily requests and an Upgrade button. The OAuth credential can deploy scripts and run AI but cannot read billing subscriptions; dashboard evidence was therefore used for the Free-plan check. No billing-write scope, payment method, paid plan, AI Gateway credits or external API account was requested or configured.

Masri's deploy/benchmark scripts fail closed unless they can verify Free status through the subscription API, or a dated, explicit dashboard confirmation exists locally. A website/domain's Free plan is not sufficient. The deployed configuration cannot prevent an account owner from later upgrading the account or changing the code. **Keep this account on Workers Free.** A request counter is not a substitute for that account-level boundary on a Paid plan; Worker invocations themselves could then be billed. No promise of zero cost applies after an external plan upgrade.

Additional safeguards:

- Only allowlisted Cloudflare-hosted models; deployment rejects absent or paid-required selected models. Fixed models per direction; request bodies cannot select one.
- No AI Gateway, paid fallback, credit purchase, scheduled jobs or automatic plan changes.
- A single SQLite Durable Object reserves usage before inference: 8,000 neurons and 500 translation calls per UTC day, with 20 calls per minute. No per-instance reset loophole.
- Successful inference reconciles against Cloudflare's reported numerical neurons plus 10%; missing usage or failed calls keep the pessimistic reservation. Interrupted calls can therefore use up the local guard early. Other account traffic also shares the provider's allowance.
- Free-limit errors leave English editable. The phone never retries automatically. The EN strip offers a manual retry; limits reset at UTC midnight, while short rate limits recover sooner.

Sources: [Workers AI pricing](https://developers.cloudflare.com/workers-ai/platform/pricing/), [Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/), [Durable Objects Free pricing](https://developers.cloudflare.com/durable-objects/platform/pricing/).

## Privacy and security

HTTPS is required by the new app; arbitrary HTTP loads and Local Network permissions were removed. A 256-bit random bearer token authenticates every route. Its hash is the only credential in Worker secrets. Cloudflare administrative OAuth/API credentials stay on the setup computer, outside the Worker and IPA. The endpoint is reachable publicly but returns 401 without the private token; no browser CORS access is granted.

Workers Logs, invocation logs, traces, Logpush and preview URLs are disabled. There are no console calls or error-body dumps in the production Worker. Errors are generic and never echo input. No message is sent to KV, R2, a database, AI Gateway, analytics, a tail consumer or logs. The Durable Object receives only a numerical reservation and random ID; it never receives conversation text. HTTP responses and the iOS client do not cache translations.

Models are invoked through the direct stateless Workers AI binding. `store: false` is set for the selected models. Cloudflare's [data policy](https://developers.cloudflare.com/workers-ai/platform/data-usage/) states zero retention for standard inference after processing/delivery and no training on content, with security/legal exceptions and operational metadata retention. Provider runtime memory and automatic tensor/prefix caching are controlled by Cloudflare, not Masri. Masri makes no claim of forensic erasure or control over Cloudflare infrastructure. No received-chat history is available to this keyboard.

## Maintenance from Windows

No maintenance terminal must stay running. For a deliberate source redeployment, use Node 24 and PowerShell in the repository:

```powershell
cd cloudflare
npm.cmd ci --ignore-scripts --no-audit --no-fund
npx.cmd wrangler login --scopes account:read user:read workers_scripts:write ai:write
$env:CLOUDFLARE_ACCOUNT_ID = 'YOUR_ACCOUNT_ID'
npm.cmd test
npm.cmd run check-plan
```

If the subscription API denies billing reads, verify Workers Free in the dashboard and run `node scripts/manage.mjs confirm-free --i-checked-workers-free` to record that explicit confirmation locally for 24 hours. Then `npm.cmd run deploy` verifies the selected benchmark and disables the service if deployed logging settings are unsafe. `npm.cmd run smoke` uses only synthetic messages to test both directions. Deployment is not performed by GitHub Actions, and no Cloudflare secret is uploaded there.

To rotate the endpoint token, remove only `cloudflare/connection.local.json`, then run the guarded deployment command. It generates a new random token, invalidates the old token and saves new local setup; transfer that to the phone. To suspend translation without deleting data, deploy with `ENABLED:false`, or use the Cloudflare dashboard's Worker disable control. No Windows migration, background service, startup agent or firewall rule is part of this setup.
