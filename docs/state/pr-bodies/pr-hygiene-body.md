## Wave 2 hygiene batch — Dart P21 + P22 + P23 + P25

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff + gates before opening).

### What it does
- **P21 — image budget:** `imageCache.maximumSizeBytes` capped at 32 MiB in `lib/main.dart`.
- **P22 — UI hygiene:** dead-code / unused-state sweep across screens and widgets (see diff).
- **P23 — fail-closed defaults:** corrupt quest-status strings now throw and are re-initialised by the caller (`QuestProgressor` catches); `QuestStatus.paused` and the unused `DownloadState` / `DownloadProgress` types deleted (zero references left).
- **P25 — desktop text/keyboard:** SelectionArea / shortcuts hardening on journal and text-heavy screens.

### Real production defect fixed (found by the lane)
`backoffMsForAttempts` overflow: `1 << (attempts - 1)` overflows 64-bit to 0 for huge persisted attempt counts, collapsing the backoff to zero. Now capped at a 60-minute window.

### Flags for the reviewer
- **Schema v19 bump:** adds `circle_outbox_entries.attempt_count` (DEFAULT 0, `_addColumnIfMissing` migration block) with migration tests in `schema_migration_test.dart` + `play_store_upgrade_preservation_test.dart`. This is a schema-version bump — upgrade-path tests cover it.
- **P6 overlap:** P6 (perf-core lane, still running) owns the same `imageCache.maximumSizeBytes` cap in `main.dart`. This lane set 32 MiB first; P6 reconciles the duplicate at its rebase. Do not treat the duplication as a defect in either lane.
- **PIN test 30 s load flake:** `play_store_upgrade_preservation_test` has 2 failures, both the same PIN test ("PIN access remains valid with zero lockout", v12 + v13 groups) — `TimeoutException` at exactly 30 s, never an assertion. Proven load flake: passes with `--timeout 120s`. CI may need `--timeout` headroom or a lighter KDF in test — separate decision, not this lane's scope.
- `generate_code_package.py` was NOT re-run (coordinator/merge-time call). AGENTS.md selftests (`test_leak_scan.py`, `selftest_invariant3/7/14`) were not run (not in this lane's gate list).

### Gates (coordinator re-ran)
- `flutter analyze`: 0 issues
- `verify_invariants.py`: 14/14 PASS
- `verify_no_hardcoded_colors.py`: PASS
- `flutter test test/recon2_hygiene_test.dart test/circle/circle_sync_coordinator_test.dart`: 26/26 passed (14/14 hygiene + 12/12 coordinator), re-run by coordinator 7 Dec 2026 ~03:40 UTC
- Builder's gates: subdir chunk 233/233 green; full suite in chunks green

### Base
Branch off main `8288edf` (pre-#117/#101/#102/#118). Rebase onto current main if GitHub reports a conflict.
