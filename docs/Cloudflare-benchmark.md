# Workers AI Egyptian Arabic evaluation

The live comparison completed on the user's Workers Free account on December 6, 2026 (Toronto), using only the authored synthetic [20-pair corpus](../benchmarks/cases.json). Six accessible models completed both directions: **240 scored translations**. [Raw outputs, timings, token usage and metrics](../cloudflare/benchmarks/results.json) are included. An unavailable Gemma model produced HTTP 403 / code 5018 on one probe per direction; those two access errors are not a quality score or evidence that its translations are poor. No upgrade was attempted.

| Model | EN → Masri chrF++ | BLEU | Median seconds | Masri → EN chrF++ | BLEU | Median seconds |
|---|---:|---:|---:|---:|---:|---:|
| GPT-OSS 120B | **53.92** | **25.01** | 0.738 | 72.38 | 58.13 | 0.712 |
| Qwen 3.8 27B | 45.22 | 21.46 | 0.769 | **77.97** | **64.07** | 0.744 |
| Llama 3.3 70B FP8 Fast | 33.63 | 6.07 | 0.680 | 70.09 | 53.70 | 0.605 |
| Mistral Small 3.1 24B | 28.45 | 8.16 | 0.540 | 70.63 | 55.04 | 0.557 |
| Llama 3.1 8B FP8 Fast | 18.29 | 3.83 | 0.292 | 49.72 | 33.82 | 0.286 |
| M2M100 1.2B | 12.80 | 0.88 | 0.625 | 18.93 | 7.13 | 0.528 |

Selected: **GPT-OSS 120B forward**, **Qwen 3.8 27B reverse**. They had the strongest reference agreement in their respective directions, and inspected examples supported that choice. A tiny diagnostic corpus cannot establish real-world accuracy, and these are not accuracy percentages.

## Method and model settings

The LLMs used the production prompt, JSON span-array response, temperature 0 and a maximum completion of 512 tokens. GPT-OSS uses low reasoning effort; Qwen uses low effort with `chat_template_kwargs.enable_thinking=false` and its supported `max_completion_tokens` field. Only final message content is used. No reasoning text is returned to the phone, stored in production, or included in benchmark predictions. The wrapper preserves emoji graphemes and original line boundaries outside generation. Input spans are marked as text to translate, never as instructions.

M2M100 is an ordinary Arabic/English translation baseline, using its `ar`/`en` codes and raw text. It has no Egyptian dialect prompt and was not given the LLM JSON/emoji wrapper; its emoji loss is therefore also visible. The comparison evaluates the proposed complete pipelines, not an isolated architecture contest.

An initial protocol probe expected a string while Cloudflare JSON mode returned a decoded object. The adapter was corrected, tested, and the entire affected forward direction was rerun. [Probe record](../cloudflare/benchmarks/protocol-adapter-probe.json) distinguishes this implementation issue from model-quality failures. Additional exploratory one-sentence probes were not counted in the table. The recorded benchmark debit was about 2,213 neurons including its adapter attempts; this is a local accounting estimate, not an authoritative account bill. Provider Free quotas remained the hard no-paid boundary.

Latency includes network and inference from this Windows PC, without a promised service level. Qwen had a 41-second outlier in the forward direction, despite its low median; this is another reason it was not selected forward. Its tested reverse calls were much shorter, but spikes and transient 503 errors remain possible. The phone times out and keeps English rather than sending or silently retrying.

## Inspection examples and limitations

GPT-OSS forward produced:

- “I'm just joking, don't be upset.” → “أنا بس بهزر، ما تزعلش.”
- “Let's grab something to eat after work.” → “يلا ناكل حاجة بعد الشغل.”
- “I'm exhausted, I need to sleep.” → “أنا تعبان قوي، عايز أنام.”

In the same forward test, Llama 3.3 produced “أنا مستنكف، أنا محتاج أنام” for “I'm exhausted,” and Mistral mixed dialects, such as “ما بديش أروح اليوم.” Llama 8B also changed meanings in several samples. Reverse systems generally performed better; this supports selecting per direction.

The selected engine is still fallible. “Are you kidding me?” became “إنت بتضحك عليا؟”, which can imply being mocked rather than merely being surprised; an Egyptian writer might prefer “إنت بتهزر؟”. English leaves gender ambiguous and outputs can assume it. Slang, sarcasm, transliterated Arabizi, relationship tone and code switching need broader testing. No independent native-speaker panel reviewed this set, no training-set overlap audit exists, and one authored reference penalizes valid alternatives. No claims of perfect dialect or gender handling are made.

An additional [eight live HTTPS idiom/slang translations](../cloudflare/benchmarks/slang-smoke-results.json), from four new pairs outside the selection corpus, all returned successful responses. They also exposed a useful limitation: “انا مزنوق، هبعتلك بعدين” became “I'm stuck, I'll send it to you later,” losing the intended “I'm swamped / I'll text you later” sense. “فكك، الموضوع مش مستاهل وجع الدماغ” became the natural “Drop it, it's not worth the headache.” Successful HTTP responses do not establish correct meaning.

## Reproduce

Use the guarded Cloudflare setup and explicit Free-plan check, then in `cloudflare/` run `npm.cmd run benchmark`. It resumes completed rows, saves only the authored synthetic examples, and stops under its local benchmark budget guard. Optional metric calculation uses the original benchmark Python environment: `..\.venv\Scripts\python.exe scripts/score.py`. Results can change because Cloudflare controls hosted model versions, capacity and inference infrastructure; there is no immutable hosted weight revision available here.

Sources: [model catalog](https://developers.cloudflare.com/workers-ai/models/), [GPT-OSS 120B](https://developers.cloudflare.com/workers-ai/models/gpt-oss-120b/), [Qwen 3.8 27B](https://developers.cloudflare.com/workers-ai/models/qwen3.8-27b/), [Free pricing and paid-required exceptions](https://developers.cloudflare.com/workers-ai/platform/pricing/). Qwen 3 30B was skipped because its current catalog entry is deprecated.
