# Validation and remaining device checks

## Windows backend

Executed on Windows x64 with an AMD Ryzen 5 3600 (12 logical CPUs) and approximately 16 GB RAM. A fresh repository `.venv` was created by the actual `scripts/Setup-Windows.ps1 -Benchmark` script, including its pinned top-level dependencies, downloads and existing conversion reuse. Setup completed. `pip check` found no broken requirements. The environment is recorded in [tested-python-environment.txt](../benchmarks/tested-python-environment.txt).

`python -m pytest backend/tests -q`: **10 passed**. Tests cover authenticated requests in both directions, rejecting unauthenticated requests, invalid/oversized input, streamed-body size limits, error-response redaction, busy responses for overlapping requests, no response cache, emoji grapheme/skin-tone preservation, newlines, punctuation and whitespace.

`python -m backend.smoke_test`: **passed** using a real loopback TCP server and the selected actual INT8 models. It sent only synthetic examples, checked both directions, emoji, multiline preservation, authentication rejection and validation redaction. It checked that the test text did not appear in stdout/stderr, then terminated the temporary server. Results: [http-smoke-results.json](../benchmarks/http-smoke-results.json). This verifies HTTP and inference together rather than relying only on a mocked model.

`python -m benchmarks.run`: all three model pairings ran in both directions with 20 synthetic examples each. The pinned environment reproduced the quality scores in [the research report](Research-and-benchmark.md). Different CPU load changes latency. The benchmark saves only these authored examples; runtime inference does not save conversations.

## Native keyboard

The Actions workflow runs portable Swift state-machine checks and a hosted iOS Simulator XCTest suite that instantiates the actual UIKit keyboard controller. Its document proxy and translation network are substituted deterministically so races and field-editing rules can be tested without a real conversation or model download on a GitHub runner. The HTTP/model path is tested separately on Windows as described above.

The native suite checks pause-triggered translation into the proxy field, edits to preserved English, switching back to English, explicit Keep, cancellation/stale results, changed document identity, empty fields with nil context, lack of Full Access, normal English typing without network, copied-message translation without field mutation, clearing on keyboard dismissal, rejecting generated newline characters, preserving emoji joiners and skin tones, and light/dark portrait/landscape bounds. It saves render attachments for visual inspection.

The unsigned device build independently compiles the application and keyboard extension for ARM64 and verifies both executable architectures. Packaging checks the embedded extension before producing an installable-layout IPA. Signing is intentionally left to the user's local iLoader/SideStore.

Final run [47690096894](https://github.com/lumenali/Masri/actions/runs/47690096894), built from commit `9786d727521c51aeebbebb225d566a7d93b14912`, passed **12 native tests, zero failures**, in 16.95 seconds, plus the ARM64 device build on Xcode 16.4 with the iOS 18.5 SDK. This is the delivered binary. The layout assertions require at least 44-point portrait and 28-point landscape key heights. The screenshot harness attaches the controller to a window and checks propagated appearance traits. All four final render attachments were visually inspected after correcting the source-strip sizing and landscape height.

Native simulator render previews: [portrait light](previews/portrait-light.png), [portrait dark](previews/portrait-dark.png), [landscape light](previews/landscape-light.png), [landscape dark](previews/landscape-dark.png). These show the actual controller at 393×330 and 852×270 points, rendered by the iPhone 16 simulator; they are not photographs or screenshots from the user's iPhone 14 Pro.

The downloaded IPA also passed [the independent package verifier](../scripts/verify_ipa.py): app and embedded keyboard are thin ARM64 device executables, the keyboard declaration and Full Access request are present, and neither a signature, provisioning profile nor test bundle is included. [Verification record](evidence/ipa-verification.json). IPA SHA-256: `6447aa2a93438cae4fe860a9b457f90d3bd9a95f420f3e575000c1578f94767b`.

The separate [backend CI run](https://github.com/lumenali/Masri/actions/runs/47688451473) passed the ten backend tests. It uses a substituted inference engine; the real selected-model HTTP smoke test was run on Windows.

## Practical limits of this validation

No physical iPhone was attached to this Windows session. The tests cannot establish iOS 26.5 signing-tool compatibility, extension launch after free provisioning, Local Network/paste permission prompts, real host-app proxy notification timing, memory pressure, or behavior in every messenger. Neither a simulator test nor an unsigned build is evidence that the IPA has already been signed or installed.

The [iPhone setup guide](iPhone-install.md#device-acceptance-check) gives the short device acceptance sequence. In particular, verify existing-text protection and changed-field behavior in each app you use before relying on automatic replacement. Keyboard extensions do not have transactional ownership of another app's field. If the host transforms/truncates text or changes selection, Masri conservatively abandons replacement and retains a recoverable English source only for the current visible keyboard session.

There is no automatic Send/Return command, and automatic replacement rejects return/control output. You still need to review dialect, gender and meaning. The engine does not guarantee correct slang, Arabizi, intent or ambiguous pronouns.
