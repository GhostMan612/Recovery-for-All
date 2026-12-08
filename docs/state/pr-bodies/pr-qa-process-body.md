test(qa-process): Q18 quarantine policy + Q19 ADB smoke + Q20 rotation coverage + Q21 device-result records

QA process batch (Wave 2, batch 2) — Q18–Q21 from the QA 10-pack audit.

## What this PR does

- **Q18 — Quarantine policy** (`CONTRIBUTING.md` + `AGENTS.md` entry): flaky test gets a tracked issue + owner + 24 h SLA, or a fix — never re-run-and-hope (Pack 9 §9.2). Every `skip:` names its issue. The two SQLCipher-conditional skips in `test/play_store_upgrade_preservation_test.dart` now name tracking issue #132.
- **Q19 — ADB smoke script** (`tools/adb_smoke.sh`, executable): package `com.recoveryforall`, `.MainActivity`, `$SERIAL` from environment only, `logcat -c`, release install, `am start -W` (status explicitly NOT the pass signal), `mResumedActivity` poll with 60 s bounded timeout, FATAL + Flutter-error logcat sweep, font_scale/animation restore in the same run via EXIT trap. Device run is Glenn-side; script only, no device pass claimed.
- **Q20 — Rotation coverage** (`test/rotation_coverage_test.dart`, 7/7 green locally): worksheet editor answers survive portrait↔landscape, dashboard + Pet Home + Meeting Map sheet at landscape widths, SOS FAB clearance + fixed 150dp `SkyCrown` at wide sizes. Bounded pumps only.
- **Q21 — Device-result records (QA D15)**: `docs/qa/README.md` + two run files at `docs/qa/runs/<date>_<sha>.json` (one JSON per run, v1.2 M15 field list verbatim, status `pass | fail | flaky | quarantined`), force-added past the `docs/` gitignore. Backfilled from handoff prose: 2026-10-30 tester round and 2026-11-29 REA Phases 1–6 verification. Nov 29 file uses the corrected `git_sha` `5eaf2096d88fe3840de9bb1a586e0bdf7e0522a4` (code head `5eaf209`, 13:19 CST) — the earlier `7472a4d…` landed after the device run and was wrong.

## Tracked flake classes (Q18)

- #132 — SQLCipher-conditional skips (tracking)
- #133 — PIN-timeout flake, reproduced 3× this session (PBKDF2 150k path, 30 s timeout under host load). No timeout weakened.
- #134 — GGUF disk-budget flake
- #136 — `schema_migration_test` backup-export/quick_check case, 30 s timeout once under host load (same class as #133, own issue per Q18)

## Local gates (host-limited; CI arbitrates)

- `flutter analyze`: 0 issues (re-run on final tree)
- `python tools/verify_invariants.py`: PASS, 14 invariants hold
- `python tools/verify_no_hardcoded_colors.py`: PASS
- `git diff --check`: clean
- `flutter test` full suite (107 files) in chunks, `--concurrency=1`, `LD_LIBRARY_PATH=~/workspace/flutter-sdk/lib`: all groups green; `shared_gguf_store` +24 clean on retry; `schema_migration` +53/54 (see #136); `rotation_coverage` 7/7; `play_store` +39 with only the #133 PIN flake. Recurring `-1` counts in some runs are Dart frontend_server deaths at file load under host memory pressure (load avg 12–82, sibling JVM lanes active) — compiler-crash artifacts, not test failures; every affected file's tests passed.

## Not in this PR (per minimal-PR brief)

- `SESSION_HANDOFF.md` / ledger / code-package regen.
- No device pass claimed; Q19 script device run is Glenn-side.
