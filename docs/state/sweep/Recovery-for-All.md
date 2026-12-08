# Recovery-for-All — Full-repo sweep audit

**Repo:** GhostMan612/Recovery-for-All (Flutter recovery companion, Android-first, offline-first)
**Main SHA audited:** `bcd4319` (`test(hygiene): P16 bounded pumps + P17 goldens + P18 PR B SOS-cluster widget tests (#130)`, merged)
**Date:** 7 Dec 2026
**Method:** Read-only. Main verified via `gh api` (compare + trees `?recursive=1` + check-runs). Local clone `~/workspace/recovery-prs/repo` was at `fe86289`, one commit behind main; the delta is the single test-only commit above, so every `lib/`/`tools/`/`android/` citation below holds at `bcd4319`. No code changes, commits, pushes, PRs, merges, builds, fetch/pull/checkout. No exec tripped the execution-risk flag. CI on the audited head is green: "Flutter analyze, tests, invariant and overlay gates" success + "Clean-clone Android Atlas SDK resolution, JVM tests, and debug APK" success (both jobs live in the legacy-named `.github/workflows/cmake-multi-platform.yml`, workflow name "Flutter Quality Gates").

**Verdict: NOT RECONCILED — 0 BLOCKER, 5 MAJOR, 11 MINOR (16 findings).**

## Domains enumerated → handbook lens

| Domain | Lens (research notes first, then placed book on main) |
|---|---|
| Flutter/Dart UI, theme, a11y, goldens | `dart-flutter-master-handbook-notes.md` — book NOT on main (draft PR #98) |
| Play Billing / RTDN / Integrity / PAD / release | `flutter-play-billing-rtdn-integrity-pad-master-handbook-notes.md` + `play-billing-release-master-handbook-notes.md` — books NOT on main (draft PRs #104/#105) |
| On-device AI: GGUF/llama.cpp, TFLite, Ollama | `local-ai-master-handbook-notes.md` → `docs/handbooks/local_ai_complete_masterbook_3_ib7k.pdf` |
| SQL/Drift/SQLCipher, migrations | `sql-sqlite-master-handbook-notes.md` → `docs/handbooks/sql_sqlite_complete_masterbook_2_1837.pdf` |
| Backup/restore, encrypted portability | `offline-backup-restore-portability-master-handbook-notes.md` → placed book |
| Testing/QA, goldens, flakes, D15 | `qa-master-handbook-notes.md` → `docs/handbooks/testing_qa_complete_masterbook_v1_2.pdf` |
| Geo: flutter_map tiles, offline cache | `geo-maplibre-master-handbook-notes.md` → `docs/handbooks/geo_maplibre_complete_masterbook_v1_2_17_ktwb.pdf` |
| Android security: KDF, cleartext, Keystore | `android-sec-master-handbook-notes.md` — NO book placed, no PR |
| OSS licensing / SBOM | `oss-licensing-compliance-sbom-master-handbook-notes.md` — NO book placed, no PR |
| Git/CI-CD, release gates | `git-cicd-master-handbook-notes.md` → `docs/handbooks/git_github_actions_complete_masterbook_5_xshs.pdf` |
| Native Android (Kotlin channel, JNI, Gradle) | `kotlin-android-master-handbook-notes.md`, `android-gradle-kts-ndk-16kb-master-handbook-notes.md` — NO book placed, no PR |

## Findings table

| ID | Sev | Finding |
|---|---|---|
| RF-1 | MAJOR | GGUF inference runs 8 threads on a 2-perf-core phone — `n_threads` never set |
| RF-2 | MAJOR | Journal PIN KDF at 150,000 iterations vs the 600,000 OWASP floor |
| RF-3 | MAJOR | Backup without restore — `exportDatabaseBackup` exists, no restore path (x-m16) |
| RF-4 | MAJOR | In-app license page says "Proprietary" + version `1.0.0+1`; repo is MIT, pubspec is `1.0.3+13` |
| RF-5 | MAJOR | Dart/Flutter + Play Billing masterbooks not on main — still open drafts #98/#104/#105 |
| RF-6 | MINOR | No Android/Kotlin-native handbook at all — no placed book, no PR |
| RF-7 | MINOR | P-PB-7 deterministic versionCode rule adopted in docs only, not wired into the build |
| RF-8 | MINOR | Model catalog drift: SmolLM2 instead of canonical LFM3-1.7B; Gemma license note missing; Ollama default `qwen2.5` stale |
| RF-9 | MINOR | GGUF downloads have no Range-resume — an interrupted 2.7 GB download restarts from zero |
| RF-10 | MINOR | Map attribution is static OSM-only while the layer switcher offers Esri + OpenTopoMap |
| RF-11 | MINOR | No `network_security_config.xml` — platform stack permits cleartext by default |
| RF-12 | MINOR | `lockScreenPublic` SOS setting is dead config — read, never consumed |
| RF-13 | MINOR | Ollama test fixture bakes the non-canonical port 11434 |
| RF-14 | MINOR | QA D15 run JSONs absent — no `docs/qa/runs/` locally or in tree |
| RF-15 | MINOR | Stale "schema v18" references in AGENTS.md, migration-test comment, handbooks README |
| RF-16 | MINOR | No SBOM / license CI gate; no OSS handbook placed; bundled binaries have no ML-BOM entry |

---

## MAJOR findings (5)

### RF-1 — GGUF inference runs 8 threads on a 2-perf-core phone (Local-AI §11.3)
`lib/services/gguf_inference_service.dart:206-217` (`_loadFromPath`) builds the llama context with only `nCtx = 2048` and `nBatch = 256` — it never sets `nThreads`. The dependency default is 8: `llama_cpp_dart-0.2.2/lib/src/context_params.dart:69-70` (`int nThreads = 8; int nThreadsBatch = 8;`). On the Moto G 2025 (Dimensity 6300: 2× A76 performance + 6× A55 little cores) inference therefore spawns 8 threads and spills onto little cores — the exact shape the corrected handbook forbids. `docs/handbooks/README.md:117` records the correction: "'Pin n_threads to your 4 performance cores' is wrong for the Dimensity 6300 — it has 2 performance cores, so n_threads = 2"; `~/workspace/research_notes/local-ai-master-handbook-notes.md:265-267,412` (§11.3) pins the same. The TFLite coach path is fine (`coach_tflite_intent_service.dart:121`, `threads = 1`); only the llama path is unpinned.
**Fix shape:** code, VM-buildable — set `nThreads = 2` (and `nThreadsBatch = 2`) in `_loadFromPath`, plus a host test asserting the constructed `ContextParams`. Device leg: confirm decode rate/thermals on the Moto G (Pack 9 budgets: decode ≥ 8–15 tok/s).

### RF-2 — Journal PIN KDF at 150,000 iterations vs the 600,000 OWASP floor (Android-Sec)
`lib/services/journal_crypto_service.dart:49-53`: `Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 150000, bits: 256)`. The android-sec notes pin the floor three ways (`android-sec-master-handbook-notes.md:170,178,186-188`): "PBKDF2WithHmacSHA256 (600k+ iters + random salt)", "600,000 iterations is the current OWASP guidance for PBKDF2-HMAC-SHA256". The durable correction for this program states the same (Argon2id is not in the Android SDK → PBKDF2WithHmacSHA256 600,000 iterations). The PIN is 6 digits (`pinLength = 6`, `:56`) — ~20 bits of entropy — so the iteration count is the only thing standing between a leaked hash+salt pair and a fast offline brute force. Mitigating: hash+salt live in `flutter_secure_storage` (Keystore-backed), so exploitation needs a secure-storage compromise first; that bounds the blast radius but does not erase the 4× shortfall (the sibling Tagger repo's 250k is already flagged as a hardening item in the offline-backup notes:77,130 — Recovery's 150k is lower still). Note the master key itself is a random 32-byte key (`loadMasterKey`, `:230-260`), not PIN-derived — the PIN only gates access, which is the right shape; only the PIN-hash KDF is under-spec.
**Fix shape:** code, VM-buildable — raise to 600,000 and re-hash on next successful `verifyPin` (old hashes cannot be upgraded without the PIN). Host-testable: assert the iteration constant and the upgrade path.

### RF-3 — Backup without restore: export exists, restore does not (Offline-Backup Pack 5/6, open item x-m16)
`lib/database/recovery_database.dart:1345` has `exportDatabaseBackup` (VACUUM INTO snapshot at `:1351`), but a repo-wide grep finds no restore/import path anywhere in `lib/` — no staged restore, no manifest verification, no reopen+migrate step. `docs/handbooks/README.md` (Offline Backup section) states it outright: "the repo has `exportDatabaseBackup` … but NO restore — open item x-m16". The placed book's Pack 5 prescribes the atomic staged restore (unpack+verify → quiesce → rollback copy → swap → reopen+migrate → commit) and Pack 1 a manifest.json with per-file SHA-256 digests; neither exists. An export whose round-trip has never been exercised is an unproven safety feature in an offline-first app whose users' journals are unrecoverable if lost.
**Fix shape:** code, VM-buildable for the staged-restore core (Pack 5 shape, golden restore fixtures per Pack 9); SAF file-pick leg is device-only.

### RF-4 — In-app license page contradicts the repo license and the pubspec version (OSS)
`lib/screens/settings_screen.dart:2435`: `showLicensePage(..., applicationVersion: '1.0.0+1', applicationLegalese: '© 2024–2026 Recovery for All — Proprietary. Third-party licenses as listed.')`. The repo is MIT: `LICENSE` ("MIT License, Copyright (c) 2026 Toxic Creationz") and `NOTICE` ("This project is distributed under the MIT License…"). The shipped version is `1.0.3+13` (`pubspec.yaml:6`). So the license page a user actually sees claims the app is proprietary at a version that never shipped, while the repo and NOTICE say MIT. The "Proprietary" string is the only occurrence of the word in `lib/` + `NOTICE` + `LICENSE`. Which side is right is Glenn's call (the string likely predates the MIT licensing), but as shipped the two cannot both be true.
**Fix shape:** code, VM-buildable — one-line fix once Glenn confirms MIT is the intent (and derive the version from `package_info_plus` instead of a hardcoded string).

### RF-5 — Dart/Flutter + Play Billing masterbooks not on main (handbook coverage)
The two most load-bearing sets for this repo exist only as open draft PRs: #98 "docs(handbooks): add Dart / Flutter 10-Pack Masterbook" (head `8427591`), #104 "docs(handbooks): add Play Billing & Store Release 10-Pack Masterbook" (head `f9bfb61`), #105 "docs(handbooks): add Flutter Play Billing / RTDN / Integrity / PAD 10-Pack Masterbook (v1.1 Patched)" (head `382d130`). `mergeable_state` was `unknown` from the API at audit time for all three. Meanwhile main's shelf (`docs/handbooks/`, 9 PDFs) covers geo, git, html/css/js, local-ai, offline-backup, react/tailwind, sql/sqlite, testing-qa, ts/node — but not the app's primary stack (Flutter/Dart) nor its monetization/Integrity surface, which is exactly where the Play Billing audit's unreconciled items live (P-FP-1–P-FP-6 spec-only until D1; see in-flight). The Dart/Flutter draft is referenced as already-placed by `docs/handbooks/README.md` ("as with … the Dart/Flutter 10-pack in PR #98"), which reads as placed to anyone who does not check the PR state.
**Fix shape:** Glenn-decision (merge the three drafts; rebase if the README add/add collisions bite, per the standing handbook-merge pattern).

---

## MINOR findings (11)

### RF-6 — No Android/Kotlin-native handbook at all (missing domain book)
The repo has real native surface — `android/app/src/main/kotlin/com/recoveryforall/SharedGgufStoreChannel.kt`, `StepCounterForegroundService`, committed prebuilt `android/app/src/main/jniLibs/arm64-v8a/*.so` (libllama etc., built with NDK 28.2), Gradle KTS with a 16 KB page-size block (`android/app/build.gradle.kts:187`) — but no Kotlin/Android, Android-Sec, Android-Gradle/NDK, Android-GFX, or Android-sensors book is placed on main, and no PR for any of them has ever been opened (full PR list `state=all` checked; nothing matches). The tuned notes exist on Phoenix's side (`kotlin-android-`, `android-sec-`, `android-gradle-kts-ndk-16kb-`, `android-gfx-`, `android-background-sensors-thermal-master-handbook-notes.md`). This is the only domain where the book does not exist even as a draft.
**Fix shape:** spec-only (place the books as draft PRs from the notes); Glenn-decision on ordering.

### RF-7 — P-PB-7 deterministic versionCode rule is docs-only, not wired into the build (Play-Billing Pack 6)
PR #107 merged the rule as docs ("adopt deterministic versionCode rule + CHANGELOG + fastlane changelog source"), and `fastlane/metadata/en-US/changelogs/13.txt` exists — but `android/app/build.gradle.kts:77` still reads `versionCode = flutter.versionCode`, i.e. the hand-bumped `+13` from `pubspec.yaml:6` (`version: 1.0.3+13`). The rule (`versionCode = major*10000 + minor*100 + patch`; next release `max(14, 10003) = 10003`, per `AGENTS.md` "VersionCode rule (P-PB-7)") has no enforcement: no Gradle derivation, no gate pins it, and the play-billing-release notes:170 already record that "Pack 6's derivation rule is unadopted everywhere". Nothing is wrong with the current `13` — the risk is the *next* release shipping `+14` instead of `10003` by habit.
**Fix shape:** code, VM-buildable (derive in Gradle or fail the build when `+N` ≠ rule value) + gate pin; Glenn-decision on the transition value (already decided in AGENTS.md — implement it).

### RF-8 — Model catalog drift vs the Dec 3 deep dive; Gemma license note missing; Ollama default stale (Local-AI §11)
Three small drifts in one file set, all against the notes' §11 corrections:
- (a) `lib/services/gguf_model_service.dart:130-138` offers SmolLM2 1.7B as the 1.7B pick; the canonical Moto G picks are Qwen3.5-0.8B and **LFM3-1.7B** (`local-ai-master-handbook-notes.md:1187,1210`). Qwen3.5-0.8B is present and correctly sourced from `unsloth/Qwen3.5-0.8B-GGUF` — consistent with the durable correction that no publisher Qwen3.5-0.8B GGUF exists (every such GGUF is a community quant).
- (b) The catalog carries license notes for SmolLM2 ("Apache 2.0") and Phi-4 Mini ("MIT") but none for Gemma 3 270M (`:105-128`) — Gemma is distributed under the Gemma Terms of Use, a custom use-restricted license, not an open-source one. Qwen3.5-0.8B likewise has no license note (Qwen is Apache 2.0; the unsloth quant inherits it, but the file does not say so).
- (c) `lib/services/ollama_service.dart:16`: `defaultModelName = 'qwen2.5'` — one generation behind; the notes:9 record the book "never mentions Qwen3.5" and the Dec 3 deep dive supersedes on model choice.
**Fix shape:** (a) Glenn-decision (LFM3 vs SmolLM2 pick); (b)/(c) code, VM-buildable one-liners.

### RF-9 — GGUF downloads have no Range-resume (Local-AI Pack 8)
`lib/services/gguf_model_service.dart:downloadAndVerifyToTemp` does a plain `GET` with no `Range` header, and `_downloadModelGuarded` deletes any stale `.tmp` at start (`if (tmpFile.existsSync()) await tmpFile.delete()`). Pack 8's downloader shape is Range-resume + SHA-256 + `.part` + atomic rename; the SHA-256 half and the atomic rename are built and gated (Q12, PR #118), but `docs/handbooks/README.md` (Local-AI section) confirms "Range resume is the open half". A 2.7 GB Phi-4 Mini download interrupted at 90% restarts from zero — on the metered connections this feature is explicitly opt-in to protect.
**Fix shape:** code, VM-buildable (resume against `Content-Length`/`Accept-Ranges`, keep the SHA-256 gate as the integrity backstop).

### RF-10 — Map attribution is static OSM-only while the layer switcher offers Esri + OpenTopoMap (Geo)
`lib/screens/meeting_map_screen.dart:2261-2265` renders a `const RichAttributionWidget` with exactly one entry: `TextSourceAttribution('© OpenStreetMap contributors')`. The same screen offers a layer switcher (dark/light/satellite/topo, `:42`, `:129`, `:139-141`) backed by `lib/services/map_tile_cache.dart:55-61`: Esri World Dark/Light Gray Canvas, Esri World Imagery, OpenTopoMap — alongside OSM. Esri's terms require Esri attribution; OpenTopoMap requires its own attribution (SRTM/ASTER data). The attribution widget never changes with the active layer, so the satellite and topo layers ship unattributed.
**Fix shape:** code, VM-buildable — attribution list follows the active layer (the OSM entry itself is correct and present).

### RF-11 — No `network_security_config.xml`: platform stack permits cleartext by default (Android-Sec Pack 2)
`android/app/src/main/res/xml/` contains only `backup_rules.xml` and `data_extraction_rules.xml`; the manifest's `<application>` sets no `android:networkSecurityConfig`. The android-sec notes' 4-pack correction #1 (notes:1824+) is that the config "governs the platform stack, not OkHttp clients built without a hardened spec" — necessary, not sufficient. Recovery's Dart `http` clients (Ollama, GGUF downloads) bypass the platform stack anyway, so the config would not touch them; the residual exposure is the platform stack itself (WebView resource viewer, `webview_flutter` + `flutter_pdfview`). Narrowed by merged PR #33 ("bound resource link probes to HTTPS without redirects"), but the default-deny half was never added, so any `http://` URL that reaches the WebView still loads in cleartext.
**Fix shape:** code, VM-buildable (default-deny config; carve an exception only for a user-configured Ollama host if the WebView ever needs it — the Ollama `http` path itself is consent-gated and disclosed in `privacy_capability.dart:157-166`, and must not be broken by the config).

### RF-12 — `lockScreenPublic` SOS setting is dead config
`lib/services/sos_notification_service.dart:24,169-180` defines `prefLockScreenPublic = 'sos_lock_screen_public'`, defaults it to `true` (`prefs.getBool(prefLockScreenPublic) ?? true`), and returns it from `getStoredSettings()`. No other file in `lib/` references the identifier — none of the four callers (`main.dart:96`, `settings_screen.dart:161`, `sos_hub_sheet.dart:80`, `encrypted_worksheet_service.dart:355`) reads `.lockScreenPublic`. The toggle is persisted and surfaced but never applied to any notification's lock-screen visibility, so its default-`true` (safety-plan content public on the lock screen) is currently moot — and silently wrong the moment someone assumes the setting works.
**Fix shape:** code, VM-buildable — either wire it to the notification visibility or delete the setting and its prefs key (invariant 3 pins prefs keys, so a deletion must update the gate).

### RF-13 — Ollama test fixture bakes the non-canonical port 11434
`test/ollama_stream_replay_test.dart:220`: `OllamaService(baseUrl: 'http://127.0.0.1:11434')`. It is only a fake-server URL under `HttpOverrides` — no live connection — but it bakes the wrong port into the suite. The canonical port is 11450 (durable correction; `blueprints/lessons-learned.md:268-271` records the incident where a default "fixed" to 11434 broke Glenn's fleet, which runs `OLLAMA_HOST=0.0.0.0:11450`; local-ai notes:200-204). Production code carries no port literal (base URL comes from `RFA_OLLAMA_BASE_URL`), so this is test-only drift with copy-paste risk.
**Fix shape:** code, VM-buildable — one-line test change to `11450`.

### RF-14 — QA D15 run JSONs absent (QA v1.2, D15)
QA D15 (decided 6 Dec 2026): one JSON per run at `docs/qa/runs/<date>_<sha>.json`, status `pass | fail | flaky | quarantined`. No `docs/qa/` exists locally in the clone or in the remote tree (`docs/` on main holds only `REPO_STATE.md`, `decisions/`, `frame-telemetry-runbook.md`, `handbooks/`). `docs/` is gitignored (`.gitignore:198`), so run JSONs cannot land without a force-add — the same mechanism the handbooks use, but no decision records whether D15 artifacts are force-added or local-only. D15 compliance is therefore unverifiable from the remote; the two most recent QA PRs (#128 goldens, #129 replay) have no recorded run JSON.
**Fix shape:** process (record runs; Glenn-decision: force-add under `docs/qa/` vs local-only).

### RF-15 — Stale "schema v18" references in three places
The schema is v19 (`lib/database/recovery_database.dart:492`, `int get schemaVersion => 19`, landed via the v19 `attemptCount` block at `:621-627`, PR #123). Three places still say v18: `AGENTS.md` ("Drift schema is at v18"), `test/schema_migration_test.dart:30` ("v18 is the version that just shipped"), and `docs/handbooks/README.md` (SQL section: "the repo runs Drift/SQLite v18 everywhere"). This is prose staleness only — the v19 migration itself is correctly covered (seeders drop `attempt_count` for the v15/v16/v17 groups at `schema_migration_test.dart:413-415,625-629,732-734`, plus a dedicated test at `:1451`).
**Fix shape:** docs, VM-buildable one-liners.

### RF-16 — No SBOM / license CI gate; no OSS handbook placed; bundled binaries have no ML-BOM entry (OSS Pack 9)
There is no SBOM file in the tree, no Trivy/Syft/license workflow (`.github/workflows/` holds only the Flutter Quality Gates file and the prune-merged-branches file), and no OSS Licensing book placed on main (notes exist, no PR). The OSS book's Pack 9 prescribes a fail-closed Trivy/Syft workflow and a CycloneDX ML-BOM inventory of bundled models. Recovery bundles binaries the SBOM would inventory: the committed TFLite INT8 coach model (`assets/models/`, noted in AGENTS.md) and the prebuilt llama `.so` files in `android/app/src/main/jniLibs/arm64-v8a/`. What exists today is good but partial: `LICENSE` (MIT) + `NOTICE` + Flutter's `showLicensePage` (pub-dependency licenses) — no inventory of the non-pub artifacts, and no gate that would catch a GPL/AGPL dependency landing.
**Fix shape:** spec-only for the gate design (workflow-scope: the token cannot touch `.github/workflows/*`, so landing the workflow needs Glenn's browser/laptop); SBOM generation itself (Syft) is VM-buildable once the scope is decided.

---

## Already covered / in-flight (do not duplicate)

- **PR #130 merged as `bcd4319` (this audit's head).** The golden-image diagnosis (4 failures = predicted ±1 LSB JPEG-decode noise) was confirmed by CI; Glenn chose "Regenerate the 4 baselines" (7 Dec 08:32 CST). That regeneration is owned by the Recovery side chat. 8 golden PNGs are present in the tree (`test/goldens/`); both CI jobs are green on `bcd4319`.
- **Invariant-9 gate bug — FIXED on main, task premise stale.** `tools/verify_invariants.py:814-823` now matches `colorScheme.` with a single dot, with a comment documenting the old double-dot bug; the three blind spots (SCHEME_PANEL double dot, HARD_FG missing colon, SCHEME_SIDE `Border.side`) were fixed by merged PR #112 (`82a03e8`, "fix(gate): invariant 9 patterns could not match real code (3 blind spots)") and are pinned by `tools/selftest_invariant9.py`. No gate-fix PR is outstanding.
- **Chatbot load-failure fingerprint — known gap, documented in code.** `lib/screens/chatbot_screen.dart:68-83` (KNOWN GAP comment): the fingerprint stats only the legacy app-private file via `GgufModelService.getModelFileModified`, so a shared-only model's fingerprint is `<modelId>@null` and never resets in-session; retry happens after restart or a re-download from that screen. Fix needs `lastModified` carried in `SharedModelInfo` + channel payload. Follow-up, not a new finding.
- **Open draft PRs (6, down from 7 — #130 merged):** #54 "enforce SQLCipher on all platforms (M8)" — production opens the DB with `enforceSqlCipher` defaulting to `false` (`lib/main.dart:117`, `RecoveryDatabase()`); on Android the `cipher_version` check still runs (`recovery_database.dart:1540`, `if (enforceSqlCipher || Platform.isAndroid)`), so the gap is non-Android platforms. #56 "declare CAMERA + POST_NOTIFICATIONS; request camera permission before QR scan" — the manifest declares neither; the runtime request exists (`sos_notification_service.dart:ensureNotificationPermission`, first SOS-sheet open only) but an undeclared permission is a no-op denial on Android 13+. #4 "consent-gate SOS records and authorize bounded nested alerts" — stale draft, created 12 Nov 2026, untouched since; appears superseded by merged #68 (M3, same scope: Firestore care-alert consent-gate + bounded nested writes, `b9647eb`, 5 Dec) — verify before closing. #98/#104/#105 handbooks — see RF-5.
- **GGUF store canonical — shipped and correct.** Shared store is Documents-based `.Sovereign_GGUFs` (`shared_gguf_store_service.dart:82`, `storeFolderName`), fd load with no app-private copy (`gguf_inference_service.dart:190-205`, `_loadFromFdPath`), grant-loss fail-closed with re-prompt (`shared_gguf_store_service.dart:18,53-56,161-165`). PR #131 (root re-point) was closed unmerged per Glenn's reversal. GGUF device legs (fd load, move-once migration, grant-loss re-prompt) are specced for the Moto G.
- **Play Billing audit NOT RECONCILED (standing).** Zero billing/Integrity code exists in `lib/` (no `in_app_purchase` dependency, no Play Integrity references outside Drift's `validateIntegrity`); P-FP-1–P-FP-6 remain spec-only until D1 is answered. "SOS must never be gated fail-closed on an Integrity verdict" is vacuously satisfied — there is no Integrity verdict anywhere to gate on. PAD decision record merged (#115); FP-M1 stands (PAD cannot carry the 4,583 MB catalog vs the 2 GB cap). D1 monetization unanswered and first; C9 parked.
- **Decision-gated, Glenn's call:** #116 maskable icon background (builder chose dark slate `#343E48`; one-line flip to BrandZoom `#0B5CFF` available; `pubspec.yaml` comment records it). D1 monetization unanswered and first; C9 parked.
- **Open issues (flake tracking, already filed):** #134 GGUF disk-budget flakes, #133 PIN-timeout flakes, #132 SQLCipher-conditional skips in the Play Store upgrade-preservation test.
- **Stale-book corrections already annotated:** `docs/handbooks/README.md:117` carries the local-ai corrections (11434 → 11450, n_threads 4 → 2, nomic 384d → 768d, 3B sweet spot → 0.8–1.7B, qwen2.5-era model names). Geo D14 explicitly does NOT apply here (no MapLibre glyph pipeline — README, Geo section). The SQL book's "v18" line is RF-15.
- **Verified clean (spot-checks, no finding):** SQLCipher `kdf_iter` pinned to 256000 (`recovery_database.dart:1518`, compliant with the android-sec Pack 5 correction to pin KDF parameters); OSM attribution present (RF-10 is about the *other* layers, not OSM); v19 migration fully covered by tests (see RF-15); `PRAGMA key` format guard fail-closed (`recovery_database.dart:1496-1504`); fellowship handshake + invariant 13 intact; `verify_invariants.py` 14 invariants + selftests present and run in CI; `flutter_launcher_icons` web `background_color`/`theme_color` already `#0B5CFF`.
- **Scope notes:** docs/ is gitignored (`.gitignore:198`) — handbooks and any future D15 JSONs need force-add. `tools/package.json` is the Firebase Admin CLI only (no glyph builder — correctly N/A). No TTS/narration code exists — GGUF LLM generates text, not speech, consistently. No FTS5 surface in `lib/` (per the SQL README note). No release.yml / signed-release workflow exists (Play-billing-release notes:223 SHA-256 release manifest not implemented) — known, not newly filed here.

## Counts summary

| Severity | Count |
|---|---|
| BLOCKER | 0 |
| MAJOR | 5 (RF-1, RF-2, RF-3, RF-4, RF-5) |
| MINOR | 11 (RF-6 – RF-16) |
| **Total** | **16** |

Top fix shapes: 9 code (VM-buildable), 3 docs/process, 2 Glenn-decision (RF-5 merge call, RF-8a model pick), 2 mixed (RF-7 code+gate, RF-16 spec + workflow-scope). Nothing in this audit required a build, a device, or Glenn's browser; the two workflow-scope items (RF-16's gate; any future release.yml) are the only ones that cannot land from this VM.
