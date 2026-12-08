## Accessibility cluster P-RT-1–P-RT-4 (React/Tailwind audit)

### P-RT-1 — unlabeled icon-only buttons (RT-B1)
`tooltip:` added to the 8 icon-only `IconButton`s / FAB the audit named: settings delete-model + download (`settings_screen.dart:1430/1492`), dashboard mood-picker (`dashboard_screen.dart:303`), community-feed close (`community_feed_screen.dart:1053`), constellation close (`constellation_screen.dart:873`), companion-guide close (`companion_guide_overlay.dart:418`), coping-tool back (`coping_tool_screen.dart:71`), daily-reflection back (`daily_reflection_screen.dart:346`), chatbot send FAB (`chatbot_screen.dart:703-709`).

### P-RT-2 — keyboard-unreachable GestureDetector actions (RT-B2)
`GestureDetector` → `InkWell` (focusable, keyboard-activatable, with `borderRadius` matching the card) at the four audit sites: coping-tool card (`coping_tool_screen.dart:98`), gratitude mood chip (`gratitude_entry_screen.dart:166`), native-resources card (`native_resources_grid.dart:100`), companion daily-care card (`dashboard_sections.dart:443`).

### P-RT-3 — fellowship stage never announced (RT-B3)
The fellowship handshake instruction is now wrapped in `Semantics(liveRegion: true, ...)` (`fellowship_sync_screen.dart:643-649`) — same shape as the breath pacer and the step position. A screen-reader user holding the phone up to scan now hears the stage advance and the both-sides-verified completion.

### P-RT-4 — keyboard-traversal test (RT-B4)
- New `test/keyboard_traversal_test.dart` (+282): traverses dashboard → skill tree → a screen with a back button using only `tester.sendKeyEvent(LogicalKeyboardKey.tab)` / enter, asserting focus actually lands on each target. Fail-first verified against unmodified lib (stashed): **+0 −4**, post-fix **+4**.
- New `test/accessibility_contracts_test.dart` (+519): tooltip presence for all P-RT-1 sites, InkWell focusability for all P-RT-2 sites, fellowship live-region announcement, and the constellation focus-panel flow.
- `test/journal_security_closure_test.dart:172`: the SOS send-button finder now uses `find.byTooltip('Send message')` (the FAB gained the tooltip; `byIcon` still matches but the tooltip is the stable contract).

### Test-harness fixes (no assertion weakened)
- **Constellation Close test:** a star tap opens a modal bottom sheet whose semantics hide the screen below, so the focus panel's tooltips read `[]` while the sheet is up. The test now asserts the sheet opened, dismisses it with `Navigator.pop` (`tester.pageBack()` requires a Cupertino back button), then lets the 500 ms focus animation finish.
- **Guide-test full-file stall:** the mood test left its modal bottom sheet open when the dashboard shell was unmounted; the stall was the test *after* the mood test, not the guide test (proven by bisection — the no-guide run stalled identically). Fix: pop the sheet before disposing the shell + 3 settle pumps in `_disposeDashboardShell`; the guide test's own `db.close()` also made fire-and-forget (`unawaited`, in-memory DB) as belt-and-braces.

### Deferred to a second PR (unchanged)
Constellation title rename, guide-bubble drag, long-press radius filter, wellness wheel. `tools/generate_code_package.py` was NOT run (regenerating `blueprints/recovery_all_code.md` would add a large generated diff) — coordinator's call.

### Verification on this VM
- `flutter analyze`: **No issues found!**
- `flutter test` full suite (builder, pre-rebase): **1305 passed, 0 failed** (~27 min, `--concurrency=1`). Post-rebase targeted: `accessibility_contracts_test` +29, `keyboard_traversal_test` + `journal_security_closure_test` +9 — **38 passed, 0 failed**.
- `python3 tools/verify_invariants.py`: **PASS — 14 invariants hold**. `verify_no_hardcoded_colors.py`: **PASS**. Selftests 3/7/14: **PASS**. All re-run after the rebase onto main `f58b753` (clean rebase, no conflicts).
