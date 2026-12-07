# Contributing to Recovery for All

> This repository is **public**, and its currently checked-in [LICENSE](LICENSE) is **MIT**, not “All Rights Reserved.” Ownership, provenance, and intended future licensing are still awaiting a decision; see [the licensing decision record](blueprints/category-platform/phase-0/LICENSE_AND_IP_DECISION.md). This document does not change the license. New feature PRs are not currently solicited; bug reports, documentation fixes, and coordinated security disclosures are welcome.

## Ways to Help

- **Report a non-sensitive bug** with `flutter doctor --verbose`, reproduction steps, and expected versus actual behavior
- **Report a security vulnerability privately** using [SECURITY.md](SECURITY.md); do not open a public security issue
- **Verify recovery resources** with `python tools/verify_resources.py` and report dead links
- **Propose a documentation correction** in an issue or focused pull request

## Contributing a Fix

1. Fork the public repository for an external PR, or request collaborator access for a direct branch.
2. Create a focused branch: `git checkout -b fix/short-name`.
3. Follow the gates in [AGENTS.md](AGENTS.md) and [RULES.md](RULES.md): run them **once, at the end of the entire plan**, not after each edit.
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   # If the Drift schema changed:
   dart run build_runner build --delete-conflicting-outputs
   # If code changed:
   python tools/generate_code_package.py
   ```
4. Stage by explicit path (`git add lib/...`); never use `git add .` or `git add -A`.
5. Open a focused PR with a change summary, verification evidence, and screenshots for UI changes.

## Golden test data is reviewed like code

Changes to golden fixture files — `test/intent_goldens.jsonl` in
particular — get the same review as a code change: every added or
changed row needs a stable `id`, a `source` saying where the text came
from, and a reason the label is right. Never bulk-regenerate rows to
make a gate pass, and never lower a gate to make a red run green; if
the goldens disagree with the classifier, one of them is wrong, and
the commit message says which.

## Flaky tests and quarantine policy

Pack 9 §9.2 (QA handbook): "Fix flakes within 24 hours or quarantine with a
tracked issue — never let red builds become normal." The v1.2 QA-M15 callout
restates the same 24-hour number for flakes. This repo implements it as
follows:

- **A flaky test gets a tracked issue + an owner + a 24-hour SLA, or a fix.**
  The issue names the flake class (not just one failing run), the test file(s),
  and the evidence (CI run or handoff note). The owner is whoever takes the
  issue; until then the owner is the repo owner. Re-running a red suite hoping
  for green is not a fix and not a quarantine.
- **Quarantine is a skip that names its issue.** A quarantined test is skipped
  with `skip:` whose reason string names the tracking issue number. The skip
  is temporary: the issue's SLA (24 h from the flake being recorded) decides
  fix-or-keep-quarantined, and the skip is removed when the fix lands.
- **Every `skip:` names its issue — including platform-conditional skips.**
  A skip that fires only on some runners (for example the SQLCipher-conditional
  skips in `test/play_store_upgrade_preservation_test.dart`, which fire exactly
  once per run depending on whether `libsqlcipher` is present) is not a
  quarantined flake, but it is still tracked the same way, so a "temporary"
  platform skip cannot silently become permanent.
- **Never weaken a test or a timeout to make a red run green.** Splitting a
  slow suite (see Q17 for the PIN/crypto suite) is a fix; pasting a longer
  `timeout:` on the file only moves the cliff.

Tracked flake classes and skips (Q18, Dec 2026):

- PIN-timeout flakes (`test/journal_crypto_test.dart`, PBKDF2 150k
  iterations; `test/play_store_upgrade_preservation_test.dart` PIN-access
  cases) — issue #133.
- GGUF disk-budget flakes (`test/gguf_services_test.dart`) — issue #134.
- SQLCipher-conditional skips (`test/play_store_upgrade_preservation_test.dart`)
  — tracking issue #132.

## Pre-commit leak gate

Commits are scanned for secrets before they land. The scanner is
`tools/leak_scan.py` (counts-only: category totals plus file:line locations;
a matched string is never printed). It blocks keystore/service-account/API-key
shapes, credential assignments, private-key blocks, real email addresses,
absolute paths, and forbidden paths (keystores, `key.properties`,
`google-services.json`, service-account JSON, `.env`).

Activate the hook once per clone (a local Git setting; the repository cannot
carry it for you):

```bash
git config core.hooksPath .githooks
```

The hook runs the scan over the staged diff and blocks the commit on a hit —
and also when the scan itself cannot run. `git commit --no-verify` skips it;
do not use it. Run the scan by hand with `python tools/leak_scan.py
--worktree`, and prove the gate can fail with `python
tools/test_leak_scan.py`. The CI backstop (the same scan over the committed
diff) is applied separately.

## The Merge Loop

This is the loop as practised in this repo. A fresh clone should be able to
run it from this file alone.

1. **PR-head green.** CI must be green on the PR head — not on `main`, not on
   an older commit. If CI never ran (for example a PR whose base is not
   `main`), the loop cannot be satisfied; fix the trigger first.
2. **MERGEABLE/CLEAN.** The PR must show mergeable with no conflicts and no
   unresolved review threads before it is merged.
3. **Squash.** Merge with squash (`gh pr merge --squash`), one commit per PR
   on `main`.
4. **Verify, then prune — as two separate steps.** After merging, confirm the
   merge commit is on `main` (`gh pr view --json state,mergeCommit` shows
   `MERGED`) and only then delete the branch, in a separate command. Never
   chain the delete after the merge in the same command.

**Rule 11 — never chain a branch delete after a merge.** On 4 Dec 2026 a
failed draft-PR merge was followed by a chained delete, which removed the
PR's head branch and auto-closed the PR (restored from `pull/<n>/head` and
reopened). The `&&` does not save it: a merge that reports success while
failing leaves the chained delete running against a live branch. Draft PRs
cannot be merged via the API at all — they must be marked ready for review
first (`gh pr ready`).

**Rules 9, 10, 12 — wording to come from Glenn.** The exact in-repo text for
these rules has not been confirmed yet; it will be written here once the
owner supplies it. Do not invent it.

### Undoing a bad merge

Never force-push, never rewrite public history. Undo a bad merge on `main`
with `git revert`:

```bash
git revert <sha>            # a normal (squash) commit
git revert -m 1 <sha>       # a true merge commit: -m 1 picks the mainline parent
```

Recent merges here are squash-shaped (one parent each), so `-m 1` is rarely
needed — but a true merge commit reverted without `-m 1` fails outright, so
check the parent count (`git log --pretty=%P -1 <sha>`) before reverting.

### Pre-PR bleed check

Before opening a PR, confirm the branch contains only the intended change:

```bash
git diff --name-only origin/main...HEAD
```

Anything unexpected in that list is a bleed from another branch — split it
out before the PR goes up.

### Folding a fix into an in-flight PR

Use `--fixup` and let rebase fold it in, so the fixup never becomes its own
commit on `main`:

```bash
git commit --fixup <sha-of-the-commit-being-fixed>
git rebase -i --autosquash
```

### Bisecting a regression

`git bisect run` needs a **single fast test file**, not the full suite — one
full `flutter test` run per bisect step is too slow. Example (the canonical
file is the owner's call to confirm):

```bash
git bisect start main <known-good-sha>
git bisect run flutter test test/daily_seed_test.dart
```

Because this repo squash-merges (one commit per PR on `main`), each bisect
step points at one PR, so a regression usually resolves in a handful of
steps.

## What We Won't Merge

- Changes that reorder the chatbot safety pipeline
- Cloud-dependent meeting finders that reintroduce `google_maps_flutter`
- Hand-edits to `lib/database/recovery_database.g.dart` or `blueprints/recovery_all_code.md`
- Tracking SDKs, analytics, or non-consensual cloud uploads

## License

The repository currently contains an [MIT LICENSE](LICENSE). Third-party assets, literature, feeds, and dependencies may have different licensing requirements. The [owner's licensing/provenance decision](blueprints/category-platform/phase-0/LICENSE_AND_IP_DECISION.md) remains pending. This contribution guide does not override the checked-in license or decide future licensing.
