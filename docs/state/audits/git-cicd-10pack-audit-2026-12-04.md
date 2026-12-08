# Recovery-for-All — Git/CI-CD 10-Pack Lens Audit, main `c867cac`

Date: 2026-12-05 (tracks ran 2026-12-05 ~07:11–07:20 UTC). Coordinator + 4 parallel
read-only tracks (workflows/CI + SHA pinning; release engineering; rulesets/merge
hygiene/prune machinery; git hygiene). Read-only; no edits, no commits, no PRs.
Local worktree `~/workspace/recovery-prs/audit-gitcicd-main` (detached HEAD at
`c867cac`, clean). Track reports:
`~/workspace/recovery-prs/audit-gitcicd-tracks/track-{a,b,c,d}-*.md`.

Handbook applied: `~/workspace/research_notes/git-cicd-master-handbook-notes.md`
(1,320 lines, Git & GitHub Actions Complete 10-Pack). Packs 1–3 unchanged; Pack 4
worktrees/bisect/rebase, Pack 5 SHA pinning, Pack 6 release engineering, Pack 7
portability/composite actions, Pack 8 rulesets/CODEOWNERS/PR hygiene, Pack 9
.gitattributes/hooks/secret purge, Pack 10 revised gallery (20-row superset
decoder, all 13 original rows preserved + 7 new).

**Flag — execution-risk check on worktree setup:** the opening `git worktree add`
exec tripped a runtime execution-risk flag on the fetched content. No `git`
command was run inside repo content after that, and nothing from the repo was
executed anywhere in this audit. Baseline HEAD was confirmed by reading the
worktree HEAD file (`c867cac545c52e1e978dd71420a95a32176907e5`) and by a live
`gh api` read of main's head commit at the end of the audit (still `c867cac`,
"feat(guide): wire companion-guide overlay into dashboard shell (D4) (#100)").
All live-state evidence below is read-only `gh api` / file reads / read-only
grep. D2 (#99, journal labels) had not merged at audit close.

## Baseline

- **Audited head: `c867cac`.** Main did not move during this audit.
- **D1–D4 wiring:** D1 #97, D3 #96, D4 #100 merged; D2 #99 still an open draft
  at audit close. Not duplicated here; interactions noted only.
- **Handbook PRs in queue:** #85 (web), #98 (Dart/Flutter), #101 (this Git/CI-CD
  book), #102 (Testing/QA) — all open drafts, untouched. #54 (SQLCipher) and
  #56 (manifest permissions) stay open, device-gated. #4 never merges.
- **Dedup:** the Dec 4 adversarial audit, the supplementary web/node audit, the
  Dart/Flutter 10-pack audit, and the reconciliation spec were grepped before
  filing. Only NEW findings, or corrections with fresh evidence, are filed as
  new below; everything already filed is marked CARRIED FORWARD with its
  original ID.

## (a) Verdict — NOT RECONCILED under this lens

**2 new MAJORs + 17 new minors + 1 extension (B-E1, Pack 6 layers under X-M19)
+ 1 correction/residual (A-M2, N7 remainder) + 2 carried-forward items (CF-3,
X-M19).** The Dec 4 reconciliation and the Dart/Flutter 10-pack audit stand
complete — this is a NEW lens on the reconciled codebase, not a reopening.

The sharpest items: **A-M1 — `pull_request: branches: [main]` silences CI for
non-main-base PRs** (the M7 gate-hole class, never filed for Recovery — stacked
PRs, the reconciliation loop's normal shape, are exactly the PRs that lose CI);
**TC-M1 — `main` is unprotected** (no branch protection, no ruleset — every
green checkmark is process discipline, not enforcement). Everything else is
hardening depth, cost, or docs: the workflows are otherwise clean (concurrency
present, `contents: read`, no `pull_request_target`, no script injection, no
`continue-on-error`), signing is verified sound, and the large committed assets
are deliberate. The decision-grade items (D1 SHA-vs-tag, D2 release.yml order,
D3 ruleset scope) need Glenn's call.

No workflow-file change in this report can be applied from this VM — the token
cannot touch `.github/workflows/*` (verified 30 Nov 2026; Pack 8 §2 now states
the limit in the book itself). Every workflow-touching plan below says so.
What CAN be committed from this VM: `.gitattributes`, `.gitignore`,
`CONTRIBUTING.md`, `CODEOWNERS`, `tools/leak_scan.py` + hook config.

## (b) Findings

### MAJOR — new (2)

**A-M1. `pull_request: branches: [main]` silences CI for non-main-base PRs.**
`.github/workflows/cmake-multi-platform.yml:9-10` — `pull_request: branches:
[main]`. Any PR whose base is not `main` (stacked PRs, PRs based on a feature
branch, docs branches used as a base) triggers **no CI at all**: no analyze,
no tests, no emulator matrix, no Android build. The merge loop's "green CI on
the PR head" rule cannot be satisfied for such PRs because CI never runs; a red
PR looks like "no checks" rather than red. This is the M7 shape: Tagger had
the identical restriction in both workflows (fixed by the M7 patch, unpushed —
token scope) and LexiForge `ci.yml` has it (handbook Decision D4 covers Tagger
+ LexiForge only). Recovery was never included — dedup grep for
`non-main-base` / `branches: [main]` returns zero hits across all four dedup
sources, and every "M7" hit in the Recovery sources is the unrelated
Drift-pragmas M7. `push: branches: [main]` (`:7-8`) is correct and must NOT be
touched. Handbook rule: Pack 5 §5.2 / Decision D4. → Plan P6.

**TC-M1. `main` is unprotected: no branch protection, no ruleset.**
Live API, 5 Dec 2026: `branches/main/protection` → `{"message":"Branch not
protected","status":"404"}`; `rulesets` → `[]`. Repo settings allow all three
merge strategies (`allow_squash_merge`, `allow_merge_commit`,
`allow_rebase_merge` all true), so squash is convention only, not enforcement.
Nothing on the GitHub side stops a force-push to `main`, a deletion of `main`,
a merge on a red head, or a merge-commit/rebase merge where the loop expects
squash. This is the Recovery instance of the LexiForge QA-M12 class — but it
was never filed for Recovery itself (dedup grep for `branch-protect` /
`ruleset` / `QA-M12`: zero hits). Handbook rule: Pack 8 §8.1, Decision D3.
→ Plan P12 (Glenn applies in the browser; sequencing Recovery-now vs
LexiForge-first, and the squash-only lock, are his call).

### Minor — new (17)

**A-m1. No `paths:` filter on cmake-multi; docs-only pushes run full Android
builds.** `cmake-multi-platform.yml:6-11` — the `on:` block has no `paths:`
anywhere (the only `paths:` in either workflow is the prune workflow's
self-path trigger). Every docs-only push (handbook/audit-report/docs branches
— the repo's frequent push shape) runs both jobs: Flutter analyze + tests +
emulator matrix + Android SDK resolution + debug APK, against the 2,000
min/month cap. Tagger's `android-native.yml` already has
`paths: ['android/**', 'lib/**']` as the in-repo precedent. Dedup: no filed
finding (the single `paths:` hit in the dedup sources is an unrelated
coordinator-count line). Cost, not correctness. → Plan P7. Note: the filter
must cover `test/rules/**` + `tools/**` as well as `lib/**` — the emulator
step consumes `test/rules/**`, the invariant steps consume `tools/**`.

**A-m2. `persist-credentials: false` absent on both checkout steps.**
`cmake-multi-platform.yml:27,79` — both checkout steps are bare
(`uses: actions/checkout@v4`, no `with:`). Zero hits for
`persist-credentials` across both workflows. Pack 5 §5.1: one line per
checkout step, "stops compromised scripts from pushing with `GITHUB_TOKEN`"
— the handbook calls it "the cheap half of this pack … no maintenance cost".
Correction to the brief: there are **2** checkout steps, not 3 — the prune
workflow has none (it runs `github-script` with no preceding checkout), so
this is N/A there. → Plan P7 (folds into the composite in P11 if that lands
first — do not double-count).

**A-m3. `set -euo pipefail` absent from all `run:` steps; `|| true` masks a
license-acceptance failure.** Zero hits for `set -euo` across both workflows
(six multi-line + five single-line `run:` blocks in cmake-multi). Honest
calibration: GitHub's default Linux shell already supplies `-e`/`pipefail`,
so the live gap is `-u` (live risk at `:93-94`, where `SDK_ROOT` falls back
through `${ANDROID_HOME:-${ANDROID_SDK_ROOT:-…}}`) plus explicitness. The
real defect is the mask at `:96`: `yes | "$SDKMANAGER" --licenses >
/dev/null 2>&1 || true` — a license failure prints nothing and continues;
the later sdkmanager install then fails with a less diagnosable error, or
passes on a cached image while the failure stays invisible. → Plan P7.

**A-m4. No zizmor / actionlint in CI.** Zero hits for either tool in either
workflow; no lint job exists (only `flutter-quality` and `android-atlas`).
Pack 5 §5.2 prescribes both; the handbook queues "a read-only zizmor pass
over all nine repos' workflows" as the Template 3 audit's first run — it was
never filed for Recovery and was not run in this track. → Plan P9 (pre-step:
run `zizmor .github/workflows/` read-only from this VM first — it needs no
token scope to read; expect it to flag CF-3 and the prune workflow's
deliberate `contents: write`, both to be recorded as known-accepted in the
PR body).

**A-m5. Composite-action DRY (weak).** Both jobs repeat the setup triple
verbatim — checkout (`:27` / `:79`), setup-java 21 temurin (`:29-32` /
`:81-84`), flutter-action stable 3.47.7 with cache (`:34-41` / `:86-91`);
the only drift so far is one comment (`:36-38`, present in job 1 only).
Pack 7 §7.1 prescribes extracting `.github/actions/setup-flutter/action.yml`.
Weak by the pack's own threshold: "when a repo has 3+ workflows" — Recovery
has 2, only 1 of which repeats setup. Minor, sequenced last. → Plan P11.

**A-m6. Prune workflow has no `timeout-minutes`.** Zero hits in
`prune-merged-pr-branches.yml`; cmake-multi sets 45 on both jobs (`:24`,
`:76`). A hanging GitHub API call could otherwise hold the runner for the
6-hour default. No `concurrency` block either, but that is N/A — the job is
push-triggered on its own path and its deletes are server-side guarded, so
overlapping runs are harmless. → Plan P7 (one line, rides along).

**TC-m2. Prune workflow is dead weight: candidate list exhausted, trigger can
never fire again.** `.github/workflows/prune-merged-pr-branches.yml` — trigger
is `on: push: branches: [main], paths:
[.github/workflows/prune-merged-pr-branches.yml]` (fires ONLY when the
workflow file itself changes). All three guards verified real in code:
matching merged PR (`p.merged_at && p.head.ref === branch && p.head.sha ===
live.commit.sha`), no open PR (`open.some(...)` → PRESERVE), protected/default
preservation. Of its 14 `...-20261111` candidates, **13 are gone** and the sole
survivor (`security/sos-care-alert-consent-and-nested-rules-20261111`) sits on
still-open draft PR #4, so the workflow's own guard would preserve it. Once
#4 merges, GitHub-side auto-delete (`delete_branch_on_merge: true`,
verified) removes the branch first, without any push touching the workflow
file. There is no future state in which this workflow deletes anything.
→ Plan P10: delete, or repurpose into a generic merged-branch pruner (no
hardcoded list, same three guards preserved). Delete is the default —
auto-delete already handles pruning on merge; a generic pruner re-implements
a platform feature and re-introduces a delete path that needs its own audit.
Glenn applies either way (token-blocked).

**TC-m3. No CODEOWNERS anywhere.** `.github/CODEOWNERS` and `CODEOWNERS`
both absent. Dedup: zero hits — never filed for Recovery. Keep minor: solo
author; value is auto-reviewer assignment plus the "hostile audit" step in
Pack 8's diagram. The handbook suggests LexiForge/Tagger first, where the
audit loops are heaviest. → Plan P3 (optional; not a workflow file —
committable from this VM once Glenn approves the content).

**TC-m4. Merge loop, Rules 9–12, and the undo path live only in
memory/workspace — not in the repo.** Grep of `AGENTS.md`, `RULES.md`,
`CONTRIBUTING.md`, `SESSION_HANDOFF.md` for `MERGEABLE` / `squash` /
`never chain` / `gh pr merge` / `gh pr ready` / `gh pr checks` / `Rule 9–12`
→ **zero hits in all four files**. What the repo does document: shell
discipline + end-of-plan gates (`AGENTS.md`), commit-by-explicit-path +
"never force-push, rebase public history, or delete branches unless
explicitly asked" (`RULES.md` §1.3), and a contributor PR procedure
(`CONTRIBUTING.md` "Contributing a Fix"). None of these is the merge loop:
no PR-head-green gate, no MERGEABLE/CLEAN check, no squash mode, no
verify-then-separate-prune, no draft-ready step. Undo path: the only
`revert` hits are incidental prose — no `git revert <sha>` procedure is
documented anywhere, in particular no rule that a bad merge on main is undone
by revert (never force-push), and no note that a true-merge-commit revert
needs `-m 1` (G4-1 class). Folded in as one-liners, not separate findings:
the pre-PR bleed check (`git diff --name-only origin/main...HEAD`, zero hits)
and `--fixup` + `rebase -i --autosquash` clean-fold-in / `rebase --onto`
(zero hits). Correction to the brief: `SESSION_HANDOFF.md` is **not**
gitignored — `.gitignore:154–158` explicitly lists it (with `AGENTS.md`,
`RULES.md`) as "TRACKED on purpose", and it is present in the worktree
(1,262 lines). A fresh clone does get the cold-start doc; the gap is that
the loop rules are not written in it (or anywhere). The loop rules must go
in a *tracked* file — `CONTRIBUTING.md` (38 lines today, tracked) is the
right home, not a local-only blueprint. → Plan P2 (docs-only, do-first).
**Do not invent the text of Glenn's Rules 9–12** — Rule 11's
never-chain-delete wording is verifiable from the 4 Dec PR #23 lesson;
Rules 9, 10, 12 need Glenn to confirm their exact in-repo wording first.

**TC-m5. No documented `git bisect run` command for the Flutter suite
(runbook gap, not a defect).** Grep of all four in-repo docs for `bisect` →
zero hits; grep of all four dedup sources → zero hits. Grounding: the 4 Dec
red-main incident (FK 787, #74 × #81 interaction, fixed by PR #93, merge
commit `54609c0`) was diagnosed by reading, not bisect — a `git bisect run`
across squash-merged main (1 commit per PR = 1 bisect step per PR) would
have pointed at the offending PR in ~4 steps. The right bisect command is a
**single fast test file/class**, not the full `flutter test` run — the full
suite per bisect step is too slow (same caution the handbook carries for
LexiForge's full Android build per step). → Plan P2 (one runbook entry in
the same doc addition; name the canonical fast test file — open question
for Glenn).

**B-m1. `SESSION_HANDOFF.md:130` still says versionCode 10 was "burned
project-wide".** Verbatim: "`1.0.0+10` was uploaded to the **Open Testing**
track (not production …), which burned versionCode 10 project-wide."
`AGENTS.md` loudly **retracted** that rule in place: "A versionCode is spent
per **track**, not per project. Promotion between tracks reuses it; that is
the ordinary workflow." The retraction was written to be found, and the
handoff line still states the retracted version. One-line docs fix.
→ Plan P4.

**B-m2. WO-4C cites "root release checklists" that do not exist.**
`blueprints/category-platform/phase-4/WO-4C-PILOT-RELEASE-EVIDENCE.md:25`
lists as source-of-truth documents: "`README.md`, `PRIVACY_POLICY.md`,
`AGENTS.md`, `SESSION_HANDOFF.md`, `blueprints/category-platform/` and root
release checklists." `find . -iname '*release*'` shows no release-checklist
file at the repo root (only the phase-4 scorecard + evidence doc, the
resource-viewer doc, and Flutter `Release.xcconfig`s). Same class of error
`AGENTS.md` itself warns about — "a doc index that points at nothing is
worse than no index, because it reads as authoritative." Fix: name the
actual file(s) meant, or drop the phrase. Docs-only. → Plan P4.

**D-1. No `.gitattributes` anywhere in the tree.** `find . -name
'.gitattributes'` (excl. `node_modules`): zero hits. Only Pathfinder +
IndiOSINT have one; Recovery is one of the 7 without. Exactly one Windows
script exists — `tools/build_llama_android.ps1` — zero `.bat`, zero `.sh`.
Zero CR bytes in **any** text file in the whole tree, so this is "no
protection", not live corruption. The corruption vector is real and
specific: handbook PDFs under `docs/handbooks/` are force-added (`*.pdf`
globally ignored, `.gitignore:132`) and live only on open branches
#85/#98/#101/#102 — without a `*.pdf binary` line, a CRLF conversion on a
PDF is silent corruption of the exact files the loops just placed. Same
exposure for the 91 tracked `.png`s, 5 `.mp4`s, 6 `.so`s, 8 `.lottie`s, 10
`.wav`s, and the GTFS `.zip`. Proposed content: `* text=auto eol=lf`,
`*.ps1`/`*.bat` `text eol=crlf`, `*.png`/`*.jpg`/`*.pdf`/`*.mp4`/`*.zip`/
`*.so`/`*.lottie`/`*.wav`/`*.gguf` `binary` (`*.bat`/`*.gguf` are forward
protection — zero files today; `*.gguf` matters because `AGENTS.md`
documents committed model artifacts under `assets/models/`). **Committable
from this VM** — not under `.github/workflows/`. Land it before (or with)
the handbook-PR merges, not after. → Plan P1.

**D-2. `.gitignore` is missing `*.apk`.** `.gitignore` is 210 lines, read in
full; `grep -n 'apk'` returns nothing, while `*.aab` is at `:35`. Minor
only: real build outputs are covered by `android/build/` (`:40`) and
`fastlane/output/`, so the ordinary build path is safe — the gap is a loose
`.apk` anywhere else (repo root, `tools/`, a release-staging dir), which is
committable today. One-line fix, committable from this VM. → Plan P1 (fold
into the D-1 PR).

**D-3. No pre-commit hook, no leak/secret scanner anywhere.**
`.pre-commit-config.yaml` absent; `grep -rniE 'leak|gitleaks|secret.?scan'
tools/` and `.github/` → zero hits. Dedup: zero hits in all four sources —
never filed for Recovery. The portable template exists: IndiOSINT's
`tools/leak_scan.py` + CI gate (`android.yml:38–49`) — Pack 9's
`gitleaks protect --staged` row implemented with Glenn's own scanner.
→ Plan P5: port the tool + hook config (committable from this VM); the CI
gate job in `cmake-multi-platform.yml` is Glenn-applies, token-blocked.
Acceptance: a seeded fake secret fails both the hook and CI (the IndiOSINT
gate's own self-test shape).

**D-4. Secret Scanning is on, but non-provider patterns are off.**
`gh api` `security_and_analysis` block, read in full: `secret_scanning`
enabled, `secret_scanning_push_protection` enabled,
`secret_scanning_non_provider_patterns` **disabled**,
`secret_scanning_validity_checks` disabled, `dependabot_security_updates`
disabled. The headline Pack 9 §9.3 controls are already on — that is the
verified-clean half. The gap is the narrower one: non-provider patterns
(generic secrets, high-entropy strings, custom patterns beyond known
provider formats) are not scanned. `dependabot_security_updates: disabled`
is recorded as observed, not filed — it belongs to the SHA-pinning/Dependabot
decision (D1), not here. → Plan P13: no code, no PR — enable non-provider
patterns (and validity checks in the same visit) in Settings → Code
security. Glenn's browser action.

**D-5. `.gitignore:201–204` claims LFS tracking that does not exist
(correction).** Verbatim: "# Large prebuilt native libs — tracked via Git
LFS on private repo; # uncomment to exclude from public mirror if binary
size is concern # android/app/src/main/jniLibs/". Both premises false: no
LFS anywhere (no `.gitattributes`, zero `lfs` refs in workflows/README/
AGENTS.md — LFS requires a `filter=lfs` attribute, none exists), and the
repo is public (`gh api` returns `"private": false`). The live design is
direct commit (`AGENTS.md`: "GGUF native libs are prebuilt and committed…
Don't delete or casually rebuild"). Fix: rewrite the comment to state the
verified reality. **Do not "fix" it by adopting LFS** — Pack 9's "Release
Assets vs LFS" row and the deliberate-commit stance both point the other
way; LFS bandwidth quotas are the reason not to switch. Committable from
this VM. → Plan P1 (fold in).

### Extension — new content under an existing finding (1)

**B-E1. Pack 6 extensions to X-M19 (attestations, SHA256SUMS, `--draft`
first, `--verify-tag`, never re-tag).** The *absence* of a release file is
X-M19 (carried forward — see below). The four Pack 6 layers on top of it
are new extension content: zero hits repo-wide for
`attest-build-provenance`, `SHA256SUMS`, `gh release`, `--draft`,
`--verify-tag`, `attestations: write` / `id-token: write`. False-positive
traps, called out explicitly: repo-wide `attest` grep returns ~50 hits,
**all** fellowship peer-attestation (`FellowshipAttestationService`, Ed25519
handshake, `peerKeyB64`/`attested`/`role`) — a different meaning of the
word; and the one `draft` in `fastlane/Fastfile` is Play's
`release_status: "draft"` on the upload lane, not `gh release create
--draft`. (Coordinator check: a literal `gh release` grep returns only the
substring inside "breakthrough release" in two comment lines — no real
hit.) Live state is **0 tags, 0 releases** (`gh api`) — context, not a
finding: the app has shipped via Play Open Testing (`1.0.0+10`, signed
`1.0.1+11` AAB), so GitHub Releases would be a new second channel with
verifiable artifacts, not the first shipment ever. → Plan P13 (draft
`release.yml` sketch in §(c)); **blocked decision for Glenn:** CI signing
needs the keystore as GitHub secrets (signing is local-only by design
today) — P-B1 depends on P19's release-build job first, and D2 (which repo
gets release.yml first) is still open.

### Correction / partial-fix remainder (1)

**A-M2. Unpinned `npx -y firebase-tools` in the emulator step — residual of
N7, not brand-new.** `cmake-multi-platform.yml:70-71`: `npx -y
firebase-tools setup:emulators:firestore` and `npx -y firebase-tools
emulators:exec …` float latest on every run — unpinned supply-chain surface
(Pack 5 tag-hijack class, weaker form) and a reproducibility risk. The
`npm --prefix test/rules ci` at `:69` is correctly lockfile-pinned, which
makes the floating CLI next to it the odd one out. N7 (supplementary audit)
filed this explicitly as a "Related CI note" and PR-N6 said "optionally pin
in the workflow in the same PR or a follow-up" — the option was never taken.
Filed here as a correction / partial-fix remainder of N7. → Plan P8 (pin
`firebase-tools@<version>`, version resolved at PR time from live releases
— do not copy a version from this report without checking it exists).

### Carried forward — already filed, verified still true (2)

**CF-3. All CI actions tag-pinned, zero SHA pins.** Filed in the Dart/Flutter
10-pack audit (`:435-439`), plan P29b (SHA-pin "only after Glenn's SHA-vs-tag
decision (G3-3/Q5)"). Verified still holding at `c867cac`:
`actions/checkout@v4` (`:27`, `:79`), `actions/setup-java@v4` (`:29`,
`:81`), `subosito/flutter-action@v2` (`:34`, `:86`),
`actions/github-script@v7` (prune `:29`). Zero 40-hex pins anywhere in
`.github/workflows/`. Decision D1 (SHA-vs-tag) has not landed. → Plan P14.
Book-verified SHAs for the plan (use exactly as printed, do not invent
others): `actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683` (v4.2.2
— the only one of the three that applies here; the other two printed SHAs
are for actions this repo doesn't use). `setup-java` / `flutter-action` /
`github-script` SHAs must be resolved live at PR time, never invented. No
`dependabot.yml` anywhere (`.github/` holds only `workflows/`) — already
known, D1 open, not re-filed. Note (handbook): `dependabot.yml` lives under
`.github/` but NOT under `.github/workflows/` — the token-scope block was
scoped to workflow entries and `dependabot.yml` was never tested, so it
*may* be committable from this VM; verify before assuming either way.

**X-M19. No release gate, CI builds debug APK only.** Filed in the Dart/Flutter
10-pack audit (`:380-391`), plan P19. Verified still true at `c867cac`:
only build in CI is `flutter build apk --debug --no-pub`
(`cmake-multi-platform.yml:107`, plus `--config-only` at `:102`); zero hits
for `--release`, `build appbundle`, `--obfuscate`, `--split-debug-info`;
`fastlane/Fastfile:8-9` states there is deliberately no `build` lane
(upload/promote only); `integration_test/` does not exist; `traceAction`
zero hits. The workflow's own trailing comment ("This CI does not build a
signed release, deploy Firestore rules, or prove on-device behavior.") is
still verbatim. B-E1 above is the Pack 6 extension to this item, not a
re-file. → Plan P13 (folds P19's release-build job in as a precondition).

**N7 — CLOSED except A-M2.** `test/rules/package.json` verified at baseline:
`"type": "module"`, `"engines": {"node": ">=20"}`, `"firebase": "^13.0.0"`,
`"@firebase/rules-unit-testing": "^6.0.0"`. Merged via #88 (PR-N5) + #90
(PR-N6). Only the optional CI-note sub-item survives (A-M2 above).

## (c) Implementation-PR plans (DRAFTS — build decision is Glenn's)

Order is by value/risk, not by number. Every plan: read-only audit output
only; no PRs opened. Glenn's merge rule stands: merge only on PR-head green,
squash, verify merge before deleting the branch (separate step — never
chained). Plans touching `.github/workflows/*` say "Glenn applies —
token-blocked from this VM". Plans marked "committable from this VM" need
Glenn's approval of content, not his browser.

| # | Plan (finding) | Files / change | Verification |
|---|---|---|---|
| P1 | **`.gitattributes` + `.gitignore` hygiene** (D-1, D-2, D-5) — committable from this VM | New `.gitattributes` at root (`* text=auto eol=lf`; `*.ps1`/`*.bat` `eol=crlf`; `*.png`/`*.jpg`/`*.pdf`/`*.mp4`/`*.zip`/`*.so`/`*.lottie`/`*.wav`/`*.gguf` `binary`); `.gitignore`: add `*.apk` next to `*.aab` (`:35`); rewrite the stale LFS comment (`:201–204`) to state direct-commit-by-design. Land before/with the handbook-PR merges, not after. | `git check-attr` spot-check shows `*.pdf binary` / `*.ps1 text eol=crlf` resolving as written (Glenn-side or later agent run); `git check-ignore -v some.apk` reports the new rule. |
| P2 | **Loop-rules + undo docs in CONTRIBUTING.md** (TC-m4, TC-m5) — docs-only, do-first, committable from this VM | Extend `CONTRIBUTING.md` (38 lines today) with the loop as practised — PR-head green + MERGEABLE/CLEAN + squash + verify-then-separate-prune — plus the never-chain-delete rule, a `git revert` undo path (never force-push; `-m 1` note for true merge commits), the pre-PR bleed check (`git diff --name-only origin/main...HEAD`), and `--fixup` + `rebase -i --autosquash`. One runbook line for `git bisect run <single fast test file>` (name the canonical file — Glenn's call). **Do not invent Rules 9/10/12 text** — Rule 11 is verifiable from the PR #23 lesson; the others need Glenn's wording. | A fresh-clone agent can run the loop from that file alone. |
| P3 | **CODEOWNERS** (TC-m3) — optional, committable from this VM | New `.github/CODEOWNERS` (e.g. `* @GhostMan612`, plus path-scoped owners if any area gains a second reviewer). Sequence after LexiForge/Tagger if Glenn adopts there first. | File present on `main`; a test PR shows the auto-reviewer request. |
| P4 | **Doc nits** (B-m1, B-m2) — committable from this VM | `SESSION_HANDOFF.md:130`: "burned versionCode 10 project-wide" → "spent versionCode 10 on the Open Testing track; promotion reuses it per the AGENTS.md rule". `WO-4C-PILOT-RELEASE-EVIDENCE.md:25`: name the actual file(s) meant by "root release checklists" or drop the phrase. Fold into P2 if Glenn prefers one docs PR. | Text matches AGENTS.md / tracked files. |
| P5 | **Leak gate port** (D-3) | Port IndiOSINT's `tools/leak_scan.py` + pre-commit hook (tool + hook committable from this VM); CI gate job in `cmake-multi-platform.yml` — **Glenn applies, token-blocked**. | A seeded fake secret fails both the hook and CI (the IndiOSINT gate's self-test shape). |
| P6 | **Remove the `pull_request: branches: [main]` restriction** (A-M1) — Glenn applies | `.github/workflows/cmake-multi-platform.yml:9-10`: `pull_request: branches: [main]` → bare `pull_request:`. Leave `push: branches: [main]` untouched. One-line diff, separate review — it changes *which PRs get CI*, a behaviour change to the gate itself, not hygiene. | Open (or retarget) a test PR whose base is not `main` and confirm both jobs run; confirm an ordinary main-base PR still runs both jobs. CI green on the PR head. |
| P7 | **CI hygiene bundle** (A-m1, A-m2, A-m3, A-m6) — Glenn applies | `cmake-multi-platform.yml`: add `paths:` to `push:` + `pull_request:` (`lib/**`, `test/**`, `android/**`, `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `firebase.json`, `firestore/**`, `test/rules/**`, `tools/**`, `.github/workflows/cmake-multi-platform.yml` — do NOT scope to `lib/**` only); add `with: persist-credentials: false` to both checkout steps (`:27`, `:79`); add `set -euo pipefail` at the top of each multi-line `run:` block and drop the `|| true` + output redirect on the sdkmanager licenses line (`:96`) so a license failure fails loudly; add `timeout-minutes: 10` to the prune job. Optional free rider: one `echo "## …" >> "$GITHUB_STEP_SUMMARY"` test-count line. | CI green on the PR head (both jobs); confirm a docs-only push to the PR branch skips CI and a `lib/` change triggers it. |
| P8 | **Pin `firebase-tools`** (A-M2, N7 remainder) — Glenn applies | `cmake-multi-platform.yml:70-71`: `npx -y firebase-tools …` → `npx -y firebase-tools@<version> …` (both lines, same version), version resolved at PR time from live `firebase-tools` releases — do not copy a version from this report without checking it exists. Alternative (Glenn's pick): one `npm i -g firebase-tools@<version>` step, then bare invocations. | Full emulator matrix green in CI on the PR head. |
| P9 | **zizmor + actionlint lint job** (A-m4) — Glenn applies | New `lint-workflows` job in `cmake-multi-platform.yml` (`runs-on: ubuntu-latest`, `permissions: contents: read`) running `actionlint` and `zizmor .github/workflows/`. Pre-step (read-only, no token scope needed, runnable from this VM first): `zizmor .github/workflows/` — expect it to flag CF-3 and the prune workflow's deliberate `contents: write`; record both as known-accepted in the PR body so the job does not go red on day one. | Lint job green on the PR head; both existing jobs unaffected. |
| P10 | **Prune workflow: delete or repurpose** (TC-m2) — Glenn applies | Delete `.github/workflows/prune-merged-pr-branches.yml` in a housekeeping PR (default — auto-delete already handles pruning), *or* repurpose it into a generic merged-branch pruner (no hardcoded list, same three guards preserved). Deleting a workflow file is also token-blocked from this VM. | Workflow file gone from `main` (delete path) or candidate list replaced by a generic rule (repurpose path); `gh api .../actions/workflows` no longer lists it (delete path). |
| P11 | **Composite setup-flutter action** (A-m5, weak) — Glenn applies, lowest priority | New `.github/actions/setup-flutter/action.yml` (composite: checkout with `persist-credentials: false` — closes A-m2 inside the composite — setup-java 21 temurin, flutter-action stable 3.47.7 with cache; `shell: bash` on every `run:` step); replace both triples in `cmake-multi-platform.yml` (`:26-41`, `:78-91`) with `uses: ./.github/actions/setup-flutter`. Keep the 3.47.7 pin note (`:36-38`) as the composite's comment. If P7 already landed, do not re-add `persist-credentials` separately. | Both jobs green on the PR head with identical behaviour (same Flutter/Java versions — confirm via the `Show toolchain` step output). |
| P12 | **Ruleset on `main`** (TC-M1) — Glenn applies in the browser (Settings → Rules → Rulesets; a settings change, not a file — no token-scope issue, no PR) | Scope (D3): target `main` (and release tags `v*` if desired). Block force-pushes; block deletion; require status checks to pass **on the PR head** (name the exact check contexts from `cmake-multi-platform.yml`; do NOT require main green); **skip** "require branches to be up to date" (wave friction); optional, Glenn's call: restrict allowed merge methods to squash-only. Explicitly NOT in scope: merge queues (pack title only, would serialise wave merges); requiring main green. **Sequencing open:** handbook D3 names LexiForge first; Recovery is the same class and fix — order between the two repos is Glenn's call. | `gh api .../branches/main/protection` no longer 404s *or* `gh api .../rulesets` returns the ruleset with the three rules above; a test force-push to `main` is rejected (Glenn to confirm — do not test-destructively from this VM). |
| P13 | **release.yml + Pack 6 layers** (B-E1 under X-M19) — Glenn applies; gated on D2 + P19 + a signing decision | New `release.yml`: tag trigger with the blueprint's tighter pattern `['v[0-9]+.[0-9]+.[0-9]+*']` (not the decoder's loose `['v*']`); `permissions: contents: write, id-token: write, attestations: write`; runner `ubuntu-latest` (the blueprint's `windows-2022` pin is TCS-specific, does not apply here); `shell: bash` on the build step; build step = `flutter build appbundle --release` (+ `flutter build apk --release --obfuscate --split-debug-info` per X-M19 plan P19 — **P13 depends on P19's release-build job existing first**); `(cd dist && sha256sum * > SHA256SUMS.txt)` adapted to the AAB/APK outputs; `actions/attest-build-provenance@c074443f1aee8d4aeeae555aebba3282517141b2` (v2.2.3, SHA verified real) with `subject-path` covering AAB/APK + SHA256SUMS.txt; `gh release create "$GITHUB_REF_NAME" <artifacts> --generate-notes --verify-tag --draft` first, verify, then publish; never re-tag. Mapping.txt goes to a **private** workflow artifact (short retention) — never a public release asset. Record track + versionCode per the ledger's RELEASED/DISTRIBUTED rule when the first GitHub release ships. **Blocking decision for Glenn:** CI signing needs the keystore as GitHub secrets (signing is local-only by design today) — alternatives: (a) approve keystore-in-secrets, or (b) releases stay manual/local (signed AAB built on his machine, published with `gh release create` + SHA256SUMS + attestation from the local flow). Do not pick one inside a PR. | First tag-triggered run produces AAB/APK + SHA256SUMS + provenance, draft release verified before publish; `--verify-tag` passes. |
| P14 | **SHA-pin all CI actions + Dependabot** (CF-3) — gated on D1, Glenn applies | Both workflows + new `.github/dependabot.yml`: `actions/checkout@v4` → `@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2` (both occurrences; SHA verified real); `setup-java`, `flutter-action`, `github-script` → 40-char SHAs resolved live from upstream at PR time, recorded in the PR body (do not invent SHAs); add `.github/dependabot.yml` (weekly, `github-actions` ecosystem, `/` directory) so the pins are bumped by PR rather than rotting. **Gate:** Glenn's D1 decision (SHA-vs-tag) must land FIRST. Note: `dependabot.yml` is NOT under `.github/workflows/`, so its token scope is untested — verify whether it is committable from this VM before assuming Glenn must apply that half. | CI green on the PR head; Dependabot opens its first bump PR within a week or the schedule is misconfigured. |

Suggested order: **P1 + P2 (+ P3/P4) first** (committable from this VM, docs/hygiene),
then **P6** (gate hole), then **P7 + P8** (same file, same review), then **P9 +
P10**, **P5**, **P11**, then **P12 / P13 / P14 after their decisions** (D3 / D2 +
signing + P19 / D1).

## (d) What cannot be verified from code (needs CI / browser / device)

- **CI gate outcomes** (X-M15 `--fatal-infos`, X-M18 coverage baseline, any
  proposed PR's CI green) — no Flutter/Dart SDK on this VM; CI is the gate for
  every plan above.
- **A-M1 in practice:** the trigger reading says non-main-base PRs get zero CI;
  a live test PR with a non-main base (P6's verification step) is the proof —
  inferred from config, not observed.
- **Ruleset acceptance** (P12): a test force-push to `main` must be rejected —
  Glenn to confirm; do not test destructively from this VM.
- **`dependabot.yml` token scope:** whether it is committable from this VM is
  untested (the 30 Nov 404 was scoped to workflow entries).
- **`tools/build_llama_android.ps1` tracked status:** inferred (sits in the
  checkout, no `.gitignore` rule matches it, carries the Genesis Header), not
  proven with `git ls-files` (no `git` run in repo content per the flag).
- **Read-only zizmor pass:** not run in this audit (proposed as P9's pre-step).
- **Secret-scanning validity checks:** observed disabled, not filed; enabling
  is the same Settings visit as P13's D-4 item.
- **Release build / signing on CI** (P13): whether a release build succeeds,
  signs, and behaves — CI builds debug only; the keystore-in-secrets decision
  is Glenn's.
- **Release checklist state:** `RELEASE_SCORECARD.md` is an unfilled Phase-4
  pilot template (all NOT RUN) — whether any release was ever scored against
  it cannot be established from code.
- **D1–D4 file list for P2 coordination:** D2 #99 still open at audit close;
  the loop-rules doc must not contradict its landing shape.

## Verified sound / not re-filed

- **Concurrency present, working as prescribed:**
  `cmake-multi-platform.yml:16-18` top-level `concurrency: group:
  flutter-quality-${{ github.workflow }}-${{ github.ref }}`,
  `cancel-in-progress: true`, covering both jobs. The main-CI cancel cascade
  is this block working as prescribed, NOT a malfunction. (G3-1 "no
  concurrency block" does not hold for this repo — it was the LexiForge
  instance; Recovery has the block.)
- **Top-level `permissions: contents: read`** (`:13-14`), no job-level
  override. Prune workflow's `contents: write` + `pull-requests: read`
  (`:19-21`) is deliberate and server-side guarded — not a finding.
- **`workflow_dispatch`** present (`:11`); **`timeout-minutes: 45`** on both
  cmake jobs (`:24`, `:76`).
- **`pull_request_target` absent** (zero hits both workflows — pwn-request hole
  does not exist here); **`::set-output` absent**; **raw `${{ }}` inside
  `run:` blocks absent** (only the concurrency group key at `:17`, the
  handbook-prescribed shape); **`continue-on-error` absent** (zero hits —
  the only mask is the explicit `|| true` at `:96`, filed as A-m3).
- **`upload-artifact` / `retention-days` N/A** (zero upload-artifact steps —
  failing runs upload no logs artefact; `gh run view --log-failed` is the
  retrieval path); **matrix / `fail-fast` N/A** (two separate single-OS jobs
  — the minutes-aware shape); **`needs:` absent** (jobs independent).
- **Prune workflow's three guards are real code**, not comments (TC-m2
  verification); **GitHub-side auto-delete ON** (`delete_branch_on_merge:
  true`, live API).
- **Recent merges all squash-shaped:** 6 sampled merge commits (#92, #93,
  #94, #96, #97, #100) each have exactly 1 parent — no G4-1 `-m 1` revert
  hazard in recent history. Caveat: repo settings still permit merge-commit
  and rebase merges, so squash is custom, not enforcement (see P12).
- **Signing VERIFIED SOUND:** `RELEASE_VARIANT_REQUESTED` +
  `throw GradleException("REFUSING TO SIGN A RELEASE WITH THE DEBUG KEY…")`
  present verbatim in `android/app/build.gradle.kts:21-23, 105-121`;
  keystore/key.properties gitignored and absent; signer
  `CN=Glenn Lee Clark IV, OU=Recovery For All, O=Recovery` has device
  evidence (ledger REA row). Windows D1 / Gradle D6 signing-route decision
  is about other repos — no signing gap filed for Recovery.
- **versionCode flow verified:** `pubspec.yaml:7` `1.0.3+13`;
  `build.gradle.kts:68-69` `versionCode = flutter.versionCode` — no hardcoded
  versionCode.
- **Fastfile lanes verified:** upload/promote/rollout only, no build lane
  (X-M19, not re-filed). No `fastlane/metadata/` directory, so the upload
  lane's `--changelogs` option has no in-repo changelog source — observation,
  not a finding.
- **Large committed assets verified intentional, not findings:** GTFS zip
  29.96 MB with full `PROVENANCE.txt` (SHA-256, feed version, integrity
  checks); 6 prebuilt `.so`s, 145 MB, documented in AGENTS.md ("prebuilt
  and committed… don't delete or casually rebuild"); 4 `media/*.mp4`s, 215
  MB, `.gitignore:146` "stay tracked on purpose"; screen `.mp4` 12.85 MB.
  Repo `size` via API: 475,697 KB (~465 MB).
- **Zero CRLF in the tree** (whole-tree grep, excl. `.git`/`node_modules`).
  **Secret Scanning + Push Protection enabled** (API).
  **LFS verified N/A by design** (no `filter=lfs` anywhere; direct commit is
  the documented design). **`git filter-repo` NOT installed** on this VM —
  insurance readiness only, one line, not a finding (break-glass playbook
  needs Glenn's go-ahead + a no-open-wave window; 4 handbook PRs alone are
  open today, so no such window exists).
- **No merge queues** anywhere to unwind (pack title only, no body — no
  adoption recommendation). **OIDC inert** (no cloud anywhere in the stack —
  Pack 3's OIDC row is not a finding).
- **M1–M22, UI/UX items, N1–N7 (except A-M2), X-M1–X-M19 (except the B-E1
  extension and the CF-3/X-M19 carry-forwards), CF-1–CF-3** not re-filed.
  **G3-2 paths-filter as filed for LexiForge does not transfer** — A-m1 is
  the first Recovery filing of that gap.

## Phoenix spot-verification (coordinator's own checks at `c867cac`)

Every headline finding above was re-verified by the coordinator with
independent reads/greps/API calls before synthesis; track reports were not
taken on trust. Confirmed by me: `pull_request: branches: [main]` at
`cmake-multi-platform.yml:9-10` (own full read of the file, incl. the `:96`
`|| true`, the bare checkout steps, the tag pins, and the verbatim trailing
comment); branch protection 404 + empty rulesets + `delete_branch_on_merge:
true` + `private: false` + size 475,697 KB (live `gh api`); PR #86 is N9
(title verified via API — see Corrections); PR #4 head
`security/sos-care-alert-consent-and-nested-rules-20261111`, OPEN (live);
`.gitattributes` / `CODEOWNERS` / `dependabot.yml` / `release.yml` /
`.pre-commit-config.yaml` all absent (own `ls`); `.gitignore:201–204` LFS
comment verbatim + `*.aab` at `:35` with zero `*.apk` (own reads);
`SESSION_HANDOFF.md:130` "burned versionCode 10 project-wide" verbatim
(own read); WO-4C `:25` "root release checklists" verbatim (own read);
B-E1 zero real hits (own grep — the only `gh release` substring matches are
"breakthrough release" inside two comment lines); main still `c867cac` at
audit close (live API).

## Fit notes (per §30) + handbook corrections applied

- Pack 8 (rulesets/prune/CODEOWNERS) landed TC-M1/TC-m2/TC-m3/TC-m4.
  Pack 6 (release.yml/attestations) landed B-E1 under X-M19. Pack 5 (SHA
  pinning) is CF-3 carried forward. Pack 9 (.gitattributes/hooks/purge)
  landed D-1–D-5. Pack 4 (worktrees/bisect/rebase) landed TC-m5 + the
  bleed-check/`--fixup` one-liners inside TC-m4. Pack 7 (portability/
  composite) landed A-m3/A-m5. Pack 2 (workflows/matrix/caching) landed
  A-m1/A-m6 + the verified-clean concurrency/permissions/timeouts. Pack 10's
  decoder informed the `gh run view --log-failed` and `concurrency` rows.
- **Pack 8 §1's lifecycle one-liner violates Glenn's Rule 11** (`gh pr ready
  && gh pr merge --squash --delete-branch` chains the branch delete after
  the merge — the `&&` does not save it). Never quoted as the lifecycle
  anywhere in this report; every plan uses ready → merge → verify MERGED +
  merge commit on main → delete as a separate step, if the branch still
  exists. The ruleset's GitHub-side auto-delete is a different mechanism
  (fires only after a successful merge) and is mechanically safe.
- **Glenn's Rules 9–12 still need appending** (the 10-pack absorbed only one
  — the token limit, Pack 8 §2). Recorded as an open documentation item in
  TC-m4/P2; the missing rules' text is NOT invented here.
- **All three SHAs printed in Packs 5–7 are REAL** (verified live via
  `gh api`) — not flagged as invented; only the checkout SHA applies to this
  repo's actions.
- **Template 2's hostile audit was run against current heads** — headline
  items clean (`pull_request_target`, script injection, `continue-on-error`
  all absent); what remains is the missing-pieces list, not a vulnerability
  list. The template's `set-output` grep gap is closed here (zero hits).
- **Pack 2's starter tag-pins while Pack 3/5 demand SHAs** — the book's
  internal contradiction survives into the 10-pack; this report follows Pack
  5 (SHA) per the handbook's own §5.1 correction. Tag patterns: use the
  tightest `['v[0-9]+.[0-9]+.[0-9]+*']`, not the decoder's loose `['v*']`.
- **Cross-repo corroboration (not Recovery evidence):** the same lens run in
  the Pathfinder chat the same day (main `804b345`) found the same classes —
  `persist-credentials` missing on all checkout steps, `.gitattributes`
  gaps, loop-rules/merge-procedure undocumented, `set -euo pipefail`
  absent. The classes replicate across repos; the findings above are all
  verified against THIS repo independently.

## Corrections to prior records (found while verifying)

- **Reconciliation spec `:440` ("#86 | Node N7 import prefixes") is wrong.**
  PR #86 is N9 ("fix: use node: prefixes for built-in imports (N9)", two
  `.mjs` files only, no workflow/package.json touched). N7 merged via #88
  (PR-N5) + #90 (PR-N6) and is CLOSED except the A-M2 residual. Correct the
  spec line when it is next touched.
- **Brief premise corrections:** "3 checkout steps" → 2 (the prune workflow
  has none); `SESSION_HANDOFF.md` is tracked, not gitignored
  (`.gitignore:154–158`, "TRACKED on purpose"); "N7 merged via #86" is
  wrong (see above). "M7" in the Recovery dedup sources is the Drift-pragmas
  M7, not the CI M7 class — hence A-M1 is genuinely new, not a rename.
- **Handbook state-table cross-check:** the Recovery row reads permissions
  "prune wf: `contents: write` + `pull-requests: read`", concurrency
  "cmake-multi only", `paths:` "prune wf only (self-path)", pins "tags" —
  each verified above at `c867cac`.

## Open questions for Glenn (not findings)

1. Ruleset scope (P12): Recovery now, or LexiForge first per D3? And the
   squash-only lock — in or out?
2. Prune workflow (P10): delete, or repurpose into a generic pruner?
3. P2 wording: confirm the exact in-repo text for Rules 9, 10, 12 before
   they are written into CONTRIBUTING.md (Rule 11 is verifiable from the
   PR #23 lesson).
4. Bisect runbook (P2): which single fast test file/class is the canonical
   bisect command for this repo?
5. Release.yml order (P13): D2 still open — which repo first? And the CI
   signing decision: keystore-in-secrets, or releases stay manual/local?
6. SHA-vs-tag (P14): D1 still open — the gate for all pinning work.
