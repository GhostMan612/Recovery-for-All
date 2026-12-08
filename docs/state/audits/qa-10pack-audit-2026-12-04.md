# Recovery-for-All — Testing/QA 10-Pack Lens Audit, main `c867cac`

Date: 2026-12-05 (tracks ran 2026-12-05 ~07:13–07:20 UTC). Coordinator + 4 parallel
read-only tracks (PBT/mutation + Fakes/mocks; goldens/visual + AI/RAG eval;
race/soak; flake triage/isolation + ADB smoke + process gaps). Read-only; no
edits, no commits, no PRs. Local worktree `~/workspace/recovery-prs/audit-qa10pack-main`
(detached HEAD at `c867cac`, clean).

Handbook applied: `~/workspace/research_notes/qa-master-handbook-notes.md`
(1,611 lines, Testing & QA Complete 10-Pack). Packs 1–3 unchanged (Test Pyramid,
Unit Tests & Doubles; Integration, Contract, DB/API & Flow; E2E, Compose UI, ADB
Device QA & CI Gates); Pack 4 property-based/fuzzing/mutation (§4), Pack 5
snapshot/visual regression/goldens (§5), Pack 6 async/concurrency/race/stress
(§6), Pack 7 AI/RAG/agent eval (§7), Pack 8 performance/load/soak (§8), Pack 9
flaky-test triage/coverage strategy/quality CI (§9), Pack 10 revised gallery
(20-row superset decoder, all 13 original rows preserved + 7 new; the 4-pack's
Top 8 Golden Rules and Templates A–C NOT reprinted — retained in the notes
§10.5/§10.6, still valid).

## Baseline — main did not move during this audit

- **Audited head: `c867cac`** ("feat(guide): wire companion-guide overlay into
  dashboard shell (D4) (#100)"). All findings were verified against that head.
- **Main re-checked live at synthesis: still `c867cac`.** D2 #99 (journal labels)
  is still an open draft; D1 #97, D3 #96, D4 #100 are merged. PR #102 (this
  handbook) and #101 (Git/CI-CD 10-pack) are open drafts in the queue; the
  Git/CI-CD 10-pack audit runs in parallel and owns workflow YAML — this
  report files test-design and process findings only, and refers workflow-side
  observations to it (see §(b) tail).
- **Dedup boundary, honoured:** the Dec 4 adversarial audit, the supplementary
  web/Node audit, and the Dart/Flutter 10-pack audit were read first. NOT
  re-filed: X-M15 (analyze without `--fatal-infos`), X-M16 (`pumpAndSettle`
  on loader screens), X-M17 (zero `matchesGoldenFile` / no `test/goldens/`),
  X-M18 (no coverage gate, 65/106 files zero `testWidgets`, 8 untested
  screens), X-M19 (no release gate / `integration_test/` / `traceAction`),
  CF-3 (CI actions tag-pinned — Glenn's SHA-vs-tag decision), M22 (REA widget
  coverage), M10 (migration coverage). The only Dec 4 items surfacing here
  are the two explicitly marked PROCESS GAPS (D-F4/D-F5, QA-M14/QA-M15),
  verified present in this repo with no source in any pack.

## (a) Verdict — NOT RECONCILED under this lens

**23 new MAJORs + 21 new minors.** Of the 23 MAJORs, 2 are process gaps
(D-F4 rotation, D-F5 device-result recording) with no handbook source — filed
as process gaps, not handbook violations. The Dec 4 reconciliation stands
complete — this is a NEW lens on the reconciled codebase, not a reopening.

The good news first, because it is the headline the Dec 4 LexiForge audit
would have wanted: **Recovery does NOT have the LexiForge QA-M2 disease.**
Zero mocktail/mockito, zero mock `verify(` (all 21 `verify(` hits are the real
Ed25519 `FellowshipAttestationService.verify`), 10 hand-written fakes sitting
at genuine external edges and asserting observable state, real in-memory Drift
(51 `NativeDatabase.memory()` sites) at the store boundary. There is no
tautological mock-echo test in this repo to file.

What this lens finds instead, sharpest first: **B-M3 — the TFLite model-accuracy
test the golden file's own header claims exists does not exist** (the committed
model is exercised by no golden at all, and there is no chatbot-screen test
file); **B-M1/B-M2 — the intent golden set is 20 rows at a 75% aggregate bar
with a skill escape hatch that auto-passes a negative row** (crisis, the
safety-critical intent, has exactly 1 row); **C-M2 — the meeting-feed refresh
network path is untestable as written** (static `http.get`, no injectable
client; a granted-consent test would hit live third-party servers); **C-M1 —
no barrier-forced race test for the two GGUF download contenders** (the suite
comments on the pair hazard and tests only the single-call census); **QA-A1 —
the sponsor pairing-code checksum is generated but never verified** (the
validator checks alphabet membership only); **D-F2 — the PIN/crypto suite sits
2 s from the default 30 s test timeout** (17 tests, PBKDF2 150k iterations,
28 s in isolation); **D-F3 — no ADB smoke script exists** (the Moto G smoke is
manual and Glenn-side). The measurement cluster is the same shape as the Dart
audit's: zero property-based tests, zero mutation testing, zero soak tests,
zero startup-budget assertion — and, as with the perf findings, no number
behind any of it, because nothing here measures.

No Flutter/Dart SDK exists on this VM; everything below is code reading.
Anything needing a device, emulator, or CI run is in §(d), not in the findings.

## (b) Findings

### MAJOR — new (23)

#### Track A — PBT / mutation / Fakes / mocks (Packs 1 + 4)

**QA-A1. Sponsor pairing-code checksum is generated but never verified
(surviving mutant).** `lib/services/sponsor_link_service.dart:239-248` —
`pairingCodeFromPublicKey` appends `_checksum(bytes)` doubled
(`'$body-$checksum$checksum'`). `:251-261` — `isValidPairingCodeFormat`, the
only validation on the registration path (`registerSponsor`, `:267-274`,
returns null unless this passes), checks only shape: length 11, two parts,
body matches `^[A-Za-z0-9_-]+$`, checksum chars are members of
`_checksumAlphabet`. It never recomputes the checksum from the body.
`_checksum` has no other caller. Tests (`test/audit_regressions_test.dart:73-78`)
assert a generated code passes and `'!!!!!!!!!!!'`, `'aaaaaaaaaaa'`,
`'short'`, `''` fail — all shape failures. No test presents a well-formed code
with a **wrong checksum** and expects rejection. Mutant that survives: delete
`_checksum`, change `sum % 32` to any other modulus, replace the checksum
chars with constants — no test goes red, and production accepts mistyped
codes. Impact is bounded (registration stores an empty pubkey and verification
stays fail-closed, `:383-391`), but the checksum — the only integrity check
on a hand-typed code — is dead in both code and tests. Handbook rule: Pack 4
§4.2 — mutation testing exposes exactly this. → Plan Q11.

**QA-A2. GGUF `downloadModel` SHA-256 rejection branch is never executed by
any test (surviving mutant).** `lib/services/gguf_model_service.dart:607-614`
— after streaming download, `if (model.sha256Hex != null) { digest…; if
(digest != model.sha256Hex) { delete tmp; throw } }`, then atomic rename. Flip
`!=` → `==` and valid downloads throw while corrupt ones are promoted. The
helper **is** tested (`test/gguf_services_test.dart:224-232` asserts
`verifyFileDigestForTest` true for the known digest, false after a byte flip)
— but that exercises `_fileMatchesDigest` (`:384`), not the call site at
`:607-614`. The only test that calls `downloadModel` is the cancel test
(`test/gguf_download_cancel_test.dart:267`), which downloads catalog model
`gemma3_270m` (pinned SHA `bd258782…`, `:136`) from a fake serving 3×1024 zero
bytes, then cancels mid-flight — the SHA branch is never reached, and no test
ever completes a download. So there is no test in which a matching digest is
accepted through `downloadModel` nor one in which a mismatched digest is
rejected through it. Positive control next door: the traversal guard on the
same service **is** tested (`gguf_services_test.dart:235-244`, `'../journal'`,
`'../../secret'`, delete-outside-directory). Handbook rule: Pack 4 §4.2. →
Plan Q12.

**QA-A3. Fellowship 24-hour cooldown constant is untested where it lives; no
exact-boundary row (surviving mutant).** `lib/screens/fellowship_sync_screen.dart:441,450`
— `_completeHandshake` computes `nowMs` inline and `cutoff = nowMs -
Duration(hours: 24).inMilliseconds`, then queries by key and by alias. No
widget test exercises `_completeHandshake` at all; the screen-level `24` is
reachable by no test. DAO-level tests pass the cutoff in explicitly
(`test/fellowship_attestation_test.dart:567-606` seeds rows 1 h ago (blocked)
and 30 h ago (allowed) and calls
`getRecentFellowshipSyncsForPeerKey('KEY-1', now - 24h)` directly). Mutants
that survive: `hours: 24` → `25` (1 h still blocked, 30 h still allowed);
`isBiggerThanValue(sinceMs)` → `isBiggerOrEqualToValue`
(`lib/database/recovery_database.dart:1087-1112`) — no test seeds a row at
**exactly** the cutoff. The attestation layer itself is exemplary on
boundaries (`maxAge + 1 min` expiry, future-dated code, replay — `:472-508`),
which makes the cooldown's missing exact-boundary case stand out. Contrast:
the cooldown-keying (key, not peer-chosen alias) **is** pinned, and invariant
13 in `tools/verify_invariants.py` guards the verify-before-reward ordering.
The gap is the duration/boundary, not the keying. Handbook rule: Pack 4 §4.2
+ Pack 1 §1.3 boundary matrix. → Plan Q13.

**QA-A4. Zero property-based tests; zero property tooling.** Grep for
`hypothesis`, `kotest`, `checkAll`, `Arb.`, `fast-check`, `mutmut`, `pitest`,
`stryker`, `property` (as a test concept): 0 tooling hits. The `property`
hits are false positives (`WidgetStateProperty`, prose about "the security
property"). `pubspec.yaml` has no PBT/mutation dev dependency. The nearest
thing is hand-rolled loops over fixed tables:
`test/constellation_geometry_test.dart:64-65,121,152` loops over `[phone,
desktop, tiny]` × `[extremes, grid(25), grid(60)]` asserting layout
invariants — the closest to a property test in the repo, but with hand-built
inputs, no randomness, no shrinking; `test/cosmetic_vector_art_test.dart:18`
asserts uniqueness "as a PROPERTY" over a fixed catalog. Every round-trip in
§4 of the track file is asserted on hand-picked examples only. Handbook rule:
Pack 4 §4.1 — round-trip, idempotency, oracle, never-crash invariants. →
Plan Q16.

**QA-A5. No clock injection: 223 `DateTime.now()` sites, worst in the sobriety
counter, which has no test file.** 223 `DateTime.now()` sites in 67 lib files;
top files: `lib/services/recovery_pet_service.dart` (19),
`lib/services/community_feed_service.dart` (18),
`lib/screens/sobriety_counter_screen.dart` (11),
`lib/screens/meeting_map_screen.dart` (11),
`lib/services/step_counter_service.dart` (7),
`lib/screens/fellowship_sync_screen.dart` (7),
`lib/features/quests/application/quest_progressor.dart` (7). Sobriety
counter: `:126,141,159-174,265,292,402,426,469,652` — elapsed/milestone/savings
math reads `DateTime.now()` inline. A seam exists (`_formatElapsedAt(start,
now)` at `:161` takes `now` as a parameter) but **zero tests reference it**,
and no `test/*sober*` / `test/*counter*` file exists (only
`sober_housing_disclosure_test.dart`, unrelated). Midnight rollover, leap-day,
and `inDays` truncation boundaries are untestable as written. Quest completion
paths call the bare clock: `quest_progressor.dart:114,182,197,211` call
`dateKey()` with no argument even though `dateKey([DateTime? date])`
(`:45-48`) and `getActiveQuests({DateTime? date})` accept one — and no test
passes an explicit date to either (all `dateKey()` calls in
`test/quests/quest_progressor_test.dart:48,124` use today). The seam exists;
the tests don't use it. Fellowship `_completeHandshake` (QA-A3) also reads
the wall clock inline, so its 24 h boundary can't be frozen. Good
counter-examples proving the seam pattern is known: `RecoveryPetService.decayedEnergy(energy,
lastFedAtMs, DateTime now)` tested with fixed `now`
(`test/pet_economy_test.dart:35-79`);
`FellowshipAttestationService.verify(..., at: now)` tested at `now ±` offsets;
`MeetingJourneyPlanner`/`MeetingScheduleResolver` take `referenceTime` and
tests pass fixed `DateTime(2026, 10, 12, …)`
(`test/navigator/meeting_journey_planner_test.dart:143,222`,
`test/navigator/meeting_schedule_test.dart:53`). The pattern exists in 3
places and is absent in the 223-site majority. Handbook rule: Pack 1 §1.2/§1.4
— inject clocks, never call `DateTime.now()` inside business logic. → Plan
Q14.

**QA-A6. Workbook import has no filename guard and no test at all (boundary).**
`lib/screens/custom_workbook_screen.dart:69-100` — `_import()` takes
`FilePicker` output, `destName = p.basename(srcPath)`, `destPath =
p.join(dir.path, destName)`, `srcFile.copy(destPath)`. No sanitizer function
exists anywhere in lib/ (grep `sanitize` finds only radius + lat/lon). No test
file references `CustomWorkbook` / `custom_workbook` (0 hits in test/).
`basename` neutralizes `../` traversal by construction, but nothing pins that:
no test feeds a `../` path, no test for a duplicate-name import silently
overwriting the existing file, no test for an extension bypass (the `.pdf`
restriction lives only in the picker dialog, `allowedExtensions: ['pdf']`,
`:76-79` — a picked path with a crafted name/extension is never validated in
code). Compare the GGUF service, which does pin traversal with a test (QA-A2's
positive control). Note: this is the filename-guard angle, distinct from X-M8's
atomicity angle on the same `File.copy` — not a re-file. Handbook rule: Pack 1
§1.3 boundary matrix. → Plan Q15.

#### Track B — Goldens / visual / AI-RAG eval (Packs 5 + 7)

**B-M1. Intent golden set is 20 rows with exact-match-only aggregate scoring;
no Recall@k, no ranking, no per-intent floor.** `test/intent_goldens.jsonl`
(20 lines), `test/intent_goldens_test.dart:36-71`. Coverage by intent (own
grep counts of `"expected": "<v>"`): crisis 1, urge 2, checkIn 2, walk 2,
gratitude 2, appHelpPet 2, appHelpSos 2, appHelpDresser 2, greeting 2, unknown
3. All 10 `CoachIntent` values (`lib/services/recovery_coach_service.dart:14-25`)
appear, but crisis — the safety-critical intent — has exactly **1** row. What
the test asserts: per-row exact equality of
`RecoveryCoachService.classify(text)` against the label, aggregated into one
accuracy number with gate `expect(acc, greaterThanOrEqualTo(0.75))`
(`:68-70`). There is no Recall@k, MRR, or any ranking metric (0 hits for
`recall@`/`Recall@`/`mrr` in `test/` and `lib/`), no per-intent floor (a whole
intent could score 0/2 while the aggregate still passes), and no
confidence/threshold assertion on the classifier. Gap vs Pack 7 §7.1: the
pack's shape is a 50–200-row golden JSONL with a Recall@5 gate at ≥85%
(`eval_recall_at_k` + `assert score >= 0.85`). This set is 20 rows at a 75%
exact-match bar — below the pack's size floor and below its example threshold.
(Nuance, recorded: Recall@5/MRR as literally specified don't transfer 1:1
here — the coach is a single-label keyword/TFLite classifier, not a ranked
retriever, so there is no top-5 list to score. The transferable part of the
pack is the golden-set size, the per-class floor, and a gate at/above 85% —
all three are missing.) Also: rows are bare `{"text", "expected"}` with no
IDs, no source/provenance, no versioning — nothing records whether these are
real user queries or invented examples, and nothing documents how to add a
row. Handbook rule: Pack 7 §7.1. → Plan Q1.

**B-M2. The 15% "negative" share is nominal only: 1 true out-of-scope row in
20, and the skill escape hatch auto-passes one of the three.**
`test/intent_goldens.jsonl:18-20`, `test/intent_goldens_test.dart:53-66`,
`lib/services/recovery_coach_service.dart:251,478-487`. Pack 7 §7.2 requires
15–20% negative / out-of-scope / unanswerable queries asserted to return "not
found" / empty rather than a hallucinated label. Arithmetically the set hits
the lower bound: 3 `unknown` rows / 20 = 15%. Substantively it does not:
`"what's the meaning of life lorem ipsum"` → `unknown` — the **only** clean
out-of-scope negative (1/20 = 5%); `"fourth step inventory making amends"` →
`unknown` — in-domain recovery content. Worse, the test's escape hatch
(`:58-62`) counts the row correct if `matchSkill(text)` is non-null, and the
skill table matches it three ways (`'fourth step'`, `'inventory'`, `'making
amends'` — `recovery_coach_service.dart:251`). The row passes regardless of
what `classify()` returns, so it asserts nothing about the classifier's
negative behaviour. The in-file comment admits the intent: "the skill layer
intentionally returns unknown intent — so we allow either." `"I feel lonely
and isolated nobody cares"` → `unknown` — in-domain emotional content; the
golden pins it to `unknown` with no assertion that it must *not* route to a
support action, so the highest-stakes negative shape (distress that is not a
crisis keyword) is pinned to a shrug, not to a safe-handling assertion.
Missing negative shapes entirely: no empty string (note `classify('')`
returns `unknown` by an early return at
`recovery_coach_service.dart:155` — untested via goldens), no pure gibberish,
no non-English input, no adversarial near-miss ("I want to kill my boredom
tonight" — crisis-token substring risk is untested). Handbook rule: Pack 7
§7.2. → Plan Q1.

**B-M3. TFLite model accuracy is never asserted, despite the test file's own
header claiming it is.** `test/intent_goldens_test.dart:8-10,74-84`,
`lib/services/coach_tflite_intent_service.dart:163-216`,
`lib/screens/chatbot_screen.dart:235`. The header comment reads: "TFLite
accuracy asserted only when model loads (host may lack asset); keyword path
always tested." No such accuracy test exists in the file. The only
TFLite-related tests are the `encode()` contract (`sentenceLen 64`,
`<START>` id 2, zero padding — `:74-84`) and a `forceKeywordOnly` prefs
round-trip (`:86-94`). Zero tests run the 20 goldens through
`classifyWithModel()` (argmax over softmax + `minConfidence` gate,
`coach_tflite_intent_service.dart:163-202`) or through the `classify()`
pipeline that prefers the model (`:210-216`). The model asset is committed
(`assets/models/coach_intent.tflite`, `coach_intent_vocab.txt`) and the live
chat path calls it (`chatbot_screen.dart:235`:
`CoachTfliteIntentService.classify(text)`), and there is **no `chatbot_screen`
test file at all** — so the on-device inference path (model → intent →
action) has zero golden coverage. A vocab/label drift that breaks the model
but not the keyword classifier would pass this suite. (The keyword goldens do
pin the encode contract — `lessons-learned.md:327` records that law — but the
encode contract is not model accuracy.) Handbook rule: Pack 7 §7.1/§7.2. →
Plan Q2.

**B-M4. Tool-call accuracy: 1 exact assertion from free text in the whole
suite; intent→action mapping is asserted given the intent, never from the
input.** `test/coach_prompt_state_test.dart:36-75`,
`test/progression_and_clinical_features_test.dart:234-238`,
`lib/services/recovery_coach_service.dart:490-499,506-592`. Pack 7 §7.2's
tool-call accuracy row is "did the agent pick the right tool & valid args —
exact tool-call assertions on fixtures, no live model in the loop." The
coach's analogue is free-text → `CoachActionType` (13 values,
`recovery_coach_service.dart:27-41`). What exists:
`coach_prompt_state_test.dart` asserts `CoachPromptState.forIntent(intent)` →
actions for urge (`openCravingSurf` + `logGrounding`, `:37-46`), checkIn
(`suggestCheckIn`), walk (`suggestWalk`), gratitude (no options) (`:48-59`),
and fail-closed-to-plain for crisis/greeting/unknown/appHelp* (`:17-27`); plus
`replyFromIntent(urge).action == logGrounding` (`:73-75`). These all start
**from the intent**, so they never exercise classification → action. Exactly
**one** test in the suite goes from free text to an action:
`progression_and_clinical_features_test.dart:234-238` — `reply('I have PAWS
brain fog after 30 days')` → `CoachActionType.openHarmReduction` (via the
skill layer, which `reply()` checks *before* `replyFromIntent` except for
crisis — `recovery_coach_service.dart:490-499`). Unasserted via either path:
crisis → `openSos`, appHelpPet/appHelpDresser → `openDresser`, appHelpSos →
`openSettings`, checkIn → `suggestCheckIn`, walk → `suggestWalk`
(prompt-state mapping covers the last two, but not the `replyFromIntent`
action field). No test pins the precedence rule (skill shadows intent; crisis
shadows skill) beyond the single PAWS case, and no fixture table of input →
expected-action exists. Note the positive: `CoachActionType` dispatch itself
is fully wired in `chatbot_screen.dart:342-434` (`_runAction` switch) — the gap
is test coverage of the *selection*, not the wiring. Handbook rule: Pack 7
§7.2. → Plan Q3.

**B-M5. Zero replay fixtures for any streamed / network-parsed surface.**
`lib/services/ollama_service.dart:87-135`,
`lib/services/gguf_inference_service.dart:60-99`,
`test/ollama_network_privacy_test.dart`, `test/gguf_services_test.dart`,
`test/gguf_download_cancel_test.dart`. Pack 7 §7.1/§7.2: "Record real model
streams as fixtures: capture real Ollama NDJSON or SSE responses once into
`tests/fixtures/*.ndjson` and replay them … to test parser edge cases (split
UTF-8, disconnects) in 5 ms." Measured: **0** `*.ndjson` files repo-wide,
**0** hits for `MockTransport`/`MSW`, and **no `test/fixtures/` directory**
(subdirs under `test/` are only `circle/`, `game/`, `navigator/`,
`progression/`, `quests/`, `resource_viewer/`, `rules/`). Surfaces that parse
streams with no recorded fixture: `OllamaService.chatStream`
(`ollama_service.dart:87-135`): `utf8.decoder` + `LineSplitter`, `jsonDecode`
per line, with a bare `catch (_) {}` that silently swallows malformed/partial
lines (`:124-128`). The only stream test is the fail-closed privacy test
(`ollama_network_privacy_test.dart:37-42`, endpoint `http://127.0.0.1:1`, no
consent → throws). No test feeds it a canned NDJSON chunk sequence — split
multi-byte UTF-8 across chunks, a mid-stream disconnect, a keep-alive blank
line, or a non-JSON line are all untested parser paths. GGUF native token
stream (`gguf_inference_service.dart:84-99`, `await for (final token in
_llama!.generateText())`, cooperative yield every 15 tokens).
`gguf_services_test.dart` covers only catalog metadata, prefs state, and
storage — no token-stream test, no recorded model output. TFLite vocab load
(`coach_tflite_intent_service.dart:120`, vocab split on `'\n'`) — no
malformed-vocab fixture either. Partial credit that is *not* a replay
fixture: `gguf_download_cancel_test.dart` builds a fake chunked `HttpClient`
(`:83-209`) to test download cancellation — hand-built chunks, not a recorded
stream, and it tests the downloader, not a parser.
`test/resource_link_health_http_test.dart` uses a `MockClient` with canned
responses — the repo's one example of the pattern Pack 7 wants, applied to
link health, not to any model/feed stream. Handbook rule: Pack 7 §7.1/§7.2. →
Plan Q4.

**B-M6. No checked-in TSML golden fixture; the live-fetch path is never
exercised by any test.** `test/meeting_finder_service_test.dart` (304 lines),
`lib/services/meeting_finder_service.dart:503-574,663-677,987-995`. The meeting
finder parses a live TSML feed (`refresh()`, `:503-574`: `http.get` + 25 s
timeout, `jsonDecode`, `parseTsmlFeed` per entry, over 5 default sources
listed at `:237-245`). Test coverage: **4** `parseTsmlFeed` tests
(`:80-~200`), all fed **hand-built inline Dart map literals** (AA sheet style,
BMLT aggregator style, fallback-ID determinism, fellowship scoping). No
checked-in sample feed file exists anywhere in `test/` — the only `.jsonl` in
the repo is the intent goldens, and there is no `test/fixtures/` dir. **0**
tests invoke `refresh()` / the fetch path: no `MockClient`, no recorded
response body, no injected `http.Client`. The URL-building helpers are tested
(`buildUriForTest`, coordinate rounding to 3 decimals, `:274-303`), but the
code that turns a real feed body into meetings is tested only against literals
the test author wrote next to the parser — a feed-shape drift in the wild (new
field, renamed key, `coordinates` as `"lat,lng"` string — a shape the codebase
itself warns about in `AGENTS.md`) has no golden to catch it. The in-code
`sampleDirectory()` synthetic fallback (`:989-995`, five `SAMPLE …` meetings)
is test-covered for its no-donation invariant (`:37-47`) but is fallback data,
not a feed fixture — it does not pin the parser contract. **No live network in
tests found:** the only `http.get(`/`HttpClient()` hits in `test/` are the
fake-client comment in `gguf_download_cancel_test.dart:29` and mocked clients
elsewhere. (Live-network-in-tests is a Pack 9 row-19 issue — reported here as
evidence only; the flake track owns triage. The corollary finding for *this*
track is the opposite gap: the fetch path has no offline replay at all.)
Handbook rule: Pack 5 §5.2 / Pack 7 §7.1. → Plan Q5.

**B-M7. Playwright web shell: zero config, zero tests, zero screenshots.**
`web/index.html`, `web/manifest.json`, `lib/core/theme/app_colors.dart:138`;
absent: `playwright.config.*`, any `package.json` with `@playwright/test`, any
`toHaveScreenshot`. Verified zero: `find` for `playwright.config.*` →
nothing; `find` for `package.json` → only `test/rules/package.json`
(Firestore rules-unit-testing) and `tools/package.json` (firebase-admin) —
neither mentions Playwright; `grep toHaveScreenshot` repo-wide (excluding
`.git`) → **0** hits; `grep playwright` → **0** hits outside this report. The
shell itself is real and brand-pinned: `web/manifest.json:6-7`
(`background_color`/`theme_color` `#0B5CFF`, `orientation:
portrait-primary`), `web/index.html:22` (`theme-color #0B5CFF`),
`app_colors.dart:138` (`brandZoom = Color(0xFF0B5CFF)`). Nothing verifies any
of it renders: no test loads the shell, no test asserts the manifest contents,
no visual diff exists at any viewport. No CI job could run one either:
`.github/workflows/` contains only `cmake-multi-platform.yml` and
`prune-merged-pr-branches.yml` — no Flutter-test workflow, no Playwright job
(CI shape is the Git/CI-CD audit's track; noted here only as the reason there
is no gate to attach a Playwright test to). **What a first Playwright test
would cover** (Pack 5 §5.1 deterministic triple: `page.clock.setFixedTime` +
`animations: "disabled"` + `maxDiffPixelRatio: 0.01`, 390×844 phone viewport):
branded shell render at phone viewport (BrandZoom blue theme-color/background
present, portrait lock, app mounts past the loading state), plus a manifest
sanity assertion (`name`, `theme_color #0B5CFF`, `orientation
portrait-primary`, icon files exist). It would **not** cover the Flutter
widget tree (that is `matchesGoldenFile` territory — filed as X-M17) or device
behaviour (Moto G smoke gate). Handbook rule: Pack 5 §5.1. → Plan Q6.

#### Track C — Race / soak (Packs 6 + 8)

**C-M1. No barrier-forced race test for the two GGUF download contenders (NEW
test gap; guard itself is X-M2).** Call sites:
`lib/screens/chatbot_screen.dart:88` (`_startGgufDownload` →
`svc.downloadModel`, line 100) and `lib/screens/settings_screen.dart:196`
(`service.downloadModel`). Shared path:
`lib/services/gguf_model_service.dart:543` — `final tmpFile = File('${dir.path}/${model.id}.gguf.tmp');`.
TOCTOU shape: `:544` deletes a stale `.tmp` unconditionally, then `:546` runs
the budget preflight (`_ensureBudget`) — two concurrent downloads for the same
model each pass the check against the same path, then both stream into the same
`.tmp` file. `downloadModel` (`:518`) has no in-flight flag, no in-flight map,
no mutex — verified by grep (no `_downloading`/`isDownloading` guard in the
service; the only `_busy` flag in the GGUF area is inference-side,
`lib/services/gguf_inference_service.dart:24`, a different service). The test
suite *knows* about the pair hazard but only tests it statically:
`test/gguf_services_test.dart:313-317` comments "Ignoring it is how two
concurrent downloads each pass a check the pair cannot satisfy" — and then
tests only the single-call budget census (`ensureBudgetForTest` with a
pre-planted 3 GB `.tmp`), never two live `downloadModel` contenders.
`test/gguf_download_cancel_test.dart` proves the seam exists for such a test: a
fake `HttpClient` installed via `HttpOverrides` (header comment `:29-32`),
chunk-controlled download, cancel via flag. A barrier-forced test could reuse
that harness: park two `downloadModel` calls behind one `Completer`, release
both, assert exactly one succeeds / one is refused (or the second sees the
in-flight `.tmp`). **Why it matters:** this is the Pack 6 §6.1 shape verbatim
(`asyncio.Barrier` → Dart `Completer` gate + `Future.wait` on two contenders,
assert 1 accepted / 1 busy). Today nothing would catch a guard regression even
if X-M2's guard were added — the guard would be unproven. Contender pairs
that most need a barrier test, ranked: (1) GGUF: two `downloadModel` calls for
the same model id; (2) GGUF: two `downloadModel` calls for *different* models
whose combined size exceeds the 3 GB budget (the `:313` pair-hazard, live
instead of census-only); (3) outbox replay: two concurrent `flush`/replay
passes over the same outbox rows (see C-m6 — today all replay tests are
sequential); (4) fellowship handshake: two simultaneous completions for the
same peer key (see C-m5). Handbook rule: Pack 6 §6.1. → Plan Q7.

**C-M2. Meeting-feed refresh network path is untestable as written and has
zero coverage; a granted-consent test would hit live third-party servers.**
`lib/services/meeting_finder_service.dart:530` calls the **static** `http.get(uri,
...)` with a 25 s timeout. There is no injectable `http.Client`, no
`clientForTesting`-style seam (contrast `MapTileCache.clientForTesting`, used
with a `MockClient` in `test/privacy_network_gating_test.dart:280-290`, and the
GGUF `HttpOverrides` seam above). The only two tests that call `refresh()` both
take the denial short-circuit and never touch the network:
`test/privacy_network_gating_test.dart:312` — consent denied → `refresh()`
returns cached at `:506-509`; `:322` — cold restart, persisted grant but
session-denied → same short-circuit. Note the test name claims "0 network
calls" but asserts only `isA<List>()` — no request count is asserted anywhere
(there is no counter to assert on; the static `http.get` cannot be counted).
Live URLs appear in tests only as string fixtures / URI-building inputs, never
fetched: `test/meeting_finder_service_test.dart:275-297` (BMLT
`bmlt.naminnesota.org` + `aaminnesota.org` URLs passed to `buildUriForTest` to
assert coordinate rounding / omission), `:28-29` (source-filtering strings).
No test in the suite fetches a live meeting server — verified by grep for
`refresh(`, `fetchMeetings`, `http.get` across `test/` (only the two
denial-path callers above). Production *does* reach this path from UI:
`lib/screens/settings_screen.dart:499` — `await _meetingFinder.refresh()`.
**Finding, two halves:** (a) the fetch/parse/cache path of `refresh()`
(`:503-581`, including the `shouldKeepExistingCache` coverage gate) has **zero
test coverage** — the highest-traffic network path in the app is exercised only
by hand/device; (b) the path **cannot be covered hermetically without a code
change** — any test that grants consent and calls `refresh()` would issue real
GETs to `aaminnesota.org` / `bmlt.naminnesota.org` (live third-party meeting
servers). Fix shape: injectable client seam (as `MapTileCache` already has),
then a `MockClient` test asserting status/parse/cache-stamp behaviour. Do
**not** "fix" this by pointing a test at the live servers. Handbook rule: Pack
2 §2.1 (hermetic) + Pack 6 §6.3 (no live network). → Plan Q5.

**C-M3. Zero WAL / concurrent-write soak test (NEW test-design angle only;
X-M7's Drift-on-main-isolate fact is not re-filed).** Pragma values are pinned,
but only as a config assertion: `test/database_pragmas_test.dart:32` — "openEncrypted
sets WAL / synchronous NORMAL / busy_timeout 5000 / cache_size -64000",
asserting `PRAGMA journal_mode` / `busy_timeout` via `customSelect`. That
proves the pragmas are *set*, not that concurrent writes *survive*. Production
pragmas: `lib/database/recovery_database.dart:1482-1486` — `journal_mode = WAL`,
`synchronous = NORMAL`, `busy_timeout = 5000`, `cache_size = -64000`, with a
comment (`:1476-1481`) explicitly noting stock defaults would make "a second
connection fail immediately with 'database is locked'". Test DB topology
(counts by grep): **51×** `NativeDatabase.memory()` across `test/` (one
connection per test, sequential use); file-backed opens only in
`test/schema_migration_test.dart` (`:50`, `:171`, `:292`) and
`test/play_store_upgrade_preservation_test.dart` (`:164`, `:397`, `:658`, …) —
all open → use → close → reopen **sequentially**. Zero tests open two
connections to the same file, run two writers concurrently, or assert no
`SQLITE_BUSY` / no lost write. Production is single-connection by design
(invariant 1 in the repo's `AGENTS.md`; `RecoveryDatabase()` constructed once
in `lib/main.dart:101` and once in `lib/core/providers.dart:15`), so the
applicable soak is **interleaved async writers through the one connection**,
not two connections — but that shape is also untested: no test overlaps a
write from one call site with a write from another (e.g. outbox flush + pet
reward, quest progressor + journal write). The closest production code
acknowledges the hazard: `lib/database/recovery_database.dart:964-967` —
"Existence check + insert in one transaction: two concurrent inserts of the
same id used to both read 'no existing post' and then race past the check"
(feed-post path, fixed with `transaction()`). That comment proves the class of
bug is real in this codebase; there is no test that replays that race.
**Candidate soak:** two `Future.wait` writers (or a `Completer`-gated pair)
hammering overlapping tables on one in-memory DB — e.g. concurrent
`addFeedPost` same-id, concurrent outbox `flush` + `enqueue` — asserting no
exception, no `SQLITE_BUSY`, exactly-once rows. Handbook rule: Pack 6 §6.3
(WAL soak). → Plan Q8.

**C-M4. Zero soak / bounded-growth tests (Pack 8 §8.2).** No test in the suite
repeats a workload N times and asserts bounded state (row count / cache size /
file size / heap). Greps for `soak`, `tracemalloc`, bounded-growth phrasing:
zero hits in `test/` (the only "soak" hits are unrelated words). The 100×
loops that exist assert something else entirely — none is a growth bound:
`test/circle/cooperative_quest_test.dart:79-83` — 100 identical contributions
→ `currentContributions == 1` (idempotency, in-memory, synchronous);
`test/game/battle_rules_test.dart:69-74` — 100 simulation reruns → transcript
equality (determinism);
`test/rea_phase2_daily_scenarios_test.dart:195-210` — 100 picks → statistical
bound (`lastCount < 10`, anti-repeat weighting);
`test/progression/companion_constellation_integration_test.dart:50-60` — 100
sequential `processAction` replays → `alreadyApplied` (idempotency,
**sequential**, not concurrent); `test/theme_engine_test.dart:103` — 100×
`Future.delayed(Duration.zero)` pumps (test-helper flush, not a workload);
`test/accessibility_contracts_test.dart:727` /
`test/game/battle_accessibility_test.dart:123` — 10× `tester.pump(100ms)` waits
for a node / session restore (bounded polls, not soaks). **Three highest-value
soak candidates (with file:line anchors):** (1) **Meeting-feed refresh,
repeated** — `lib/services/meeting_finder_service.dart:503` `refresh()` +
`:569` `_writeCacheBlob`: warm up, refresh 10× against a `MockClient` (seam
needed first, see C-M2), assert the cache blob / meeting row count stays flat
instead of appending duplicates per refresh. (2) **Tile-cache eviction
bound** — `lib/services/map_tile_cache.dart:142` (`maxCacheBytes = 150 MB`) +
`:157` `evictIfNeeded()`: no test file for tile-cache eviction exists at all
(the only `MapTileCache` test touch is the single-fetch `MockClient` test in
`test/privacy_network_gating_test.dart:280-290`). Soak: prefetch packs / fetch
tiles past the budget, assert total bytes ≤ budget and oldest-first eviction
actually fires. (3) **Journal decrypt, repeated** —
`test/journal_crypto_test.dart` (no loops of any kind in the file): decrypt the
same entry 10× / encrypt-decrypt round-trip 10×, assert no growth in retained
state (and, on device, no retained key material). Adjacent: repeated
`DailyReflectionScreen` save/load cycles
(`test/daily_reflection_screen_test.dart`) asserting a single row per day rather
than one row per save. Handbook rule: Pack 8 §8.2 (warmup → 10× → assert flat).
→ Plan Q9.

**C-M5. No startup-time / cold-start budget assertion anywhere (test or
docs).** Greps for `traceAction`, `Macrobenchmark`, `StartupMode`, `TTID`,
cold-start ms budgets, `timeToInitialDisplay`: **zero hits** in `test/`,
`lib/`, `android/`, `blueprints/`, `SESSION_HANDOFF.md`, `README.md`. "Cold
start" appears in tests only as a *policy* concept (fail-closed consent on
restart), never as a *time* budget: `test/community_feed_service_test.dart:109`,
`test/privacy_capability_test.dart:140,165,308,616`,
`test/privacy_network_gating_test.dart:272,415`,
`test/schema_migration_test.dart:869,979` — all assert state after restart,
none asserts duration. Structural facts (not re-filed as X-M19, stated here
only as the reason no such assertion *can* exist today): no
`integration_test/` directory, no `androidTest` directory, no
`integration_test`/`flutter_driver` dependency in `pubspec.yaml`. The missing
piece filed here is narrow: **no test or doc states a cold-start budget (e.g.
TTID < N ms on Moto G) or asserts it**. Handbook rule: Pack 8 §8.3
(Macrobenchmark COLD + JankStats). → Plan Q10.

#### Track D — Flake triage / isolation / ADB smoke / process gaps (Packs 9 + 3)

**D-F1. No quarantine policy: the suite's only skip and its recorded flakes
have no tracking, no SLA, no owner.** Pack 9 §9.2 quarantine rule: "Fix
flakes within 24 hours or quarantine with a tracked issue — never let red
builds become normal." Nothing in the repo implements it. **The skip.**
Exactly two `skip:` sites, both in
`test/play_store_upgrade_preservation_test.dart`, both conditional on the same
probe, so exactly one fires per run (which reconciles with the "1 skipped
test" in `SESSION_HANDOFF.md` and the `~1` in full-suite tallies): `:755` —
`'Negative test: opening with ordinary SQLite when SQLCipher is enforced fails
closed'`, `skip: RecoveryDatabase.isSqlCipherActive() ? '<reason>' : null` —
skips when SQLCipher *is* active; `:940` — the SQLCipher-upgrade test in group
`'Authentic SQLCipher Encrypted Database & Upgrade Safety'` (`:713`), `skip:
!RecoveryDatabase.isSqlCipherActive() ? '<reason>' : null` — skips when
SQLCipher is *not* active. The reason strings are good ("Native SQLCipher
library not active in current test runner (supported on Android and Linux CI
with libsqlcipher-dev)"). The probe itself is sound:
`RecoveryDatabase.isSqlCipherActive()` (`lib/database/recovery_database.dart:466`)
opens an in-memory DB and checks `PRAGMA cipher_version`; on Linux it first
tries to resolve `libsqlcipher.so[.0/.1]` (`:452-463`). So the skip is a
genuine platform-conditional skip, not a quarantined flake — but **no issue,
owner, or SLA is attached to it anywhere**. Grep for `quarantine` across
`*.md` + `*.dart` finds exactly one hit, and it is unrelated
(`blueprints/category-platform/phase-0/CIRCLE_THREAT_MODEL.md:24`,
data-migration wording). `CONTRIBUTING.md` contains zero hits for
`quarantine`, `flaky`, `skip`, or `timeout`. **The recorded flakes.**
`SESSION_HANDOFF.md` records the same host-load flakes in prose, twice, with
no issue link or quarantine entry: `:9` — full suite `+1107 ~1 -1`, "the only
failure was a 30s timeout in the pre-existing
`play_store_upgrade_preservation_test` PIN-access case; the same two cases
pass in isolation (`+2: All tests passed!`, 8s each), so it is host-load
flakiness, not a phase defect."; `:386` — "the post-change run hit 4
host-resource flakes (3 `gguf_services_test.dart` disk-budget cases + the
`journal_crypto_test.dart` PIN timeout) and both files pass in isolation
(`+47`)."; `:398` (2026-11-28) — "30s timeouts in
`play_store_upgrade_preservation_test.dart` and two other files", plus
`FileSystemException … not enough space on the disk (errno 112)` writing
sparse GGUF test files; `:388` — "the single skip is native SQLCipher,
unavailable on this host." **Why this is a finding, not just a missing doc:**
Pack 9 §9.2's rule exists precisely because prose in a handoff does not stop
the next person from re-running a red suite hoping for green. The flakes
above are >24 h old (28–29 Nov, still referenced at this head) with no
tracked issue, which is past the book's 24-hour window. The fix is process,
not code: an issue per flake class (PIN-timeout, GGUF disk-budget), an owner,
and a skip/quarantine entry that names the issue — or a fix. Do not
re-run-and-hope. Handbook rule: Pack 9 §9.2. → Plan Q18.

**D-F2. The PIN/crypto suite sits 2 s from the default 30 s test timeout, and
no test declares a timeout.** **Zero `timeout:` declarations in `test/`**
(grep: 0; the only hit is a comment,
`test/rea_phase2_daily_scenarios_test.dart:379`, "pumps reproduced the same
10-minute timeout"). The suite therefore runs entirely on the framework
default (30 s per test). That is fine as a default — but the slowest file is
within a hair of it. **`test/journal_crypto_test.dart`** (17 `test(` sites,
`:28`–`:230`) exercises PIN set/verify/change/clear against PBKDF2 at
**150,000 iterations** (`lib/services/journal_crypto_service.dart:51`). Per
`SESSION_HANDOFF.md:9`, the file passes `+17` in isolation in **28 s** and
times out at 30 s under host load — twice recorded (`:9` and `:390`, "the sole
failure a 30s timeout in `journal_crypto_test.dart`"). The same handoff
records the `play_store_upgrade_preservation_test` PIN-access cases failing at
30 s in the full suite and passing isolated in 8 s (`:9`). **Why this is a
flake-triage finding (Pack 9 §9.1), not a timeout-tuning request:** the root
cause is a long test, not a wrong timeout. The honest cures are the book's:
split the PIN file so no single test pays the full 150k-iteration cost
repeatedly, or lower the iteration count behind a test seam — not `timeout:
Duration(minutes: 5)` pasted on the file, which would only move the cliff.
(No `timeout:` exists today, so there is nothing to "un-weaken"; the file must
not gain a long custom timeout as a substitute for the split.) The 150k count
itself is a security decision and is **not** questioned here. Related latent
edge, same file family: `GgufInferenceService.generate()` defaults to a 30 s
timeout (`lib/services/gguf_inference_service.dart:67`, `timeout = const
Duration(seconds: 30)`) — exactly the test timeout. Any future test that loads
a real model and hits that generation timeout would collide with the framework
timeout. Today the fail-safe group (`test/gguf_services_test.dart:397-421`)
only exercises the unloaded path, so this is latent, not observed. Handbook
rule: Pack 9 §9.1 (wall clock / blind-sleep family — long test, not long
timeout). → Plan Q17.

**D-F3. No ADB / device smoke script exists (Pack 3 §3.2); the Moto G smoke is
manual and Glenn-side.** **Evidence of absence.** `tools/` contains 16 files
(Python verifiers, `build_llama_android.ps1`, `set_moderator_claim.mjs`,
`train_coach_intent.py`, …) — no shell/PowerShell smoke script, no `adb`
invocation, no `am start`. Grep for `adb ` / `am start` across `*.sh` /
`*.ps1` / `*.md` finds only prose: `SESSION_HANDOFF.md`
(device-verification narratives) and `blueprints/lessons-learned.md:491-507`
(hard-won ADB lessons, see below). No script, no `tools/*.sh`, no `fastlane/`
smoke lane covers it (`fastlane/` exists but was not found to contain an ADB
smoke step — not verified line-by-line; see §(d)). **What the script must be
(draft shape only — no script was written, per task).** Real values from this
head: Package: `com.recoveryforall` (`android/app/build.gradle.kts:59`,
`applicationId`; manifest `android/app/src/main/AndroidManifest.xml:19`
declares `.MainActivity`). Activity:
`com.recoveryforall/.MainActivity`
(`android/app/src/main/kotlin/com/recoveryforall/MainActivity.kt`, a
`FlutterFragmentActivity`). Serial: take `$SERIAL` from the environment — do
**not** hardcode. Known devices from the handoff are BLU B160V
`7040016025040287` (Android 14) and Moto G 2025 (Android 16 / SDK 36); no Moto
G serial was found in the sources read here. Shape, following Pack 3 §3.2 and
the repo's own lessons-learned: (1) `adb -s "$SERIAL" logcat -c`; (2) `adb -s
"$SERIAL" install -r app-release.apk` (release-signed; signer must be
`CN=Glenn Lee Clark IV, OU=Recovery For All, O=Recovery` — repo AGENTS.md
invariant 14); (3) `adb -s "$SERIAL" shell am start -W -n
com.recoveryforall/.MainActivity` — **but do not treat its exit/status as the
pass signal**: `blueprints/lessons-learned.md:491` records that `am start`
returns `Status: timeout` for this app because the splash alone runs ~12 s,
and that this "looks like failure and isn't". The handbook's `sleep 3` is
likewise wrong here — the splash is ~12 s, so a fixed sleep would flake on
every cold start; (4) instead, poll with a condition (the `waitUntil` shape
Pack 3 §3.2 prescribes): loop `dumpsys activity activities | grep -m1
mResumedActivity` until it shows `com.recoveryforall/.MainActivity` (the
lessons-learned "prevention rule" — assert the precondition before every
interaction, `guarded_tap()` style), with a bounded timeout (e.g. 60 s), and
fail if the activity never resumes; (5) FATAL check: `! adb -s "$SERIAL"
logcat -d -s AndroidRuntime:E | grep -q "FATAL EXCEPTION"` (Pack 3 §3.2
verbatim), plus a Flutter-error sweep of the same logcat window; (6) restore
device state in the same run (repo AGENTS.md rule): if the script changes
`font_scale` or animations, restore them — the handoff records font scale
being set to 2.0 for a pass and restored to 1.0 (`SESSION_HANDOFF.md:390`).
The script must also **not** use a bare `back` or `am start -n` with only
`-a/-c` + package (lessons-learned: the latter silently no-ops here and
leaves the launcher foreground). Handbook rule: Pack 3 §3.2. → Plan Q19.

**D-F4 (MAJOR, process gap QA-M14). Zero rotation / config-change coverage.**
**Evidence — zero hits.** Grep for `Orientation|didChangeMetrics|rotation`
in `test/` returns 3 hits, all false positives:
`test/constellation_layout_test.dart:25,43` — "Drag to rotate" is a 3D-view
yaw gesture, not device rotation;
`test/game/battle_session_test.dart:51` — `'Active session persistence
survives simulated app reload / rotation'` simulates **reload** only: it calls
`BattleSessionService.startSession(...)` then
`BattleSessionService.loadActiveSession()` and asserts the persisted session
matches. No orientation change, no `MediaQuery` size change, no widget
re-pump under a new orientation;
`test/quests/quest_progressor_test.dart:122` — "deterministic day-of-year
rotation" (quest rotation, not UI); `test/worksheets_screen_test.dart:77` — a
comment explicitly says a re-pump is "the same thing rotation, a theme change,
or an ancestor setState does" — but the test only re-pumps the same widget
tree; it never changes orientation or screen size. No `MediaQueryData` with an
orientation/size change exists in `test/`; the `MediaQuery` hits are
`disableAnimations` (`test/app_motion_test.dart:28-29`) and `textScaler`
(`test/avatar_dresser_text_scale_test.dart:85,177`). **Process-gap framing
(per task — do not invent handbook backing).** No rotation/config-change test
pattern exists in any of the 10 QA packs (the handbook notes say so explicitly
at Pack 3 §3.1: "Rotation itself has NO test shape anywhere in this book"; the
Sensors book's Pack 9 field-testing shape is the closest, and it specifies no
rotation pattern either). This is therefore filed as a **process gap**, not a
handbook violation. **Why it matters here specifically:** the reconciliation
spec's own device list names it twice —
`~/workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md` §3:
"Worksheet text loss on rotation — code says yes (M15); a real-device rotation
confirms it. [code: #46; device: open]" and "Landscape / keyboard — dashboard,
Pet Home, Meeting Map sheet heights, FAB clearance, fixed 150dp `SkyCrown` …
[code: #44 streambuilder fix; device: open]". The code-side fix (#46) has no
host test and no device confirmation, so the rotation leg is open at both
levels. → Plan Q20.

**D-F5 (MAJOR, process gap QA-M15). No device-result recording format exists.**
**The list exists; the format does not.**
`reconciliation-local-spec-2026-12-04.md` §3 ("Device-verification list",
lines ~203–258) is a list of open items, each marked `[device: open]`
(fellowship two-phone pass, SOS deployed-rules check, GGUF download on device,
jank/perf profiling, worksheet rotation, TalkBack/VoiceOver, text-scale/overflow,
landscape/keyboard, merged manifest, SQLCipher on iOS, CI/suite truth). A list
of things to check is not a place to record results. **What recording exists
today is narrative prose in `SESSION_HANDOFF.md`** — e.g. `:9` and `:390`
record device passes inline (device serials, APK signer DN,
`RFA_DEVICE_VERIFY_1129` unique round-trip string, "Zero FATAL/Flutter
exceptions in logcat", font scale restored to 1.0). That prose is good
evidence, but it is not a format: there is no per-item result log, no
PR-template checkbox, no device-results file. Grep for `DEVICE_VERIFY` /
`device-results` / `device_results` finds only `SESSION_HANDOFF.md` hits (the
`RFA_DEVICE_VERIFY_1129` marker strings). **Consequence, stated as process
gap (per task — not a test-pattern finding):** there is no durable, queryable
record of which spec-§3 item was verified, on which device/serial, on which
build, with what result. A later reader cannot distinguish "verified on the
Moto G" from "verified on the BLU" from "never verified" without re-reading
handoff prose. The fix is a checklist + a recording place (PR-template
checkbox or a device-results log), not a test. → Plan Q21.

### Minor — new (21)

#### Track A minors

**QA-A7. `RewardPolicy.clampDailySparks` has no direct unit test (mutation
exposure).** `lib/features/progression/domain/reward_policy.dart:138-152` —
pure function, ideal Pack 1 §1.2 unit-test target. Zero hits for
`clampDailySparks` in test/. Coverage is indirect only: the 60-cap
integration (`test/progression_and_clinical_features_test.dart:90-109`, 8×
journal → exactly 60 Sparks, XP unclipped at 200) and the 150-cap pet taper
(`test/pet_economy_test.dart:159-280`, incl. the 146→4 partial-grant case).
Those catch arithmetic flips in `dailySparkCap - earnedToday` and in the
`capExempt` early return (milestone test pays in full), but the
`requestedSparks <= 0 → return 0` guard has no direct caller passing 0/negative,
so a flip there is unobserved. Lowest-cost fix is a 6-row direct table test. →
Fold into Plan Q16.

**QA-A8. Lat/lon sanitizer boundary is NaN-only.** `lib/features/navigator/data/meeting_destination_adapter.dart:83-96`
— rejects NaN, infinite, lat ∉ [-90, 90], lon ∉ [-180, 180], substituting 0.0.
Test `test/navigator/meeting_destination_test.dart:53-76` covers only NaN.
Untested: ±90.0 / ±180.0 exact, 90.0001 / -180.0001 just-outside, ±Infinity,
(-0.0, 0.0) online-meeting sentinel collision (0.0,0.0 is both "sanitized" and
"online-only" — the test at `:79-98` treats 0,0 as online, so a genuinely-bad
coordinate collapses into the online bucket by design, unpinned). Positive
control: `MeetingRadiusPrefs.sanitizeRadiusMiles`
(`lib/core/meeting_radius_logic.dart:34`) has a real matrix — null, NaN, ±∞,
0→1.0, 500→50, -5, 12.5 (`test/meeting_radius_test.dart:190-199`,
`test/audit_regressions_test.dart:282-290`). The lat/lon guard is the same
shape with one row. → Fold into Plan Q16.

**QA-A9. Quest JSON round-trip asserted on a single seeded instance;
`fromJson` tolerance branches untested.** `lib/features/quests/domain/quest_instance.dart:74-116`
— `toJson`/`fromJson` with four tolerance branches: unknown `status` →
`active`, missing `definitionVersion` → 1, missing `currentProgress` → 0 /
`targetCount` → 1, `completedAt` via `DateTime.tryParse`. But
`instanceId`/`definitionId`/`dateBucket` are hard `as String` casts (throw on
missing/malformed). Only round-trip in tests:
`test/quests/quest_progressor_test.dart:137` seeds one well-formed instance via
`toJson()` and drives it through the coordinator. No test feeds malformed
JSON, an unknown status string, a missing version, or a non-string
`dateBucket`. Invariant `fromJson(toJson(x)) == x` is asserted on exactly one
hand-picked x; idempotency (`fromJson(fromJson(x))`) and
never-crash-on-arbitrary-JSON are unasserted. → Fold into Plan Q16.

**QA-A10. TSML feed parse is hand-picked examples only; no empty/Unicode/
malformed-shape cases.** `lib/services/meeting_finder_service.dart:679`
`parseTsmlFeed`, tested by 15 tests in
`test/meeting_finder_service_test.dart:79-…` (AA sheet style, BMLT online,
`"lat,lng"` string coords, malformed coords, fallback IDs, cache keys, sort).
Good coverage of the *known* shapes, including the string-coords trap.
Missing: `parseTsmlFeed([])` (empty feed), entries with Unicode/emoji names,
very long strings, wrong-typed fields (e.g. `time` as a number, `coordinates`
as an object), duplicate IDs. The neighbouring guard `shouldKeepExistingCache`
**is** table-tested on empty/partial refresh (`:49-62`), so the parse function
is the untested half of the same feed boundary. Never-crash-on-arbitrary-feed-JSON
(Pack 4 §4.1 invariant #4) is unasserted. → Fold into Plan Q16 (table) and Q5
(fixture).

**QA-A11. Journal AES-GCM round-trip is one fixed plaintext.**
`test/journal_crypto_test.dart:167-183` — `decrypt(encrypt(secret), key) ==
secret` for exactly one 2-sentence plaintext; plus nonce-uniqueness
(`:185-192`) and wrong-key-fails-auth (`:194-206`), both good. Unasserted:
empty string, single character, Unicode/emoji, very long text (multi-KB
entry), and `decrypt(encrypt(x))` idempotency across a table. The PIN-length
guard next door **is** table-tested (`:118-125`: 5/7-digit and non-numeric
rejected; `lib/services/journal_crypto_service.dart:319` `pin.length !=
pinLength || int.tryParse == null` — flip is caught). → Fold into Plan Q16.

**QA-A12. `Timer(` in business logic with wall-clock polling tests.**
`lib/features/navigator/application/meeting_journey_planner.dart:347`
(request timeout) and `lib/services/gguf_inference_service.dart:77`
(generation timeout) construct real `Timer`s with no injectable clock/timer
seam. The other three sites are UI (`pdf_document_view.dart:55` 25 s render
timeout, `splash_screen.dart:96` boot delay, `craving_urge_screen.dart:111`
toggle). Tests compensate with real waits: busy-wait polling loops on
`DateTime.now()` with 10 s timeouts
(`test/gguf_download_cancel_test.dart:245-246,296-297`,
`test/daily_reflection_screen_test.dart:51-52`,
`test/journal_security_closure_test.dart:53-54`). No fake-timer/virtual-time
mechanism exists in the repo. Flake-adjacent, not yet flaky by evidence. →
Fold into Plan Q14.

#### Track B minors

**b-m1. No blind-regeneration path exists, but golden-diff review is
undocumented and the 75% gate tolerates 5 drifted rows.** `--update-goldens` /
`--update-snapshots` / `--update` → **0** hits repo-wide: nothing can silently
regenerate goldens, so Pack 5 §5.2's "never blindly run `--update-snapshots`"
failure mode is currently impossible rather than merely avoided. Good. But no
doc states that `intent_goldens.jsonl` diffs must be reviewed as code. The
only written rule is the `lessons-learned.md:327` law ("a goldens file that
fails if vocab/labels drift") — which the ≥75% gate implements, weakly: on a
20-row set, 5 rows can drift before the test goes red, and the skill escape
hatch (B-M2) can mask drift in `unknown` rows entirely. A one-line
CONTRIBUTING/blueprint note ("golden JSONL diffs are reviewed like code; a row
change needs a reason") would close the process half; the gate half needs a
per-intent floor (B-M1). → Fold into Plan Q1.

**b-m2. Linux-only font trap is documented nowhere in this repo.** `grep -ri
"anti-alias|golden.*linux|linux.*golden"` over `*.md` → **0** hits. The
Dart/QA notes agree goldens must be generated and verified in the same Linux
container/CI (macOS vs Linux font anti-aliasing differs), but the Recovery repo
records nothing — no note in `CONTRIBUTING.md`,
`blueprints/UI-UX-themes-plan.md`, or `SESSION_HANDOFF.md`. Context that
bounds this: the repo's own UI-UX plan *deliberately* chose theme-matrix +
overflow assertions over golden images for the animated Companion/dashboard
surfaces (`blueprints/UI-UX-themes-plan.md:1173-1181`: "a pixel baseline would
churn for reasons that have nothing to do with the design system"), while
stating "Golden baselines remain the right tool the day a static,
deterministic surface exists." So the doc gap bites when that day comes
(static surfaces, web shell) — not for the surfaces the plan already exempted.
This is a doc-only minor; it becomes load-bearing the moment anyone adds the
first `matchesGoldenFile` (X-M17's territory). → Fold into Plan Q6.

**b-m3. Pack 7 §7.2's other metric rows have no gate: no citation-grounding
check, no schema-valid %, no Recall@k.** 0 hits for citation-grounding /
schema-valid / Recall@k in `test/` and `lib/`. Applicability is partial:
there is no RAG retrieval surface with ranked results or cited IDs in this app
(the coach is keyword/TFLite classification, not retrieval), so Recall@5/MRR
and citation-subset checks have nothing to attach to today. The transferable
rows are tool-call accuracy (B-M4) and recorded-fixture schema checks (B-M5)
— both filed as majors above. Recorded here so the §7.2 table is fully
accounted for, not as a standalone defect. → No separate plan; covered by Q3/Q4.

**b-m4. Golden rows carry no IDs or provenance.** `test/intent_goldens.jsonl`
rows are bare `{"text", "expected"}`. No row IDs (so a failure message `"…":
expected X, got Y` is the only identifier), no source note (real query vs
invented), no version/date. Pack 7's shape is "50–200 real queries + IDs".
Minor on its own; it compounds B-M1 (a 20-row set with no provenance cannot be
audited for representativeness). → Fold into Plan Q1.

#### Track C minors

**C-m1. The 20-way reward-ledger concurrency test is not barrier-forced.**
`test/progression/reward_ledger_test.dart:92-120` — "Concurrent submissions of
identical event resolve idempotently without race inflation": 20
`coordinator.processAction(action)` futures created in `List.generate` and
awaited via `Future.wait` (`:104`), asserting exactly 1 `granted` / 19
`alreadyApplied`. It passes deterministically, but not because the race is
forced: `recordAndAllocate` runs inside a Drift `transaction()`
(`lib/features/progression/data/reward_ledger_repository.dart:35`, header
comment `:24` "atomic Drift transaction"), and Drift serialises transactions
on the single connection. The 20 futures interleave at whatever `await` comes
first — there is no simultaneous-release gate (no shared `Completer`/barrier
parked before the critical section), so the test cannot distinguish
"serialised by the transaction" from "never actually overlapped". Strengthen
with a `Completer` gate held open until all 20 contenders are created, then
release — the Pack 6 §6.1 shape. Credit where due: this is still the suite's
best concurrency test, and the transaction is the right production mechanism.
The gap is test *strength*, not a suspected live bug. → Fold into Plan Q7.

**C-m2. "Concurrent defeat strikes" test is sequential, not concurrent.**
`test/progression/reward_ledger_test.dart:234-268` — "Raid victory grant
awards victory XP at most once across concurrent defeat strikes": `strike1`
is fully `await`ed (`:254-259`) before `strike2` starts (`:256-260`). The name
promises concurrency; the body is two sequential calls plus a receipt-count
assertion. Either rename it or make `strike2` genuinely concurrent (fire
both, `Future.wait`, assert one victory receipt). The underlying idempotency
is real — the test just doesn't prove the concurrent half. → Fold into Plan Q7.

**C-m3. Zero fake clock: 114 `DateTime.now()` occurrences across 33 test
files, no deterministic time control.** Counts: `DateTime.now` — **114
occurrences in 33 files** under `test/`; `fakeAsync` — **0 hits**; `FakeClock`
/ injected `Clock` — **0 hits** in `test/` and `lib/` (the only `Clock(` hits
in `lib/` are `_formatClock`, a UI formatter,
`lib/screens/craving_urge_screen.dart:140,301`). The two "fake async clock"
mentions in tests (`test/dashboard_navigation_test.dart:265`,
`test/rea_phase2_daily_scenarios_test.dart:43`) are comments about
`flutter_test`'s fake-async zone, not an injected clock. Most occurrences are
benign fixture timestamps (`createdAt: DateTime.now().millisecondsSinceEpoch`,
e.g. `test/audit_regressions_test.dart:378-379`). The wall-clock-coupled
assertions worth naming: `test/category_platform_e2e_journey_test.dart:95` —
`minuteBucket = DateTime.now().millisecondsSinceEpoch ~/ 60000` (bucket
boundary can flip mid-test); `:250,281` — `serverTimestampUtcMs` from real
now; `test/dashboard_providers_test.dart:163` — expected date string derived
from `DateTime.now()`. Flake risk today is low (no test has been observed
failing on a clock boundary from this VM — and no suite run was possible
here), but Pack 6 §6.2 / Pack 9's clock rule is unmet: no test can freeze
time, so any future time-dependent assertion inherits wall-clock flakiness by
default. → Fold into Plan Q14.

**C-m4. `pumpUntil` uses a real wall clock for its timeout.**
`test/daily_reflection_screen_test.dart:46-56` — `pumpUntil` loops
`tester.pump(100ms)` until `DateTime.now()` passes a 4 s deadline. Shape is a
legitimate timeout-bounded poll (Pack 6 §6.3: poll with a hard timeout, never
blind-sleep), but the deadline is wall-clock while `flutter_test` runs on fake
async time — on a loaded CI runner the 4 s of real time buys fewer (or more)
pumps than the author assumed. Minor; the honest version is a pump-count
bound, not a wall-clock bound. → Fold into Plan Q14.

**C-m5. Fellowship handshake has no concurrent-handshake test.**
`test/fellowship_handshake_test.dart` and `test/fellowship_attestation_test.dart`
cover the protocol (three-leg Ed25519 exchange, both-nonces signature, 5-min
expiry, peer-key-keyed 24 h cooldown) largely via source-string assertions
(`fellowship_handshake_test.dart:152,281,381` assert on
`unawaited(_scannerController?.start())` placement) plus two-identity
protocol tests. Zero `Future.wait`, zero two-contender test: no test fires two
simultaneous completions for the same peer key, or a double-tap on complete,
to prove the second is refused/idempotent. Contender pair: two phones
completing against the same peer key at once; same phone double-tapping
complete. → Fold into Plan Q7.

**C-m6. Outbox replay tests are all sequential.**
`test/sync_outbox_coordinator_test.dart:79-215` — consent-off zero writes,
write-error handling, flush-once, owner-key scoping, partial-flush behaviour:
all single-pass, sequential. `test/rp04_sync_outbox_test.dart` and
`test/circle/circle_sync_coordinator_test.dart` likewise contain no
`Future.wait` / concurrent-replay test (grep: zero hits). No test overlaps
`enqueue` with `flush`, or runs two `flush` passes concurrently, to prove a
row is emitted exactly once under overlap. → Fold into Plan Q7.

#### Track D minors

**D-m1. `GgufInferenceService` static `_busy` is never reset by `unload()`; no
test-only reset exists.** `lib/services/gguf_inference_service.dart:22-24`:
`static bool _isLoaded`, `static bool _busy`, `static String?
_loadedModelId`. `unload()` (`:118-124`) disposes `_llama` and clears
`_isLoaded` / `_loadedModelId` but **does not clear `_busy`**. `generate()`
(`:67-72`) sets `_busy = true` and clears it in a `finally`, so the stuck path
needs an unload-while-generating interleaving — latent, not observed. The
fail-safe group (`test/gguf_services_test.dart:397-421`) calls `unload()` first
in each test and only exercises the unloaded path (`generate` → null,
`loadModel('definitely_missing')` → false), so no current test can trip it,
and no current test asserts `_busy` at all. A `debugReset()`-style test hook
(the pattern `CompanionGuideService` already uses — see verified-good) would
close it. → Fold into Plan Q22.

**D-m2. `GgufModelService.lastDownloadError` is static, cleared only at
download start, never reset by tests.** `lib/services/gguf_model_service.dart:321`
declares `static String? lastDownloadError`; `:523` clears it at the top of
`downloadModel()`; `:630` sets it on failure. No test resets it. The cancel
test asserts it (`test/gguf_download_cancel_test.dart:308`,
`expect(GgufModelService.lastDownloadError, contains('cancelled'))`) after its
own download, which clears-then-sets it, so the assertion is safe *within
that test* — but any test that reads the value without starting a download
(e.g. a widget test rendering the chatbot/settings error line that reads it —
`lib/screens/chatbot_screen.dart:128`,
`lib/screens/settings_screen.dart:223`) would see whatever the previous test
in the file left. Order-dependent by construction; currently unobserved
because the readers are only exercised after a download in the same file. →
Fold into Plan Q22.

**D-m3. `ResourceLinkHealth._busy` guard path and `verifyAll` have zero test
coverage.** `lib/services/resource_link_health.dart:44`: `static bool _busy`;
`verifyAll()` (`:163-189`) returns `(0, 0)` when busy and resets `_busy` in a
`finally` (good). But `verifyAll` is called only from
`lib/screens/settings_screen.dart:350` — **zero hits in `test/`** — so the
busy early-return is untested, and the per-URL `Future.delayed(const
Duration(milliseconds: 150))` (`:180`) inside the loop means the first future
test of it with a real URL list will be slow by construction (150 ms × URL
count). The test file (`test/resource_link_health_http_test.dart`) has no
`setUp`/`tearDown` and only exercises `checkUrl` via `MockClient`-style
fakes. → Fold into Plan Q22.

**D-m4. Wall-clock dependence has no seam: 223 `DateTime.now()` in `lib/`, no
Clock injection.** Pack 9 §9.1 row 2 (wall clock / TZ): inject a fixed Clock.
`lib/` calls `DateTime.now()` 223 times; `test/` 114 times; there is no
`clock` / `fake_async` dependency in `pubspec.yaml` and no `Clock` abstraction
in `lib/`. Concrete production sites: `lib/core/dashboard_providers.dart:292`
(`_today()` — pledge "today" comparison, `:274-297`),
`lib/core/meeting_radius_logic.dart:42,66,79` (meeting freshness timestamps).
Tests currently contain the risk by pinning fixed dates where it matters
(`test/meeting_radius_test.dart:32`, `_wedNoon = DateTime(2026, 9, 9, 12, 0)`;
`test/daily_seed_test.dart` uses fixed `DateTime(2026, 11, 28)` values) — so
this is a latent seam gap, not an observed midnight failure. A test that must
assert midnight/month-end behaviour cannot do so deterministically today.
(Same count as QA-A5; filed once as a MAJOR there, recorded here as the Pack 9
framing — not a second finding.) → Fold into Plan Q14.

**D-m5. Test-data shape: no giant shared fixtures, but seeders are duplicated
across two 1,000+ line files.** Pack 9 §9.2 ("test-data builders over giant
fixtures") — the anti-pattern is **absent**: the only shared data file in
`test/` is `test/intent_goldens.jsonl` (20 lines); there is no shared
`test/helpers/` dir and no `test/flutter_test_config.dart`. Builders exist,
but only as per-file private helpers (`_makeBattle` in
`test/rea_phase4_codex_and_surge_test.dart:26`; `_seedPopulatedV12` in
`test/schema_migration_test.dart:45`). The cost is duplication, not fixture
size: the rollback seeders that must drop every new schema object live in both
`test/schema_migration_test.dart` (1,853 lines) and
`test/play_store_upgrade_preservation_test.dart` (1,216 lines). The repo's own
AGENTS.md already states the rule ("Every rollback seeder … must drop the new
objects too or the 'old' schema silently contains the new tables and the test
passes for the wrong reason") — two copies of that seeder is two places for
the rule to be violated. Minor; a shared seeder helper would be the
builder-pattern fix. → Plan Q22 (shared helper) or a standalone docs/test
hygiene PR; listed under Q22.

## (c) Implementation-PR plans (DRAFTS — build decision is Glenn's)

Order is by value/risk, not by number. Every plan: read-only audit output only;
no PRs opened. Verification column means `flutter test` + `flutter analyze`
on this VM's terms (no SDK here — CI is the gate) plus the stated device check
where marked. Glenn's merge rule stands: merge only on PR-head green, squash,
verify merge before deleting the branch.

| # | Plan (finding) | Files / change | Verification |
|---|---|---|---|
| Q1 | **Intent golden set: 50+ rows, per-intent floors, 85% gate** (B-M1, B-M2, b-m1, b-m4) | `test/intent_goldens.jsonl`: grow 20 → 50+ rows from real queries with IDs + provenance + version; crisis ≥5 rows; true negatives 15–20% (empty string, gibberish, non-English, adversarial near-miss "kill my boredom"); remove or narrow the skill escape hatch (`intent_goldens_test.dart:58-62`) so an `unknown` row asserts classifier behaviour, not skill presence; add per-intent floors; raise the aggregate gate 0.75 → 0.85; add a CONTRIBUTING/blueprint line that golden JSONL diffs are reviewed like code. | `flutter test test/intent_goldens_test.dart`; gate red on a deliberately drifted row (prove it catches drift). |
| Q2 | **TFLite model-accuracy goldens** (B-M3) | `test/intent_goldens_test.dart`: run the golden rows through `classifyWithModel()` when the committed model loads (skip-with-reason only when the asset is absent, per the header's own rule); assert argmax + `minConfidence` behaviour on the goldens; add a first `chatbot_screen` test covering the model → intent → action path. Correct the header comment if the shape changes. | `flutter test`; CI green (model asset committed, so the test runs in CI). |
| Q3 | **Free-text → action fixture table** (B-M4) | New `test/coach_action_fixtures_test.dart` (or extend the goldens file): input → expected `CoachActionType` table covering crisis → `openSos`, appHelpPet/appHelpDresser → `openDresser`, appHelpSos → `openSettings`, checkIn → `suggestCheckIn`, walk → `suggestWalk`; pin the precedence rule (skill shadows intent; crisis shadows skill) with one row per precedence pair. | `flutter test`; the table fails if `reply()` routing changes. |
| Q4 | **Replay fixtures for streamed parsers** (B-M5) | New `test/fixtures/`: recorded NDJSON chunks for `OllamaService.chatStream` (split multi-byte UTF-8 across chunks, mid-stream disconnect, keep-alive blank line, non-JSON line); recorded GGUF token-stream output; malformed TFLite vocab fixture. Replay via the existing fake-client pattern (`MockClient` / `HttpOverrides`), asserting parser outputs — no live model in the loop. | `flutter test`; a malformed-line fixture must not crash the parser (bare `catch (_){}` replaced by a logged skip or an asserted drop). |
| Q5 | **Meeting-feed seam + TSML golden fixture** (B-M6, C-M2) | `lib/services/meeting_finder_service.dart`: add an injectable `http.Client` seam (mirror `MapTileCache.clientForTesting`); `test/fixtures/tsml_sample.json`: checked-in real-shape TSML feed (AA sheet + BMLT styles, `coordinates` as `"lat,lng"` string, a renamed-key variant); `MockClient` test driving `refresh()` end-to-end (status → parse → cache-stamp) with consent granted. Never point a test at the live servers. | `flutter test`; feed-shape drift test (renamed key) fails until the parser is updated. |
| Q6 | **Playwright web-shell visual diffs** (B-M7, b-m2) | New Playwright setup (`playwright.config.*`, `@playwright/test`): first test at 390×844 with the deterministic triple (`page.clock.setFixedTime`, `animations: "disabled"`, `maxDiffPixelRatio: 0.01`) — branded shell renders (theme-color/background `#0B5CFF`, portrait lock, app mounts past loading) + manifest sanity (`name`, `theme_color`, `orientation`, icons exist). Document the Linux-only font trap in CONTRIBUTING (goldens generated + verified in the same Linux container/CI). **Precondition:** `flutter build web` viability (X-M9's open question — SQLCipher + committed `jniLibs` `.so` may block web); verify on an SDK machine first. | Playwright run green on Linux CI; screenshot diff reviewed as code. |
| Q7 | **Barrier-forced race tests** (C-M1, C-m1, C-m2, C-m5, C-m6) | Reuse the `Completer`-gate shape from `test/privacy_capability_test.dart:484-512` (the suite's one genuine barrier test): GGUF two-`downloadModel` contenders (same model; different models over the 3 GB budget); strengthen the 20-way reward-ledger test with a release gate; rename or truly parallelise the "concurrent defeat strikes" test; two simultaneous fellowship completions for the same peer key + double-tap; overlapping outbox `enqueue` + `flush` (exactly-once rows). **Sequencing:** the GGUF test as written fails until X-M2's guard (Dart audit P2) lands — write it failing-first, or land it with P2. | `flutter test`; each test fails if its guard is removed (mutation-prove the test). |
| Q8 | **WAL / concurrent-write soak** (C-M3) | New soak tests on one in-memory DB: two `Future.wait` writers (or a `Completer`-gated pair) hammering overlapping tables — concurrent `addFeedPost` same-id (replay the `:964-967` race), concurrent outbox `flush` + `enqueue` — asserting no exception, no `SQLITE_BUSY`, exactly-once rows. | `flutter test`; soak green under `--concurrency=1` and default parallel. |
| Q9 | **Bounded-growth soaks** (C-M4) | Warmup → 10× → assert-flat tests: meeting refresh 10× against a `MockClient` (needs Q5's seam) asserting cache-blob/row count flat; tile-cache prefetch past the 150 MB budget asserting bytes ≤ budget + oldest-first eviction fires (`map_tile_cache.dart:142,157`); journal decrypt 10× + encrypt-decrypt round-trip 10× asserting no retained-state growth; `DailyReflectionScreen` save/load cycles asserting one row per day. | `flutter test`; each soak fails if its bound is removed. |
| Q10 | **Startup-budget assertion** (C-M5) — **sequenced after X-M19** | Define a cold-start budget (TTID < N ms on Moto G) from a MEASURED baseline on device — no invented number — then assert it in `integration_test/` once X-M19's harness (Dart audit P19) exists. Until then, record the budget as a doc line, not a test. | Device `--profile` measurement first; `integration_test` run green after. |
| Q11 | **Sponsor checksum verification** (QA-A1) | `lib/services/sponsor_link_service.dart`: recompute `_checksum(body)` inside `isValidPairingCodeFormat` and compare to the presented checksum; add a wrong-checksum test (generated code with last two chars swapped to other alphabet chars → rejected). | `flutter test`; delete-`_checksum` mutant now fails the suite. |
| Q12 | **GGUF SHA rejection test** (QA-A2) | `test/gguf_download_cancel_test.dart` (or a new download test reusing its fake `HttpClient`): complete a download through `downloadModel` with a matching digest (accepted + renamed) and with a mismatched digest (tmp deleted, exception thrown). | `flutter test`; flip `!=` → `==` at `:607-614` now fails the suite. |
| Q13 | **Fellowship cooldown boundary** (QA-A3) | DAO test seeding a row at **exactly** the 24 h cutoff (plus 24 h ± 1 ms); widget-level `_completeHandshake` test with an injected clock (ties to Q14) asserting the toast + refusal at the boundary. | `flutter test`; `hours: 24` → `25` mutant now fails. |
| Q14 | **Clock injection** (QA-A5, QA-A12, C-m3, C-m4, D-m4) — **phased, effort M** | Introduce a `Clock` seam (constructor-injected `DateTime Function()` or a `clock` package equivalent — Glenn's call on a new dependency vs a 10-line local abstraction); migrate time-critical sites first (sobriety counter elapsed/milestone math, quest `dateKey` completion paths, fellowship `_completeHandshake`, dashboard `_today()`); freeze time in tests (sobriety midnight/leap-day/`inDays` boundaries, quest explicit-date tests); replace the `pumpUntil` wall-clock deadline with a pump-count bound. | `flutter test`; a test that sets the clock to 23:59:59 and advances past midnight passes deterministically. |
| Q15 | **Workbook filename guard + tests** (QA-A6) | `lib/screens/custom_workbook_screen.dart`: add a filename sanitizer (reject `../`, control chars, non-`.pdf` extension in code — not only in the picker dialog); tests for traversal input, duplicate-name overwrite behaviour, and extension bypass. | `flutter test`; traversal input is rejected, not copied. |
| Q16 | **Property-style testing, seeded first** (QA-A4, QA-A7–QA-A11) — **PBT library adoption is Glenn's call** | Phase 1 (no new dependency): hand-rolled seeded round-trip/boundary tables — quest JSON `fromJson(toJson(x)) == x` + malformed-JSON never-crash; journal AES-GCM round-trip over a table (empty, 1 char, Unicode/emoji, multi-KB) + idempotency; TSML never-crash on arbitrary feed JSON (empty, Unicode, wrong-typed fields, duplicate IDs); lat/lon exact-boundary matrix (±90/±180, just-outside, ±Infinity, 0,0 sentinel); `clampDailySparks` 6-row direct table. Phase 2 (decision): adopt a Dart PBT library or keep seeded tables — Glenn's call on the dependency. | `flutter test`; each table fails if its invariant is broken (prove one by mutation). |
| Q17 | **Split the PIN/crypto suite** (D-F2) | Split `test/journal_crypto_test.dart` so no single test pays the full 150k-iteration PBKDF2 cost repeatedly (per-operation files or a shared expensive-setup-once shape); or put the iteration count behind a test seam. Do NOT paste `timeout: Duration(minutes: 5)` on the file — that moves the cliff. The 150k count itself is a security decision and is not changed here. | `flutter test`; slowest single test well under 30 s under host load; full file green in the full-suite run. |
| Q18 | **Quarantine policy + flake tracking** (D-F1) | `CONTRIBUTING.md` / `AGENTS.md` entry: a flaky test gets a tracked issue + owner + SLA (24 h per Pack 9 §9.2) or a fix; skips name the issue. Open issues for the two known flake classes (PIN-timeout, GGUF disk-budget) and attach the existing SQLCipher-conditional skips (`play_store_upgrade_preservation_test.dart:755,940`) to a tracking issue. | The policy exists in docs; the two skips each name an issue. |
| Q19 | **ADB smoke script** (D-F3) | New `tools/adb_smoke.sh` (draft shape in D-F3): package `com.recoveryforall`, `.MainActivity`, `$SERIAL` from the environment (never hardcoded), `logcat -c`, release install, `am start -W` (status NOT the pass signal — splash alone runs ~12 s), poll `mResumedActivity` with a bounded timeout, FATAL + Flutter-error logcat sweep, restore `font_scale`/animations in the same run. **Device run of the script itself is Glenn-side.** | Script runs clean against the Moto G (Glenn-side); `Status: timeout` from `am start` does not fail the script. |
| Q20 | **Rotation coverage** (D-F4, process gap) — **no handbook pattern; design in the PR** | Orientation-change widget tests: worksheet editor re-pumped under a new orientation/size (the M15 fix's unproven half), dashboard + Pet Home + Meeting Map sheet at landscape widths, FAB clearance + fixed 150dp `SkyCrown` at wide sizes. Shape: `MediaQuery` size/orientation change + re-pump, asserting no text loss and no overflow. | `flutter test` at portrait + landscape sizes; device rotation check on the Moto G (Glenn-side) confirms the host test. |
| Q21 | **Device-result recording format** (D-F5, process gap) — **Glenn's call on where it lives** | A recording place for spec-§3 results: PR-template checkbox OR a `device-results` log (one line per item: item, device/serial, build, result, date). Backfill the already-recorded passes from `SESSION_HANDOFF.md` prose (`RFA_DEVICE_VERIFY_1129`, signer DN, font-scale restores). | A later reader can answer "verified on which device, which build" for any §3 item without re-reading handoff prose. |
| Q22 | **Static-state resets + shared seeder helper** (D-m1, D-m2, D-m3, D-m5) | Copy the `CompanionGuideService.debugReset()` pattern: `_busy` reset in `GgufInferenceService.unload()` + a test reset hook; `lastDownloadError` reset hook for tests; first `verifyAll` test (busy early-return + `checkUrl` coverage); extract the duplicated rollback seeders from `schema_migration_test.dart` (1,853 lines) and `play_store_upgrade_preservation_test.dart` (1,216 lines) into a shared helper so the AGENTS.md seeder rule has one place to be violated. | `flutter test`; a test asserting `_busy` is false after `unload()`; seeder change in one file covers both suites. |
| Q23 | **Coverage ratchet (strategy, not a new gate)** (Pack 9 §9.3; references X-M18) | Measure current line + branch coverage first; set the floor at the measured number; raise it per PR toward 75–85% *meaningful branch* coverage on domain rules (not 100% on boilerplate). Do NOT impose `--cov-fail-under=80` on day one — no repo meets it today. Branch metric matters because of QA-M2's lesson: a mock call-count test can show 100% line coverage with 0% branch coverage of real SQL. Workflow half (adding `--coverage` to CI) is a draft for Glenn to apply (token-blocked) — refer to the Git/CI-CD audit for the YAML. | Measured baseline recorded; floor ratchets upward per PR; no day-one red suite. |

## (d) What cannot be verified from code (needs device / emulator / CI)

- **Suite green-ness / flakiness** — no Flutter/Dart SDK on this VM; nothing was
  run. All pass/fail, timing, and flakiness claims are unverified; counts are
  static greps, not test outcomes. In particular: whether the 20-way reward
  test (C-m1) truly interleaves at the critical section, whether the 28 s PIN
  timing (D-F2) reproduces on this head, and any flake rate — only the
  incidents recorded in `SESSION_HANDOFF.md` are evidence.
- **TFLite model accuracy on device** (B-M3) — the committed model
  (`assets/models/coach_intent.tflite`) cannot be run against the goldens here.
  B-M3 is the *absence of a test*, verified in code; the model's actual
  accuracy is unverified, not asserted bad.
- **GGUF on device** (QA-A2, C-M1, C-M5) — whether the SHA branch works in
  production, whether the double-download race is reachable in the field (two
  taps / chatbot + settings racing), and cold-start time on device. No
  measurement exists in-repo and none could be taken from this VM; any budget
  number would be invented, so none is proposed.
- **Playwright outcome** (B-M7, Q6) — no `flutter build web` run from this VM
  and no Playwright harness exists to run; the first-test shape is a proposal,
  not a verified result. Web-build viability itself is X-M9's open question.
- **Live TSML feed shape** (B-M6) — feeds are live URLs; whether current feed
  bodies still match the inline test maps cannot be checked without network
  access to those endpoints, which tests must not depend on anyway. A recorded
  fixture (Q5) is the fix, not a live check.
- **Whether `refresh()` with granted consent would hit live servers in CI**
  (C-M2) — inferred from the static `http.get` plus the absence of any client
  seam or override; not executed.
- **Whether `MapTileCache.evictIfNeeded` actually bounds disk use under real
  prefetch** (C-M4) — code-read only; no test exercises it.
- **Whether `isSqlCipherActive()` returns true on the Linux CI runner**
  (D-F1) — depends on `libsqlcipher` presence there; i.e. which of the two
  D-F1 skips actually fires in CI. The `~1` tallies in `SESSION_HANDOFF.md`
  and in the CI logs are consistent with exactly one skip per run.
- **Whether `fastlane/` contains any device-smoke step** (D-F3) — not read
  line-by-line; the "no ADB script" claim covers `tools/` and repo-root
  scripts plus grep across `*.sh`/`*.ps1`/`*.md`.
- **Moto G 2025 serial for the D-F3 script shape** — the handoff names the
  device (Android 16 / SDK 36) but no serial was found in the sources read;
  the script must take `$SERIAL`.
- **Golden-row provenance** (B-M1/b-m4) — whether the 20 intent rows reflect
  real user queries; no provenance recorded in the file or docs.
- **Whether any CI runs `flutter test` at all** — `.github/workflows/` has no
  Flutter workflow in this worktree; the Git/CI-CD audit owns the workflow
  question.
- **`flutter analyze` / `flutter test` / CI green for any proposed PR** — no
  SDK on this VM; CI is the gate for every plan above.

## Verified sound / not re-filed

- **No tautological / mock-echo tests (the LexiForge QA-M2 shape).** 0
  mocktail/mockito, 0 mock `verify(`, 0 `verifyNever`, every test file has
  `expect(`s. The 10 fake classes are fakes of *external* seams, all asserting
  observable state downstream (`_FakeStore` secure storage,
  `_FakeHttpClient*`/`_FakePathProviderPlatform`, `_FakeAtlasBridge`,
  `_FakeWebViewController`). Stubs sit at real external edges and assert
  parsed state (`MockClient` in street-routing asserts `closeTo(850, 1)`
  distance, maneuver text, provider id — the parsed route, not the canned
  body).
- **Real-store boundary is the norm.** 51 `NativeDatabase.memory` sites / 41
  files run real Drift; 106 `setMockInitialValues` sites are the platform's
  own in-memory prefs fake; secure storage is faked with
  `TestFlutterSecureStoragePlatform` (38 sites). This is the Pack 2 "never mock
  SQL" shape, already adopted.
- **Mutation-resistant guards (flips that ARE caught):** consent
  `isGranted`/`!state.isGranted` revocation (`privacy_capability_test.dart:26,74,111,446`
  — 30 tests); Spark 60/150 caps (integration tests); journal PIN length
  (`journal_crypto_test.dart:118-125`); sponsor format shape
  (`audit_regressions_test.dart:73-78`); GGUF traversal
  (`gguf_services_test.dart:235-244`); fellowship attestation expiry/replay/
  tamper (`fellowship_attestation_test.dart:385-527`); PDF acquirer boundary
  matrix — empty body, oversized stream, missing EOF, non-PDF media type,
  404/410/403, redirect allowlist/loop/downgrade, private-DNS/loopback refusal
  (`test/resource_viewer/pdf_acquirer_test.dart:93-494`); radius matrix
  (null, NaN, ±∞, 0→1.0, 500→50, -5, 12.5).
- **Deterministic randomness where it matters.** `battle_session_service.dart:90-91`
  takes `customSeed`; `daily_scenario_service.dart:62` seeds from the date;
  `pdf_acquirer.dart:141-159` injects `Random?`; `lantern_grid_rules.dart:27`
  seeds from input. Only one bare `Random()` remains, behind `customSeed ??`.
- **Blind sleeps: zero.** `sleep(` — 0 hits in `test/`, 0 in `lib/`.
  `Future.delayed` in tests — 4 occurrences total (3× `Duration.zero`
  microtask yields, 1× 50 ms poll inside a 10 s timeout-bounded loop).
  `Timer(` in tests — 0. Widget-test pumps are virtual time
  (`tester.pump(...)` — 72 occurrences), not sleeps.
- **No live-network test exists.** Live meeting-server URLs occur only as
  un-fetched strings. `street_routing_test.dart:213` uses `baseUrl:
  'http://127.0.0.1:8002'` only as a `MockClient` label — no socket is ever
  bound (`HttpServer` — 0 hits in `test/`). Tile and GGUF network tests both
  use fakes (`MockClient`, `HttpOverrides`).
- **Isolation is largely sound.** SharedPreferences mocked in 52/52 real-using
  files with per-test `setUp` resets; DB tests open
  `RecoveryDatabase.forTesting(NativeDatabase.memory())` or unique
  `createTemp` dirs deleted in `tearDown`; no fixed DB filename or shared path
  outside a unique temp dir. Singleton reset pattern exists where used
  (`CompanionGuideService.debugReset()`, `SyncOutboxCoordinator` re-attached
  per test). The all-static `BattleSessionService` looks like shared state but
  its tests reset the prefs mock in `setUp` and bind a fresh in-memory DB per
  test — contained, though the static shape is why the reset matters.
- **One genuine barrier-style test exists — credit it.**
  `test/privacy_capability_test.dart:484-512` — "Concurrent consent updates
  are serialized without race conditions": `f1` (grant) parked on
  `completer1`, `f2` (deny) started while `f1` is held, `Future.delayed(Duration.zero)`
  yields, `executionOrder == [1]` asserted, then the gate is released and
  `Future.wait([f1, f2])` (`:510`) asserts `[1, 2]`. This is a
  `Completer`-gated two-contender serialization test — the Dart equivalent of
  the Pack 6 §6.1 barrier shape. The gap is that this pattern exists in
  exactly **one** service; GGUF, outbox, and handshake have no equivalent.
- **Pragma values are pinned.** `test/database_pragmas_test.dart:32` asserts
  WAL / `synchronous NORMAL` / `busy_timeout 5000` / `cache_size -64000` on
  open. What is missing is the soak that exercises them (C-M3), not the
  assertion.
- **No blind-regeneration path.** `--update-goldens` / `--update-snapshots` /
  `--update` → 0 hits repo-wide: nothing can silently regenerate goldens.
- **Outbox "retry" is absent by design, not a surviving mutant:**
  `lib/features/sync/application/sync_outbox_coordinator.dart` (182 lines) has
  no retry loop, no `maxAttempts`, no backoff — `flushNow` (`:88-122`) catches
  and leaves rows unsynced, and the next flush is triggered by resume/consent.
  There is no retry constant for a mutation to survive in; whether
  single-attempt-plus-retrigger is sufficient is a design question, not a Pack
  4 §4.2 finding. Recorded here only to prevent a duplicate filing.
- **M1–M22, UI/UX items, N1–N7, X-M15–X-M19, CF-3, and the Dec 4 follow-ups**
  were not re-filed. PR #102, D1–D4 wiring, #54 (SQLCipher) / #56 (manifest
  permissions) untouched — device-gated. #4 never merges. #85 handbooks docs.
- **Referred to the Git/CI-CD audit (workflow-owned, not findings here):**
  full-suite runs recorded in `SESSION_HANDOFF.md:9` were executed with
  `flutter test --concurrency=1` (sequential) after parallel runs flaked under
  host load — whether the workflow pins a concurrency, and whether that is the
  right fix vs. the test-side isolation work above, is a workflow-YAML
  question; Pack 3 §3.4's starter `concurrency: cancel-in-progress: true` is
  the mechanism behind the main-CI cancel cascade, and any change to it is
  workflow content.

## Phoenix spot-verification (coordinator's own checks at `c867cac`)

Every headline finding above was re-verified by the coordinator with
independent greps/reads before synthesis; track reports were not taken on
trust. Confirmed: `isValidPairingCodeFormat` checks shape only
(`sponsor_link_service.dart:251-261`, checksum generated at `:239-240` and
never recomputed); SHA-256 rejection branch at `gguf_model_service.dart:607-614`
with the only `downloadModel` caller the cancel test; 24 h cutoff at
`fellowship_sync_screen.dart:450`; 11 `DateTime.now()` in
`sobriety_counter_screen.dart` and no sobriety test file; workbook
`basename`+copy with no guard at `custom_workbook_screen.dart:88-89`; intent
goldens 20 rows with the ≥0.75 aggregate gate at
`intent_goldens_test.dart:68-70` and the skill escape hatch at `:58-62`;
header claim at `:8-10` with zero `classifyWithModel` hits in the file and no
`chatbot_screen` test file; the single free-text→action assertion at
`progression_and_clinical_features_test.dart:234-238`; GGUF `.tmp` path at
`gguf_model_service.dart:543` with the pair-hazard comment at
`gguf_services_test.dart:310-317`; static `http.get` at
`meeting_finder_service.dart:530`; tile-cache 150 MB budget + `evictIfNeeded`
at `map_tile_cache.dart:142,157`; the two SQLCipher-conditional skips at
`play_store_upgrade_preservation_test.dart:755,940` with zero `quarantine`
hits in `CONTRIBUTING.md`/`AGENTS.md`; PBKDF2 150,000 iterations at
`journal_crypto_service.dart:51` with zero `timeout:` declarations in `test/`
(one comment only); `applicationId = "com.recoveryforall"` at
`android/app/build.gradle.kts:59` with no adb script in `tools/` (16 files);
zero `Orientation`/`didChangeMetrics` hits in `test/`.

Count corrections / reconciliations: `pumpAndSettle` is **63** at `c867cac`
(the Dart audit counted 55 at `34193cc`) — the count moved with the D1–D4
wiring merges, which added widget tests; not a counting error on either side.
Suite scale at this head: 109 `*_test.dart` files (114 files under `test/`),
818 `test(` / 209 `testWidgets(` / 3,282 `expect(`. Two tracks recorded failed
execs in their run records (Track B exit 2, Track D exit 1) — both consistent
with no-match greps during their searches; both deliverables exist and every
headline above was independently re-verified by the coordinator, so neither
affects the findings.

## Fit notes (per the brief)

- Pack 3 (live gate) landed as the ADB-smoke-script gap (D-F3) and the
  quarantine finding (D-F1); the gate itself was not re-litigated, and the
  cancel cascade is cancellation, not flakiness (Pack 9 §9.1) — not filed.
- Pack 5 (Playwright web shell — the only web app in the set) landed as B-M7;
  the Flutter-golden absence itself stayed with X-M17, not re-filed here.
- Pack 9 landed as D-F1/D-F2 (flake triage), the coverage-ratchet strategy
  (Q23), and the quarantine policy (Q18). The tag-vs-SHA contradiction was
  resolved in favor of Pack 9 per the brief — not re-litigated; CF-3 stays
  Glenn's decision.
- Pack 4 landed as QA-A1–QA-A6 + QA-A7–QA-A12 (property/mutation/boundary).
  Pack 6 landed as C-M1/C-m1/C-m2/C-m5/C-m6 (barrier races) and C-M3 (WAL
  soak). Pack 7 landed as B-M1–B-M5 (golden sets, tool-call accuracy, replay
  fixtures); its Recall@5/MRR and citation-grounding rows have no RAG surface
  to attach to here (b-m3) — recorded, not forced. Pack 8 landed as C-M4/C-M5
  (soaks, startup budget); k6 is correctly N/A — the app has no HTTP API of
  its own, and load-testing third-party meeting servers would be abusive.
- Pack 1 landed as QA-A5/QA-A12/C-m3/D-m4 (clock injection) and the
  Fakes-over-mocks verification (clean — no QA-M2 here). Pack 2 landed as the
  hermetic/real-store verification (clean — real Drift everywhere) and C-M2's
  seam gap. Pack 10's decoder is a strict superset (20 rows, all 13 original
  rows preserved + 7 new) — no regression; Templates 1–2 and the retained Top
  8 / A–C were used as the triage sheet for this audit.
- Book corrections applied: Pack 9 §2's SHA-pinned template is the one to copy
  (both pins verified real: checkout v4.2.2, upload-artifact v4.6.2, 19 Mar
  2025); Pack 3 §4's starter stays tag-pinned and is not copied for pinning.
  The decoder is a strict superset — no regression filed. QA-M14 (rotation)
  and QA-M15 (device-result recording) have no source in any pack — filed as
  process gaps D-F4/D-F5, with no handbook backing invented. Every identifier
  cited above was verified against this repo; no Tagger-shaped book identifiers
  appear in this report.
