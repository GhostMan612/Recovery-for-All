Implements QA D15 (6 Dec 2026 closeout, PR #64): one JSON file per QA run at
`docs/qa/runs/<date>_<sha>.json`, status `pass | fail | flaky | quarantined`.
This settles D-QT-D2 (Testing/QA 10-pack v1.2 delta).

## What this PR adds (3 new files, 0 modifications)

- `docs/qa/runs/README.md` — the convention: path rule, `<date>_<sha>`
  filename rule (`YYYY-MM-DD` UTC date + 7-char SHA), the eight-field record
  list verbatim from the v1.2 book (`timestamp_utc`, `suite_name`,
  `device_model`, `android_api`, `git_sha`, `cold_start_ms`, `peak_rss_mb`,
  `status`), the status enum, the one-file-per-run rule (never edit a filed
  record in place), the collision rule (disambiguating suffix only on
  collision, e.g. `2026-12-06_2575092_adb-smoke.json`), and the
  `WORK_LOG.md` pointer rule (at most a one-line pointer; no results table).
- `docs/qa/runs/schema.json` — JSON Schema for the record: all eight fields
  required, `status` restricted to `pass | fail | flaky | quarantined`.
- `docs/qa/runs/example.json` — example record, clearly labelled in the
  README as a template, not a real run (placeholder SHA `0000000`).

## Deliberate deviations from the book and from D-QT-D2's recommendation (b)

Deliberate deviations from the Testing/QA book (v1.2 QA-M15 callout) and from
D-QT-D2's recommendation (b) as printed in the v1.2 delta: the directory is
`docs/qa/runs/`, not `docs/qa/device_results/` (book: single accumulating
`device_results.json`; D-QT-D2 (b): `device_results/<timestamp>_<suite>.json`),
and the filename is `<date>_<sha>`, not `<timestamp>_<suite>`. These are per
the 6 Dec closeout decision, not the book. The closeout kept option (b)'s
shape (one file per run, under the book's `docs/qa/` directory) but renamed
the directory from `device_results` to `runs/` and changed the filename to
date + short SHA; the suite is carried inside the record as `suite_name`, not
in the filename. Not D-QT-D1's `docs/device-results/` either (option (c)) —
rejected in favour of the book's `docs/qa/` directory, which keeps the
location book-citable. A single accumulating file was rejected because it
merge-conflicts across Glenn-side manual runs on two handsets with PRs
landing between runs.

## QA-19's acceptance — recorded here, no in-repo line changed

QA-19's acceptance ("first dated per-leg pass/fail recorded in `WORK_LOG.md`")
is updated by this decision: the JSON file is now the record; see
`docs/qa/runs/README.md`. That acceptance lives only in the Dec 4 QA audit
report (line 314), not in the repo — no in-repo acceptance line is changed by
this PR. No `docs/WORK_LOG.md` edit is included (the spec permits a one-line
pointer, but sequential reconciliation PRs would conflict on `WORK_LOG.md`;
the acceptance update is recorded in this PR body and the coordinator's
ledger instead). When QA-19 itself lands (new `docs/RELEASE_SMOKE_GATE.md`),
that doc must point at `docs/qa/runs/` for run records instead of a
`WORK_LOG.md` table.

## No device run claimed

This PR records a convention only. The first real run record is Glenn-side
when QA-18/QA-19 execute (Blu + Moto G). No device run, no Android SDK, and
no CI change is needed to land it — and none is claimed.

## Validation (docs-only, this VM)

- `python3 -m json.tool docs/qa/runs/schema.json` — exit 0 (valid JSON).
- `python3 -m json.tool docs/qa/runs/example.json` — exit 0 (valid JSON).
- `example.json` validated against `schema.json` with `jsonschema` 4.10.3 —
  passes; example has exactly the 8 required fields, `status` in enum.
- `git status` shows exactly the 3 new files; no other files changed.
