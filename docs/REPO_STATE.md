# Recovery-for-All — repo state snapshot (8 Dec 2026, round 3 complete)

Snapshot date: 8 Dec 2026. Generated from live GitHub state (`gh api` /
`gh pr list`) on 8 Dec 2026; main verified at the SHA below.

## Head

- **Main:** `b8985af68cd3ae422c32a5ce20b7f7fccd272ba9`
  ("feat(ui-polish): raid hit feedback, dresser atlas icons, map-pin legend, reduce-motion gates, deniedForever fail-soft-once (#167)")
- **Default branch:** `main`
- **Local clone:** `~/workspace/recovery-prs/repo`
- **Open issues:** 4 (#132, #133, #134, #136 — all flake/tracking, see below)

## Open PRs — 4

### State handoff (1)

| PR | Branch | Title | State |
|----|--------|-------|-------|
| #139 | `docs/state-handoff-2026-12-07` | docs(state): VM-side state handoff — triage snapshot (main 9328a69) | DRAFT — stale, draft only, do not merge |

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

## Merged since the last snapshot (8 Dec, `31298b7`) — #158 refresh + round 3 (18 merges)

### Snapshot refresh (main `31298b7` → `0fa7641`)

| PR | Merge SHA | What |
|----|-----------|------|
| #158 | `0fa7641` | docs(state): refresh REPO_STATE snapshot — Wave 2 complete (8 Dec 2026) |

### Round 3 — coordinator run (main `0fa7641` → `0577222`, 13 merges)

| PR | Merge SHA | What |
|----|-----------|------|
| #143 | `2604e81` | REA: growth stages + deterministic tree widget (Grove clean-room) |
| #144 | `44894f3` | REA: habit-strength score wired into quest streak (Loop clean-room) |
| #166 | `f599bfb` | fix(test): seed both prefs stores in test setUp — fixed main-red #1 (habit-strength test-isolation leak) |
| #159 | `59683b1` | docs(cognitive-root): add soul/intent/memory/brain repo-root files (4-file foundation, adapted from Vision-Engine PR #47) |
| #160 | `97f3000` | x-m2: use MediaQuery.sizeOf in companion guide overlay |
| #161 | `57b58e5` | fix(rules): T5 sponsor relay nested rules, parent diff guard, SOS lock-screen visibility |
| #162 | `36815dc` | docs(m18): refresh handoff + ledger to main 44894f3 / Drift v19; correct RP-05a/b, RP-01/02/03 + REA rows, README ledger contradiction, UI-UX counts |
| #140 | `547aca9` | REA: download dedup by model id (PocketPal, steal #7) |
| #164 | `86a272b` | P19 (X-M19): integration-test perf harness + release build gate |
| #169 | `9cd1a72` | recon2: primitives adoption + centralized theme (U7/U9/T1) |
| #165 | `e767a6a` | fix(crypto): fail-closed legacy journal rows; PIN wraps master key; key rotation (T3 + T5-crypto) |
| #171 | `fe70fb4` | feat(qa): Q14 clock injection — local Clock/TimerFactory seam (QA-A5, QA-A12, C-m3, C-m4, D-m4) |
| #163 | `0577222` | P24 (x-m12): move heavy main-isolate work to Isolate.run |

### Round 3 — continuation (main `0577222` → `b8985af6`, 5 merges)

| PR | Merge SHA | What |
|----|-----------|------|
| #173 | `462cdfd` | fix(test): isolate decrypt expectation follows T3 fail-closed legacy reads — fixed main-red #2 (stale test literal from the #163/#165 latent conflict) |
| #168 | `5f98491` | fix(hygiene): dispose outbox coordinator, SOS care-alert at all sites, invariant 8/9 + 3D labels (T2+T6) |
| #170 | `8f502ae` | feat(sync): outbox is multi-producer now (M6 residual; + ProviderScope wrap commit `24bc02fc`) |
| #172 | `f6eab62` | nav/focus/routing: U5 refresh + double-back, U8 keyboard/focus, U11 replay + guard, U15 pageRoute (recon3; rebased onto post-#170 main) |
| #167 | `b8985af` | feat(ui-polish): raid hit feedback, dresser atlas icons, map-pin legend, reduce-motion gates, deniedForever fail-soft-once (rebased onto post-#172 main) |

Handbooks on main now: 20 PDFs under `docs/handbooks/` (the previous
snapshot's "21" was a miscount, corrected by the 8 Dec masterbook
re-check — verified live via the recursive tree at `b8985af6`).
`docs/handbooks/README.md` is 53,842 bytes.

## Loop status

- **Round 3 reconciliation COMPLETE (8 Dec 2026).** 18 merges (13
  coordinator + 5 continuation), main `0fa7641` → `b8985af6`. Main was
  RED twice during the round (habit-strength test-isolation leak, fixed
  by #166; the #163/#165 latent conflict, fixed by #173) and is GREEN
  at close — Flutter Quality Gates + Android, both success on
  `b8985af6`. Standing merge rule unchanged: both CI jobs green on the
  PR head + MERGEABLE/CLEAN, drafts marked ready first, SQUASH, verify
  merge + SHA before pruning. See
  `~/workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md`
  (local spec, not in the repo).
- **4-file foundation ON main (#159, `59683b1e`).** `soul.md`,
  `memory.md`, `intent.md`, `brain.md` at the repo root, adapted from
  Vision-Engine PR #47's pilot (not copied).
- **Masterbook re-check (8 Dec ~09:58 CST): NEEDS-UPDATE, NEED-NEW
  none.** Drive unchanged (64 sets + 1 zip, no new sets). 20 PDFs on
  main, 0 open handbook PRs. Update items: Local AI 4-pack errors (no
  corrected Drive version — rebuild on Drive), QA v1.2 contradicts D15
  (rebuild as D15-conformant), SQL README + AGENTS.md still say v18
  (schema is v19), no QA run attests current main, OSS v1.2 C1/C3 +
  Flutter Play Billing v1.1 C2/C3 in-book errors (errata already in the
  README). No handbooks placed in round 3.
- **Masterbook buildout CLOSED 6 Dec 2026** — 60 sets across 13 repos,
  zero book-sized Matrix gaps left. "Place them all" (Glenn, 8 Dec
  ~00:15 CST) is complete in this repo: every named set placed.
- **Laptop handoff (round 3):**
  `~/workspace/recovery-prs/laptop-handoff-round-3-2026-12-08.md` —
  workflow patches, Moto G / device legs, and Glenn's decisions (§1–§3).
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
- **REA auto-copy final report — still owed.** All 13 builders finished
  7 Dec ~22:12 CST; the coordinator's full final report handoff has not
  arrived. Its remaining open drafts (#140/#143/#144) are all merged now.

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
  `~/workspace/recovery-prs/recon2-workflow-patches/` + WEB-CI-1/2
  patches (canonical order P10 → P11 → P7 → P6 → P8 → P9 → P5 → P15 →
  P18a → P19 → P19b → Q2-DRAFT → Q23 → WEB-CI-1 → WEB-CI-2) + the X-M19
  CI half as a drafted patch + `ci-gate-completeness.patch`. The token
  cannot push `.github/workflows/*`; Glenn applies them via
  browser/laptop. Two WEB-CI flags for Glenn before applying (Node 20 vs
  22/24; WEB-CI-2 vs P8 pin collision).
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
