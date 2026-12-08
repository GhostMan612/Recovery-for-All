# PR #167 rebase — recon2/ui-polish onto live main (post-#173/#168/#170/#172)

- Old head: `0c20e3a0a77ed873e8384ffe1bc027fa2f042026` (3 commits on base `f599bfb0b1d97233ad5831bd01725a84f8ec37fe`)
- Live main at rebase: `f6eab629a5b04c0667f131203201068d1e943b97` (#173 + #168 + #170 + #172)
- New head: `549fb10a2eb1331cc3a1769dc69d18eb5d3293e0`
- New tree: `b166838bc372fa49b4068e8bd68877d317b6ef9f` (base tree = main `0bcd71c1eb6de1c0607354a2fa703888427ffdd6`)
- Commit message: squashed from the 3 original commit messages in order, each verbatim (c27197f7 feat + 061d185f fix(test) + 0c20e3a0 fix(ui-polish)), joined with blank lines. Verified each original is contained verbatim.
- One squashed commit, parent = live main. Still draft.

## Verification (compare API main...new head)
- ahead_by 1, behind_by 0, total_commits 1
- 10 files, per-file +/- identical to the original PR: +1359/−103 total
  - lib/screens/avatar_dresser_screen.dart +43/−5
  - lib/screens/constellation_screen.dart +6/−0
  - lib/screens/meeting_map_screen.dart +138/−2
  - lib/screens/pet_trials_screen.dart +29/−12
  - lib/widgets/raid_boss_card.dart +170/−84
  - test/avatar_dresser_atlas_test.dart +233/−0 (added)
  - test/map_pin_legend_test.dart +81/−0 (added)
  - test/meeting_map_denied_forever_test.dart +151/−0 (added)
  - test/raid_boss_card_test.dart +132/−0 (added)
  - test/ui_polish_reduce_motion_test.dart +376/−0 (added)

## 3-way merges (diff3 -m main base head)
- All 5 lib files merged clean, zero conflict markers. Main had moved all 5 since f599bfb (e.g. meeting_map 2783→2759 lines, constellation 1200→1198, pet_trials 1407→1400) but every hunk was disjoint.
- All 5 test files: new, absent on base and main — taken as-is from PR head.

## Change-content proof (line-set comparison, verify.py)
- For every file: the added/removed line SETS of main→merged equal base→head (PR change intact), and head→merged equal base→main (main change intact). No line dropped or altered on either side.

## CI status on the new head
- Run 48140808320 (pull_request, created 2026-12-08T19:20:04Z) in_progress at rebase time. Merge only after CI goes green on `549fb10a` under the standing rule.
- No local clone used; no execution-risk flag tripped. Ref update needed force:true (rebase rewrites history) — expected.

## Work files
- `~/workspace/recovery-prs/merge-monitor-2026-12-08/rebase-167/` — base/, main/, head/, merged/, diffs/, payloads/, verify.py, squashed-message.txt, commit-shas.txt, this report.
