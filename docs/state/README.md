# Recovery-for-All — fresh living-repo state placement (docs/state)

**Placed:** 8 Dec 2026 (fresh snapshot, generated from live main — NOT a rebase of PR #139).
**Base:** main `9a306381242e0310b511ae736a995e21008d0990` ("docs(state): refresh REPO_STATE snapshot — round 3 complete (8 Dec 2026) (#174)").
**Branch:** `docs/state-fresh-2026-12-08`.
**Method:** GitHub API data-route only (blobs/trees/commits/refs/PRs). No git fetch, checkout, or clone ran anywhere in this task.
**Placement work dir (VM):** `~/workspace/recovery-prs/state-place-2026-12-08/`.

This directory is the fresh state snapshot for Glenn and the laptop agents to pull.
After a `git pull`, this repo tells any agent exactly where Recovery-for-All stands:
what merged, what is open, what is stale, and what only the laptop / device / Glenn can finish.

## The "life" of this repo (living-repo rule, Glenn 8 Dec 13:57 CST)

- **Artifact chain:** the reconciliation spec, the round-3 re-audit findings, the
  adversarial + 10-pack audits, the REA pass-1/pass-2 reports, and the round-3
  laptop handoff — all placed here under `docs/state/`.
- **Quad-found 4-part files:** `soul.md`, `intent.md`, `memory.md`, `brain.md` are
  ON main at the repo root (merged as PR #159, `59683b1e`, adapted from the
  Vision-Engine PR #47 pilot — not copied). They are referenced here, not duplicated.
- **Sovereign council chain:** Recovery-for-All has NO council chain of its own.
  The council chain is the Pathfinder God pilot; it has not been built for this repo.
  Its absence is recorded here, not fabricated. This is a laptop/fleet-level item.

## Live state at placement (verified live via `gh api`, 8 Dec ~14:10 CST)

- **Main:** `9a30638` (see above). Round 3 closed with 19 merges total
  (18 round-3 + the #174 REPO_STATE refresh). Main was GREEN at round-3 close.
- **Open PRs (4, the excluded set only):** #139 (stale 7 Dec state-handoff draft —
  SUPERSEDED by this fresh placement; left open, closable on Glenn's call),
  #56 (manifest CAMERA + POST_NOTIFICATIONS, device-gated),
  #54 (SQLCipher enforcement M8, device-gated), #4 (SOS consent-gate draft, never merges).
- **Open issues (4, flakes/tracking — do not weaken timeouts):** #136 schema_migration
  timeout flake, #134 GGUF disk-budget flake under host load, #133 PIN-timeout flake,
  #132 SQLCipher-conditional skips tracking.
- **Handbooks:** 20 PDFs on main under `docs/handbooks/` — referenced, not duplicated.
- **Masterbook re-check (8 Dec ~09:58–10:00 CST):** verdict NEEDS-UPDATE, NEED-NEW none.
  Drive unchanged (64 sets + 1 zip, no new sets). See `masterbook-recheck-2026-12-08.md`.

## Round-3 merge table (in merge order, all squash)

| PR | Merge SHA | What |
|---|---|---|
| #143 | `2604e81f` | (round-3 coordinator) |
| #144 | `44894f36` | (round-3 coordinator) |
| #166 | `f599bfb0` | fixed main-red #1 |
| #159 | `59683b1e` | 4-file foundation (soul/intent/memory/brain) |
| #160 | `97f3000f` | (round-3 coordinator) |
| #161 | `57b58e57` | (round-3 coordinator) |
| #162 | `36815dc` | (round-3 coordinator) |
| #140 | `547aca91` | (round-3 coordinator) |
| #164 | `86a272b1` | (round-3 coordinator) |
| #169 | `9cd1a722` | (round-3 coordinator) |
| #165 | `e767a6a` | (round-3 coordinator) |
| #171 | `fe70fb45` | (round-3 coordinator) |
| #163 | `0577222` | (round-3 coordinator) |
| #173 | `462cdfd7` | fixed main-red #2 |
| #168 | `5f984917` | hygiene: dispose outbox coordinator, SOS care-alert, invariants 8/9 + 3D labels |
| #170 | `8f502ae2` | outbox multi-producer M6 (+ ProviderScope wrap `24bc02fc`) |
| #172 | `f6eab629` | nav/focus/routing U5+U8+U11+U15 |
| #167 | `b8985af6` | feat(ui-polish) |
| #174 | `9a30638` | REPO_STATE refresh — round 3 complete |

Main `0fa7641` → `b8985af6` (round 3) → `9a30638` (refresh). 19 merges total.

## What was placed (fresh, VM-side-only — none of these are on main)

| File | Bytes | VM source |
|---|---|---|
| `docs/state/specs/reconciliation-local-spec-2026-12-04.md` | 260,977 | `workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md` |
| `docs/state/audits/recon3-adversarial-findings.md` | 17,196 | `workspace/recovery-prs/recon3-adversarial/findings.md` |
| `docs/state/audits/recon3-billing-findings.md` | 11,362 | `workspace/recovery-prs/recon3-billing/findings.md` |
| `docs/state/audits/recon3-dart-flutter-findings.md` | 15,194 | `workspace/recovery-prs/recon3-dart-flutter/findings.md` |
| `docs/state/audits/recon3-git-cicd-findings.md` | 13,517 | `workspace/recovery-prs/recon3-git-cicd/findings.md` |
| `docs/state/audits/recon3-qa-findings.md` | 16,795 | `workspace/recovery-prs/recon3-qa/findings.md` |
| `docs/state/audits/recon3-react-web-findings.md` | 12,533 | `workspace/recovery-prs/recon3-react-web/findings.md` |
| `docs/state/audits/adversarial-audit-2026-12-04.md` | 73,424 | `workspace/recovery-prs/adversarial-audit-2026-12-04.md` |
| `docs/state/audits/dart-flutter-10pack-audit-2026-12-04.md` | 71,545 | `workspace/recovery-prs/dart-flutter-10pack-audit-2026-12-04.md` |
| `docs/state/audits/git-cicd-10pack-audit-2026-12-04.md` | 46,626 | `workspace/recovery-prs/git-cicd-10pack-audit-2026-12-04.md` |
| `docs/state/audits/qa-10pack-audit-2026-12-04.md` | 95,358 | `workspace/recovery-prs/qa-10pack-audit-2026-12-04.md` |
| `docs/state/audits/react-tailwind-10pack-audit-2026-12-04.md` | 39,045 | `workspace/recovery-prs/react-tailwind-10pack-audit-2026-12-04.md` |
| `docs/state/audits/html-css-js-10pack-audit-2026-12-04.md` | 26,124 | `workspace/recovery-prs/html-css-js-10pack-audit-2026-12-04.md` |
| `docs/state/audits/play-billing-release-10pack-audit-2026-12-04.md` | 53,654 | `workspace/recovery-prs/play-billing-release-10pack-audit-2026-12-04.md` |
| `docs/state/audits/flutter-play-billing-10pack-audit-2026-12-04.md` | 62,288 | `workspace/recovery-prs/flutter-play-billing-10pack-audit-2026-12-04.md` |
| `docs/state/audits/supplementary-audit-web-node-2026-12-04.md` | 27,600 | `workspace/recovery-prs/supplementary-audit-web-node-2026-12-04.md` |
| `docs/state/rea/rea-pass-1-2026-12-07.md` | 27,736 | `workspace/recovery-prs/rea-pass-1-2026-12-07.md` |
| `docs/state/rea/rea-pass-2-2026-12-07.md` | 48,754 | `workspace/recovery-prs/rea-pass-2-2026-12-07.md` |
| `docs/state/handoffs/laptop-handoff-round-3-2026-12-08.md` | 19,910 | `workspace/recovery-prs/laptop-handoff-round-3-2026-12-08.md` |
| `docs/state/masterbook-recheck-2026-12-08.md` | 2,511 | `workspace/recovery-prs/state-place-2026-12-08/masterbook-recheck-2026-12-08.md` |
| `docs/state/merge-monitor/rebase-167-report.md` | 2,542 | `workspace/recovery-prs/merge-monitor-2026-12-08/rebase-167/REBASE-REPORT.md` |
| `docs/state/merge-monitor/rebase-172b-report.md` | 3,484 | `workspace/recovery-prs/merge-monitor-2026-12-08/rebase-172b/REBASE-REPORT.md` |
| `docs/state/workflow-patches/README.md` | 51,686 | `workspace/recovery-prs/recon2-workflow-patches/README.md` |
| `docs/state/workflow-patches/p5-leak-gate-ci.patch` | 2,794 | `workspace/recovery-prs/recon2-workflow-patches/p5-leak-gate-ci.patch` |
| `docs/state/workflow-patches/p6-trigger.patch` | 310 | `workspace/recovery-prs/recon2-workflow-patches/p6-trigger.patch` |
| `docs/state/workflow-patches/p7-ci-hygiene.patch` | 3,758 | `workspace/recovery-prs/recon2-workflow-patches/p7-ci-hygiene.patch` |
| `docs/state/workflow-patches/p8-pin-firebase-tools.patch` | 779 | `workspace/recovery-prs/recon2-workflow-patches/p8-pin-firebase-tools.patch` |
| `docs/state/workflow-patches/p9-lint-workflows.patch` | 3,234 | `workspace/recovery-prs/recon2-workflow-patches/p9-lint-workflows.patch` |
| `docs/state/workflow-patches/p10-prune-workflow.patch` | 4,357 | `workspace/recovery-prs/recon2-workflow-patches/p10-prune-workflow.patch` |
| `docs/state/workflow-patches/p11-composite-action.patch` | 3,251 | `workspace/recovery-prs/recon2-workflow-patches/p11-composite-action.patch` |
| `docs/state/workflow-patches/p15-fatal-infos.patch` | 478 | `workspace/recovery-prs/recon2-workflow-patches/p15-fatal-infos.patch` |
| `docs/state/workflow-patches/p18a-golden-tests.patch` | 2,148 | `workspace/recovery-prs/recon2-workflow-patches/p18a-golden-tests.patch` |
| `docs/state/workflow-patches/p19-release-build.patch` | 3,809 | `workspace/recovery-prs/recon2-workflow-patches/p19-release-build.patch` |
| `docs/state/workflow-patches/p19b-release-comment.patch` | 741 | `workspace/recovery-prs/recon2-workflow-patches/p19b-release-comment.patch` |
| `docs/state/workflow-patches/q23-coverage.patch` | 389 | `workspace/recovery-prs/recon2-workflow-patches/q23-coverage.patch` |
| `docs/state/workflow-patches/webci1-html-validate.patch` | 3,658 | `workspace/recovery-prs/recon2-workflow-patches/webci1-html-validate.patch` |
| `docs/state/workflow-patches/webci2-node-pin.patch` | 4,854 | `workspace/recovery-prs/recon2-workflow-patches/webci2-node-pin.patch` |
| `docs/state/workflow-patches/ci-gate-completeness.patch` | 3,491 | `workspace/recovery-prs/ci-gate-completeness.patch` |
| `docs/state/workflow-patches/q2-tflite-lib.DRAFT.patch` | 3,373 | `workspace/recovery-prs/q2-so-probe/q2-tflite-lib.DRAFT.patch` |
| `docs/state/gguf/SPEC.md` | 23,137 | `workspace/shared-gguf-store/SPEC.md` |
| `docs/state/gguf/GLOBAL-SHARED-PATH-DESIGN.md` | 45,766 | `workspace/shared-gguf-store/GLOBAL-SHARED-PATH-DESIGN.md` |

**41 files, 1,110,188 bytes total** (plus this README).

## What is REFERENCED on main (not duplicated)

- `docs/REPO_STATE.md` — the canonical state snapshot (refreshed by #174). Read it first.
- `SESSION_HANDOFF.md` — on main, byte-identical to the canonical variant.
- `soul.md`, `intent.md`, `memory.md`, `brain.md` — root 4-file foundation (#159).
- `docs/handbooks/` — 20 handbook PDFs + `docs/handbooks/README.md`.
  The live masterbook README copy (`~/workspace/masterbook-codex-brain/recovery-readme-2026-12-08.md`)
  is byte-identical to `docs/handbooks/README.md` on main (blob `8d34f0da`) — referenced,
  not duplicated. See `masterbook-recheck-2026-12-08.md` for the re-check findings.
- `.github/workflows/cmake-multi-platform.yml` — the live workflow file. The workflow
  patches in `workflow-patches/` are REFERENCE copies only; they are not live workflow
  files and must be applied from Glenn's browser/laptop (token lacks workflow scope).

## What was EXCLUDED (and why)

- **PR #139's stale snapshot** — superseded by this fresh placement; #139 is not rebased,
  not closed here (closable on Glenn's call).
- **IndiOSINT material** mixed into `~/workspace/recovery-prs/` — wrong repo.
- **Decompiled content: NONE placed.** REA pass 2 exercised decomp 0 times; clean rooms are empty.
- **Frankenstein tree** `~/workspace/recovery-prs/GhostMan612-Recovery-for-All-44894f3/`
  (517M, multi-PR) — never trusted as a clean tree; not read from, not placed from.
- **Full-tree clones** (`audit-*-main/`), **`chunk*` / `coverage-schunk-*` /
  `invariant9-c16-*` / `ci-*.log` scratch** — logs are evidence, not placement material.
- **`*-pr/` and `fix-*/` API payload dirs** — intermediate JSON payloads; the readable
  reports are placed instead.
- **Merge-monitor raw job logs** (`job-168-flutter.log`, `job-168-fresh.log`,
  `job-170-fresh.log`, `job-172-fresh.log`, ~625 KB each) and the rebase scratch trees
  (`rebase-167/`, `rebase-172b/` base/head/main/merged file copies + payload JSONs +
  scripts) — the curated record is the two `REBASE-REPORT.md` files placed under
  `merge-monitor/`. Raw logs stay on the VM at
  `~/workspace/recovery-prs/merge-monitor-2026-12-08/`.
- **Workflow-patch scratch** — `webci-green-run-logs.zip` (binary), `webci-logs/`
  (raw logs), `webci-scratch/`, `webci-verify/` (scratch verification trees), and
  `webci-live-main.yml` (byte-identical to the live workflow on main, blob-verified).
- **Handbook PDFs** — already on main under `docs/handbooks/`; the QA book copy in
  `recon3-qa/` (`qa-book-v1.2.pdf` + `.txt` extraction) was not placed either.
- **Recon work copies** — `recon3-*/work/`, `recon3-qa/main/`, `recon3-react-web/files/`,
  `recon3-qa/tree-*.json`, `recon3-react-web/tree-0fa7641.txt` (copies of main files /
  audit scratch, not placement material). Only each lane's `findings.md` is placed.
- **Q2 LiteRT draft patch** (`q2-so-probe/q2-tflite-lib.DRAFT.patch`) IS placed under
  `workflow-patches/` as a DRAFT reference copy — it is gated by the Q2 LiteRT
  draft-patch gate (laptop decision, see the laptop handoff §1a).

## GGUF — canonical path (do not re-propose root)

The shared GGUF folder for ALL AI apps is `Documents/.Sovereign_GGUFs`
(`/storage/emulated/0/Documents/.Sovereign_GGUFs`). Root is out.
Snapshot copies of the shared spec live under `docs/state/gguf/`:
`SPEC.md` + `GLOBAL-SHARED-PATH-DESIGN.md` (copied from
`~/workspace/shared-gguf-store/`; the VM-side originals are canonical, these are snapshots).

## Left for the laptop crew (see `handoffs/laptop-handoff-round-3-2026-12-08.md` §1–§3)

- Workflow patches (§1a canonical order P10→P11→P7→P6-by-hand→P8→P9→P5→P15→P18a→
  P19→P19b→Q2-DRAFT→Q23→WEB-CI-1→WEB-CI-2) — Glenn's browser/laptop step (workflow scope).
- Q2 LiteRT draft-patch gate.
- All Moto G / device legs (incl. #56, #54, #190-equivalent device checks).
- Full Glenn-decision list (§3 of the handoff).
- Masterbook Drive rebuilds (Local AI 4-pack, QA v1.2 D15-conformant) — see
  `masterbook-recheck-2026-12-08.md`.
- Council chain — fleet-level, not built for this repo.
