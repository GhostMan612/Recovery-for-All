## Wave 2 QA replay — Q4 + Q5 (replay fixtures + meeting-feed seam)

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff + gates before opening).

### What it does
**Q4 — replay fixtures (`test/fixtures/`, new dir + `README.md` with provenance):**
- `ollama_chat_stream.ndjson` + `test/ollama_stream_replay_test.dart` (6 tests): recorded NDJSON replayed through the existing `HttpOverrides` fake-client pattern (copied from `gguf_download_cancel_test.dart` — `OllamaService.chatStream` builds its own `http.Client()`, so no service seam was needed). Covers split multi-byte UTF-8 across chunks (split inside the ☕ bytes), keep-alive blank line, non-JSON line, empty-content line, clean mid-stream disconnect (partial tokens, completes), error disconnect (prior tokens then throws), non-200 status.
- `gguf_token_stream.json` + `test/gguf_token_stream_replay_test.dart` (4 tests): recorded token list replayed through new `GgufInferenceService.foldTokenStreamForTest` (the accumulation half of `generate()`, extracted verbatim — join, 15-token cooperative yield, `maxTokens` cut-off, trim, empty → null). The native `generateText()` stream itself cannot run on host (no model/native context); the fixture pins the folding rules, documented as such.
- `coach_vocab_malformed.txt` + `coach_vocab_no_start.txt` + `test/coach_vocab_fixture_test.dart` (3 tests): replayed through new `CoachTfliteIntentService.parseVocabForTest` (extracted verbatim from `_loadModelOnce`; the `<START>`/≥8 load gate stays in the loader). Malformed lines dropped, duplicate last-wins, committed vocab still satisfies the gate.

**Q5 — meeting-feed seam + TSML golden:**
- `lib/services/meeting_finder_service.dart`: `@visibleForTesting static http.Client? clientForTesting` mirroring `MapTileCache.clientForTesting` (one client per `refresh()`, closed only when not the test client). `test/fixtures/tsml_sample.json` (AA sheet style, BMLT style with `coordinates` as `"lat,lng"` string, renamed-key entry, online entry) + `test/meeting_finder_refresh_test.dart` (3 tests): `MockClient` drives `refresh()` end-to-end (status → parse → cache-stamp) with `directoryRefresh` granted; 404 recorded in `lastRefreshErrors` with no stamp; consent-denied makes 0 requests. Feed URL is fictional `example.org` — no test touches a live server.
- **Drift probe, red-proven:** the renamed-key entry (`meeting_name` instead of `name`) initially failed — refresh returned 3 meetings, not 4. Parser now falls back `name ?? meeting_name`; test passes. `meeting_name` is a synthetic rename (not an observed feed change), documented in the fixture README.

### Audit premises re-verified on `8288edf` — all held
Bare `catch (_){}` in `OllamaService.chatStream`, static `http.get` in `refresh()`, no `test/fixtures/`, no NDJSON fixtures, TFLite vocab parse inline in `_loadModelOnce`, GGUF token loop inline in `generate()`. Line numbers shifted slightly from the `c867cac` audit; behavior identical.

### Production-code deviations (all minimal, behavior-preserving unless noted)
1. **Ollama silent swallow fixed** (task-required): the bare `catch (_){}` is now a **logged skip** — `debugPrint('[ollama] skipping malformed stream line: $e')`. The keep-alive test captures `debugPrint` and asserts the log line appears.
2. **GGUF log line changed trivially:** `generate()` previously logged `generated N tokens, M chars`; the extracted fold helper doesn't return the count, so it now logs `generated M chars`. Cosmetic only.
3. **Meeting parser accepts `meeting_name`** as a `name` fallback (see red proof above).

### Gates (builder, in-worktree)
- `flutter analyze` (full repo): **0 issues** (first run found 2 issues in the test file — unused import, missing `@override` — fixed, re-verified)
- `flutter test`: **new tests 16/16 pass**. Full suite run in 8-file chunks (`--concurrency=1`): all exit 0
- `verify_invariants.py`: 14/14 PASS; `verify_no_hardcoded_colors.py`: PASS
- `generate_code_package.py` run; `blueprints/recovery_all_code.md` unchanged (no diff), so not in the commit

### Pre-existing failure — not caused by this lane (proven)
`test/play_store_upgrade_preservation_test.dart`: 3 failures in the full-file run, all `TimeoutException after 0:00:30` on the PIN-access tests — the audit's documented D-F2 host-load flake (PBKDF2 150k iterations). **Proof it's pre-existing:** the builder stashed all 4 lib changes and re-ran the same PIN filter on pristine `8288edf` — it failed there too (count varies run to run, which is itself the flake signature). This is Q17's fix, out of scope here.

### For the coordinator / Q9 soak lane
- **Seam to reuse:** `MeetingFinderService.clientForTesting` (static, nullable `http.Client`, set in `setUp`, reset to `null` in `tearDown`). Set a `MockClient` once, assert request count, drive `refresh()` 10× and assert cache/row count flat. The test file's `setUp` (consent grant + fake `PathProviderPlatform` temp dir + `setSources`) is the template.
- **Caveats for Q9:** `refresh()` creates one client per call and only closes it when it isn't the test client; the cache blob is written via write-then-rename under the app-documents dir, so the fake path provider must stay installed for the whole soak.
- **Backlog (not built, per scope freeze):** the native GGUF `generateText()` stream still has no host-replayable fixture (needs a model + native context — device/CI only); the Ollama `generateResponse`/`chat` (non-streaming) paths have no replay fixture either; `test/fixtures/` has no loader helper yet — each test file reads with `File('test/fixtures/...')` directly, which will want consolidating if more lanes add fixtures.

### Base
Branch off main `8288edf`. Rebase onto current main if GitHub reports a conflict.
