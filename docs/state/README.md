# Recovery-for-All — VM-side state handoff (docs/state)

**Placed:** 7 Dec 2026 ~19:5x CST as a draft PR. This is a state snapshot for Glenn and the laptop agents to pull — DO NOT MERGE as a code change.
**Base:** main `9328a6934fdceca9e1977ab6edd059eeea576497` (7 Dec 2026 22:36 UTC, "qa(Q18-Q21): quarantine policy, ADB smoke, rotation coverage, device-result records (#137)").
**Source:** VM work dir `~/workspace/recovery-prs/` (199,857 files) + sweep + goal files. Inventory: `~/workspace/inventory-2026-12-07/INVENTORY.md` (15-repo inventory, 8 Dec ~00:30 CST).

## Live state at placement (verified via `gh api`, no git run)

- Main: `9328a69` (see above). What landed after the inventory brief's stale `bcd4319` (#130 merge, 08:49 CST): #137 (Q18–Q21) merged 16:36 CST; no merges after #137 at placement time.
- Open PRs (8): #138 REA auto-copy (quest streak model, Grove clean-room, steal #16/#19, draft), #135 React minors (green + CLEAN, held for the prefs-seams merge + rebase), #105/#104/#98 handbooks (DIRTY, README conflicts), #56 manifest permissions + #54 SQLCipher (device-gated), #4 SOS draft (never merges).
- Open issues (4, all flakes/tracking): #136 schema_migration timeout, #134 GGUF disk-budget flake, #133 PIN-timeout flake, #132 SQLCipher-skips tracking.
- Standing order (Glenn, 7 Dec ~17:17 CST): ALL green PRs auto-merge + auto-prune. This handoff PR is explicitly DRAFT ONLY and must NOT be merged — it is a state snapshot, not a code change.

## Triage — what the inventory found and what was decided

### 1. Canonical snapshot variants — CHOSEN, then found already on main

- `docs/REPO_STATE.md`: 43 copies in 2 variants. CHOSEN: 6,531 B, sha256 `4e008396c494…` (main `8288edf`, post-Wave-1) over 3,757 B, sha256 `34735474…` (main `1226aec`, pre-Wave-1). The 6,531 B variant is in the two full snapshots (`recon2-repo-state/`, `repo/`) and in the newer Wave 2 lanes; the 3,757 B variant lives only in older Wave 1-era worktrees.
- `SESSION_HANDOFF.md`: ~95 copies in 8 variants. CHOSEN: sha256 `222a4b7dd1e5…` (141,067 B) — plurality (38/95 copies), largest variant, in the canonical snapshot and the newest lanes. Other variants: `1db1ef85…` (130,718 B, 27 copies), `8ee36cbf…` (133,893 B, 19), `d5cc74ca…` (135,119 B, 9), `1c130a19…` (7), `142c4497…` (4,657 B, 3 — a stub), `c4181138…` (1), `fb2ab47c…` (1).
- **Verification finding (blob-SHA comparison against main `9328a69`, 800 blobs): the chosen snapshot is already on main, byte-identical.** `SESSION_HANDOFF.md`, both PHASE0/PHASES_1_TO_4 overlay manifests + READMEs, `RULES.md`, `docs/REPO_STATE.md` (blob `e94e5b3d9446`), `docs/decisions/masterbook-closeout-2026-12-06.md`, all 112 `blueprints/` files, and all 3 handbooks PDFs in `recon2-repo-state/` match main exactly. Two files DIFFER and are STALE in the snapshot: `AGENTS.md` (snapshot `0d44da50982c` vs main `7e129606352e` — main has the Q18 quarantine-policy entry from #137) and `docs/handbooks/README.md` (snapshot `b0bca640f58d` vs main `2ed526cc4ba7` — main has the masterbook placements + Wave 2 merges). Main is truth for both.
- **Decision: no snapshot files were duplicated into `docs/state/`.** Re-placing byte-identical copies (or stale ones) would confuse, not help. The snapshot is referenced here, not re-placed. A laptop agent that needs the snapshot reads it from main at the paths above.

### 2. IndiOSINT material — EXCLUDED

Mixed into `recovery-prs/` and left out of this placement (wrong repo):

- `rea-pass2-tracks/indiosint-track1-genealogy-oss.md`, `indiosint-track2-genealogy-prop.md`, `indiosint-track3-parcel-prop.md`, `indiosint-track4-llm-mesh-vault-maps.md`
- `scope/WO-FOLDINS-SAF-OAUTH.md`, `scope/WO-FOLDINS-SAF-OAUTH-REBUILD-SPEC.md`, `scope/ka1-brief.md`, `scope/tr4-spec.md`, `scope/dqtd2-spec.md`, `scope/gmd1-spec.md`
- (`indiosint-tree-45072b1.txt`, named in the inventory, no longer exists on disk — not placed, nothing to exclude.)

### 3. No standalone canonical state files exist outside worktrees

There is no standalone VM-side `REPO_STATE.md` outside worktrees, and no Recovery-specific `soul.md` / `intent.md` / `memory.md` / `brain.md`. The overlay exists only as the in-worktree PHASE manifests + `SESSION_HANDOFF.md` — both already on main (see §1). No decision-log file exists outside worktrees except `docs/decisions/masterbook-closeout-2026-12-06.md` (on main). Nothing was invented to fill these gaps.

## What was placed (VM-side-only files — none of these are on main)

| File | Bytes | VM source |
|---|---|---|
| `docs/state/reconciliation-local-spec-2026-12-04.md` | 153,427 | `workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md` |
| `docs/state/audits/adversarial-audit-2026-12-04.md` | 73,424 | `workspace/recovery-prs/adversarial-audit-2026-12-04.md` |
| `docs/state/audits/dart-flutter-10pack-audit-2026-12-04.md` | 71,545 | `workspace/recovery-prs/dart-flutter-10pack-audit-2026-12-04.md` |
| `docs/state/audits/flutter-play-billing-10pack-audit-2026-12-04.md` | 62,288 | `workspace/recovery-prs/flutter-play-billing-10pack-audit-2026-12-04.md` |
| `docs/state/audits/flutter-play-billing-v11-delta-2026-12-05.md` | 15,925 | `workspace/recovery-prs/flutter-play-billing-v11-delta-2026-12-05.md` |
| `docs/state/audits/git-cicd-10pack-audit-2026-12-04.md` | 46,626 | `workspace/recovery-prs/git-cicd-10pack-audit-2026-12-04.md` |
| `docs/state/audits/html-css-js-10pack-audit-2026-12-04.md` | 26,124 | `workspace/recovery-prs/html-css-js-10pack-audit-2026-12-04.md` |
| `docs/state/audits/play-billing-release-10pack-audit-2026-12-04.md` | 53,654 | `workspace/recovery-prs/play-billing-release-10pack-audit-2026-12-04.md` |
| `docs/state/audits/qa-10pack-audit-2026-12-04.md` | 95,358 | `workspace/recovery-prs/qa-10pack-audit-2026-12-04.md` |
| `docs/state/audits/qa-10pack-v11-delta-2026-12-04.md` | 10,655 | `workspace/recovery-prs/qa-10pack-v11-delta-2026-12-04.md` |
| `docs/state/audits/qa-10pack-v12-delta-2026-12-05.md` | 14,852 | `workspace/recovery-prs/qa-10pack-v12-delta-2026-12-05.md` |
| `docs/state/audits/react-tailwind-10pack-audit-2026-12-04.md` | 39,045 | `workspace/recovery-prs/react-tailwind-10pack-audit-2026-12-04.md` |
| `docs/state/audits/supplementary-audit-web-node-2026-12-04.md` | 27,600 | `workspace/recovery-prs/supplementary-audit-web-node-2026-12-04.md` |
| `docs/state/audits/ui-ux-audit-2026-11-18.md` | 40,029 | `workspace/recovery-prs/ui-ux-audit-2026-11-18.md` |
| `docs/state/audits/residuals-lane-report-2026-12-07.md` | 19,236 | `workspace/recovery-prs/residuals-lane-report-2026-12-07.md` |
| `docs/state/rea/rea-pass-1-2026-12-07.md` | 27,736 | `workspace/recovery-prs/rea-pass-1-2026-12-07.md` |
| `docs/state/rea/rea-pass-2-2026-12-07.md` | 48,754 | `workspace/recovery-prs/rea-pass-2-2026-12-07.md` |
| `docs/state/pr-bodies/pr-a11y-body.md` | 3,890 | `workspace/recovery-prs/pr-a11y-body.md` |
| `docs/state/pr-bodies/pr-adaptive-body.md` | 2,738 | `workspace/recovery-prs/pr-adaptive-body.md` |
| `docs/state/pr-bodies/pr-body-backup-10pack.md` | 1,592 | `workspace/recovery-prs/pr-body-backup-10pack.md` |
| `docs/state/pr-bodies/pr-body-ka3.md` | 6,729 | `workspace/recovery-prs/pr-body-ka3.md` |
| `docs/state/pr-bodies/pr-data-layer-body.md` | 4,025 | `workspace/recovery-prs/pr-data-layer-body.md` |
| `docs/state/pr-bodies/pr-gguf-load-guard-body.md` | 5,552 | `workspace/recovery-prs/pr-gguf-load-guard-body.md` |
| `docs/state/pr-bodies/pr-gguf-root-body.md` | 3,765 | `workspace/recovery-prs/pr-gguf-root-body.md` |
| `docs/state/pr-bodies/pr-gguf-store-body.md` | 7,197 | `workspace/recovery-prs/pr-gguf-store-body.md` |
| `docs/state/pr-bodies/pr-hygiene-body.md` | 2,604 | `workspace/recovery-prs/pr-hygiene-body.md` |
| `docs/state/pr-bodies/pr-invariant9-body.md` | 4,048 | `workspace/recovery-prs/pr-invariant9-body.md` |
| `docs/state/pr-bodies/pr-journal-sos-body.md` | 5,110 | `workspace/recovery-prs/pr-journal-sos-body.md` |
| `docs/state/pr-bodies/pr-pad-record-body.md` | 2,507 | `workspace/recovery-prs/pr-pad-record-body.md` |
| `docs/state/pr-bodies/pr-perf-core-body.md` | 2,995 | `workspace/recovery-prs/pr-perf-core-body.md` |
| `docs/state/pr-bodies/pr-pwa-icons-body.md` | 3,312 | `workspace/recovery-prs/pr-pwa-icons-body.md` |
| `docs/state/pr-bodies/pr-qa-accuracy-body.md` | 4,859 | `workspace/recovery-prs/pr-qa-accuracy-body.md` |
| `docs/state/pr-bodies/pr-qa-process-body.md` | 3,115 | `workspace/recovery-prs/pr-qa-process-body.md` |
| `docs/state/pr-bodies/pr-qa-replay-body.md` | 5,801 | `workspace/recovery-prs/pr-qa-replay-body.md` |
| `docs/state/pr-bodies/pr-react-minors-body.md` | 3,506 | `workspace/recovery-prs/pr-react-minors-body.md` |
| `docs/state/pr-bodies/pr-test-hygiene-body.md` | 7,700 | `workspace/recovery-prs/pr-test-hygiene-body.md` |
| `docs/state/pr-bodies/cv11-pr-body.md` | 3,613 | `workspace/recovery-prs/cv11-pr-body.md` |
| `docs/state/pr-bodies/dqtd2-pr-body.md` | 3,620 | `workspace/recovery-prs/dqtd2-pr-body.md` |
| `docs/state/pr-bodies/geo-pr-body.md` | 1,697 | `workspace/recovery-prs/geo-pr-body.md` |
| `docs/state/pr-bodies/gguf-pr-body.md` | 17,034 | `workspace/recovery-prs/gguf-pr-body.md` |
| `docs/state/pr-bodies/ka16-pr-body.md` | 7,243 | `workspace/recovery-prs/ka16-pr-body.md` |
| `docs/state/pr-bodies/ka6-pr-body.md` | 4,707 | `workspace/recovery-prs/ka6-pr-body.md` |
| `docs/state/pr-bodies/ka9-pr-body.md` | 6,980 | `workspace/recovery-prs/ka9-pr-body.md` |
| `docs/state/pr-bodies/kg2-kg5-pr-body.md` | 5,600 | `workspace/recovery-prs/kg2-kg5-pr-body.md` |
| `docs/state/pr-bodies/kp22-pr-body.md` | 2,417 | `workspace/recovery-prs/kp22-pr-body.md` |
| `docs/state/pr-bodies/localai-pr-body.md` | 1,511 | `workspace/recovery-prs/localai-pr-body.md` |
| `docs/state/pr-bodies/qa2-pr-body.md` | 5,843 | `workspace/recovery-prs/qa2-pr-body.md` |
| `docs/state/pr-bodies/recon-ka1-pr-body.md` | 7,166 | `workspace/recovery-prs/recon-ka1-pr-body.md` |
| `docs/state/pr-bodies/recon-pp2-pr-body.md` | 4,146 | `workspace/recovery-prs/recon-pp2-pr-body.md` |
| `docs/state/pr-bodies/recon-tr4-pr-body.md` | 8,970 | `workspace/recovery-prs/recon-tr4-pr-body.md` |
| `docs/state/pr-bodies/sql-10pack-pr-body.md` | 1,822 | `workspace/recovery-prs/sql-10pack-pr-body.md` |
| `docs/state/pr-bodies/pr118-body.md` | 3,821 | `workspace/recovery-prs/pr118-body.md` |
| `docs/state/pr-bodies/pr40-body-narrowed.md` | 3,116 | `workspace/recovery-prs/pr40-body-narrowed.md` |
| `docs/state/pr-bodies/pr100-body.md` | 6,485 | `workspace/recovery-prs/residuals-notes/pr100-body.md` |
| `docs/state/pr-bodies/pr113-body.md` | 5,553 | `workspace/recovery-prs/residuals-notes/pr113-body.md` |
| `docs/state/pr-bodies/pr96-body.md` | 3,343 | `workspace/recovery-prs/residuals-notes/pr96-body.md` |
| `docs/state/working-files/recon-worker-brief.md` | 3,693 | `workspace/recovery-prs/recon-worker-brief.md` |
| `docs/state/working-files/localai-entry.md` | 3,131 | `workspace/recovery-prs/localai-entry.md` |
| `docs/state/working-files/all-but-gguf.txt` | 4,203 | `workspace/recovery-prs/all-but-gguf.txt` |
| `docs/state/working-files/ci-110-passed-tests.txt` | 3,794 | `workspace/recovery-prs/ci-110-passed-tests.txt` |
| `docs/state/working-files/fix-meeting-finder-paths.txt` | 269 | `workspace/recovery-prs/fix-meeting-finder-paths.txt` |
| `docs/state/working-files/invariant9-test-files.txt` | 4,268 | `workspace/recovery-prs/invariant9-test-files.txt` |
| `docs/state/working-files/prefs-seams-testfiles.txt` | 4,503 | `workspace/recovery-prs/prefs-seams-testfiles.txt` |
| `docs/state/working-files/qa-misc-all-tests.txt` | 5,097 | `workspace/recovery-prs/qa-misc-all-tests.txt` |
| `docs/state/working-files/qa-process-test-list.txt` | 9,572 | `workspace/recovery-prs/qa-process-test-list.txt` |
| `docs/state/working-files/qa-race-soak-all-tests.txt` | 5,149 | `workspace/recovery-prs/qa-race-soak-all-tests.txt` |
| `docs/state/working-files/pr102-commit1-readme.txt` | 2,137 | `workspace/recovery-prs/pr102-commit1-readme.txt` |
| `docs/state/working-files/pr105-readme-content.md` | 7,339 | `workspace/recovery-prs/pr105-readme-content.md` |
| `docs/state/working-files/pr105-readme-v1-demoted.md` | 5,380 | `workspace/recovery-prs/pr105-readme-v1-demoted.md` |
| `docs/state/working-files/pr105-readme-v1.md` | 5,379 | `workspace/recovery-prs/pr105-readme-v1.md` |
| `docs/state/sweep/Recovery-for-All.md` | 26,932 | `workspace/sweeps/2026-12-07/Recovery-for-All.md` |
| `docs/state/sweep/recovery-tree.txt` | 39,465 | `workspace/sweeps/2026-12-07/recovery-tree.txt` |
| `docs/state/sweep/GOAL.md` | 556 | `workspace/goals/recovery-for-all-meeting-finder-loading-fix/GOAL.md` |

**73 files, 1,142,877 bytes total** (plus this README).

## What was NOT placed and why

- Canonical snapshot files (`recon2-repo-state/`): already on main byte-identical (see §1); the 2 stale files are superseded by main.
- IndiOSINT material: wrong repo (§2).
- Worktree/chunk/log noise: the 199,857-file `recovery-prs/` tree is mostly worktrees (`recon2-*`, `recon-*`, `place-*`, `audit-*`), `chunk00–19` + logs, `q2-so-probe/` (42,453 files), `recon-node-*`, `tmp-flutter-*`, `joblog*.txt`. None of it is state — it is build scratch. Not placed.
- Decompiled content: NONE exists. REA pass 2 exercised decomp 0 times (0 of 4 proprietary APKs obtainable from this VM); `~/workspace/rea-cleanrooms/recovery-for-all/` is empty; the REA reports contain no decompiled source. Nothing to exclude, verified.
- Shared GGUF spec/design/build-tracker (`~/workspace/shared-gguf-store/`): cross-repo, not Recovery-specific — referenced, not placed. The Recovery GGUF build follows SPEC.md D9–D14.
- The 15-repo inventory itself (`~/workspace/inventory-2026-12-07/INVENTORY.md`): covers three repos; referenced, not placed.

## How to use this handoff

- Pull this branch (`docs/state-handoff-2026-12-07`) to read the VM-side state. The reconciliation spec (`reconciliation-local-spec-2026-12-04.md`) is the source of truth for the loop; the audits are the evidence base; the REA reports are the reuse findings; the PR-body files are the merge record.
- Do NOT merge this PR as a code change. It is a draft state snapshot. If the state needs updating, open a new handoff PR from a fresh snapshot — do not extend this one.
- Open work at placement time: Wave 2 batch 2 (prefs-seams, qa-race-soak, qa-misc, residuals), handbooks #98/#104/#105, GGUF hardened-status-quo PR, REA auto-copy (PR #138 landed), REPO_STATE refresh. See the spec for the queue.

## Verification

- Every placed file was read from disk, confirmed non-empty, and its git blob SHA checked against main's full tree (800 blobs, `9328a69`): none of the placed files exist on main. Every blob created via the GitHub API was verified non-empty before the commit.
- Placement used the GitHub API data route only (blobs/trees/commits/refs/PRs) — no git fetch/checkout/clone ran anywhere in this task.
