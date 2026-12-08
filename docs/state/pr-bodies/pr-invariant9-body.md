## Invariant 9 gate fix — three patterns that could not match real code

The invariant 9 gate (hardcoded white/black foreground on a `colorScheme` panel) had three blind spots, all "pattern cannot match real code". This PR fixes all three, pins them with a new selftest, and fixes the one pre-existing violation the repaired gate surfaces.

### The three fixes (`tools/verify_invariants.py`)

1. **`SCHEME_PANEL`** (the tasked bug): required a **double dot** after `colorScheme` (`colorScheme\.\.`), which never occurs in real code — so the window pass could only ever fire via `APP_ACCENT_FILL`, and a `Colors.black` border on a `primary` dot shipped straight past it (D4). Fixed to a single dot, plus a bare-`colorScheme.` alternative for the `final colorScheme = Theme.of(context).colorScheme;` local form used by several screens.
2. **`HARD_FG`**: `foregroundColor` was missing its `\s*:` — the pattern only matched `foregroundColor Colors.white` (no colon), which is not valid Dart, so the statement pass could **never** fire on the canonical `foregroundColor: Colors.white` shape. The four shipped pairings in the gate's own header comment would still sail past it.
3. **`SCHEME_SIDE`**: wrote `Border\.(?:all|side)` — matches `Border.all` and the nonexistent `Border.side`, never the real `BorderSide(` constructor. Fixed to `(?:Border\.all|BorderSide)`.

Also: the scan is refactored into `check_paired_foreground(text)` (imported by the selftest — no duplicated regex, so a regression fails the selftest), and the statement pass now requires the two halves within 12 lines of each other. That last part was forced: fixing `HARD_FG` immediately false-positived on `meeting_map_screen.dart:1417` — the whole `showModalBottomSheet(...)` argument list joins the sheet's scheme background with the nested Zoom button's `foregroundColor: Colors.white` 59 lines apart (white on brightness-independent `AppColors.brandZoom`, explicitly correct). The gate's own docstring claimed such joining "cannot" happen; it can, and the comment now says so. One documented known gap remains (panel >12 lines from its text), same class as AGENTS.md already records.

### Selftest — PASS, 12 cases (`tools/selftest_invariant9.py`, new, 310 lines)

Imports the real `check_paired_foreground`. Positives: the exact pre-D4 missed shape (restored verbatim), white text on `surfaceContainer`, bare-`colorScheme` local, `styleFrom` statement pass, `side: BorderSide(dangerSoft)` statement pass. Negative controls: fixed forms (`onSurface`, `onPrimary`), white icon with no panel nearby, raw colour in a `CustomPainter`, comments-only (L32 failure mode), and the sheet/Zoom-button false positive.

### The one surfaced violation — fixed in-PR

The fully repaired gate flagged exactly one site: `lib/widgets/companion_guide_overlay.dart:377`, `BoxShadow(color: Colors.black.withValues(alpha: 0.4))` on the `surfaceContainer` tutorial panel. Fixed with the M3 role `Theme.of(context).colorScheme.shadow.withValues(alpha: 0.4)` (visually identical — scheme shadow is black in both modes), with a comment citing invariant 9. The fixed `SCHEME_SIDE` surfaced nothing further (the two real `BorderSide` sites use scheme foregrounds).

`AGENTS.md` invariant-9 description updated in sync (same commit, per the house rule).

### Verification on this VM

- `flutter analyze`: **No issues found!**
- `flutter test` (full suite, run in 16 chunks covering all 110 test files — a single-process run is not runnable on this VM right now: `/tmp` tmpfs pressure + runtime restarts; per-file coverage audited from the logs): **1292 passed, 0 failed**. Two flaky PIN/crypto failures under extreme load, both cleared on retry, unrelated to this change.
- `python3 tools/verify_invariants.py`: **PASS — 14 invariants hold**. `python3 tools/verify_no_hardcoded_colors.py`: **PASS**. Selftests 3/7/9/14: **all PASS**.
- Gates re-run after rebasing onto main `90a50cd` (clean rebase, no conflicts): invariants, selftest 9 (12 cases), colors, selftests 3/7/14 all PASS.
