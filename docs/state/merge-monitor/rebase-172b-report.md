# PR #172 rebase #2 — recon2/nav-focus-routing onto live main (post-#168/#170)

- Old head: `05b1e8d457ad583a3a96e8dbaf388bca5521da53` (69f841a4 + empty refresh commit; base `0577222`)
- Why: #168's merge made #172 CONFLICTING/DIRTY (both touch chatbot/dashboard/journal/onboarding screens). A push alone could not fix a textual conflict.
- Live main at rebase: `8f502ae2c70ca40925e935e200746e1c51a49bc1` (#173 + #168 + #170)
- New head: `68d8c24f61c0fc76b46e6e532e14a770b0dba33f`
- New tree: `0bcd71c1eb6de1c0607354a2fa703888427ffdd6` (base tree = main `d117ac05b1c02b5782d065ec5bea010664a5f559`)
- Commit message: byte-identical to the original 69f841a4 message (verified by diff)
- One squashed commit, parent = live main. Still draft.

## Verification (compare API main...new head)
- ahead_by 1, behind_by 0, total_commits 1
- 8 files, per-file +/- identical to the original PR: +857/−49 total
  - lib/database/recovery_database.dart +8/0
  - lib/screens/chatbot_screen.dart +25/−10
  - lib/screens/dashboard_screen.dart +35/−24
  - lib/screens/journal_screen.dart +21/0
  - lib/screens/onboarding_screen.dart +63/−3
  - lib/screens/settings_screen.dart +74/−4
  - test/dashboard_navigation_test.dart +61/−8
  - test/nav_focus_routing_test.dart +570/0 (added)

## 3-way merges (diff3 -m main base head)
- 6 files clean, zero conflict markers: recovery_database, dashboard_screen, journal_screen, onboarding_screen, settings_screen, dashboard_navigation_test.
- chatbot_screen.dart: ONE conflict, both sides import-only, disjoint keep-both — main #168 `import '../core/dashboard_providers.dart';` + head U15 `import '../core/motion/app_motion.dart';`, kept both in alphabetical order.
- test/nav_focus_routing_test.dart: new file, absent on base and main — taken as-is from PR head.

## Change-content proof (line-set comparison, not raw diff text)
- For every file: the added/removed line SETS of main→merged equal base→head (PR change intact), and head→merged equal base→main (main change intact). No line dropped or altered on either side. (verify.py)

## Must-survive invariants (checked on merged files)
- U8 journal write pane: `_contentFocusNode` owned by the field, `onTapOutside: (_) => _contentFocusNode.unfocus()` (line 1084).
- U11: `getAllCounters()` one-shot in onboarding finalize; the only `watchAllCounters().first` occurrence is inside a code comment; `biometricLockEnabled` preserved.
- U15: zero `MaterialPageRoute` in dashboard/chatbot/settings; chatbot 10× `AppMotion.pageRoute`; dashboard `_push` + double-back (`SystemNavigator.pop()`, "Press back again to exit").
- U5: settings `refreshState()` re-reads meeting sources (`_loadMeetingSources()`); "Replay onboarding" tile present; onboarding PopScope guard + `_handleBack` + `_isFinalizing` present.
- Main-side survivals: JournalScreen is ConsumerStatefulWidget with dashboardDataProvider reads; #170 `OutboxProducer.enqueueJournalEntry` in `_saveEntry`; chatbot carries both imports.

## CI status on the new head
- Run 48138710558 (pull_request, created 2026-12-08T19:09:30Z) in_progress at rebase time. Merge only after CI goes green on `68d8c24f` under the standing rule.
- No local clone used; no execution-risk flag tripped. Ref update needed force:true (rebase rewrites history) — expected.

## Work files
- `~/workspace/recovery-prs/merge-monitor-2026-12-08/rebase-172b/` — base/, main/, head/, merged/, diffs/, payloads/, verify.py, orig-message.txt, this report.
