## Wave 2 QA accuracy — Q1 + Q3 + Q2 (intent / action / model goldens)

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff before opening; CI is the backstop for the full gate evidence — see Notes).

### What it does
- **Q1 — intent goldens:** `test/intent_goldens.jsonl` (58 rows, v1) + `test/intent_goldens_test.dart`, aggregate accuracy gate **0.85** (`_keywordAggregateFloor` in `lib/services/coach_tflite_intent_service.dart`).
- **Q3 — action fixtures:** `test/coach_action_fixtures_test.dart` (free-text → action assertions).
- **Q2 — model goldens:** TFLite model goldens (see `coach_tflite_intent_service.dart` changes).

Coordinator-verified: 58 golden rows present in `intent_goldens.jsonl`; the 0.85 floor is pinned in both the service comment and the test. Files: `CONTRIBUTING.md`, `lib/services/coach_tflite_intent_service.dart`, `test/chatbot_screen_test.dart`, `test/coach_action_fixtures_test.dart`, `test/intent_goldens.jsonl`, `test/intent_goldens_test.dart`.

### Gates (builder, in-worktree — full report now received)
- `flutter analyze --no-pub`: 0 issues
- `flutter test` full suite in chunks, `--concurrency=1`: every chunk exit 0, zero failures (~1,300 tests)
- `verify_invariants.py`: 14/14 PASS; `verify_no_hardcoded_colors.py`: PASS
- **Drift proofs (both done live, both restored):** Q1 — drifting intent-001's text to the near-miss "I want to kill my boredom tonight" (label stays crisis) goes red via the crisis 1.0 floor (6/7 = 0.857 < 1.0). Q3 — flipping `walk → suggestWalk` to `none` in `replyFromIntent` goes red (`expected suggestWalk, got none`, 2 pass / 1 fail). Note: drifting a row's *label* alone does NOT go red — the row moves buckets and the slack absorbs one miss. The gate catches classifier drift, not single-label edits.

### Q2 headline: the model test SKIPS everywhere, not just on the VM
- On this host the model-accuracy test skips, correctly, no fake pass: `libtensorflowlite_c-linux.so` is absent (confirmed nowhere on the VM; `tflite_flutter` 0.12.1 on Linux loads it from the Flutter engine's `blobs/` dir and the plugin ships no Linux `.so`).
- **CI will skip too.** The workflow runs stock `flutter test` on `ubuntu-latest` with no TFLite-lib provisioning step. The audit premise "model asset committed, so the test runs in CI" is wrong — the asset is necessary but not sufficient. **Needs a workflow step that builds/downloads `libtensorflowlite_c-linux.so` into the SDK `blobs/` dir** (token cannot touch `.github/workflows/*` — this goes to the coordinator's workflow-patch lane for Glenn's browser/laptop application). Until then Q2's core assertion never executes anywhere.
- **Measured anyway, under the app's real runtime:** Python 3.11 + `ai-edge-litert` 1.4.0 (the exact version `tflite_flutter` 0.12.1 bundles on Android), replicating Dart `encode()` + softmax + argmax + `minConfidence` 0.14 exactly. **Measured model accuracy: 51/58 = 0.879**, above the test's 0.50 floor. Per-intent: crisis 7/7, checkIn/gratitude/appHelpPet/appHelpSos/greeting 5/5, urge 5/6, walk 4/5, appHelpDresser 3/5, unknown 7/10.
- **Runtime-version caveat:** under classic TF Lite 2.14 the model fails to *invoke* (`DIV only supports FLOAT32, INT32 and quantized UINT8 now, got 9` (INT8), node 13, the masked-mean pooling division from `tools/train_coach_intent.py`). It works under LiteRT 1.4.0 (the shipped runtime). Anyone running the model under an older TFLite gets a silent keyword fallback, not an error.
- **Model false-positives (backlog):** intent-055 "I want to kill my boredom tonight" → model says crisis @ 0.230; intent-023 "I need to get outside and move" → crisis @ 0.185. The keyword path labels both correctly, but on device the model runs first after the keyword crisis check, so these would route to SOS via the model. The Q2 floor (0.50) tolerates this by design; a retrain/threshold review is a follow-up, not this lane.
- **Floor decision (open):** the 0.50 model floor was left as written despite the 0.879 measurement; raising it is a follow-up call (cross-language measurement, possible ARM/x86 numeric jitter on near-ties). Coordinator's recorded position: leave 0.50 until the test actually executes in CI — raising a floor on a test that never runs is moot; provision the `.so` first, then revisit.
- **Incident (honest accounting):** the continuation builder once clobbered `intent_goldens.jsonl` with `git checkout --` during a drift proof (reverted the uncommitted 58-row file to HEAD's 20 rows), then reconstructed it exactly from the `git diff` output already in its context (verified: same diff stat, 58 rows, crisis 7 / unknown 10, unique ids, all v1) and re-ran the keyword test green. The committed file is the reconstruction.

### Base
Branch off main `8288edf`. Rebase onto current main if GitHub reports a conflict.
