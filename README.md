# Masri مصري

A personal native iPhone keyboard: type English, pause, and get Egyptian Arabic in the conversation's actual message field. The original English stays in a small in-memory editor above the keys. **Masri never sends a message.**

Swift + UIKit companion app and Custom Keyboard Extension; HTTPS translation through your own Cloudflare Workers AI **Free** account. **Your Windows PC can be off.** No paid inference, subscription, always-on PC, analytics, conversation database or translation cache. Ordinary English typing works without network access. Translation text is processed by Cloudflare.

## Start here

1. [Connect the Cloudflare Free translator](docs/Cloudflare-setup.md).
2. [Sign and install the unsigned IPA from Windows](docs/iPhone-install.md).
3. Add Masri in iPhone keyboard settings, enable Full Access, and transfer the PC connection using the companion app's setup button.

The [GitHub Actions workflow](https://github.com/lumenali/Masri/actions/workflows/ios.yml) compiles an **unsigned ARM64 device IPA containing the keyboard extension**. Download the `Masri-unsigned-iPhone` artifact, extract it, and sign/install `Masri-unsigned.ipa` with iLoader or SideStore. An unsigned IPA cannot launch until signed. Do not remove app extensions when signing.

## Typing

- **English / Masri مصري** switches between normal typing and translation. Start Masri before entering a new draft; existing message text is not silently adopted.
- In Masri, typing edits the original English and immediately displays that English in the field. After **650 ms** without typing, it translates the active draft and replaces only its own verified text. Network/inference latency comes after that pause.
- The **EN** strip retains the source. **◀ / ▶** move its editing cursor; backspace edits the English source, including after translation. The source editor is limited to 160 Swift Characters per draft to reduce problems with truncated host context.
- **Keep** ends the current draft and leaves the current field text alone. It does not flush a pending translation or send anything. Wait for Arabic before using it if you want to keep Arabic. Continue typing to start a new segment.
- Switching to **English** restores the active draft's English if ownership is still valid. No history is saved.
- **Read copy** reads the clipboard only when tapped, translates up to 600 characters of Egyptian Arabic into English, and shows it in the keyboard panel. It does not insert the result into your reply. **Close translation** clears the panel.
- **123 / ABC** switches symbols; **☺** provides common emoji; **🌐** switches keyboards. The conversation's own Send button remains the way to send. There is deliberately no Return/Send key to accidentally submit a message.
- If the field, selection or cursor changes externally, automatic replacement stops. During the same visible keyboard session, **⚙ → Recover EN** explicitly inserts the detached English at the current cursor. This can duplicate content: use it only where you want that source inserted.

## Engine choice and limits

Live tests selected **Cloudflare-hosted GPT-OSS 120B** for English → Egyptian Arabic and **Qwen 3.8 27B** for Egyptian Arabic → English, with a translation-only JSON prompt. Llama 3.3 70B, Llama 3.1 8B, Mistral Small 24B and the M2M100 translation baseline were also evaluated. Gemma's configured model returned an access error and was excluded. See the [Cloudflare benchmark report](docs/Cloudflare-benchmark.md), [raw synthetic predictions](cloudflare/benchmarks/results.json), and [test scope](docs/Testing.md).

Gender, slang, idioms, Arabizi and code switching can still be wrong. Review the translated field before sending. Exact emoji graphemes and original line boundaries are preserved outside model generation. The keyboard's existing English-draft ownership and no-send behavior remain intact.

Cloudflare Free provides 10,000 AI neurons per day across the account and stops inference when exhausted; it does not automatically upgrade to Paid. Masri additionally enforces an 8,000-neuron reservation budget, at most 500 translation requests per UTC day and 20 per minute. Successful calls reconcile reservations against Cloudflare's reported numerical usage with a margin; failures keep their full reservation. Other account usage can exhaust the provider allowance earlier. At a limit, English remains editable; there is no retry loop, alternate paid model or paid API fallback. Keep this account on **Workers Free**; a domain's Free plan is unrelated. [Cost boundary and limitations](docs/Cloudflare-setup.md#free-plan-boundary).

The original local MarianMT/NLLB investigation remains available as [historical research](docs/Research-and-benchmark.md). The old Windows backend is retained for research; the new IPA accepts HTTPS origins only. No model is embedded in the iOS keyboard and no on-device inference is claimed.

## Privacy

Masri sends only the active English draft or explicitly copied text over HTTPS to the configured Worker. Drafts and read results remain in process memory and clear when the keyboard closes. The Worker uses a direct, stateless Workers AI binding, with no AI Gateway, content cache, analytics SDK, request-body logs or conversation storage. Workers Logs, invocation logs, traces, Logpush and preview URLs are explicitly disabled and the deployment script verifies those settings.

The SQLite Durable Object stores only quota totals, a UTC date/minute, and random pending-reservation identifiers. It never receives text, prompts, generated output, endpoint tokens or IPs. Cloudflare [states zero content retention for standard stateless inference and no training on content](https://developers.cloudflare.com/workers-ai/platform/data-usage/), with operational metadata and security/legal exceptions. This is a cloud processor, not a local-only privacy guarantee. Your conversation app, clipboard and operating system have their own retention behavior.

The endpoint uses a random 256-bit bearer token. Only its SHA-256 hash is deployed as a Worker secret; the phone saves the token and HTTPS origin in each target's Keychain. No Cloudflare administrative credential is embedded in the IPA or Worker. Setup transfer remains an explicit local-only clipboard item with a two-minute expiry. Local connection files are ignored by Git and excluded from the source archive. No App Group entitlement is used.

## Build and cost

The public repository uses standard `macos-15` GitHub runners with a 15-minute timeout, manual dispatch only, single active build, and three-day artifact retention. No scheduled builds, large runners, model downloads, signing secrets or hosting in Actions. Standard public-repository runners are free under [GitHub's documented policy](https://docs.github.com/en/billing/concepts/product-billing/github-actions); artifact storage has separate allowances. Download what you need promptly. Changing the repository to private changes compute accounting.

Free Apple signing needs periodic renewal; it is not a permanent install. Account/device limitations and the keyboard extension matter: [installation notes](docs/iPhone-install.md).

Development of the historical Windows backend: Python 3.11 x64; `scripts/Setup-Windows.ps1 -Benchmark` installs test tools and comparison models, then `.venv\Scripts\python -m pytest backend/tests -q` and `.venv\Scripts\python -m benchmarks.run`. On macOS, `cd ios && xcodegen generate`, then build/test the `Masri` scheme. The generated project is reproducible from `ios/project.yml`.

Cloudflare development: Node 24, `cd cloudflare`, `npm ci`, `npm test`. Deployment is manual and guarded by an explicit Free-plan check; see [the setup guide](docs/Cloudflare-setup.md).
