# Translation research and benchmark

Investigated and executed on 6 December 2026. This is a small personal-use engineering diagnostic, not a validated translation-quality study or a native-speaker acceptance review.

## Bing / Microsoft Translator `arz`

The consumer Bing language selector and the developer Translator service are separate integration surfaces. A consumer UI option alone does not establish permission, a stable API contract or equivalent model access.

The documented [Translator language-support table](https://learn.microsoft.com/en-us/azure/ai-services/translator/language-support) lists Arabic `ar`, not Egyptian Arabic `arz`. We also called Microsoft's public [Languages endpoint](https://learn.microsoft.com/en-us/azure/ai-services/translator/text-translation/reference/v3/languages), which requires no authentication. The saved [probe](../benchmarks/microsoft-languages.json) records `arz_present: false` and the returned `ar` entry.

No documented, permitted, reliable `arz` text API was established. Masri therefore contains no Bing scraping, browser session-token extraction, undocumented website POST requests or endpoint impersonation. The official service's `ar` option would not meet the explicit Egyptian-dialect requirement; a free tier would still require an external service/account. Bing translation quality was **not benchmarked**, because no suitable permitted integration was available. No claim is made that consumer Bing lacks Egyptian Arabic or that every possible future Microsoft API is unsupported.

## Candidates actually executed

| Model | Role | Pinned revision | Model-card license |
|---|---|---|---|
| [NLLB-200 distilled 600M, INT8 conversion](https://huggingface.co/JustFrederik/nllb-200-distilled-600M-ct2-int8) | Both directions; `eng_Latn` ↔ `arz_Arab` | `302d78f00e6fdb50a1064059df7c392b735e9d05` | CC BY-NC 4.0 from [Meta](https://huggingface.co/facebook/nllb-200-distilled-600M) |
| [Omar Egyptian Marian v1](https://huggingface.co/Omar-youssef/english-egyptian-arabic-translation-v1) | English → Egyptian comparator | `4992ca53e8b9477cdb1bc3e292279563b256b616` | Apache 2.0 |
| [NAMAA Masrawy v2.9](https://huggingface.co/NAMAA-Space/masrawy-english-to-egyptian-arabic-translator-v2.9) | English → Egyptian, selected | `f6bf1426711797f73f9a8f911406d75789897d22` | CC BY 4.0 |
| [miscovery Egyptian → English 77M](https://huggingface.co/miscovery/arabic-egyptian-to-english-77m) | Egyptian → English, selected | `9c2202be825dc4ea6ce6f3529fe392a5df6ae986` | Apache 2.0 |

Both forward Marian models are Egyptian fine-tunes of Helsinki-NLP's large English–Arabic Marian model. The reverse model is an Egyptian/Arabic fine-tune of Helsinki-NLP's Arabic–English Marian model. We converted the source safetensors locally to CTranslate2 INT8 rather than assuming a model-card score described our texting use case. Meta describes NLLB as a research model and limits commercial use through its license; it is an optional comparator, not Masri's default service.

## Method

- [20 authored English/Egyptian pairs](../benchmarks/cases.json), evaluated independently in both directions. Topics include casual greetings, negation, idioms, affection, timing, slang, WhatsApp code switching, emoji and a multiline message.
- Single supplied reference per example; no independent verification that these common utterances were absent from the models' training data. They were not copied from either model's published evaluation reports, but overlap is possible.
- CPU inference on this Windows machine, CTranslate2 4.6.0 INT8, four intra-op threads, beam size 4, repetition penalty 1.1, decoding cap 320. No GPU, hosted API or paid compute. Platform details and revisions are recorded in [results.json](../benchmarks/results.json).
- Exact emoji graphemes, edge whitespace and line breaks are preserved by a wrapper; the surrounding text spans are translated separately. This is the same wrapper used by the backend. Its isolation can reduce context around an emoji. Emoji preservation is engineered behavior, not a learned-model accuracy score.
- Median/max inference seconds exclude model loading, HTTP, the keyboard's 650 ms debounce and phone/network latency. These are measurements from this PC, not guarantees for another PC.
- SacreBLEU BLEU and chrF++ are string-overlap metrics on a tiny sample. Different valid spellings/translations can score poorly. **These are not percentages of correct translations.** No independent native Egyptian speaker scored naturalness, and no confidence scores are fabricated.

## Measured results

| Engine | Direction | chrF++ ↑ | BLEU ↑ | Median inference |
|---|---|---:|---:|---:|
| NLLB INT8 | English → Egyptian | 23.00 | 2.48 | 0.75 s |
| Omar Marian INT8 | English → Egyptian | 19.45 | 1.95 | 0.20 s |
| **NAMAA Masrawy INT8** | **English → Egyptian** | **43.68** | **14.53** | **0.22 s** |
| NLLB INT8 | Egyptian → English | 56.47 | 41.46 | 0.70 s |
| **miscovery Marian INT8** | **Egyptian → English** | **74.74** | **65.89** | **0.11 s** |

The same reverse Marian model was used in both Marian system pairings; its repeated score is not independent evidence. All 120 direction/system predictions, including failures, remain in the raw report. No phrase dictionary, manual output fixes or MSA-to-Egyptian replacement list was added to inflate the results.

## What the outputs show

The following short outputs are from our own local inference in the saved report:

| Input | Selected output | Finding |
|---|---|---|
| `Where are you now?` | `أنت فين دلوقتي؟` | Natural colloquial vocabulary; NLLB instead included `الان` |
| `I can't come tomorrow, sorry.` | `انا مش هقدر اجي بكره معلش` | Colloquial construction and apology |
| `I'm just joking, don't be upset.` | `انا بهزر بس ما تزعلش` | Useful Egyptian phrasing |
| `I'm exhausted, I need to sleep.` | `انا تعبانه محتاجه انام` | Introduces feminine speaker gender without English evidence |
| `Let's grab something to eat after work.` | `نمسك حاجه ناكلها بعد الشغل` | Literal handling of “grab”; awkward Egyptian phrasing |
| `ده كان جامد اوي! 🔥` | `That was awesome! 🔥` | Reverse model recognizes this slang sense; NLLB said “so cold” |
| `وحشتني اوي ❤️` | `I miss you so much ❤️` | Useful reverse affection example |
| `ممكن تبعتلي اللوكيشن على واتساب؟` | `Can you send me the logo on Watsab?` | Reverse code-switch failure; cannot trust all informal terms |
| `مش جايلي نفس اخرج النهارده.` | `I'm not getting the same out today.` | Reverse idiom failure |

Masrawy was selected for the better measured forward overlap, more colloquial outputs and lower latency than NLLB. miscovery was selected for substantially better reverse overlap and slang examples. This is a reasonable personal-use baseline, not a claim of uniformly natural or faithful texting. Gender agreement, context, Arabizi/Franco-Arabic, novel slang, names and sarcasm need particular review. Translation does not automatically send anything.

## On-device assessment

Apple documents that custom keyboards run in a separate, memory-constrained process and are terminated when they exceed device-dependent limits. It does **not** specify a universal 30/50 MB allowance: [Creating a custom keyboard](https://developer.apple.com/documentation/uikit/creating-a-custom-keyboard).

On disk, our selected forward and reverse INT8 `model.bin` files are approximately 235 MiB and 77 MiB. NLLB's INT8 weights alone are approximately 594 MiB. Even the selected pair needs tokenizers, runtime code, active tensors, buffers and UIKit memory beyond its weight size. Converting to Core ML/ONNX would not itself prove acceptable peak resident memory. Splitting or further quantizing a model can also change translation quality.

Apple's [Translation language availability API](https://developer.apple.com/documentation/translation/languageavailability) is the correct runtime check for supported pairs, but generic Arabic availability is not evidence of Egyptian `arz` support. No reliable Egyptian pair and extension-safe on-device path was established in this environment. Apple Intelligence is not used as a dependency.

This implementation therefore uses the explicitly allowed Windows fallback. **No on-device engine, Core ML conversion, physical iPhone memory measurement or iOS 26.5 compatibility test is claimed.** A future on-device option would need its own dialect benchmark, actual iPhone peak-memory measurements and recovery testing before automatic use.

## iOS boundaries implemented

Masri uses only [UITextDocumentProxy editing](https://developer.apple.com/documentation/uikit/handling-text-interactions-in-custom-keyboards). It owns a short suffix it inserted, binds it to a document identifier and full available context, and rejects stale revisions or changed fields before replacement. It checks the remaining suffix during deletion and clears active ownership on external changes. Exact context equality is intentionally conservative: some hosts truncate or transform text and Masri will stop replacing in those cases.

The English source is a volatile buffer, not recovered from an Arabic back-translation. It can be edited with source-cursor arrows while the host cursor remains at the managed suffix. Full Access is required for network and pasteboard access: [Apple open access documentation](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard). Settings transfer avoids App Groups. Secure/phone-pad fields and apps that block custom keyboards remain outside its reach. It cannot atomically control the host app or discover every host-specific behavior without on-device testing.

## Reproduce

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Setup-Windows.ps1 -Benchmark
.\.venv\Scripts\python -m benchmarks.run
```

The script uses the pinned model identities in `backend/models.py` and overwrites `benchmarks/results.json` with your machine's timing and predictions. Only authored synthetic test cases are saved by this benchmark. The runtime service does not save user input or outputs.
