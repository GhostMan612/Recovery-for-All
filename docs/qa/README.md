# Device-result records

D15 ADOPTED (QA 10-pack v1.2 delta, decision D15): one JSON file per run at
`docs/qa/runs/<date>_<sha>.json`, with the v1.2 QA-M15 field list VERBATIM
and status `pass | fail | flaky | quarantined`.

This adopts the book's field list but NOT the book's single accumulating
file (`docs/qa/device_results.json`): one file per run survives PR merges
cleanly, while a single file grows unboundedly and merges poorly across
concurrent device runs.

## Format

One JSON object per file, exactly these fields (v1.2 QA-M15, verbatim):

| Field | Meaning |
|---|---|
| `timestamp_utc` | When the run happened, ISO 8601 UTC. |
| `suite_name` | Test/suite name — here, the device-verification set that ran. |
| `device_model` | Device model, e.g. `BLU B160V`, `Moto G 2025`. |
| `android_api` | Android API level, e.g. `14`, `36`. |
| `git_sha` | Full SHA of the source the build came from. |
| `cold_start_ms` | Cold-start time in ms, or `null` when not measured. |
| `peak_rss_mb` | Peak RSS in MB, or `null` when not measured. |
| `status` | `pass` \| `fail` \| `flaky` \| `quarantined`. |

`cold_start_ms` / `peak_rss_mb` are `null` when the run did not measure
them — never invent a number. A run that found a defect and fixed it the
same day is still `pass` if the verification set passed; the defect is
noted in the provenance table below, not by fudging the status.

## Recording a new run

1. Copy the field list above into `docs/qa/runs/<YYYY-MM-DD>_<full-sha>.json`.
   The date is the run date; the SHA is the source the APK/AAB was built from.
2. Fill every field. Name the device and the build: a later reader must be
   able to answer "verified on which device, which build" for any spec §3
   item from this file plus the provenance table, without re-reading
   `SESSION_HANDOFF.md` prose.
3. `docs/` is gitignored (`.gitignore`), so force-add the file:
   `git add -f docs/qa/runs/<date>_<sha>.json`.
4. Add a row to the provenance table below (device serial, signer DN,
   what was verified, anything the 8 fields cannot carry).

The ADB smoke script that produces these runs is `tools/adb_smoke.sh`
(Q19). A run of that script is Glenn-side; the script itself is in-repo.

## Provenance — backfilled runs

Backfilled from `SESSION_HANDOFF.md` prose (Q21). Where the prose did not
record a value, the file carries `null` or a documented derivation — never
a guessed value.

| File | What was verified (spec §3 items where they apply) | Device / serial | Build / signer | Notes |
|---|---|---|---|---|
| `runs/2026-11-29_5eaf2096d88fe3840de9bb1a586e0bdf7e0522a4.json` | REA synthesis Phases 1–6 on device: Resilience Vignettes, Trials, Lantern Walk, Daily Scenarios/CBT, Urge Traps, Recovery Codex, Tactical Playbook, Coach chat — all render at 1.0x and 2.0x with no overflow or runtime exception (text-scale/overflow §3 item, partial); Tactical Playbook AES-256-GCM round-trip with unique text `RFA_DEVICE_VERIFY_1129` surviving save → exit → reopen; `Move East` Turn 0 → 1; splash resolves in ~12 s; state persists across relaunch; zero FATAL/Flutter exceptions in logcat. | BLU B160V / `7040016025040287` (Android 14) | Release-signed APK; signer DN `CN=Glenn Lee Clark IV, OU=Recovery For All, O=Recovery` (via `apksigner`; `jarsigner` reports "unsigned" because v1 signing is off — v2/v3 are authoritative). Installed with `-r` over the existing install, preserving data. | `font_scale` was set to 2.0 for the pass and **restored to 1.0**. `timestamp_utc` is date-accurate only (noon UTC placeholder — the prose records the date, not the time of day). `git_sha` is the code head when the run was recorded (`5eaf209`, rea-synthesis Phases 1–6, 13:19 CST; the recording commit `7e1a786` at 15:30 is docs-only) — NOT the end-of-day head: `7472a4d` (16:54) and `41fc2a7` landed after the device run, so the APK cannot have contained them. `cold_start_ms` / `peak_rss_mb` were not measured: `null`. Full-suite evidence the same day: `+1106 ~1 -1`, sole failure a 30 s timeout in `journal_crypto_test.dart` (now tracked as flake issue #133), passing `+17` isolated in 28 s; play-store PIN cases `+2` in 8 s. |
| `runs/2026-10-30_e68e488a2393d213032348139e8b592b47f41a79.json` | Oct tester round: nav order (Path · Companion · Library · Profile); Meeting Finder header "198 meetings · 2 mi" with radius surviving navigation; map renders north-up and stays north-up after touch; "Welcome, Anonymous" title; SOS sheet (all four actions, Call Sponsor correctly disabled); all three palettes (Midnight Slate, Deep Forest, OLED Pitch true `#000000`); constellation empty-sky "Begin My Path" + "Add Star" FAB; onboarding completed by hand (steps 1 and 4 of 7 seen rendering). | BLU B160V (Android 14) | Debug APK, versionCode 9, fresh install. | Device serial was not recorded in the handoff prose for this round (the same device as the Nov run; serial `7040016025040287` is that device's Nov-recorded serial, not asserted here). `timestamp_utc` is date-accurate only (noon UTC placeholder). `git_sha` is the main head on 2026-10-30 (`git log --before="2026-10-31" -1` — the last commit before 31 Oct is 13 Oct, so this is the head the round ran against). `android_api` 14 is inferred from the same device's Nov entry — the Oct prose does not restate it. `cold_start_ms` / `peak_rss_mb` were not measured: `null`. This round FOUND a real defect the suite had missed (constellation zoom stranding stars), fixed the same day — see `SESSION_HANDOFF.md` §7a. Device left clean: `font_scale` confirmed 1.0, all `/sdcard` screenshots removed. |

## Open device items (not yet recorded here)

The spec §3 device-verification list
(`reconciliation-local-spec-2026-12-04.md` §3) still has open items with no
run file: fellowship two-phone pass, SOS deployed-rules check, GGUF download
on device, jank/perf profiling, worksheet rotation, TalkBack/VoiceOver,
merged-manifest behaviour, SQLCipher on iOS, and the landscape/keyboard leg
(Q20's device half). Each gets a run file here when it is verified — the
file, not handoff prose, is the record.

## Recording a perf-harness run (X-M19)

The integration-test harness (`integration_test/dashboard_perf_test.dart`)
produces a report carrying the eight fields above verbatim, plus one
additive top-level object, `frames` (frame count, build/raster/total
p50/p90/p95/p99/worst, missed-budget count, timeline capture). The eight
D15 fields themselves are unchanged by the addition; `cold_start_ms` /
`peak_rss_mb` stay `null` — the harness does not measure them.

Run it on device (see `integration_test/README.md` for the exact
`flutter drive --no-dds` command and the `--dart-define` values), then:

1. Copy the report into `docs/qa/runs/<YYYY-MM-DD>_<full-sha>.json` —
   the date is the run date, the SHA is the source the build came from
   (pass it as `--dart-define=RFA_GIT_SHA=...` so the report carries it).
2. Add a provenance row above, noting the device, the traced action
   (`dashboard_load`), and that the report's `status: pass` means "the
   harness ran and produced this report" — it asserts no frame-time
   threshold, because no device baseline exists yet (Pack 8: record your
   own baseline on target hardware; never gate on generic budgets).

Until a device run is recorded, the jank/perf profiling item above stays
open — the harness existing is not a measurement.
