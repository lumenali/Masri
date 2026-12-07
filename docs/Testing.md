# Validation and remaining device checks

## Current Cloudflare backend

`cd cloudflare && npm test`: **13 passed** on Windows and in [backend CI run 47726598052](https://github.com/lumenali/Masri/actions/runs/47726598052). These cover authentication, HTTPS and fixed model selection, bounded streamed inputs, redacted errors, no paid fallback or retry, emoji/whitespace preservation, strict JSON model output, global UTC-day/burst quotas, persistent counters, one-time numerical usage refunds, and disabled logging configuration. Wrangler dry-run also passed.

The deployed [real HTTPS smoke test](../cloudflare/benchmarks/http-smoke-results.json) passed GPT-OSS forward and Qwen reverse inference through the Worker and SQLite quota guard: authenticated health, rejection without a token, both directions, family emoji/skin tones/line breaks, no HTTP caching and input-error redaction. An initial translation immediately after deployment returned a transient 503; a subsequent complete smoke run passed. No automatic client retry was introduced. Another [eight live slang/idiom samples](../cloudflare/benchmarks/slang-smoke-results.json) succeeded over HTTP, while exposing a context-sensitive mistranslation documented in the report.

[Deployment privacy evidence](evidence/cloudflare-deployment.json) records API-verified disabled observability (reported by Cloudflare as null), false Logpush, no tail consumers or AI Gateway. This settings/code audit cannot inspect Cloudflare internal operational metadata or override its service policy. Only authored synthetic text was used and saved. No real conversations were used.

Six accessible hosted models completed 20 samples in each direction: **240 scored translations**, plus excluded access probes and protocol diagnostics. [Benchmark report](Cloudflare-benchmark.md). A successful response is not evidence of correct meaning; the report includes failure examples and evaluation limits.

## Native keyboard and delivered IPA

Run [47726528022](https://github.com/lumenali/Masri/actions/runs/47726528022), from commit `bb00fd723cf6c3730c772ff4099b72318d29a6d1`, passed **15 native tests, zero failures**, and the ARM64 device build. This is the delivered Cloudflare IPA. The portable Swift draft-state checks also passed.

The hosted XCTest suite instantiates the actual UIKit keyboard controller with a deterministic document proxy and translator. Twelve keyboard tests cover pause-triggered replacement in the actual proxy field, editing preserved English, switching modes, Keep/no send, stale requests, changed document identity, nil context in empty fields, lack of Full Access, English typing without network, copied-message reading without field mutation, clearing on dismissal, generated-return rejection, emoji joiners/skin tones and layout/appearance. Three connection tests cover HTTPS origin restrictions, authenticated JSON protocol and quota/auth errors without automatic retry. The real Cloudflare HTTP/model path is tested separately above; the native tests do not claim to exercise it end-to-end on an iPhone.

The layout test requires minimum 44-point portrait and 28-point landscape key heights. All four final simulator renders were inspected: [portrait light](previews/portrait-light.png), [portrait dark](previews/portrait-dark.png), [landscape light](previews/landscape-light.png), [landscape dark](previews/landscape-dark.png). These are actual controller renders at 393×330 and 852×270 points on an iPhone 16 simulator, not screenshots from the user's iPhone 14 Pro.

The [independent IPA verifier](../scripts/verify_ipa.py) passed: thin ARM64 app and embedded keyboard executables, correct keyboard service declaration and Full Access request, no signature/provisioning profile/test bundle, and no arbitrary HTTP-load exception or Local Network permission. [Verification record](evidence/ipa-verification.json). SHA-256: `cf6229714257b20271c46ebd6f64919e0a54b7035f25d591c65b222b33c733d9`.

## Practical limits

No physical iPhone was attached to this Windows session. Signing and installation on iOS 26.5, free-provisioning extension launch, paste permission prompts, real messenger proxy timing, memory pressure and behavior in every conversation app still need the [device acceptance check](iPhone-install.md#device-acceptance-check). The IPA is unsigned; simulator success is not evidence of installation.

Keyboard extensions have no transactional ownership of another app's field. If a host transforms/truncates text or changes selection, Masri conservatively abandons replacement. English recovery lasts only for the visible keyboard session. No Return/Send command exists, and automatic insertion rejects return/control output.

The Free account boundary is explained in [setup](Cloudflare-setup.md#free-plan-boundary). A later external upgrade to Workers Paid changes billing; the code does not control the account owner's subscription choices. The phone keeps English when internet, model capacity or free quota is unavailable.

## Historical local-backend checks

The retained Windows MarianMT/NLLB research backend passed ten API/unit tests, actual INT8 model inference over loopback HTTP, and its pinned-environment benchmark. These checks are recorded in [the historical research report](Research-and-benchmark.md), [HTTP smoke results](../benchmarks/http-smoke-results.json) and [tested environment](../benchmarks/tested-python-environment.txt). The current keyboard uses Cloudflare HTTPS instead of that PC service.
