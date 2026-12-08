# Integration tests — device-perf harness (X-M19)

Record-only. These tests trace a representative user action, record frame
timings, and write a p95 JSON report. They assert **no frame-time
threshold** and invent **no baseline**: Pack 8 (Testing & QA v1.2) says
"never treat generic benchmark ranges as facts about your app" and "record
your own baseline on target hardware". No Moto G baseline exists yet, so
there is nothing honest to gate against. The report's `status: pass` means
"the harness ran and produced this report", not "the frames were fast".

## What runs

`dashboard_perf_test.dart` — traces **dashboard load** (initial pump plus
bounded settle pumps) on the real `DashboardScreen`, with an in-memory DB
and the static dashboard-data notifier from `test/dashboard_navigation_test.dart`.

- Frame timings come from a `SchedulerBinding` timings callback
  (`perf_report.dart`), independent of the VM-service timeline, so the p95
  report is produced even when the timeline is unavailable.
- The raw VM timeline is captured via `binding.traceAction` when a
  VM-service connection exists, and lands in `build/integration_response_data.json`
  under `flutter drive` (key `dashboard_load_timeline`).
- The p95 report itself is handed to the driver the same way (key
  `dashboard_perf_report`), printed to the log, and best-effort written to
  a file (app documents dir on device, `build/dashboard_perf_report.json`
  on host).

## How to run

On device (the real measurement — host timings are not device timings):

```bash
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/dashboard_perf_test.dart \
  --no-dds \
  --dart-define=RFA_GIT_SHA=$(git rev-parse HEAD) \
  --dart-define=RFA_DEVICE_MODEL="Moto G 2025" \
  --dart-define=RFA_ANDROID_API=36
```

`--no-dds` matters: `traceAction` cannot connect to the VM service through
DDS and fails without it (the p95 report is still produced from the timings
callback; the miss is recorded as `timeline_captured: false`).

Host smoke check (proves the harness executes and the report pipeline
works; timings are host timings, not device timings):

```bash
flutter test integration_test/dashboard_perf_test.dart
```

`flutter test` (no args) does **not** run this directory — it runs `test/`
only — so the host suite is unaffected. `flutter analyze` does cover it.

## Recording a run (D15)

The report carries the eight D15 fields verbatim (`timestamp_utc`,
`suite_name`, `device_model`, `android_api`, `git_sha`, `cold_start_ms`,
`peak_rss_mb`, `status`) plus one additive `frames` object. To record a
device run, copy the report into `docs/qa/runs/<YYYY-MM-DD>_<full-sha>.json`
and add a provenance row in `docs/qa/README.md` (see "Recording a
perf-harness run" there). `cold_start_ms` / `peak_rss_mb` stay `null` —
this harness does not measure them; cold start is `tools/adb_smoke.sh`.

## What this harness does NOT prove

- No frame-time threshold, no baseline, no pass/fail on speed.
- No cold start (process launch) — see `tools/adb_smoke.sh`.
- No release build — see `tools/release_build_gate.sh`.
- No on-device behaviour beyond the traced dashboard load (no two-phone
  pass, no rotation, no TalkBack — those are spec §3 device items).

## Extending it

A future harness (tab tour, journal open, map pan) follows the same shape:
trace the action inside `traceAction`, collect with
`FrameTimingCollector`, report with `buildPerfReport` under a new
`suite_name`. New actions go in the backlog — do not grow this file's
single traced action without a decision.
