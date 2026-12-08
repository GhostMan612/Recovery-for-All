# Recovery-for-All — repo state snapshot (8 Dec 2026, Wave 2 complete)

Snapshot date: 8 Dec 2026. Generated from live GitHub state (`gh api` /
`gh pr list`) on 8 Dec 2026; main verified at the SHA below.

## Head

- **Main:** `31298b71ace661008656a6d300a2da37ec2d306f`
  ("docs(handbooks): add Play Billing & Store Release 10-Pack Masterbook (#104)")
- **Default branch:** `main`
- **Local clone:** `~/workspace/recovery-prs/repo`
- **Open issues:** 4 (#132, #133, #134, #136 — all flake/tracking, see below)

## Open PRs — 7

### REA clean-room drafts (3)

| PR | Branch | Title | State |
|----|--------|-------|-------|
| #144 | `rea/habit-strength` | REA: habit-strength score (Loop clean-room, steal #20) | DRAFT |
| #143 | `rea/quest-growth` | REA: growth stages + deterministic tree widget (Grove clean-room, steal #17/#18) | DRAFT |
| #140 | `rea/download-dedup` | REA: download dedup by model id (PocketPal, steal #7) | DRAFT |

### State handoff (1)

| PR | Branch | Title | State |
|----|--------|-------|-------|
| #139 | `docs/state-handoff-2026-12-07` | docs(state): VM-side state handoff — triage snapshot (main 9328a69) | DRAFT |

### Device-gated code drafts (2)

| PR | Branch | Title | State |
|----|--------|-------|-------|
| #56 | `fix/manifest-permissions` | fix(manifest): declare CAMERA + POST_NOTIFICATIONS; request camera permission before QR scan | DRAFT — device-gated, stays open even if CI-green |
| #54 | `fix/sqlcipher-enforce-all-platforms` | fix(db): enforce SQLCipher on all platforms (M8) | DRAFT — device-gated, stays open even if CI-green |

### Never merges (1)

| PR | Branch | Title | State |
|----|--------|-------|-------|
| #4 | `security/sos-care-alert-consent-and-nested-rules-20261111` | security(draft): consent-gate SOS records and authorize bounded nested alerts | DRAFT — never merges (content ported by #68) |

## Open issues — 4

| Issue | Title |
|-------|-------|
| #132 | [tracking] SQLCipher-conditional skips in play_store_upgrade_preservation_test (one fires per run) |
| #133 | [flake] PIN-timeout: journal_crypto + play-store PIN cases time out at 30 s under host load |
| #134 | [flake] GGUF disk-budget: gguf_services_test cases fail under host load / disk exhaustion |
| #136 | [flake] schema_migration backup-export/quick_check case times out at 30 s under host load |

## Merged since the last snapshot (6 Dec, `8288edf`) — Wave 2 batch 1, batch 2, #135, handbook wave

### Wave 2 batch 1 (main `8288edf` → `fe86289`, then #130)

| PR | Merge SHA | What |
|----|-----------|------|
| #117 | `874c884` | REPO_STATE refresh |
| #119 | `e2539c8` | Geo/MapLibre v1.2 Masterbook (sibling placement) |
| #101 | `c5edde0` | Git/CI-CD 10-Pack Masterbook |
| #102 | `e94811a` | Testing/QA 10-Pack Masterbook v1.2 |
| #118 | `da374cf` | QA guards Q11+Q12+Q13+Q15+P-RT-7 (Q11 BREAKING: old codes no longer validate) |
| #122 | `411a616` | Offline Backup/Restore 10-Pack Masterbook (sibling placement) |
| #123 | `dcfaa88` | Dart P21+P22+P23+P25 hygiene (schema v19, `circle_outbox_entries.attempt_count`) |
| #121 | `e747e0d` | SQL 10-Pack Masterbook (sibling placement) |
| #120 | `3266aac` | On-Device AI 10-Pack Masterbook (sibling placement) |
| #125 | `d6e589a` | Dart P5+P10+P11 adaptive |
| #124 | `add22c9` | Dart P6+P3+P4 perf-core (P6 owns the 50 MiB imageCache cap) |
| #129 | `87c5ed9` | QA Q4+Q5 (`clientForTesting` seam unblocks Q9) |
| #128 | `0ce7210` | QA Q1+Q3+Q2 (Q2 model-accuracy test SKIPS everywhere — no `libtensorflowlite_c-linux.so` on Linux hosts incl. CI; model 51/58 = 0.879 under LiteRT 1.4.0; floor stays 0.50) |
| #127 | `5a543e0` | Dart P13+P20+P29a (SOS trio → `flutter_secure_storage`) |
| #126 | `fe86289` | Dart P7+P8 data-layer (Drift background isolate + atomic writes) |
| #130 | `bcd4319` | Dart P16+P17+P18 PR B test-hygiene — 4 golden baselines regenerated per Glenn's call (option 1); ±1 LSB JPEG-decode noise only, no tolerance change |

### Wave 2 batch 2 (main `bcd4319` → `87381d1`)

| PR | Merge SHA | What |
|----|-----------|------|
| #137 | `9328a69` | QA Q18+Q19+Q20+Q21 process (quarantine policy, ADB smoke script, rotation coverage, D15 device-result records) |
| #141 | `1774f12` | Residuals: #113 fingerprint, D1 cap, D3 enum, D4 back, engines floor, M4 ordering |
| #145 | `01148b8` | Splash Layer 2: Android 12+ SplashScreen API (core-splashscreen 1.0.1, `installSplashScreen`, v31 themes → `Theme.SplashScreen`) |
| #146 | `848f894` | GGUF hardened shared path D9–D14 (EXTRA_INITIAL_URI hint, doc-ID resolution, grant-recovery, models.json hardening, lease/refcount deletion guard, missing-model scan, 2× free-space gate, onboarding copy) |
| #155 | `372f963` | QA Q7+Q8+Q9 race + soak tests (handshake, GGUF, outbox, tile, journal) |
| #156 | `80b8590` | Prefs-seams P26+P28 (migrate prefs to `SharedPreferencesAsync`; plugin bridge seams) |
| #157 | `87381d1` | QA Q17+Q22+Q23 (PIN/crypto split, GGUF static-state resets, line-coverage baseline 58.18%) |

### React minors + handbook wave (main `87381d1` → `31298b7`)

| PR | Merge SHA | What |
|----|-----------|------|
| #135 | `f3162d3` | React P-RT-5 quest persist rollback + P-RT-6 shared SOS phone validator + P-RT-8 rules-matrix timeout (P-RT-5 test store migrated to `SharedPreferencesAsync`) |
| #98 | `a3fc68f` | Dart/Flutter 10-Pack Masterbook |
| #149 | `d96b60d` | Kotlin & Android 10-Pack Masterbook |
| #150 | `e5d6b87` | Android Security Hardening 10-Pack Masterbook |
| #151 | `9720471` | Android Gradle KTS, NDK & 16 KB Compliance 10-Pack Masterbook |
| #148 | `3c883aa` | Android Graphics 10-Pack Masterbook |
| #147 | `9e731ae` | Android Background Work, Foreground Services, Sensors & Thermal 10-Pack Masterbook |
| #152 | `72753a5` | Android Sensors, GNSS & CameraX 10-Pack Masterbook |
| #153 | `a9560ea` | Firebase Backend 10-Pack Masterbook |
| #154 | `0a6cac2` | Open-Source Licensing, Commercial Compliance & SBOM Governance 10-Pack Masterbook (v1.2) |
| #105 | `2373721` | Flutter Play Billing / RTDN / Integrity / PAD 10-Pack Masterbook (v1.1 Patched) |
| #104 | `31298b7` | Play Billing & Store Release 10-Pack Masterbook |

Handbooks on main now: 21 PDFs under `docs/handbooks/` (10 pre-existing +
11 placed in this wave). `docs/handbooks/README.md` is 53,842 bytes.

## Loop status

- **Wave 2 reconciliation COMPLETE (8 Dec 2026).** Batch 1 (13 merges),
  batch 2 (7 merges), #135, and all 11 remaining handbook placements are
  on main. Standing merge rule unchanged: both CI jobs green on the PR
  head + MERGEABLE/CLEAN, drafts marked ready first, SQUASH, verify merge
  + SHA before pruning. See
  `~/workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md`
  (local spec, not in the repo).
- **Masterbook buildout CLOSED 6 Dec 2026** — 60 sets across 13 repos,
  zero book-sized Matrix gaps left. "Place them all" (Glenn, 8 Dec
  ~00:15 CST) is complete in this repo: every named set placed.
- **GGUF canonical (Glenn, 6 Dec ~22:13 CST):** shared folder is
  `Documents/.Sovereign_GGUFs` (`/storage/emulated/0/Documents/.Sovereign_GGUFs`)
  for ALL AI apps. Root re-point is cancelled everywhere (PR #131 closed
  unmerged). D9–D14 on main via #146.
- **QA D15 — ADOPTED 6 Dec 2026.** One JSON file per run at
  `docs/qa/runs/<date>_<sha>.json`; status `pass | fail | flaky |
  quarantined`.

## Key open decisions (Glenn's call — specced, never built without it)

- **Flutter D1 — monetize at all? OPEN.** Recovery is a free recovery
  companion; no paid tier exists. Billing is a product decision first,
  code second. If yes, D2 is a one-time lifetime unlock, not
  subscriptions. (See `docs/decisions/masterbook-closeout-2026-12-06.md`.)
- **Flutter C9 — PARKED until D1.** Pack 6 subscription state machine
  misses `PENDING` / `PENDING_PURCHASE_CANCELED` (latter must map to
  access OFF).
- **D2 signing route — OPEN. D3 release.yml adoption order — OPEN.**
- **#116 maskable background** — builder chose the icon's own slate
  `#343E48`; Glenn can flip to BrandZoom `#0B5CFF` in one line.
- **Q23 coverage floor/ratchet — OPEN.** Line coverage 58.18%
  (20,329/34,940 lines); branch coverage is NOT measurable from
  `flutter test --coverage` (`lcov.info` has 0 `BRDA` records — Dart
  emits line data only). Floor/ratchet needs a different approach.
- **GGUF spec values (Glenn can change, do not change in a PR):**
  D13 stale lease = 30 days; D14 free-space gate = 2× model size.
- **Decision-gated, spec-only:** Dart P9/P12/P14/P27/P29b; Git
  P12/P13/P14; QA Q6/Q16; React P-RT-10; Play Billing P-PB-1/2/3/5/6/9;
  Flutter P-FP-2–P-FP-6.

## Live catches / open gaps

- **Flakes tracked, not fixed:** #133 (PIN timeout), #134 (GGUF
  disk-budget), #136 (schema_migration timeout) — all 30 s timeouts
  under host load; #132 tracks the SQLCipher-conditional skips. Do not
  weaken any timeout; fixes belong to the issue owners.
- **Q2 LiteRT `.so` build — pending.** A detached source build is (or
  was) running under `~/workspace/recovery-prs/q2-so-probe/` to produce
  `libtensorflowlite_c.so` exporting `TfLiteInterpreterCreate`, so the Q2
  model-accuracy test can execute instead of skipping. Draft patch:
  `q2-tflite-lib.DRAFT.patch`. Promote only if the build produces the
  `.so` AND the test executes and passes locally.
- **Workflow patches — drafted, Glenn applies.** 12 patches under
  `~/workspace/recovery-prs/recon2-workflow-patches/` (canonical order
  P10 → P11 → P7 → P6 → P8 → P9 → P5 → P15 → P18-A → P19 → P19b → Q2 →
  Q23). The token cannot push `.github/workflows/*`; Glenn applies them
  via browser/laptop.
- **Device legs owed (Moto G, Glenn-side):** GGUF T1/T2/T7 + D13/D14
  device checks; splash cold-start gate (API 31+ + pre-31);
  PWA install appearance; #54/#56 device checks; SOS rules deployment
  (owner-authorized step from #68); Q19 ADB smoke script device run;
  on-device pass of each D1–D4 flow.
- **uuid@9.0.1 / firebase-admin 14 — specced, not built**
  (`~/workspace/recovery-prs/residuals-lane-report-2026-12-07.md` §S1):
  firebase-admin → ^14.5.1 + modular moderator-claims script + uuid ≥
  11.1.1 (GHSA-w5hq-g745-h8pq / CVE-2026-41907); major bump of a
  privileged script, Glenn's call.

## Notes

- `docs/` is gitignored in this repo (`.gitignore:198`). Files under
  `docs/` are force-added (`git add -f`), as with the handbook PRs.
- App: Flutter 3.47.7, Android-first, offline-first addiction-recovery
  companion. Drift schema v19. `flutter analyze` must stay at zero
  issues; the Python gates (`verify_no_hardcoded_colors.py`,
  `verify_invariants.py`) are standing.
