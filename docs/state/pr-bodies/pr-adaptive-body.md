## Wave 2 adaptive — Dart P5 + P10 + P11

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff + gates before opening).

### What it does
- **P5 — off-screen tickers:** each `IndexedStack` child wrapped in `TickerMode(enabled: _selectedIndex == i)`.
- **P10 — adaptive navigation:** `MediaQuery.sizeOf(context)` breakpoint at 600dp — `NavigationBar` below, `NavigationRail` at/above; tab bodies capped at 720dp via `_capWideBody` (`_buildPathTab`, `_buildLibraryTab`). Shared `_onDestinationSelected` extracted.
- **P11 — Meeting Finder side-by-side:** at ≥600dp a `Row` (360dp list rail + `VerticalDivider` + map); toggle kept below the breakpoint; live-count and walking-correction behavior preserved; weather loading gated on `_isMapVisible` (state captured before the first await, no `use_build_context_synchronously`).

### Deviations from the plans
- Rail sits **beside** the Scaffold as the `Row`'s expanded child (official adaptive-navigation shape), not inside the Scaffold body — AppBar spans content width only, SOS FAB stays in the Scaffold.
- 720dp cap asserted at a **1024dp** surface, not 800dp: at 800dp the rail (~128dp) eats enough width that the cap never binds (measured 639.5dp). The 800dp test asserts rail/no-bar/tickers only.
- `dashboard_navigation_test.dart` `pumpShell` now pins a 400dp phone surface + DPR 1.0 (test-only).

### Gates (builder, in-worktree)
- `flutter analyze`: 0 issues
- `flutter test test/adaptive_navigation_test.dart`: 11/11 passed
- Touched areas (`dashboard_navigation`, `meeting_map_screen_walking_correction`, `accessibility_contracts`, `companion_guide_overlay`): 48/48 passed
- Full suite in chunks, every file covered by an exit-0 chunk: ~1,300 tests
- `verify_invariants.py`: 14/14 PASS; `verify_no_hardcoded_colors.py`: PASS

### Notes
- Test-environment OOM/starvation is severe on this VM under sibling-lane load; CI on this PR is the remaining independent verification.
- Three test-harness traps, all fixed in the new test file and documented in its comments: (1) test-engine default DPR is 3.0 — surfaces must set `devicePixelRatio = 1.0`; (2) finders cannot see off-screen `TickerMode` wrappers — `tickerEnabled` walks the element tree by hand; (3) a Drift `StreamQueryStore.markAsClosed` zero-duration timer stays pending after unmount — `disposeShell` unmounts in-body and pumps **with a duration**.
- Pre-existing note, unchanged: a `curly_braces_in_flow_control_structures` info appears only if `dashboard_screen.dart` is reformatted; the file was left unformatted.
- Device checks (profile tickers, tablet Meeting Finder) are Glenn-side.

### Base
Branch off main `8288edf`. Rebase onto current main if GitHub reports a conflict.
