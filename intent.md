<!-- Genesis: new file, 8 Dec 2026 — Recovery-for-All repo-root cognitive file, 4-file protocol (Vision-Engine PR #47 model). -->
# intent.md — Recovery-for-All

**What this file is.** Recovery-for-All's repo-root cognitive file under
the 4-file Cognitive Root Protocol. The north star, the locked decisions,
the active milestone and its Work Orders, and the explicit non-goals.
Updated per milestone or ADR lock; finished phases move to history, not
to the bin. Distinct from the Codex Brain skill and from the Drive/SQLite
Codex store. If this file disagrees with `RULES.md`, `RULES.md` wins.

## North star

An offline-first recovery companion a person can trust with their worst
day: counters, journal, meetings, and SOS that work with no signal;
private records encrypted on-device; a companion that never punishes;
help that is never gated behind payment, currency, or a server being up.
Nothing ships on a claim the gates did not prove.

## Where the product stands (verified live 8 Dec 2026)

- **Wave 2 reconciliation COMPLETE (8 Dec 2026).** Main: `44894f3`
  ("feat(quests): habit-strength score wired into quest streak (REA
  clean-room) (#144)"). Wave 2 closed at `0fa7641` ("docs(state):
  refresh REPO_STATE snapshot — Wave 2 complete (8 Dec 2026)
  (#158)"); since then #143 (REA growth stages) merged as `2604e81`
  and #144 (REA habit-strength) merged as `44894f3`. Batch 1 (13
  merges), batch 2 (7 merges), #135, and all 11 remaining handbook
  placements are on main. 20 handbook PDFs under `docs/handbooks/`
  (live-tree count at `44894f3`; `docs/REPO_STATE.md` says 21 — off by
  one, to be corrected at the next refresh). Masterbook buildout
  CLOSED 6 Dec 2026 — "place them all" (Glenn, 8 Dec ~00:15 CST) is
  complete in this repo. Masterbook re-check 8 Dec ~10:00 CST:
  NEEDS-UPDATE, NEED-NEW none (see `memory.md`).
- **Open PRs: 5, all drafts.** #140 REA clean-room draft; #139 state
  handoff (stale, main `9328a69`); #56 / #54 device-gated code drafts;
  #4 never merges (content ported by #68).
- **Open issues: 4** — #132, #133, #134, #136, all flake/tracking
  (see `memory.md`).
- **UI/UX 17-phase program complete** (Phases 0–17, device-verified).
  Splash Layers 1+2+3 built (#145 Layer 2 merged 8 Dec).
- **GGUF hardened shared path on main** (D9–D14, #146): SAF grant,
  `models.json` index, lease/refcount deletion guard, missing-model
  scan, 2× free-space gate, onboarding copy.
- **Line coverage 58.18%** (20,329/34,940 lines); branch coverage is
  NOT measurable from `flutter test --coverage` (Dart emits line data
  only). Full suite ~1,613 passed, 2 skipped (8 Dec, #135 merge
  record).
- **No release on any store track is recorded.** `RELEASED` in the
  ledger means merged + green CI + evidence; `DISTRIBUTED` means a
  build is actually available to users. Nothing here is `DISTRIBUTED`.

## Locked decisions

- **GGUF store — `Documents/.Sovereign_GGUFs` via SAF, never storage
  root.** Canonical for ALL Sovereign Android apps (Glenn, 6 Dec 2026,
  re-confirmed 7 Dec; scan-in-place alternative proposed then CLOSED
  7 Dec ~16:44 CST — keep the shared folder). Root re-point PR #131
  closed unmerged.
- **QA D15 — one JSON file per QA run** at
  `docs/qa/runs/<date>_<sha>.json`; status `pass | fail | flaky |
  quarantined`. Settled by Glenn, 6 Dec 2026.
- **Auto-merge order (Glenn, 7 Dec 2026 ~17:17 CST):** merge only after
  CI is verified green on the PR head AND the PR is MERGEABLE/CLEAN
  (both CI jobs — Flutter + Atlas); mark drafts ready first;
  squash-merge; prune the branch only after confirming the merge, as a
  separate step, never chained; red stays open. Applies to handbook and
  knowledge-base draft PRs too.
- **VersionCode rule (P-PB-7):** `versionCode = major*10000 +
  minor*100 + patch` from the `versionName` in `pubspec.yaml`.
  Current release is 1.0.4+10004 (transition completed 2026-12-19);
  future releases derive from their own versionName. VersionCode is spent **per track**, not per
  project (retraction recorded in `AGENTS.md`); promotion between
  tracks reuses it. Never renumber downwards.
- **D0-01 – MIT license vs prior proprietary claim (approved
  2026-11-29, `430fc00`):** keep `LICENSE` as MIT untouched; no
  exclusivity claim added; third-party attribution via `NOTICE` /
  in-app licenses. Formal human legal/provenance review remains a
  post-Phase-0 check.
- **D0-02 – remote Community Circle sharing (approved 2026-11-29):**
  keep `CommunityFeedService.remoteWritesDisabled` (`kReleaseMode =>
  true`) until D0-03 and P0-09 two-device acceptance pass; explicit
  local/read-only fallback preserved.
- **D0-03 – server-issued moderator claims (approved 2026-11-29):**
  `isModerator()` reads only the ID-token `moderator` claim; both rules
  files enforce `request.auth.token.moderator == true`; client-side
  `feed_moderator_v1` trust removed.
- **D0-04 – remote post erasure / legacy v1 owner mapping (approved
  2026-11-29):** `circle_v2` owner-bound deletion; legacy
  `community_feeds` strictly read-only until an explicit retirement
  plan is approved.
- **Flaky-test policy (Q18):** tracked issue + owner + 24-hour SLA, or
  a fix — never re-run-and-hope, never weaken a timeout.
- **Minnesota-first doctrine:** fallbacks center Twin Cities; MN feeds
  first; other states are additive.
- **Tailoring doctrine:** onboarding choices drive the dashboard,
  meeting fellowships, and downloads. Never show the user everything —
  show what they chose.
- **Splash template (Glenn, 7 Dec 2026):** three layers — (1) launch
  theme windowBackground drawable, (2) SplashScreen API, (3) launch
  composable/widget with a full animated image. Never plain white/black
  on cold start, no video player on launch path, no web-fetched images,
  no invented logo. All three layers are built here; no red-light mode
  (Glenn's call); logo Lottie is a separate design task.

## Active milestone — Wave 3 (dispatched on the parent's call, not started)

Wave 3 is specced in the local reconciliation spec
(`~/workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md`,
not in the repo) and ready to dispatch: fellowship notifications
(#33/#34/#37 combined, one PR), withdrawal timeline + trigger analysis
(#36), debounced autosave journal UX (#8), PWA manifest categories
(#9). All four touch disjoint files. None is authorized until
dispatched.

## Work Orders (build instructions, not authorization)

- **Spec → Implementation → Verification Ledger** —
  `blueprints/SPEC_IMPLEMENTATION_LEDGER.md` is the status source of
  truth. A merged plan PR is not delivery; only `RELEASED` rows have
  code merged and green CI on `main`. A docs-only change never advances
  a row.
- **Decision-gated, spec-only (never built without Glenn's call):**
  Dart P9/P12/P14/P27/P29b; Git P12/P13/P14; QA Q6/Q16; React P-RT-10;
  Play Billing P-PB-1/2/3/5/6/9; Flutter P-FP-2–P-FP-6.
- **uuid@9.0.1 / firebase-admin 14 — specced, not built:** firebase-admin
  → ^14.5.1 + modular moderator-claims script + uuid ≥ 11.1.1
  (GHSA-w5hq-g745-h8pq / CVE-2026-41907); major bump of a privileged
  script, Glenn's call.
- **Q2 LiteRT `.so` build — pending:** a detached source build under
  `~/workspace/recovery-prs/q2-so-probe/` to produce
  `libtensorflowlite_c.so` so the Q2 model-accuracy test can execute
  instead of skipping. Promote only if the build produces the `.so`
  AND the test executes and passes locally.
- **Workflow patches — drafted, Glenn applies:** 12 patches under
  `~/workspace/recovery-prs/recon2-workflow-patches/` (canonical order
  P10 → P11 → P7 → P6 → P8 → P9 → P5 → P15 → P18-A → P19 → P19b → Q2 →
  Q23). The token cannot push `.github/workflows/*`.
- **Device legs owed (Moto G, Glenn-side):** GGUF T1/T2/T7 + D13/D14
  device checks; splash cold-start gate (API 31+ + pre-31); PWA install
  appearance; #54/#56 device checks; SOS rules deployment
  (owner-authorized step from #68); Q19 ADB smoke script device run;
  on-device pass of each D1–D4 flow.

## Explicit non-goals

- No paid tier until D1 is decided. Recovery is a free recovery
  companion; billing is a product decision first, code second. If yes,
  D2 is a one-time lifetime unlock, not subscriptions. C9 (Pack 6
  subscription state machine) is PARKED until D1.
- No remote Circle publishing until the trust controls land (D0-02 /
  D0-03 / P0-09 two-device acceptance). Remote moderation writes are
  local-only by design (C5): there is no authorisable moderator claim,
  so the rules deny remote `status` writes.
- No GGUF model on 1 GB devices, ever (`blueprints/gguf-feasibility.md`
  — deferred LLM spec). The scripted coach remains the floor.
- No cloud sync of private journal content. The `cloudSync` capability
  does not synchronize journal content.
- No clinical efficacy claim. Outcomes are personal.
- No re-freeze or re-numbering of versionCode downwards; no hand-bumped
  build number to dodge the derived value — the jump was the rule working.
- No weakening any timeout to clear a flake. No re-running-and-hoping.
