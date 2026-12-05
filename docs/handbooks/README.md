# Git / GitHub Actions Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `git_github_actions_complete_masterbook_5_xshs.pdf` — Git / GitHub Actions Complete 10-Pack Masterbook, all 10 packs, 20 pp (Git Mastery, Branching, Undo/Rescue & gh CLI; Actions Workflows, Matrix & Caching; Security, OIDC, Releases & Reusable; Worktrees, Bisect & Clean Rebase; Supply-Chain & 40-Char SHA Pinning; Release Engineering & Attestations; Portability & Composite Actions; Rulesets, CODEOWNERS & PR Hygiene; .gitattributes, Hooks & Secret Purge; Gallery & Master Index). This is the 10-pack EXPANSION of the original 4-pack (Packs 1–3 reproduced verbatim — footers still read "Pack n of 4"; Packs 4–9 new; Pack 10 revised — 20-row superset decoder, all 13 original rows preserved + 7 new).

Fit here: Pack 8 (Recovery's prune workflow is the existing safe-delete machinery — prune-merged-pr-branches.yml: matching merged PR, unchanged head SHA, no open PR — the mechanical confirm-first; the ruleset's GitHub-side auto-delete is distinguished as mechanically safe, only fires after a successful merge — the CLI chain stays forbidden either way), Pack 6 (release.yml — none exists anywhere), Pack 5 (SHA pinning), Pack 9 (.gitattributes — this repo is one of the 7 without one).

Corrections: Pack 8 §2 names the token-scope limit IN THE BOOK ITSELF (first handbook to state it: standard fine-grained PATs without the workflows scope cannot push edits to .github/workflows/*.yml — agents draft workflow patches for human review and local push). Pack 8's draft-PR lifecycle command VIOLATES Glenn's Rule 11 (gh pr ready && gh pr merge --squash --delete-branch chains the branch delete after the merge — the && does not save it — ready → verify the merge commit on main → delete as a separate step). All three SHAs printed in Packs 5–7 are REAL (verified live via gh api). Template 2's hostile audit was run against current heads — headline items clean. Glenn's Rules 9–12 still need appending (the 10-pack absorbed only one — the token limit).

NOTE: docs/ is gitignored in this repo (.gitignore:194) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85 and the Dart/Flutter 10-pack in PR #98.

Working notes (tuned to this repo): `~/workspace/research_notes/git-cicd-master-handbook-notes.md` (595 → 1,320 lines) on Phoenix's side.
