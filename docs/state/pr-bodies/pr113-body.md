## GGUF model load (X-M1) + single-slot heavy-op guard (X-M2)

### P1 — `loadModel` was never called from production code (X-M1)

`GgufInferenceService.loadModel` had no call sites in `lib/`, so `generate()` always returned null and every message silently fell through to the scripted coach. This PR wires it up:

- `lib/screens/chatbot_screen.dart` — `loadModel` fired once after a successful download and lazily on the first GGUF-enabled message. A failed load is reported once per model file (fingerprint `<modelId>@<mtime>`, reset on re-download) with scripted-coach fallback; `generate()` logs not-loaded distinctly from generation failure. FAB untouched.
- `lib/services/gguf_inference_service.dart` — `loadModel`/`generate` routed through the guard (below); `_inFlightLoad ??=` shared-load pattern (mirrors `coach_tflite_intent_service.dart:89-94`); `_busy` check in `loadModel`/`unload` (`unload()` now returns `Future<bool>`, false when a generation runs — all callers just await it, no breakage).
- `lib/services/gguf_model_service.dart` — new cheap `getModelFileModified()` (stat only, no re-hash) for the fingerprint.

### P2 — single-slot heavy-op guard (X-M2)

New `lib/services/heavy_op_guard.dart` — `HeavyOpGuard` single-slot `runExclusive(owner, body)`, `cancelCurrent()`, `HeavyOpBusyException` naming both owners; rejection-not-queueing; `stealableWhenCancelled` opt-in (PDF only); `@visibleForTesting resetForTesting()`.

- `downloadModel` routed through the guard (second concurrent download → `false` + `lastDownloadError`); `pdf_acquirer.dart` `acquire()` shares the slot (`stealableWhenCancelled: true`, uniquely-named temp files make stealing safe); busy slot → presentable `PdfAcquisitionException`.
- New `test/heavy_op_guard_test.dart` — guard contract (rejection, throw-release, cancel, stealable/non-stealable), two-concurrent-downloads/one-`.tmp`-writer test, load/generate guards, `resetForTesting` test.

### Merge with the shared GGUF store (#111) — done in this branch

This branch rebased onto main `82a03e8` (which includes #111). The two designs are merged, not stacked:

- **One loader:** P1's `_loadModelOnce` feeds #111's single `_loadFromPath` construction (shared fd first via `resolveSharedFd` → `_loadFromFdPath`, then legacy file) instead of duplicating the `Llama(...)` construction — exactly as #111's code comment prescribed. `loadSharedModel` is now guard-wrapped too (same slot, `_busy` check; the guard serialises it against a concurrent `loadModel`).
- **One guarded download:** the legacy `downloadModel` keeps P1's guard wrap, and `SharedGgufStoreService.downloadModelToShared` is now wrapped the same way (per #111's code comment) — the router calls exactly one guarded download per transfer, so the slot is acquired once, never nested. `unload()` keeps P1's `Future<bool>` shape **and** #111's fd-closing.
- **Known gap, documented in code** (`chatbot_screen.dart`, fingerprint comment): the load-failure fingerprint stats only the legacy app-private file. A model that lives only in the shared folder has fingerprint `<modelId>@null`, so an in-session re-download from Settings does not reset it — the load is retried after an app restart (state resets), or after a re-download from the chatbot screen (which clears the fingerprint on success). Fixing it needs the shared scan to carry the file's `lastModified` (add it to `SharedModelInfo` and the channel payload); follow-up, not this PR.

### Deviation — M16 cancel-test regression from the guard (fixed in-branch)

The P2 guard broke `gguf_download_cancel_test.dart`: the ChatbotScreen widget test deliberately orphans its download (fake never sends another chunk, completion I/O stalls in fake-async), so the shared guard slot stayed held and the SettingsScreen test's download was refused ("already in progress"). Draining the orphan from the widget test does **not** work (verified: slot stayed busy after a 10 s pump — the file's own M16 note predicts this). Fix: one `@visibleForTesting HeavyOpGuard.resetForTesting()` seam, called in that file's tearDown, plus a unit test pinning it. This is a test-isolation artifact, not a production leak — on device a cancelled download drains on the next chunk/socket close.

### Verification on this VM

- `flutter analyze`: **No issues found!**
- `flutter test` (targeted GGUF files — `heavy_op_guard_test`, `gguf_services_test`, `gguf_download_cancel_test`, `shared_gguf_store_test`): **67 passed, 0 failed**. The builder's pre-rebase full run was **1302 passed, 1 skipped, 0 failed** (36 chunks; a single `flutter test` invocation never completes on this VM — `/tmp` tmpfs + OOM under load — so **CI is the authoritative full-suite run**).
- `python3 tools/verify_invariants.py`: **PASS — 14 invariants hold**. `verify_no_hardcoded_colors.py`: **PASS**. Selftests 3/7/9/14 + leak_scan: **PASS**. All re-run after the rebase.

### Device-gated (Glenn's Moto G)

P1's literal test ("`generate()` returns non-null after `loadModel` on a fake model path") cannot run on host: `loadModel` needs a catalog id whose file SHA-256 matches the pinned digest, and the native llama constructor rejects a fake GGUF file. The assertion is the **device end-to-end: real model load + one reply**. The load-failure branch is covered (`loadModel` false for a missing file) and by the existing fail-safe contract in `gguf_services_test.dart`. The chatbot load-failure notice has no widget test (same fake-async I/O stall) — also covered by the device end-to-end.

