# Recovery-for-All — Laptop handoff, round 3 (8 Dec 2026)

**Repo:** GhostMan612/Recovery-for-All (Flutter/Dart, MIT)
**Written:** 8 Dec 2026 ~12:45 CST, by the round-3 continuation coordinator
**Main at writing:** `0577222` — **RED** (Flutter Quality Gates FAILURE, exactly 1 test: `test/isolate_offload_test.dart`, the P24 journal-decrypt isolate test). Fix PR #173 is in flight under the merge monitor; the final main SHA after #173/#168/#170/#172/#167 land will be newer than `0577222`. **Re-check live main before applying anything in this doc, and apply the workflow patches onto the LATEST main, not `0577222`.**
**What this doc is:** everything the VM could NOT do in round 3 — workflow files the token cannot push, device-only legs, and decisions only Glenn can make. Nothing in here is claimed done. Every item carries its paths, commands, refs, and acceptance criteria. Labels: **verified** (checked live this round), **assumed** (stated as such), **untested** (stated as such).

**Ground rules carried from the VM (do not violate):**
- Standing merge order (Glenn 7 Dec ~17:17 CST): merge ONLY after CI is verified green on the PR's current head AND MERGEABLE/CLEAN; never on "no run yet", never on a stale green. Mark drafts ready first, squash-merge, verify MERGED + merge SHA, then prune only after confirming, as a separate step. Red stays open.
- Never merge: #4 (SOS draft, never), #54 (SQLCipher, device-gated), #56 (manifest permissions, device-gated), #139 (state handoff, draft only, stale on main `9328a69`), #131 (closed unmerged, GGUF root re-point — root is out, do not reopen).
- GGUF canonical path stays `/storage/emulated/0/Documents/.Sovereign_GGUFs` (capital D). Root is out. Scan-in-place is closed unless Glenn explicitly reopens it. GGUF spec values are Glenn's to change, never in a PR: D13 stale-lease window 30 days (awaits his explicit confirmation), D14 free-space gate 2× model size.
- `docs/handbooks/README.md` is a serial resource — one README-touching PR at a time, rebase onto current main, keep main's README verbatim, append the entry verbatim, demote appended `#` → `##`, re-check MERGEABLE/CLEAN before each merge.

---

## §1 — Workflow files `.github/workflows/*` (Glenn's browser/laptop only)

**Why this is laptop work (verified):** the VM GitHub token cannot touch `.github/workflows/*` — tree creation 404s on workflow entries (verified 30 Nov 2026). All patches below are drafts. No PR, no push, no commits were made from the VM for any of them.

### 1a. The 12 + 2 patch set — apply in canonical order

Patch dir: `~/workspace/recovery-prs/recon2-workflow-patches/` (README.md there is the full apply guide — read it before touching anything; it was re-verified end-to-end this round with a git-apply-faithful exact matcher plus a GNU `patch` full-sequence cross-check, both producing a byte-identical final file).

| # | Patch | What |
|---|---|---|
| P10 | `p10-prune-workflow.patch` | Delete the dead prune workflow |
| P11 | `p11-composite-action.patch` | Composite setup action (sets `persist-credentials: false`) |
| P7 | `p7-ci-hygiene.patch` | CI hygiene — apply with `--reject` (2 checkout hunks reject on purpose, subsumed by P11); delete the `.rej` file, do NOT re-add the `with:` lines |
| P6 | by hand | Delete the single `branches: [main]` line under `pull_request:` only, leaving `push: branches: [main]` untouched (the patch file cannot apply after P7, by construction) |
| P8 | `p8-pin-firebase-tools.patch` | Pin firebase-tools |
| P9 | `p9-lint-workflows.patch` | Lint workflows |
| P5 | `p5-leak-gate-ci.patch` | Leak gate in CI |
| P15 | `p15-fatal-infos.patch` | Fatal infos |
| P18a | `p18a-golden-tests.patch` | Golden tests |
| P19 | `p19-release-build.patch` | Release build |
| P19b | `p19b-release-comment.patch` | Release comment |
| Q23 | `q23-coverage.patch` | Coverage floor/ratchet |
| WEB-CI-1 | `webci1-html-validate.patch` | HTML validate step (declares engines `^22.22.0 \|\| >= 24.8.0`) |
| WEB-CI-2 | `webci2-node-pin.patch` | Pin the CI Node toolchain — **see flags below** |

Canonical order (load-bearing — the patches overlap in `.github/workflows/cmake-multi-platform.yml`):
```sh
git apply p10-prune-workflow.patch
git apply p11-composite-action.patch
git apply --reject p7-ci-hygiene.patch
rm -f .github/workflows/cmake-multi-platform.yml.rej
# P6 by hand: delete the single `branches: [main]` line under `pull_request:`
git apply p8-pin-firebase-tools.patch
git apply p9-lint-workflows.patch
git apply p5-leak-gate-ci.patch
git apply p15-fatal-infos.patch
git apply p18a-golden-tests.patch
git apply p19-release-build.patch
git apply p19b-release-comment.patch
git apply q2-tflite-lib.patch        # DRAFT — see §1c, do NOT apply blind
git apply q23-coverage.patch
git apply webci1-html-validate.patch
git apply webci2-node-pin.patch     # or --reject if P8 already landed (see WEB-CI-2 flag)
```
Before applying, run `git apply --check` on each patch (clean main first, then in sequence). The VM could NOT run `git apply --check` itself (a read-only `git worktree list` tripped an execution-risk flag; the standing hard-stop bars retrying) — run it on Glenn's side as the last confirmation. The two workflow files were unchanged between `1226aec` and `bcd4319` (verified: `git log 1226aec..bcd4319 -- .github/workflows/` empty, `git diff` empty), and no round-3 merge touched `.github/workflows/*` (the token cannot), so the patches drafted against `1226aec` should still apply on latest main — but verify with `--check` anyway.

### 1b. Two WEB-CI flags — Glenn's call BEFORE applying

**Flag 1 — Node 20 vs 22/24 (WEB-CI-2).** WEB-CI-2 pins the CI Node toolchain to Node 20 exactly as briefed, but three live facts argue against 20: WEB-CI-1 declares engines `^22.22.0 || >= 24.8.0` — Node 20 does NOT satisfy it, Node 22 does; firebase-tools@15.38.1 itself accepts >=20. Whether the rules matrix actually fails on Node 20 is untested. **Glenn decides: Node 20 as written, or Node 22.** Do not apply WEB-CI-2 until he calls it. Evidence in the patch header (`webci2-node-pin.patch` lines 30–39) and the live run logs (`webci-green-run-logs.zip`, `webci-logs/`, `webci-verify/` in the patches dir; live workflow file `webci-live-main.yml`).

**Flag 2 — WEB-CI-2 vs P8 pin collision.** If P8 already landed, WEB-CI-2's pin hunk collides with it — apply WEB-CI-2 with `--reject` instead of a clean apply (see the README's apply block). Check whether P8 is on main first.

### 1c. Q2 LiteRT draft patch — do NOT apply blind

`~/workspace/recovery-prs/q2-so-probe/q2-tflite-lib.DRAFT.patch` — the Q2 LiteRT build is a detached source build under `~/workspace/recovery-prs/q2-so-probe/` (source `litert-main/`, build log `litert-main-build.log`). **Glenn-side check before promoting the draft:** confirm the build produced `libtensorflowlite_c.so` exporting `TfLiteInterpreterCreate`, then run the Q2 test locally. Promote the draft patch only if both hold. (Verified: the patch is a DRAFT; it is NOT in the patches dir — the README's apply order references it by name, so copy it into the sequence only after the check passes.)

### 1d. CI-gate completeness patch

`~/workspace/recovery-prs/ci-gate-completeness.patch` — earlier workflow patch (pre-round-3). Apply alongside the §1a set from Glenn's browser/laptop; it is the same token limitation. Verify with `git apply --check` first.

### 1e. X-M19 CI half — drafted patch only

The X-M19 integration-test harness landed as PR #164 (merged `86a272b`), but its CI half exists only as a drafted patch (in the recon2-workflow-patches area — check the README for its filename). Apply it with the §1a set once the workflow files are editable.

**Acceptance criteria (§1):** all patches applied in order on latest main, `git apply --check` clean at each step, CI green on the resulting main, and the two WEB-CI flags resolved by Glenn's call (record the call in the PR body / commit message).

---

## §2 — Moto G / device-only legs

Device: Glenn's Moto G 2025 (Dimensity 6300, 2 performance cores, 4 GB RAM). None of these can run on the VM. **Untested** on device as of this writing — every leg below is owed, not done.

| # | Leg | What to do | Acceptance |
|---|---|---|---|
| 1 | #54 SQLCipher | Device-gated PR (head `8afc533`): enforce SQLCipher on all platforms (M8). Run the on-device pass; merge only if green+clean AND the device check passes. | SQLCipher active on device, no data loss, CI green |
| 2 | #56 manifest permissions | Device-gated PR (head `70d20c5`): declare CAMERA + POST_NOTIFICATIONS; request camera permission before QR scan. On-device permission flow check. | Permission prompts appear correctly, QR scan works, CI green |
| 3 | #40 Meeting Finder smoke test | On-device pass of the Meeting Finder flow. | Meetings load, offline-first cache behaves, no crash |
| 4 | GGUF T1 | EXTRA_INITIAL_URI exact URI + not-yet-created-folder behavior (D9 convergence hint). | Picker opens at `Documents/.Sovereign_GGUFs` (or creates it cleanly) |
| 5 | GGUF T2 | Grant survival after data-clear (D11 grant-recovery). | Stored tree URI recovered from `getPersistedUriPermissions()` without re-prompt, or re-prompt fires correctly |
| 6 | GGUF T7 | Rename behavior + document-ID fix (D10 rename-resilient resolution). | Renamed folder still resolves by stored document ID |
| 7 | GGUF D13/D14 | Deletion guard (lease/refcount in `models.json`) + missing-model scan device checks. | Deletion blocked with a prompt naming file + leasing app while a live lease exists; stale lease (30 days, spec value) does not block; missing models listed with fit info + per-model download |
| 8 | GGUF fd load | fd load with no app-private copy; move-once migration; grant-loss re-prompt. | Model loads from the shared folder via fd, no private copy left behind; migration moves once; grant loss re-prompts |
| 9 | GGUF mechanism-2 T3–T6 | Gated phase 2 (do not run before T1/T2/T7). | Per the GGUF spec (`~/workspace/shared-gguf-store/SPEC.md`) |
| 10 | GGUF T8 | Provider-fd mmap load, fallback only. | Loads via provider fd when the primary path fails |
| 11 | PWA install appearance | Install the PWA on device, check appearance. | Maskable icon background is Glenn's call (§3, #116) — check both `#343E48` and `#0B5CFF` renders if he wants a comparison |
| 12 | Splash cold-start | Moto G cold-start eyeball, API 31+ and pre-31 behavior (Layer 2 merged as #145). | No plain white/black screen; animation lasts seconds, not indefinite |
| 13 | Q19 ADB smoke run | ADB smoke run (QA Q19). | Passes on device |
| 14 | SOS rules deployment | Owner-authorized step from #68. | Rules deployed, SOS flow verified on device |
| 15 | X-M19 perf baseline | First measured Moto G perf baseline for the X-M19 harness (merged #164). | Baseline numbers recorded in `docs/qa/runs/` per D15 (one JSON per run) |
| 16 | D1–D4 on-device pass | On-device pass of each D1–D4 flow (coop quests #97, support tickets #96, companion guide #100, journal labels #99 — all merged). | Each flow works on device |
| 17 | Release gate run | Needs JDK + Android SDK on the laptop. | Release build + gate run green |

---

## §3 — Decisions only Glenn can make (spec-only, do not build)

These were decision-gated through round 3 and stay spec-only until Glenn calls them. Each is listed with what it gates and the current state. **Do not settle any of these inside a PR body.**

| Decision | What it gates / current state |
|---|---|
| **D1 monetize-at-all** | OPEN. Gates ALL billing + Flutter C9 (PARKED until D1). If yes, D2 is one-time lifetime unlock, not subscriptions. |
| **D2 signing route** | OPEN. |
| **D3 release.yml order** | OPEN. |
| **Dart P9 go_router** | Spec-only. |
| **Dart P12 splash** | Spec-only. |
| **Dart P14 sealed migration** | Spec-only. |
| **Dart P27 restore design** | Spec-only. |
| **Dart P29b SHA-pinning** | Spec-only. |
| **Git P12 ruleset** | Spec-only; texts must come from Glenn. |
| **Git P13 release.yml + CI-signing** | Spec-only. |
| **Git P14 SHA-pinning** | Spec-only. |
| **Git Rules 9/10/12 wording** | Spec-only; texts must come from Glenn. |
| **QA Q6 Playwright** | Spec-only. |
| **QA Q16 PBT library** | Spec-only. |
| **React P-RT-10** | Spec-only. |
| **Play Billing P-PB-1/2/3/5/6/9** | Spec-only (gated on D1). |
| **Flutter Play Billing P-FP-2–P-FP-6** | Spec-only (gated on D1). |
| **#116 maskable PWA icon** | `#343E48` (dark slate, chosen by the builder) vs BrandZoom blue `#0B5CFF` (Glenn picked `#0B5CFF` for web-shell branding). Glenn's call; do not silently treat it as settled. |
| **Q23 coverage floor** | Line-coverage baseline is 58.18% (merged #157). Branch coverage is NOT measurable from `flutter test --coverage` (0 BRDA records) — do not invent a branch-coverage number. Floor/ratchet values are Glenn's call. |
| **uuid@9.0.1 / firebase-admin 14** | Specced, not built. Proposed direction: firebase-admin → ^14.5.1 + uuid ≥ 11.1.1, but it is a major bump of a privileged script — needs Glenn's call. |
| **GGUF D13 30-day stale-lease window** | Spec value; awaits Glenn's explicit confirmation. Guard builds with 30 days; PRs must not change it. |
| **GGUF D14 2× free-space gate** | Spec value (free space must be ≥ 2× model size before download); Glenn can change it; do not change it in a PR. |
| **Meeting-cache NetworkOnly** | Recovery deliberately serves meetings from cache first (24h TTL, offline-first). Adopting BMLT's NetworkOnly rule would be a behaviour change — Glenn's call. |
| **Sobers LICENSE-vs-README** | Sobers (`github.com/VolvoxCommunity/sobers`): LICENSE file says MIT, README says "Private and confidential. All rights reserved." Contradiction unresolved — do not copy Sobers patterns until Glenn resolves it. |
| **REA ideas (new scope)** | PIN lock, home-screen widget, HF search with siblings — Glenn's call / new scope; spec-only. Grove deep-dive if wanted. |
| **Crypto raw-fallback removal** | Removing the raw fallback risks forgotten-PIN lockout — Glenn's call. |
| **WEB-CI flags** | See §1b (Node 20 vs 22/24; WEB-CI-2 vs P8 pin collision). |
| **Sovereign-Nodes #9-vs-#1** | Separate repo — not this handoff, listed only so it is not lost: merge #9 + close #1, or merge #1 first then rebase #9. Spec at `~/workspace/sovereign-nodes-pr9-vs-pr1-decision.md`. |

---

## §4 — What the VM finished in round 3 (do not redo)

- **13 merges** (all green on head + MERGEABLE/CLEAN, squash, prune after verification): #143 REA growth stages (2604e81f), #144 REA habit-strength (44894f36), #166 prefs-test-isolation — fixed main-red #1 (f599bfb0), #159 4-file foundation soul/memory/intent/brain (59683b1e — now on main at the repo root), #160 x-m2 MediaQuery.sizeOf (97f3000f), #161 T5 firestore rules (57b58e57), #162 M18 docs refresh (36815dc), #140 REA download dedup (547aca91), #164 X-M19 harness (86a272b1), #169 primitives + theme (9cd1a722), #165 crypto hardening T3+T5 (e767a6a), #171 Q14 clock injection (fe70fb45), #163 x-m12 isolate offload (0577222).
- **In flight at writing (merge monitor):** #173 (main-red fix), #168, #170, #172, #167 — see the final report for their merge SHAs.
- **Re-audits completed (read-only):** Dart/Flutter (42 findings, 30 DONE, 3 OPEN-BUILDABLE — all built), Git/CI-CD (23 findings, 0 OPEN-BUILDABLE), React/Web (15 findings, 2 OPEN-BUILDABLE — workflow patches only, §1), Play Billing (24 findings, 0 OPEN-BUILDABLE), QA (44 findings, 5 OPEN-BUILDABLE — all Q14, built as #171), Adversarial (123 findings, 54 DONE, 32 OPEN-BUILDABLE). Reports: `~/workspace/recovery-prs/recon3-*/findings.md`.
- **Masterbook re-check (8 Dec ~09:58 CST):** verdict NEEDS-UPDATE, NEED-NEW none. Drive unchanged (64 sets + 1 zip, no new sets). 20 PDFs on main. Update items: Local AI 4-pack errors (no corrected Drive version — rebuild on Drive), QA v1.2 contradicts D15 (rebuild as D15-conformant), SQL README + AGENTS.md still say v18 (schema is v19 — one-line prose fixes), no QA run attests current main, OSS v1.2 C1/C3 + Flutter Play Billing v1.1 C2/C3 in-book errors (errata already in the README). No handbooks placed this round.
- **Open issues (4, flakes/tracking — do not weaken timeouts to make these pass):** #136 schema_migration backup-export/quick_check timeout flake; #134 GGUF disk-budget test flake under host load; #133 PIN-timeout flake; #132 SQLCipher-conditional skips tracking.
- **Known cross-PR interactions (do not re-learn):** (1) #165's PIN-wrap + #170's setPin-in-body = fake-async PBKDF2 hang — any future test deriving a PIN/key inside a testWidgets body without pumps or runAsync hangs the same way. (2) #168's Consumer conversions break bare pumps that drive a save/action on chatbot/journal/gratitude screens — the canned-notifier ProviderScope override is the established repair. (3) `Isolate.run` awaited from widget-test-covered paths hangs — isolate offload must stay off widget-awaited paths. (4) `FocusScope.unfocus()` from a field behind a modal route is a scope-wide side effect — prefer per-field focus nodes (#172).

---

## §5 — Open PRs at writing (verify live — the merge monitor may have landed some)

| PR | State at writing |
|---|---|
| #173 | Fix(test): isolate decrypt expectation follows T3 fail-closed legacy reads. Head `efaaf80`. Merge when green+clean — fixes main-red, unblocks #168/#170. |
| #168 | Fix(hygiene): dispose outbox coordinator, SOS care-alert, invariant 8/9 + 3D labels. Head `bb7bf21`. Merge after #173, when green+clean. |
| #170 | Feat(sync): outbox multi-producer (M6). Head `6b5fc3f`. Merge after #173, when green+clean. If #168 merges first, the ProviderScope wrap goes on its test file first. |
| #172 | Nav/focus/routing U5+U8+U11+U15. Head `69f841a` (rebased onto `0577222`). Merge when green+clean. |
| #167 | Feat(ui-polish). Head `0c20e3a` (based on `f599bfb`). Rebase onto current main first, then merge when green+clean. |
| #139 | State handoff draft — STALE, draft only, do not merge. |
| #56 / #54 | Device-gated (§2 legs 1–2). Stay open even if CI-green. |
| #4 | SOS draft — never merges. |

---

## §6 — Verification commands (laptop)

```sh
# Live state
cd <repo-clone> && git fetch origin && git rev-parse origin/main
gh pr list --state open --json number,title,headRefOid,mergeable,mergeStateStatus,isDraft
gh api repos/GhostMan612/Recovery-for-All/actions/runs --jq '.workflow_runs[0] | (.name + " " + .status + " " + (.conclusion // "none"))'
# Gates (run from the repo root; Flutter SDK on the VM was at ~/workspace/flutter-sdk/flutter — laptop path will differ)
flutter analyze
flutter test --concurrency=1
python3 tools/verify_invariants.py
python3 tools/verify_no_hardcoded_colors.py
# QA run attestation (D15): one JSON per run at docs/qa/runs/<date>_<sha>.json, status pass | fail | flaky | quarantined
```

## Key paths

- Spec (updated through round 3): `~/workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md`
- Workflow patches + apply guide: `~/workspace/recovery-prs/recon2-workflow-patches/` (README.md is the guide)
- CI-gate completeness patch: `~/workspace/recovery-prs/ci-gate-completeness.patch`
- Q2 LiteRT draft patch + build: `~/workspace/recovery-prs/q2-so-probe/` (`q2-tflite-lib.DRAFT.patch`, `litert-main-build.log`)
- Round-3 re-audit findings: `~/workspace/recovery-prs/recon3-*/findings.md`
- GGUF spec: `~/workspace/shared-gguf-store/SPEC.md`
- 4-file foundation (on main): `soul.md`, `memory.md`, `intent.md`, `brain.md` at the repo root
- State snapshot: `docs/REPO_STATE.md` on main (note: at the masterbook re-check it recorded main `31298b7` while live main was `0fa7641` — one commit stale; refresh it after the round-3 merges land)
- REA reports: `~/workspace/recovery-prs/rea-pass-1-2026-12-07.md`, `~/workspace/recovery-prs/rea-pass-2-2026-12-07.md`
