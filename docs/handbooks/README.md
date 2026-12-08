# Web Handbooks (Dec 2026)

Reference sets handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the web pages and Node API surface can read the same source.

- `ts_node_master_handbook_all_4_packs_22_36th.pdf` — TypeScript/Node master set, all 4 packs (TS core, Node LTS runtime, backend APIs/Zod/tooling, capstone)
- `html_css_js_master_handbook_all_4_packs_20_n0zf.pdf` — HTML/CSS/JS master set, all 4 packs (semantic HTML/forms/a11y, CSS layout, vanilla JS ES2024+, capstone)

Fit call: the zero-framework HTML/CSS/JS stack is complete with no build step — plain HTML + Tailwind beats React for simple static pages (see the React/Tailwind notes). Hono is the pick for any Node API surface.

Working notes (tuned to this repo): `~/workspace/research_notes/ts-node-master-handbook-notes.md` and `~/workspace/research_notes/html-css-js-master-handbook-notes.md` on Phoenix's side.

## Update — HTML/CSS/JS 10-Pack (Dec 2026)

The HTML/CSS/JS 4-pack PDF (833,641 bytes) has been swapped for the HTML/CSS/JS Complete 10-Pack Masterbook (`html_css_js_complete_masterbook_0_j1hh.pdf`, 17 pp). The TypeScript/Node PDF is untouched (737,317 bytes). Packs 1–3 reproduced VERBATIM (same sections, code blocks, diagrams; footers still read "Pack n of 4"), including the Pack 3 cover-line glitch "Async &WriteStorage" — still present, unfixed by the reprint. Packs 4–9 NEW: 4 @layer, Nesting, Popovers & @starting-style; 5 Web Components & Shadow DOM; 6 Offline Web — IndexedDB, Web Workers, OPFS & Service Workers; 7 Constraint Validation, FormData, Observers & View Transitions; 8 Canvas 2D (HiDPI), Inline SVG, Web Audio API & Browser I/O; 9 Web Security (XSS, CSP, CORS), DevTools Profiling & CI. Pack 10 revised gallery (first in file order): 4 blueprints rewritten (A Semantic Shell + @layer CSS; B Portable Web Component Widget; C Offline-First PWA & Worker Engine; D Hardened Canvas/Audio Web Tool); 23-row strict-superset decoder — all 13 original rows preserved + 10 new, verified row-by-row, no regression; 3 prompt templates rewritten (Template 3 is now "Hardened Offline Vanilla ES Module App" — Worker + IndexedDB/OPFS + strict CSP + html-validate + Playwright); Top 8 Golden Rules revised (rules 1, 3, 4 kept; 2 merged with flat-specificity; 5 expanded with CSP; 6 kept; 7 replaced — delegate events → "Keep Main Thread Free"; 8 replaced — delegate events → "Verify Before Shipping").

Fit correction — the 4-pack notes' Recovery fit claim is WRONG as built. Recovery's web surface is the stock Flutter shell only (web/index.html = flutter_bootstrap.js loader + manifest + theme-color #0B5CFF); zero hand-written JS/CSS in the repo. The rendered UI is Dart/Flutter, so Packs 1–3 do not touch it — only the shell HTML + web/manifest.json are HTML. The book's Recovery value is shell hygiene + future plain-HTML pages. Pack 6's Service Worker angle does NOT transfer (Flutter generates its own service worker at build time).

Decisions for Glenn: D3 Recovery — is the HTML book shell-reference only (as built, yes); D4 TCS Web Companion — Template 3 (hardened) still the pick for its first screen, or trim the hardening half for v1.

Working notes: ~/workspace/research_notes/html-css-js-master-handbook-notes.md (488 → 1,148 lines) on Phoenix's side.

## React / Tailwind Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 5 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `react_tailwind_complete_masterbook_1_sxm2.pdf` — React / Tailwind Complete 10-Pack Masterbook, all 10 packs, 22 pp. Packs 1–3 reproduced VERBATIM (same sections, numbers, examples, code blocks). Two visible differences only: Pack 1 §06 adds a "Plain const — derived values" row to the hook chooser table (the 4-pack stated the same rule in prose), and Pack 3 §03 flips the Zustand example default from dark: false to dark: true. Packs 4–9 NEW: 4 React 19 Actions & Compiler; 5 Tailwind v4 @theme, Tokens & cva; 6 Forms (RHF + Zod) & Virtualized Tables; 7 Accessibility WCAG 2.2 & Overlays; 8 Performance, Profiler & Vite Bundles; 9 Vitest, MSW, Playwright & CI. Pack 10 revised gallery (sits FIRST in the PDF file order): 4 wireframes rewritten, 20-row strict-superset decoder — all 10 original Pack 4 rows preserved verbatim + 10 new Packs 4–9 rows, verified row-by-row, no regression; 3 prompt templates rewritten; Top 8 Golden Rules are NEW (the 4-pack had none). Dropped, not reprinted: wireframe D Command Palette (cmdk) & Toast (Sonner) — replaced by the test pipeline; the ecosystem chooser; the Vite folder blueprint; the 4-pack's Templates 1–3 + 5 power phrases. All retained in the notes §10.5.

Fit here — reference + vocabulary, NOT a description of shipped code. There is NO live React surface in any of Glenn's repos: Recovery's web shell is Flutter web (web/index.html is the Flutter bootstrap, flutter_bootstrap.js; web/manifest.json; theme-color #0B5CFF) — zero React, zero Tailwind. Its two package.json files are Node tooling, not a web app (tools/package.json firebase-admin CLI; test/rules/package.json Firestore rules tests). Pathfinder's Command Center is PySide6 Qt desktop; the hub is FastAPI with no frontend. The vault has zero .html files and zero package.json. The council overlay has no package.json and no web UI. Do not file findings against any repo's "React code". What transfers: the Tailwind layout vocabulary for plain HTML/JS artifact pages, Pack 5's @theme tokens as the shape for the brand colour (#0B5CFF, app_colors.dart:138 brandZoom), Pack 7's a11y checklist as the shape for Recovery's Flutter Semantics work, and Packs 4/6/9 as the spec for the future TCS Web Companion.

Corrections: Pack 7's touch-target row mislabels its standard — the "WCAG 2.2 AA" checklist says minimum min-h-11 min-w-11 (44×44 px). WCAG 2.2 SC 2.5.8 Target Size (Minimum), Level AA, requires 24×24 CSS px. 44×44 is SC 2.5.5 Target Size (Enhanced), Level AAA (and the Apple HIG recommendation). 44px is a fine target to build to, but it is not the AA requirement. animate-in is NOT core Tailwind — on v4 it comes from tw-animate-css (@import "tw-animate-css";); on v3 from the tailwindcss-animate JS plugin. shadcn deprecated tailwindcss-animate in favor of tw-animate-css on 19 Mar 2025. Without the import the class silently does nothing and the build still passes. Every npm/npx command needs Bun translation (Glenn's TS runtime is Bun — translate to bunx/bun run; do not re-platform). Pack 9's CI gate is a command line, not a workflow (no paths:, no concurrency:, no SHA pins). "10,000 rows @ 60fps" is the book's unsourced claim. Pack 5's v4 migration content is greenfield-only (no tailwind.config.js exists anywhere). The book's /api/v1/notes example endpoint exists nowhere (hub is :8000 FastAPI with /ask, /stream, /rules/search).

Decisions for Glenn: D1 Recovery web shell — keep Flutter web, or ever build a React dashboard?; D2 TCS Web Companion stack — Hono pick stands, or React 19 + Tailwind v4?; D3 adopt --color-brand: #0B5CFF as the canonical web brand token?; D4 Pack 7 a11y checklist as the shape for Recovery's Flutter Semantics work?; D5 Pack 9 CI gate adoption for any future web UI (Bun-translated)?; D6 Tailwind v4 vs v3 for any greenfield web UI?; D7 TanStack Table + Virtual as the shape for any future 1,000+ row web list?; D8 tw-animate-css vs hand-rolled keyframes for shadcn-style animations?

Working notes (tuned to this repo): `~/workspace/research_notes/react-tailwind-master-handbook-notes.md` (272 → 1,016 lines) on Phoenix's side.
## Git / GitHub Actions Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `git_github_actions_complete_masterbook_5_xshs.pdf` — Git / GitHub Actions Complete 10-Pack Masterbook, all 10 packs, 20 pp (Git Mastery, Branching, Undo/Rescue & gh CLI; Actions Workflows, Matrix & Caching; Security, OIDC, Releases & Reusable; Worktrees, Bisect & Clean Rebase; Supply-Chain & 40-Char SHA Pinning; Release Engineering & Attestations; Portability & Composite Actions; Rulesets, CODEOWNERS & PR Hygiene; .gitattributes, Hooks & Secret Purge; Gallery & Master Index). This is the 10-pack EXPANSION of the original 4-pack (Packs 1–3 reproduced verbatim — footers still read "Pack n of 4"; Packs 4–9 new; Pack 10 revised — 20-row superset decoder, all 13 original rows preserved + 7 new).

Fit here: Pack 8 (Recovery's prune workflow is the existing safe-delete machinery — prune-merged-pr-branches.yml: matching merged PR, unchanged head SHA, no open PR — the mechanical confirm-first; the ruleset's GitHub-side auto-delete is distinguished as mechanically safe, only fires after a successful merge — the CLI chain stays forbidden either way), Pack 6 (release.yml — none exists anywhere), Pack 5 (SHA pinning), Pack 9 (.gitattributes — this repo is one of the 7 without one).

Corrections: Pack 8 §2 names the token-scope limit IN THE BOOK ITSELF (first handbook to state it: standard fine-grained PATs without the workflows scope cannot push edits to .github/workflows/*.yml — agents draft workflow patches for human review and local push). Pack 8's draft-PR lifecycle command VIOLATES Glenn's Rule 11 (gh pr ready && gh pr merge --squash --delete-branch chains the branch delete after the merge — the && does not save it — ready → verify the merge commit on main → delete as a separate step). All three SHAs printed in Packs 5–7 are REAL (verified live via gh api). Template 2's hostile audit was run against current heads — headline items clean. Glenn's Rules 9–12 still need appending (the 10-pack absorbed only one — the token limit).

NOTE: docs/ is gitignored in this repo (.gitignore:194) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85 and the Dart/Flutter 10-pack in PR #98.

Working notes (tuned to this repo): `~/workspace/research_notes/git-cicd-master-handbook-notes.md` (595 → 1,320 lines) on Phoenix's side.
## Testing / QA Master Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `testing_qa_master_complete_masterbook_4_u7fo.pdf` — Testing / QA Master Complete 10-Pack Masterbook, all 10 packs, 21 pp (Test Pyramid, Unit Tests & Doubles; Integration, Contract, DB/API & Flow Testing; E2E, Compose UI, ADB Device QA & CI Gates; Property-Based Testing, Fuzzing & Mutation Testing; Snapshot, Visual Regression & Golden-File Testing; Async, Concurrency, Race-Condition & Stress Testing; AI, RAG & Agent Evaluation: Golden Sets & Recall@K; Performance, Load & Soak Testing; Flaky-Test Triage, Coverage Strategy & Quality CI; QA Strategy Gallery & Master Index). This is the 10-pack EXPANSION of the original 4-pack (Packs 1–3 reproduced verbatim; Packs 4–9 new; Pack 10 revised — 20-row superset decoder, all 13 original rows preserved + 7 new; the 4-pack's Top 8 Golden Rules and Templates A–C are NOT reprinted — retained in the notes §10.5/§10.6, still valid).

Fit here: Pack 3 (live gate), Pack 5 (Playwright web shell — the only web app in the set), Pack 9 (the cancel cascade is cancellation, not flakiness — Pack 9 §9.1 is how you know; the merge loop runs hot by design).

Corrections: internal contradiction resolved in favor of Pack 9 (Pack 3 §4 CI starter is tag-pinned @v4 while Pack 9 §2 template is SHA-pinned — both Pack 9 pins VERIFIED real: checkout v4.2.2, upload-artifact v4.6.2 19 Mar 2025; first CI template in any handbook SHA-pinned as printed). Decoder is a strict superset — no regression. Remaining gaps with no source in any pack: rotation/config-change testing (QA-M14); device-result recording format (QA-M15 — a process gap).

NOTE: docs/ is gitignored in this repo (.gitignore:194) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, and the Git/CI-CD 10-pack in PR #101.

Working notes (tuned to this repo): `~/workspace/research_notes/qa-master-handbook-notes.md` (627 → 1,611 lines) on Phoenix's side.

## v1.1 (5 Dec 2026) — Patched

- **File swapped:** `testing_qa_complete_masterbook_v1_1.pdf` (1,602,350 bytes, 21 pp, A4 — same page count as v1). The v1 PDF (`testing_qa_master_complete_masterbook_4_u7fo.pdf`) is removed from this branch. Real metadata now present: Title "Testing & QA Master — Complete 10-Pack Masterbook: (v1.1 Patched: QA-M14 & QA-M15)", Author "Sovereign Engineering Masterbook Series". The version marker exists ONLY in the metadata — "v1.1" / "Patched" appear nowhere in the body text, so the PR retitle carries the revision visibly.
- **What changed (one content change site, 43-line extraction diff):** Pack 9 p.1 gains two bottom callouts. **QA-M14 Rotation & Config-Change Resilience — NEW (gap FIXED):** assert `ActivityScenario.recreate()` and Compose `StateRestorationTester` survive rotation, dark-mode flips, and process death via `SavedStateHandle` / `rememberSaveable` with zero duplicate collectors. All four API names are real; "zero duplicate collectors" is the right acceptance criterion. It lands on Pack 9 (flake triage) rather than Pack 3 (E2E/device) — odd placement, rotation is a Pack 3 topic. **QA-M15 Physical-Device Result Format — NEW (gap FIXED):** record every hardware smoke run in a versioned table/JSON: `device_model`, `android_api`, `git_sha`, `cold_start_ms`, `peak_rss_mb`, pass/fail evidence. No timestamp and no test/suite name in the field list — a result without a time field is unauditable across runs (D11). Both gaps were still open in code at re-verification (LexiForge main 20a91db: zero `ActivityScenario` / `cold_start_ms` hits; no device-results log exists yet). The Pack 10 decoder gains NO new rows for either (still 20 rows).
- **What was DROPPED (regressions in the book, not fixes):** the Pack 9 "Quarantine Policy (Zero Broken Windows)" callout — v1's "Fix flakes within 24 hours or quarantine with a tracked issue" appears nowhere in v1.1; the 24-hour SLA is now a workspace rule only (D13). The "Test-Data Builders Over Giant Fixtures" callout (`make_user(role="admin")` factory pattern) is gone entirely, no replacement — the pattern itself is sound (Tagger's golden fixtures and the hub's factories already use it); carry it as standing practice, not book content (D14).
- **Unchanged:** Pack 3 §4 YAML starter still tag-pinned `@v4` (still wrong; the Pack 9 SHA-pin resolution stands). `--cov-fail-under=80` still printed as a hard gate in three places (ratchet rule stands). Everything else byte-identical — Packs 1–8 entire, Pack 9 §2 SHA-pinned template, the 20-row decoder, the four-pillar architecture, Top 8 Golden Rules and Templates A–C (still not reprinted, still retained in the notes).
- **Lens recommendation: DELTA track, not a full re-audit** — verify the QA-M14 shape against the rotation gap, verify the QA-M15 format against the device-result gap, and record the two dropped callouts as workspace rules rather than book content. Diff of the two extractions kept at `~/workspace/research_notes/qa-v11-diff/v1-v11.diff`.

## v1.2 (6 Dec 2026) — Patched (Full QA-M14/QA-M15)

- **File swapped:** `testing_qa_complete_masterbook_v1_2.pdf` (1,601,566 bytes, 21 pp, A4 — same page count as v1/v1.1). The v1.1 PDF (`testing_qa_complete_masterbook_v1_1.pdf`) is removed from this branch.
- **What changed — exactly ONE content change site:** the Pack 9 p.1 QA-M15 callout is revised. **C2 FIXED:** the field list is now printed as a JSON object with a storage path (`docs/qa/device_results.json`) and the two missing fields added — `timestamp_utc` and `suite_name` — so a device result is now auditable across runs. QA-M14 is unchanged from v1.1.
- **C4 partially restored:** the "24h" number is back — for flakes only. The standalone Quarantine Policy callout is NOT restored; D13 remains the authority for red builds generally.
- **Still dropped:** C5 — test-data builders (D14 standing practice, not book content).
- **Still wrong:** C6 — Pack 3 §4 YAML starter still tag-pinned `@v4` (Pack 9 SHA-pin resolution stands). C7 — `--cov-fail-under=80` still printed as a hard gate (ratchet rule stands).
- **C10 new — the title overstates the patch:** the metadata calls it "Full QA-M14/QA-M15" with only the M15 callout changed. QA-M14 gains nothing in v1.2.
- **New decisions D15–D17** (see notes): D15 adopt the v1.2 M15 field list verbatim — single accumulating file vs one-file-per-run still open; status enum recommended `pass | fail | flaky | quarantined`.
- **Lens recommendation: DELTA track, not a full re-audit** — verify the revised QA-M15 field list against the device-result gap (D15) and record C4's partial restoration correctly (flakes only; D13 still governs red builds).

## Offline Backup, Restore, Encrypted Portability & Schema Migration Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `offline_backup_restore_encrypted_portability_complete_masterbook.pdf` — Offline Backup, Restore, Encrypted Portability & Schema Migration Complete 10-Pack Masterbook, all 10 packs, 12 pp (Archive Format & Zip-Slip; SQLite Hot Backups; Encrypted Portable .sbk; Android SAF Streaming; Atomic Staged Restore; Schema-Versioned Restore; Media Dedup & Paths; Android Auto Backup; Golden & Fuzz Restore CI; Gallery, Decoder & Index).

Fit here: the repo has `exportDatabaseBackup` (`lib/database/recovery_database.dart:1345`, VACUUM INTO snapshot at :1351) but NO restore — open item x-m16 — and the backup-rules finding PB-m1. This book is the lens for that work: Pack 5's atomic staged restore (unpack+verify → quiesce → rollback copy → swap → reopen+migrate → commit), Pack 1's manifest.json with per-file SHA-256, Pack 3's passphrase .sbk (Argon2id + chunked AES-256-GCM) for portability, Pack 9's 6-gate golden/fuzz restore CI. Pack 6's Room Migration(n, n+1) language needs translation — Recovery's DB is Drift/SQLite, not Room — and Pack 9's "zero emulator needed" JVM suite needs the same translation (Drift tests run on the Flutter host, not JVM).

Corrections: the book's size numbers are template values, not Glenn's repos (Pack 7/8's "137 MB lexicons / 141 MB Whisper weights / 140 MB models" — LexiForge's lexicon is 0.19 MB, its GGUF models 491–2,105 MB; do not quote them). Pack 3 names no Argon2id implementation for Android (not in the Android SDK or Dart stdlib — Bouncy Castle or libsodium-JNI, or PBKDF2 ≥ 600k as the zero-dependency floor). Pack 9's "zero emulator needed" does not cover SQLCipher apps as printed (relevant if #54's SQLCipher enforcement lands). The "1.1x / 2.2x" free-space figures and "3–5x faster" are rules of thumb, not measurements. The book's worked example names LexiForge (`lexiforge-backup-2026-12-05.sbk`) — it is written for Glenn's repos, not generically.

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/offline-backup-restore-portability-master-handbook-notes.md` on Phoenix's side.

## SQL & SQLite Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `sql_sqlite_complete_masterbook_2_1837.pdf` — SQL & SQLite Complete 10-Pack Masterbook, all 10 packs, 24 pp (Core Queries, Joins, Grouping & CTEs; FTS5, JSONB, sqlite-vec & Graph CTEs; Indexing, WAL PRAGMAs, Migrations & Pitfalls; Window Functions & Keyset Pagination; Transactions, WAL & Lock Elimination; Schema Craft: STRICT & Triggers; Covering Indexes & EXPLAIN PLAN; Migrations, Backups & Recovery; Python, Room, Node & CI Gates; Schema Gallery & Master Index). This is the 10-pack EXPANSION of the original 4-pack (Packs 1–3 reproduced verbatim — 9 pp; Packs 4–9 new, 2 pp each; Pack 10 revised — 18-row superset decoder, all 10 original rows preserved + 8 new).

Fit here: the repo runs Drift/SQLite v18 everywhere. Pack 3's 5-PRAGMA block is the lens behind M7 (merged #45) and the SQL guards (merged #71). Pack 7's Equality-Range-Cover rule + Pack 9's EXPLAIN plan-gate test is the lens for any future index work on Drift DAO hot queries. Pack 5's BEGIN IMMEDIATE + single-writer rule is the mechanism behind SQLITE_BUSY flakes. Pack 4's keyset pagination (unique-id tie-breaker rule) is the shape for any paginated list. Pack 8's 12-step atomic rebuild + foreign_key_check is the migration shape (Drift-side, not Room). Pack 2's FTS5 half has no live surface here — zero FTS5 hits in lib/.

Corrections: Pack 9's plan-gate assertion as printed is too blunt — a covering-index scan prints as `SCAN … USING COVERING INDEX`, which contains the substring SCAN, so `assert "SCAN" not in plan` rejects even the fastest scan form; assert no `SCAN <table>` without a `USING … INDEX` clause instead. Pack 8's 12-step rebuild never mentions re-creating triggers/views after the RENAME (DROP TABLE drops them). Pack 9's Node row (`node:sqlite`) has no home here — Glenn's TS runtime is Bun. The vec0 examples use 384d (MiniLM default) — Glenn's embeddings are 768d (EmbeddingGemma). The "100x faster" and "saves 30–45% space" figures are the handbook's, not independently measured.

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/sql-sqlite-master-handbook-notes.md` on Phoenix's side.

## On-Device AI & Local LLMs Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `local_ai_complete_masterbook_3_ib7k.pdf` — On-Device AI & Local LLMs Complete 10-Pack Masterbook, all 10 packs, 24 pp (GGUF, Quantization, KV Cache & Decoding; Runtimes: llama-server, Ollama, JNI & RAG; Agents, MCP, Context & Pitfall Audit; KV-Prefix Caching & Sessions; Android NDK llama.cpp & Thermals; Structured Output & Speculative Decode; Embeddings, VLMs & Rerankers; Model Delivery & SHA-256 Integrity; Benchmarking, Peak RSS & CI Gates; Local AI Gallery & Master Index). This is the 10-pack EXPANSION of the original 4-pack (Packs 1–3 reproduced verbatim; Packs 4–9 new; Pack 10 revised — 18-row superset decoder, all 10 original rows preserved + 8 new).

Fit here: GGUF/TFLite/Ollama are core — the shared GGUF store merged as #111 (SAF folder, scanner, suggester, fd loader, migration) and the load + single-slot guard as #113 (X-M1/X-M2). Pack 5's NDK/JNI shape (cooperative atomic abort, single-slot guard, onTrimMemory() eviction, big-core thread pinning, 16 KB ELF alignment) is the native half of that engine. Pack 8's Range-resume + SHA-256 + .part + atomic-rename download is the spec for the GGUF downloader — the SHA-256 half is built (pinned digests + _fileMatchesDigest in lib/services/gguf_model_service.dart, gated by Q12 in #118); Range resume is the open half. Pack 4's KV-prefix layout (byte-identical static system prefix, llama_memory_seq_rm tail eviction, compact at 75% of n_ctx) is the rule for the chatbot's repeat turns. Pack 9's budgets (KV-hit < 50 ms, decode ≥ 8–15 tok/s, RSS < 35%, cancel < 150 ms) are the acceptance numbers for the on-device engine. Pack 6's json_schema/GBNF is the fix for the chatbot's structured outputs. The notes' §11.2 "no fit for Recovery" line predates the shared GGUF store (#111) and X-M1/X-M2 (#113) — the fit is the on-device GGUF engine, not the web shell.

Corrections: the 3B "mobile sweet spot" is wrong for the 4 GB Moto G — the book's own formula puts 3B Q4_K_M at ≈2.2 GB loaded before OS overhead; the realistic phone picks are 0.8–1.7B. Ollama's port is 11434 in Pack 2's runtime chooser but Glenn's stack runs 11450 (Pack 7 gets it right — 11450 wins). "Pin n_threads to your 4 performance cores" is wrong for the Dimensity 6300 — it has 2 performance cores, so n_threads = 2. "nomic (384d)" is wrong — nomic-embed-text is 768d. Pack 5's "<1.2 GB for 1B–3B Q4_K_M" peak RSS contradicts Pack 1's own 2.2 GB figure for 3B — read it as a 1–1.7B budget. Model names are one generation behind (qwen2.5-era; the Dec 3 deep dive supersedes on model choice).

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/local-ai-master-handbook-notes.md` on Phoenix's side.

## Geospatial, MapLibre & MBTiles Complete 10-Pack Masterbook (v1.2 Patched) (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `geo_maplibre_complete_masterbook_v1_2_17_ktwb.pdf` — Geospatial, MapLibre & MBTiles Complete 10-Pack Masterbook (v1.2 Patched: Heading-Up & PBF Glyph CLI), all 10 packs, 21 pp (Coordinates, Projections, GeoJSON, KML & GPX; Offline Tiles: MBTiles, PMTiles, Vector & GDAL; MapLibre GL Style JSON, Layers & Offline; Android & Compose Lifecycle; Offline Packs, Tile Storage & Local Tile Servers; Terrain-RGB, Contours & 3D; R*Tree, Geofencing & Math; Clusters, Sprites & Providers; Field GPS, Compass, Provider ETL & GIS CI Gates; Gallery, Superset Decoder & Index). v1.2 changes exactly one site over v1.1: Pack 8 §2 now prints the glyph CLI (`npx build-glyphs Font.ttf assets/glyphs/Font/`, emitting 0-255.pbf … 65280-65535.pbf) and prescribes the CI assertion that style.json glyphs resolve to real .pbf files.

Fit here: offline maps are real (flutter_map ^8.3.1 + flutter_map_marker_cluster, lib/services/map_tile_cache.dart, Meeting Finder map). The tile-pyramid math (Z/X/Y, 5-decimal precision, Haversine) and the offline-pack storage discipline (Pack 5) transfer directly, and the basemap/overlay split is the house rule: pre-tiled basemap vs runtime GeoJSON overlay, never rebuild layers per GPS tick. The MBTiles half is reference, not description — the cache stores per-tile PNG files (`{z}_{x}_{y}.png`), not an .mbtiles SQLite file — so Pack 2's MBTiles schema + TMS-flip SQL is the shape a future MBTiles-backed cache would use, not the current lookup. The MapLibre half is reference only — the app uses flutter_map, not MapLibre, so the MapLibre API snippets do not paste. Geo D14 (glyph builder pinning) does NOT apply here — there is no MapLibre glyph pipeline in this repo.

Corrections: Meshtastic is still unmentioned anywhere in the book (the real distribution blocker for the atlas family). Pack 4 §1 still calls mapView.onDestroy() twice (ON_DESTROY branch AND onDispose) — copy HuntingDog's NativeMapCanvas.kt, not the book's snippet. The `padding(0.0, 0.0, 0.0, …)` form is unverified (the SDK exposes padding(double[])). The KML "no spaces after commas" rule is a producer-side convention — parsers stay lenient, correctly. v1.2's `npx build-glyphs` is unpinned (pin the version before it lands in CI) and the tool name `fontnik` no longer appears in the text (it is fontnik's CLI — mapbox/node-fontnik).

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/geo-maplibre-master-handbook-notes.md` on Phoenix's side.
## Dart / Flutter Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `dart_flutter_complete_masterbook_1_qje5.pdf` — Dart / Flutter Complete 10-Pack Masterbook, all 10 packs, 29 pp (UI/Layouts/Screens; CustomPainter/Audio/GLSL; State/Isolates/Native; DevTools/Impeller/Profiling; Dart 3 Sealed/Patterns/Records; go_router & Adaptive Layouts; Offline Storage/Drift/Files; Pigeon/FFI/Heavy-Op Guards; Testing/Goldens/Flutter CI; Master Index & Visual Gallery). This is the 10-pack EXPANSION of the original 4-pack (Packs 1–3 reproduced verbatim — 6+4+4 pp, which is why this book is 29 pp instead of 21; Packs 4–9 new; Pack 10 revised). The 4-pack's 18-widget gallery and T1–T3 templates are NOT reprinted — retained in the notes §28, still valid.

Fit here: Pack 1 (UI/layouts), Pack 4 (DevTools/Impeller/Profiling — first Flutter-side frame measurement in ANY set), Pack 6 (go_router — web deep links + SelectionArea/CallbackShortcuts), Pack 9 (Testing/Goldens/Flutter CI). Pack 8's FFI row has no fit here (web — no native bridges). BrandZoom blue confirmed at app_colors.dart:138 (Color(0xFF0B5CFF)); web/manifest.json exists.

Corrections: the book invents identifiers that look Tagger-shaped but aren't in any repo — verify every identifier against the repo before pasting. Pack 4 §2 snippet is broken as printed (dev.log('...') string literal breaks across two lines — Dart syntax error, corrected in the notes). Stale flags: --trace-skia is legacy (Perfetto is the current path); --enable-impeller is a no-op (Impeller is default); flutter drive is the legacy route (modern: flutter test integration_test).

NOTE: docs/ is gitignored in this repo (.gitignore:194) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85.

Working notes (tuned to this repo): `~/workspace/research_notes/dart-flutter-master-handbook-notes.md` (357 → 1,134 lines) on Phoenix's side.
## Kotlin & Android Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `kotlin_android_complete_10_pack_masterbook_6_b7lf.pdf` — Kotlin & Android Complete 10-Pack Masterbook, all 10 packs, 25 pp (Core Kotlin, Null Safety, Coroutines & Flow; Architecture, Room SQLite, Hilt DI & WorkManager; Gradle KTS, Flavors, NDK, 16 KB & ADB QA; Networking, OkHttp, Retrofit & Offline-First Sync; Lifecycle, Process Death, SavedState & Navigation; Foreground Services (API 34-36), Notifications & Doze; Scoped Storage, MediaStore, SAF & DataStore; Performance, Memory, StrictMode & Baseline Profiles; Kotlin Testing, Turbine, Migrations & Compose UI QA; Visual Gallery, 15-Row Decoder, Muse Prompts & 10-Pack Index).

Fit here: the repo's native layer has had no handbook at all — MainActivity, the step-counter foreground service, SharedGgufStoreChannel, and the committed llama.cpp JNI libs (libllama, libggml, libggml-base, libggml-cpu, libmtmd, libllama-common under android/app/src/main/jniLibs/arm64-v8a/). Pack 3's Gradle/NDK/16 KB row and Pack 6's foreground-service row are the live surfaces. Pack 2's Room half needs translation — Recovery's DB is Drift/SQLite, not Room — and Pack 9's Compose UI QA half is reference (the app's UI tests are Flutter widget/golden tests, not Compose).

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/kotlin-android-master-handbook-notes.md` on Phoenix's side.
## Android Security Hardening Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `android_security_hardening_complete_masterbook_3_lky8.pdf` — Android Security Hardening Complete 10-Pack Masterbook, all 10 packs, 21 pp (Secrets, Android Keystore & Cryptography; Network Security, TLS, OkHttp & WebView; Manifest, IPC, Storage & Release Hardening; BiometricPrompt, CryptoObject, StrongBox & Attestation; SQLCipher, Scoped Storage, FileProvider & Screen Privacy; Deep Links, Intent Redirection, Tapjacking & Providers; NDK Memory Safety, JNI Hardening & 16 KB ELF Flags; OAuth2 PKCE, Passkeys & Single-Flight Sessions; Security Testing, APK Self-Audit, R8 & SHA-Pinned CI; Threat-Surface Gallery, Superset Decoder & 10-Pack Index).

Fit here: SQLCipher enforcement (open draft #54), the biometric lock (SplashScreen), secure storage (flutter_secure_storage), and the Firestore rules surface — no reference book until now. Pack 5's SQLCipher row is the #54 lens; Pack 4's BiometricPrompt row is the lock-screen lens; Pack 9's SHA-pinned CI row is the shape for the pinning the Git book's Pack 5 already requires.

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.
## Android Gradle KTS, NDK & 16 KB Compliance Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `android_gradle_kts_ndk_16kb_complete_masterbook_13_4qnk.pdf` — Android Gradle KTS, NDK & 16 KB Compliance Complete 10-Pack Masterbook, all 10 packs, 21 pp (Gradle KTS Architecture, Version Catalogs & Lifecycle; Build Types, Product Flavors & Dual-Edition Apps; Dependencies, BOMs, KSP & Multi-Module Convention Plugins; R8 Shrinking, ProGuard Rules, Resource Shrinking & Retrace; Android NDK, CMake Integration, ABIs & Native Packaging; Google Play 16 KB Page-Size Compliance; APK vs AAB Signing, Play App Signing & Bundletool; Gradle Build Performance, Config Cache & Disk Isolation; GitHub Actions Android CI-CD, 16 KB Gates & Play Tracks; Master Index & Visual Gallery).

Fit here: the 16 KB page-size block lives in android/app/build.gradle.kts:187 and the NDK .so libs are committed under android/app/src/main/jniLibs/arm64-v8a/ — the book that documents them is this one. Pack 6's 16 KB compliance row is the lens for the Play targetSdk 35+ 16 KB ELF gate; Pack 5's NDK row is the lens for the committed llama.cpp libs (a release rebuild is still pending validation); Pack 9's CI gate is the shape for the 16 KB gate in CI. Pack 7's signing row is the reference for the upload-keystore guard (invariant 14).

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/android-gradle-kts-ndk-16kb-master-handbook-notes.md` on Phoenix's side.
## Android Graphics — Filament, Lottie & Compose Canvas Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `android_graphics_complete_masterbook_17_vmh9.pdf` — Android Graphics, Filament, Lottie & JankStats Complete 10-Pack Masterbook, all 10 packs, 21 pp (Google Filament & .filamat PBR Materials; Lottie & DotLottie in Jetpack Compose; Compose Canvas, Path & AGSL RuntimeShader; In-App Frame Measurement — Jetpack JankStats & FrameMetrics; Compose Graphics Performance — graphicsLayer, drawWithCache & Blur; Filament Advanced — glTF 2.0, IBL Lighting & Touch Picking; Compose Motion, Shared Element Transitions & Spring Physics; Android Hardware Surfaces — SurfaceView, TextureView & Vulkan; GPU Profiling, Overdraw Audits & Screenshot QA; Master Index & Visual Gallery).

Fit here: the Lottie aura/mood underlays (assets/lottie/, thermal-gated via HardwareTierService.isLowEnd on <3GB) and the code-painted avatar/celestial art (avatar_painter.dart, CelestialCompassEmblem) are live surfaces. Pack 2's Lottie/DotLottie rows transfer as format knowledge (the app plays .lottie DotLottie zips via the Flutter lottie package, not Compose) and Pack 4's JankStats shape is the measurement lens. The Compose Canvas half is reference only — the app paints with Flutter CustomPainter, not Compose Canvas — so Pack 3's DrawScope/AGSL rows do not paste. The Filament half has no live surface here.

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.
## Android Background Work, Foreground Services, Sensors & Thermal Complete 10-Pack Masterbook (v1.1) (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `android_background_sensors_thermal_complete_masterbook_v1_1_15_j7q3.pdf` — Android Background Work, Foreground Services, Sensors & Thermal Complete 10-Pack Masterbook (v1.1), all 10 packs, 12 pp (Background Execution Decision Tree, API 36; FGS Types, Permissions, 6Hr, onTimeout; WorkManager 2.1.2 Unique Constraints; Location, Raw GNSS, Geofencing, GPS; Hardware Sensors, Compass, Barometer; bigLITTLE, PCore Threading, Affinity; Thermal Headroom API 36, Shedding; Doze, Standby Buckets, WakeLocks; ADB Hardware Profiling, Perfetto, QA; Master Index, Decoder, Systems Gallery).

Fit here: the step-counter foreground service (StepCounterForegroundService, health type, Android 14 compliance) and the scheduled notifications (flutter_local_notifications, boot receivers) are live. Pack 2's FGS-types row is the service's lens; Pack 7's thermal-headroom row is the shape for thermal shedding if the app ever needs it (today's device gating is memory-tier based — HardwareTierService.isLowEnd on <3GB, throttling the Lottie underlays). The GNSS/sensor packs overlap the Sensors, GNSS & CameraX book — this set covers sensors broadly; that book covers GNSS/CameraX specifics.

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/android-background-sensors-thermal-master-handbook-notes.md` on Phoenix's side.
## Android Sensors, GNSS & CameraX Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `android_sensors_gnss_camerax_complete_masterbook_15_xcdv.pdf` — Android Sensors, GNSS & CameraX Complete 10-Pack Masterbook, all 10 packs, 21 pp (Android Location & GNSS — LocationManager, Fused & Satellites; GPS Track Recording, Drift Filtering, GPX Export & Battery; Compass, Magnetometer, Barometer & Sensor Fusion; CameraX Architecture — Preview, ImageCapture & ImageAnalysis; EXIF Metadata, GPS Geotagging, Privacy Scrubbing & Thumbnails; Offline Field Math — Haversine, Bearing, MGRS-UTM & Solar-Lunar; Field Connectivity — BLE Sensors, Wi-Fi Direct & USB OTG; Android 14-16 Permissions, Scoped Storage & Background Survival; Field-Companion Testing — Mock GPS, Sensor Replay & Device QA; Master Index & Visual Gallery).

Fit here: live surface in pubspec.yaml — geolocator ^14.0.3 (meeting-finder/map location) + mobile_scanner ^3.5.6 (QR scan for the fellowship handshake; CameraX-based on Android) + qr_flutter. Pack 4's CameraX row is the scanner's lens; Pack 1's GNSS row is the meeting-finder's. The Background Work set covers sensors broadly; this book covers GNSS/CameraX specifics.

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/android-sensors-gnss-camerax-master-handbook-notes.md` on Phoenix's side.
## Firebase Backend — Firestore Rules, Cloud Functions v2 & Auth Pairing Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `firebase-backend-10pack.pdf` — Firebase Backend — Firestore Rules, Cloud Functions v2 & Auth Pairing Complete 10-Pack Masterbook, all 10 packs, 12 pp (Firestore Multi-Match Security Rules Architecture; Consent-Gated Reads & Document-Layer vs Functions Seam; Firestore Rules Unit Testing & Local Emulator CI; Firebase Auth, Anonymous Auth & Token Lifecycle; Cryptographic Pairing Identity & Who Is the Parent; Cloud Functions v2 & Hardened Callables onCall; Firestore v2 Triggers onCallRoomWritten & onPttClipWritten; Transactions, Admin SDK & Orphaned Data Cleanup; Firebase CI-CD, Deploy Gates & Agent Safety Boundaries; Visual Capstone, Architecture Gallery & Prompt-Builder). Same filename as Call-Dad PR #24 for the identical book (same Drive file).

Fit here: the repo maintains a real Firestore rules surface — firestore/firestore.rules + firestore_v2.rules, test/rules/, deployed-ruleset snapshots, firebase.json. The Firestore Rules half (Packs 1–3) belongs; Pack 2's document-layer-vs-Functions seam is the lens for the consent boundary — the rules enforce it at the document layer, and any Functions added later must not be assumed to enforce it. Cloud Functions v2 (Pack 6) does not exist in the repo (no functions/ dir) and Firebase Auth (Pack 4) is not used (the fellowship handshake is Ed25519 over QR) — those halves are reference-only.

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/firebase-backend-master-handbook-notes.md` on Phoenix's side.
## Open-Source Licensing, Commercial Compliance & SBOM Governance Complete 10-Pack Masterbook (v1.2) (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `oss_licensing_commercial_compliance_sbom_complete_masterbook_v1_2.pdf` — Open-Source Licensing, Commercial Compliance & SBOM Governance Complete 10-Pack Masterbook (v1.2), all 10 packs, 12 pp (License Taxonomy, Commercial Matrix; Copyleft, Linking, IPC, CleanRoom; AI Models, Weights, Research-Only Traps; Fonts, Maps, Audio, Creative Commons Assets; Android AboutLibraries 15.3.0, Native .so; Python, C++, Godot, Polyglot Auditing; SBOM, CycloneDX 1.7, SPDX 3.0, CISA 2026; Dual Licensing, NOTICE, Commercial Editions; CI License Policy Gates, SBOM; Master Index, Decoder, Compliance Gallery).

Fit here: sweep RF-16 — no SBOM/license CI gate, no OSS book, no PR. The repo is MIT-licensed; Pack 2's clean-room rules are the standing REA guardrail (permissive code only with attribution; GPL/AGPL clean-room spec only; proprietary understanding-only); Pack 9's CI gate is greenfield here (zero license/SBOM CI gates in any repo). Pack 3's AI-weights row is the lens for the GGUF model supply chain (SHA-256 pinned digests).

Corrections (verified against the v1.2 PDF text): C1 — Pack 6 labels JUCE as GPLv3; JUCE 9 is AGPL-3.0-only (the AGPL network-use trigger DOES apply to JUCE) — do not cite GPLv3 for JUCE. C3 — Pack 9's `scanners: "license"` + `severity: "HIGH,CRITICAL"` is wrong as printed — license findings carry no severity.

NOTE: docs/ is gitignored in this repo (.gitignore:198) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85, the Dart/Flutter 10-pack in PR #98, the Git/CI-CD 10-pack in PR #101, and the Testing/QA 10-pack in PR #102.

Working notes (tuned to this repo): `~/workspace/research_notes/oss-licensing-compliance-sbom-master-handbook-notes.md` on Phoenix's side.
## Handbooks

## Flutter Play Billing, RTDN / Play Integrity Backend & Play Asset Delivery — Complete 10-Pack Masterbook (Set #56, Wave 4)

- **File:** `flutter_play_billing_rtdn_integrity_pad_complete_masterbook_v1_1.pdf` (1,271,477 bytes, 12 pp, A4)
- **Metadata (real):** Title "Flutter Play Billing, RTDN / Play Integrity Backend & Play Asset Delivery — Complete 10-Pack Masterbook"; Subject "Flutter in_app_purchase 3.3.1, Play RTDN Pub/Sub, subscriptionsv2, Play Integrity 1.6.0, Play Asset Delivery 2.3.0"; Author "Sovereign Engineering Masterbook Series"; Producer pypdf. No date/version.
- **Pins:** `in_app_purchase: ^3.3.1`, `com.google.android.play:integrity:1.6.0`, `com.google.android.play:asset-delivery-ktx:2.3.0`.

**Recovery is the primary fit — the only Flutter app with a real user base, and the billing surface is greenfield.** Flutter 3.47.7 / Dart 3.13.5, `targetSdk` 36 / `minSdk` 24 defaults already clear the Billing 8 floors (V9 — no bump needed for `in_app_purchase` 3.3.1); `flutter_secure_storage: ^11.0.0` already in-tree (Pack 4's cache dep, `pubspec.yaml:19`); release `signingConfigs` exists (`android/app/build.gradle.kts:73`); version 1.0.3+13. But: **zero** billing code, zero `in_app_purchase` hits, no paid-tier concept anywhere (the `pro`/`premium` grep hits are game-icon names and `isProtected` flags), no backend, no evidenced Play Console presence, and `assets/models/` is 36K (tiny tflite) — **no PAD payload at all**.

**Billing is a product decision first (D1), code second.** Recovery is a free recovery companion; no paid tier exists. If Glenn says no, Packs 1–4 are reference-only. If yes, D2: a one-time lifetime unlock (Pack 2/3 only, no backend) fits the offline-first ethos; subscriptions drag in the full RTDN backend (Packs 5–6).

**What the book gets right (verified live, 5 Dec 2026):** V1 — `in_app_purchase` 3.3.1 is current as printed (Sept 2026; `in_app_purchase_android` 0.5.5 wraps BillingClient 8.0.0). V2 — Play Integrity 1.6.0 current (released 2025-11-20). V3 — `asset-delivery-ktx` 2.3.0 current. V4 — the 72-hour ack auto-refund rule is real. V5 — PAD size limits: each fast-follow/on-demand pack max 512 MB; all install-time packs combined max 1 GB; all packs in one AAB max 2 GB; max 50 packs. V7 — all API names real (`purchases.subscriptionsv2.get`, `purchases.voidedpurchases.list`, `decodeIntegrityToken`, `setCloudProjectNumber`, `AssetPackStatus.WAITING_FOR_WIFI`, Slow Test Cards, RTDN `testNotification`). Pack 9 says "SHA-pinned actions" — aligned with Glenn's SHA-pin decision, where set #42's Pack 9 CI gate was broken three ways.

**Corrections — do not take the book's word:** C1 — PAD's 512 MB per-pack ceiling is NEVER STATED, and it breaks Prompt 4 for LexiForge's real tiers (LITE 491 MB fits; BALANCED 1,117 MB needs a 3-way split; PRO 2,105 MB exceeds the 2 GB all-packs cap — PAD cannot carry PRO at all). C2 — the Billing Library version floor is never stated (0.5.5 bundles Billing 8.0.0; Billing 7 died 31 Aug 2026, extension 1 Nov 2026 also passed). C3 — Pack 8 merges two apps' payloads into one pack ("141 MB Whisper / 137 MB lexicon" — Whisper lives in Tagger, the lexicon in LexiForge; no single app ships both; printed filename `ggml-base.bin` vs Tagger's actual `ggml-base.en.bin`). C4 — PAD is Play-only; the book never says so — on a sideloaded/FOSS build the asset packs are simply not delivered and the app must keep its HTTP downloader. C5 — the book never mentions the `store_asset_packs` Flutter plugin (0.1.0, wraps `asset-delivery-ktx` 2.3.0); the hand-rolled 30-line MethodChannel is presented as the only Flutter path, it isn't. C8 — Packs 5/6/7 assume a backend that exists nowhere in Glenn's program (no RTDN endpoint, Pub/Sub topic, Play service account, or server). C9 — Pack 6's subscription state machine is INCOMPLETE: `PENDING` and `PENDING_PURCHASE_CANCELED` are missing from the ACCESS_MAP; a `PENDING_PURCHASE_CANCELED` notification must map to access OFF. C10 — Pack 4's "14-day grace" and "<5 ms" boot cache are book policy, not Play rules; and `flutter_secure_storage` on Android sits on EncryptedSharedPreferences, which Google has deprecated (DataStore + Tink + Keystore) — unmentioned. C11 — Pack 7's "±2–5 min" token-freshness window is guidance, not an API rule.

**Closes three open matrix gaps:** the #1 gap (Flutter billing path — set #42 was Kotlin-native throughout), the Play backend RTDN + Integrity server-decode gap, and the Play Asset Delivery gap.

**Decisions:** D1 monetize at all? D2 lifetime unlock vs subscription? D3 RTDN backend stack: FastAPI (Prompt 2) or the Pathfinder hub (TS/Node — hub has zero Play/MCP surface today and its own DNS-rebinding hole to fix first)? D6 Integrity gate scope (checkout/unlock only, or all sensitive calls — needs a Cloud project + Play Console linkage first; the debug/sideload bypass must be decided before any gate ships, sideloaded builds must not lock out Glenn's own testing). D8 offline cache shape: adopt Pack 4's HMAC-signed entitlement cache for whichever app bills first.

**Notes:** `~/workspace/research_notes/flutter-play-billing-rtdn-integrity-pad-master-handbook-notes.md`

## v1.1 (6 Dec 2026) — Patched

Exactly **3 change sites**, all on Pack 8's page; everything else is byte-identical to v1.0, and the v1.0 findings stand as filed.

- **C1 partially fixed — ceilings now printed.** Pack 8's page now states the PAD ceilings: 512 MB per pack, 2 GB all-packs cap. The per-pack ceiling that broke Prompt 4 for LexiForge's real tiers is no longer unstated; the 2 GB total was already in the v1.0 README tier table.
- **C3 partially fixed — filename fixed.** Pack 8's module is now `pack_whisper_base` with the filename `ggml-base.en.bin` (was `ggml-base.bin`). Still wrong: the single module still merges two apps' payloads (141 MB Whisper is Tagger's, 137 MB lexicon is LexiForge's) — do not copy verbatim.
- **C2 still wrong, AND the floor has moved (C13).** The Billing floor is still never stated in-book — and the v1.0 notes' claim "0.5.5 wraps Billing 8.0.0" is withdrawn: `in_app_purchase_android` 0.5.5 now wraps **Billing 9.1.0**, with the Billing 8 enforcement deadline moved to **31 Aug 2028**. Verify the floor live before citing it.
- **C14 — the 1 GB install-time combined cap is dropped.** v1.1 drops the install-time combined cap v1.0 stated; the binding install-time figure is restored in the README tier table per D11 (the v1.0 V5 limits line stands: each fast-follow/on-demand pack max 512 MB; all install-time packs combined max 1 GB; all packs in one AAB max 2 GB; max 50 packs).
- **C9 still wrong — highest-value open fix from this book (D14).** Pack 6's subscription state machine still misses `PENDING` and `PENDING_PURCHASE_CANCELED` (latter must map to access OFF). Only matters once billing exists (D1).
- **Pins re-verified live 6 Dec 2026:** `in_app_purchase` 3.3.1, Play Integrity 1.6.0, `asset-delivery-ktx` 2.3.0 — all still latest. This remains the only 10-pack in the program with zero stale version pins.
- **New decisions D11–D14** (see notes); **delta track**, not a full re-audit.

**Placement note:** `docs/` is gitignored in this repo (`.gitignore:194`); the PDF and this README were force-added with `git add -f`.

## Play Billing & Store Release Engineering Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 5 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `play_billing_release_complete_masterbook_4_eitb.pdf` — Play Billing & Store Release Engineering Complete 10-Pack Masterbook, all 10 packs, 14 pp (Pack 10 sits first in the PDF file order, then Packs 1–9). Packs: 1 PBL 9.1 Core & Products; 2 Ack, Pending & Restore; 3 Offline Entitlements & Flavors; 4 Subscriptions & RTDN; 5 Play Integrity API; 6 App Signing & AAB Hygiene; 7 R8, Symbols & 16 KB / API 36; 8 Tracks, Vitals & Auto Backup; 9 Billing QA & Release CI; 10 Gallery, Decoder & Index (4 blueprints, 22-row decoder, 3 prompt templates, Top 8 Golden Rules).

Fit here, light-medium: Pack 7 AAR pins are already handled in-repo (forced pins for ML Kit / CameraX artifacts whose bundled .so files are 16 KB-aligned, with a comment naming the 4 KB offenders libbarhopper_v3.so, libimage_processing_util_jni.so). No Flutter billing path in the book (in_app_purchase / in_app_purchase_android pinning is not in it — needed for Tagger/Vision/Recovery).

Corrections: C5 — Feb 1, 2027 16 KB date VERIFIED against Google's official page-size guide — but Google has moved this date before, so re-check Play Console before release. C11 — no release.yml in any repo's own workflows; no bundleRelease in any CI. C4 — Pack 9's CI gate is broken three ways, do not copy verbatim. C13 — Pack 4 (RTDN) and Pack 5 (Integrity server-decode) have no backend to run on.

Decisions for Glenn: D2 signing route (upload key + CI secret vs Azure Trusted Signing ~$10/mo vs SignPath free for OSS — still open; no keystore exists anywhere); D3 release.yml adoption order (token-blocked, draft-from-here, Glenn applies).

Working notes (tuned to this repo): `~/workspace/research_notes/play-billing-release-master-handbook-notes.md` (338 lines) on Phoenix's side.
