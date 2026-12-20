<!-- Genesis: new file, 8 Dec 2026 — Recovery-for-All repo-root cognitive file, 4-file protocol (Vision-Engine PR #47 model). -->
# memory.md — Recovery-for-All

**What this file is.** Recovery-for-All's repo-root cognitive file under
the 4-file Cognitive Root Protocol. A compact snapshot of verified state:
main SHA, test counts, open audit items, hardware quirks, post-mortems.
Updated post-merge or on a milestone — not on every PR. Distinct from
the Codex Brain skill and from the Drive/SQLite Codex store. If this
file disagrees with `RULES.md`, `RULES.md` wins.

**Snapshot date:** 8 Dec 2026. Main verified live 8 Dec 2026 (morning CST).

**For changing state, read `docs/REPO_STATE.md`** (on main, refreshed
by PR #158). Open-PR states, CI results, and the decision list go stale
within hours; they live there, not here. This file carries only the
slow-moving facts.

## Verified main

- Main: `44894f3` — "feat(quests): habit-strength score wired into
  quest streak (REA clean-room) (#144)", squash-merged 8 Dec 2026.
  Wave 2 closed at `0fa7641` ("docs(state): refresh REPO_STATE
  snapshot — Wave 2 complete (8 Dec 2026) (#158)", merged 8 Dec 2026
  06:40:41 CST under Glenn's auto-merge order, CI run 48060585730,
  both jobs SUCCESS on head `9f0c7fa`); since then #143 (REA growth
  stages) merged as `2604e81` and #144 merged as `44894f3`.
- Wave 2 complete: batch 1 (13 merges), batch 2 (7 merges), #135, and
  all 11 remaining handbook placements on main. 20 handbook PDFs under
  `docs/handbooks/` (live-tree count at `44894f3`; `REPO_STATE.md` says
  21 — off by one, to be corrected at the next refresh).
  `docs/handbooks/README.md` is 53,842 bytes.
- Masterbook re-check 8 Dec ~10:00 CST: **NEEDS-UPDATE, NEED-NEW
  none** (Drive unchanged 64 sets + 1 zip; 0 open handbook PRs).
  6 items: Local AI 4-pack errors; QA v1.2 vs D15; SQL README /
  `AGENTS.md` v18 staleness vs v19 schema; QA run attestation of
  current main missing; OSS v1.2 C1/C3; Flutter Play Billing v1.1
  C2/C3. Top 3: rebuild Local AI + QA books on Drive, fix v18→v19
  prose + land a QA run for current main.
- App: Flutter 3.47.7, `recovery_for_all` 1.0.4+10004, Drift schema v19,
  `flutter analyze` must stay at zero issues; Python gates
  (`verify_no_hardcoded_colors.py`, `verify_invariants.py`) standing.
- **Note — stale line in `AGENTS.md`:** it still says "Drift schema is
  at v18" in the gotchas section. The live schema is **v19** (PR #123,
  `circle_outbox_entries.attempt_count`; `REPO_STATE.md` confirms v19).
  `RULES.md` §3 still says v13 and is older still. Trust `REPO_STATE.md`
  + the migration blocks in `lib/database/recovery_database.dart`, and
  fix the stale lines when a lane touches those files — do not cite
  them as current.

## Test counts (verified)

- Full suite ~1,613 passed, 2 skipped, 0 failures (8 Dec, #135 merge
  record; the one recurring failure class is the #133 PIN-timeout
  flake under host load, never a code defect).
- Line coverage 58.18% (20,329/34,940 lines, PR #157). Branch coverage
  is NOT measurable from `flutter test --coverage` (`lcov.info` has 0
  `BRDA` records — Dart emits line data only).
- Q2 model-accuracy test SKIPS everywhere (no
  `libtensorflowlite_c-linux.so` on Linux hosts incl. CI). Model
  measured anyway (Python + LiteRT 1.4.0): 51/58 = 0.879 accuracy,
  above the 0.50 floor. Floor decision is Glenn's (open).
- CI is two jobs: Flutter + Atlas. Both must be green on the PR head
  before any merge. A green CI run on a Dart/Kotlin PR proves the host
  half only — the laptop Flutter/Gradle/device gates are the acceptance
  authority for device behaviour.

## Open PRs (5, all drafts — verified live 8 Dec 2026)

| PR | Branch | State |
|----|--------|-------|
| #140 | `rea/download-dedup` | REA clean-room draft (PocketPal, steal #7) |
| #139 | `docs/state-handoff-2026-12-07` | State handoff, stale (main `9328a69`) |
| #56 | `fix/manifest-permissions` | Device-gated; stays open even if CI-green |
| #54 | `fix/sqlcipher-enforce-all-platforms` | Device-gated; stays open even if CI-green |
| #4 | `security/sos-care-alert-consent-and-nested-rules-20261111` | Never merges (content ported by #68) |

Merged since Wave 2 closed (`0fa7641`): #143 (REA growth stages,
`2604e81`), #144 (REA habit-strength, `44894f3`).

## Open issues (4, all flake/tracking)

| Issue | What |
|-------|------|
| #132 | [tracking] SQLCipher-conditional skips in `play_store_upgrade_preservation_test` |
| #133 | [flake] PIN-timeout: journal_crypto + play-store PIN cases time out at 30 s under host load |
| #134 | [flake] GGUF disk-budget: `gguf_services_test` cases fail under host load / disk exhaustion |
| #136 | [flake] schema_migration backup-export/quick_check case times out at 30 s under host load |

Do not weaken any timeout; fixes belong to the issue owners.

## Open audit items

- **Play Billing audit NOT RECONCILED** (2 MAJOR, 7 minor, 1 info).
  FP-M1: PAD cannot carry real payloads (4,583 MB catalog vs 2 GB
  cap). SOS must never be gated fail-closed on an Integrity verdict.
- **Invariant-9 gate bug verified in code — fix PR not built.**
  (Recorded in fleet memory, 8 Dec 2026; verify against
  `tools/verify_invariants.py` before citing the shape.)
- **Q2 LiteRT `.so` build pending** — detached source build under
  `~/workspace/recovery-prs/q2-so-probe/`; promote only if the build
  produces the `.so` AND the test executes and passes locally.
- **uuid@9.0.1 / firebase-admin 14 — specced, not built** (major bump
  of a privileged script, Glenn's call).
- **12 workflow patches drafted, Glenn applies** (token cannot push
  `.github/workflows/*`).
- Sound areas — do not re-litigate without new evidence: Drift
  migration discipline (v1→v19 chain tested on populated DBs);
  SQLCipher-on-all-platforms direction; SAF-only GGUF store; the
  fellowship handshake proving presence-not-identity; the 14-invariant
  gate set (with its documented known gaps — read them in `AGENTS.md`
  before trusting a gate blindly).

## Hardware quirks

- **Moto G 5G (2025, Android 16)** — the target device. Device legs
  owed: GGUF T1/T2/T7 + D13/D14 checks; splash cold-start gate (API 31+
  + pre-31); PWA install appearance; #54/#56 checks; SOS rules
  deployment; Q19 ADB smoke run; on-device pass of each D1–D4 flow.
- **BLU B160V (BLU View 5), serial `7040016025040287`, Android 14 /
  API 34** — USB-connected to Glenn's laptop. Most device evidence so
  far is B160V (UI/UX phases 0–17 device-verified on B160V + Moto G).
- **This VM has no Java/Android SDK and no device.** Flutter/Gradle
  gates cannot run here. Flutter 3.47.7 exists at
  `~/workspace/flutter-sdk/flutter/bin/flutter` on the VM, but the
  gates that matter run on Glenn's laptop. Kotlin API-signature errors
  are caught only by CI here (PR #146's `buildTreeDocumentUri` fix is
  the standing example).
- `/tmp` on this VM is wiped mid-task and nearly full — keep working
  files under `~/workspace/`, never `/tmp`. `flutter test` needs
  `TMPDIR=~/workspace/...` + `--concurrency=1` on this loaded VM.
- **PowerShell 5.1 corrupts UTF-8.** Never round-trip source through
  `Get-Content | Set-Content`. Use the file tools, or Python with
  `io.open(..., encoding='utf-8', newline='\n')`.
- **Python is 3.14 → no TensorFlow wheels.** Coach-model training uses
  an isolated env: `python -m uv venv .venv-tf --python 3.12`.

## Post-mortems (durable lessons, earned the hard way)

1. **A missing release keystore USED TO silently produce a
   DEBUG-signed release.** Fixed and gated (invariant 14), but the
   manual signer check is still required: `jarsigner` is not on `PATH`
   (it lives at `C:\android\Android Studio\jbr\bin\jarsigner.exe`), and
   "it built and it verified" does not prove the upload key was used.
   A self-signed upload key always prints a harmless PKIX warning
   alongside `jar verified.`
2. **Prove an artifact contains the current code; do not assume it.**
   Grep a string literal unique to the new code inside the AOT blob
   (e.g. `PRAGMA table_info(` inside `base/lib/arm64-v8a/libapp.so` in
   the signed `.aab`).
3. **A versionCode is spent per track, not per project — RETRACTED
   loudly, in place.** An earlier lesson claimed project-wide spend and
   talked Glenn out of versionCode 10 for a production release. Wrong:
   Play's constraint is per track; promotion reuses the versionCode.
   Never write a numbered "lesson" from a plausible mechanism — state
   the observation *and* its source, or do not write it down.
4. **A comment describing a fix is not the fix.** The constellation 3D
   one-way door shipped *and* was documented-as-fixed in the same file,
   in prose directly above the wrong line. Pair every behavioural claim
   with a gate or a test.
5. **The fellowship handshake bug shipped past the regex.** `'$role.wire|$alias|$nonceA'`
   rendered literally — every leg signed an identical string — and
   invariant 7's regex cannot be widened to catch it (`'$modelId.gguf'`
   is the same token shape and is correct code). Coverage comes from
   asserting the **exact** signed string, not from a pattern. Do not
   "fix" that regex.
6. **A resource referenced only by name from Dart does not exist to
   the resource shrinker.** `--release` shrinking deletes it; the build
   compiles, installs, launches, and only fails on the device. Anything
   reached by a runtime name lookup needs a `tools:keep` in
   `res/raw/keep.xml` **and** verification against the built artifact.
7. **Never XML-escape a `--` inside a comment.** Android's resource
   parser rejects it fatally at `parseReleaseLocalResources`.
8. **Never chain a branch delete after a merge.** Prune only after
   confirming the merge succeeded, as a separate step. (Fleet-wide
   lesson, 4 Dec 2026.)
9. **Never merge on a fabricated padded SHA.** Copy SHAs verbatim from
   tool output only. (Fleet-wide lesson.)
10. **Handbook PRs collide on `docs/handbooks/README.md`.** Only the
    first merges cleanly; the rest need rebase + cumulative README
    handling. That is the known pattern, not a new problem.
11. **Draft PRs cannot merge via the API.** Mark ready first
    (`gh pr ready N`), then squash-merge.
12. **`docs/` is gitignored in this repo** (`.gitignore:198`). Files
    under `docs/` are force-added (`git add -f`), as with the handbook
    PRs. The four root files in this protocol are NOT under `docs/`,
    so they need no force-add.

## Decisions still Glenn's (do not settle in a PR body)

- **Flutter D1 — monetize at all? OPEN.** C9 PARKED until D1. If yes,
  D2 is a one-time lifetime unlock, not subscriptions.
- **D2 signing route — OPEN. D3 release.yml adoption order — OPEN.**
- **#116 maskable background** — builder chose the icon's own slate
  `#343E48`; Glenn can flip to BrandZoom `#0B5CFF` in one line.
- **Q23 coverage floor/ratchet — OPEN.** Line coverage 58.18%;
  branch coverage is not measurable from `flutter test --coverage`.
- **GGUF spec values (Glenn can change, do not change in a PR):**
  D13 stale lease = 30 days; D14 free-space gate = 2× model size.
- **Q2 floor 0.50** — leave until the test executes in CI.
- **uuid@9.0.1 / firebase-admin 14** major bump of a privileged
  script. **12 workflow patches** (Glenn's browser/laptop step).
- **License call** — MIT on file vs earlier proprietary claim;
  owner/legal review pending (D0-01 keeps MIT untouched meanwhile).
- Full decision list with options: `docs/REPO_STATE.md` +
  `docs/decisions/masterbook-closeout-2026-12-06.md`.

## Standing rules (pointers, not copies)

- Shared GGUF store: `Documents/.Sovereign_GGUFs` via SAF, never
  storage root. D13 = 30 days, D14 = 2× model size (Glenn's values).
- Merge rule: both CI jobs green on the head + MERGEABLE/CLEAN,
  drafts ready first, squash-merge, prune after confirming, red stays
  open.
- Shell discipline: no shell mid-plan; the end-of-plan gate batch runs
  once, batched, at the end. See `AGENTS.md` + `brain.md`.
- GHC-001 Genesis header on new source files. Full code only, no TODO
  stubs. Explicit-path commits only.
