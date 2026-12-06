# Masri مصري

A personal native iPhone keyboard: type English, pause, and get Egyptian Arabic in the conversation's actual message field. The original English stays in a small in-memory editor above the keys. **Masri never sends a message.**

Swift + UIKit companion app and Custom Keyboard Extension; local Python/CTranslate2 translation on your Windows PC. No translation API keys, paid inference, hosting, analytics, history database, or translation cache. The keyboard has ordinary English mode without network access.

## Start here

1. [Set up the Windows translator](docs/Windows-setup.md).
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

Measured results selected **NAMAA Masrawy MarianMT** for English → Egyptian Arabic and **miscovery Egyptian Arabic MarianMT 77M** for Egyptian Arabic → English. NLLB-200 and another Egyptian Marian fine-tune were actually run as comparators. See the [research and benchmark report](docs/Research-and-benchmark.md), [all raw predictions](benchmarks/results.json), and [test scope](docs/Testing.md).

Egyptian style improves substantially over the evaluated alternatives, but gender, slang, idioms, Arabizi and code switching can still be wrong. English often leaves gender ambiguous; these models can invent it. Review the translated field before sending.

The models are **not embedded in the keyboard**. On-device translation was evaluated as a deployment option, but no reliable on-device Egyptian engine was established within the keyboard extension's constrained process. The forward and reverse INT8 model binaries alone are roughly 235 MiB and 77 MiB, before tokenizers, activations and runtime. Apple does not publish one universal keyboard memory allowance. No iPhone memory profile or on-device success is claimed.

Your Windows PC must be awake, running the service and reachable. Home Wi-Fi is the straightforward setup; mobile data cannot reach a private LAN address. A private VPN or an HTTPS endpoint you operate is an optional remote-access route. No public port forwarding is required or recommended. Basic HTTP is unencrypted on the LAN; use only a trusted LAN or an encrypted private network.

## Privacy

Masri sends only the active English draft or explicitly copied text to your configured PC. Runtime inference is local and offline after model downloads. Drafts, results and requests are transient in process memory. No conversation is intentionally written to disk, logs, metrics, crash reports, model training, or cloud services by Masri. Windows/iOS can page memory or create system diagnostics; Masri cannot guarantee forensic erasure. Your messaging app, clipboard and any proxy/VPN you choose have their own behavior.

Only endpoint and random token are saved in separate app/extension Keychains. There is no App Group entitlement, shared conversation container, third-party SDK, conversation backup, HTTP response cache, cookie jar or analytics. Connection setup is explicitly copied to a local-only pasteboard item with a two-minute expiry. The backend config and downloaded model weights are ignored by Git.

## Build and cost

The public repository uses standard `macos-15` GitHub runners with a 15-minute timeout, manual dispatch only, single active build, and three-day artifact retention. No scheduled builds, large runners, model downloads, signing secrets or hosting in Actions. Standard public-repository runners are free under [GitHub's documented policy](https://docs.github.com/en/billing/concepts/product-billing/github-actions); artifact storage has separate allowances. Download what you need promptly. Changing the repository to private changes compute accounting.

Free Apple signing needs periodic renewal; it is not a permanent install. Account/device limitations and the keyboard extension matter: [installation notes](docs/iPhone-install.md).

Development: Python 3.11 x64 on Windows; `scripts/Setup-Windows.ps1 -Benchmark` installs test tools and comparison models, then `.venv\Scripts\python -m pytest backend/tests -q` and `.venv\Scripts\python -m benchmarks.run`. On macOS, `cd ios && xcodegen generate`, then build/test the `Masri` scheme. The generated project is reproducible from `ios/project.yml`.
