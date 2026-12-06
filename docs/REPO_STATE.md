# Recovery-for-All — repo state snapshot (6 Dec 2026)

Snapshot date: 6 Dec 2026. Generated from live GitHub state (`gh api` /
`gh pr list`) on 6 Dec 2026; local clone verified at the same SHA.

## Head

- **Main:** `1226aecfd2ae1e90a1fec768eff94aefdf613c13`
  ("Wire RP-05a journal labels into the journal screen (D2) (#99)")
- **Default branch:** `main`
- **Local clone:** `~/workspace/recovery-prs/repo`, clean tree at `1226aec`
- **Open issues:** 0

## Open PRs — 10, all DRAFT

### Handbook 10-packs (docs-only, 7)

| PR | Branch | Title |
|----|--------|-------|
| #105 | `docs/handbooks-flutter-play-billing-10pack-2026-12-05` | docs(handbooks): add Flutter Play Billing / RTDN / Integrity / PAD 10-Pack Masterbook (v1.1 Patched) |
| #104 | `docs/handbooks-play-billing-release-10pack-2026-12-04` | docs(handbooks): add Play Billing & Store Release 10-Pack Masterbook |
| #103 | `docs/handbooks-react-tailwind-10pack-2026-12-04` | docs(handbooks): add React / Tailwind 10-Pack Masterbook |
| #102 | `docs/handbooks-testing-qa-10pack-2026-12-04` | docs(handbooks): add Testing / QA 10-Pack Masterbook (v1.2 Patched) |
| #101 | `docs/handbooks-git-cicd-10pack-2026-12-04` | docs(handbooks): add Git / CI-CD 10-Pack Masterbook |
| #98 | `docs/handbooks-dart-flutter-10pack-2026-12-04` | docs(handbooks): add Dart / Flutter 10-Pack Masterbook |
| #85 | `docs/handbooks-web-2026-12-04` | docs(handbooks): add TypeScript/Node and HTML/CSS/JS 10-Pack Masterbooks |

### Code drafts (3)

| PR | Branch | Title |
|----|--------|-------|
| #56 | `fix/manifest-permissions` | fix(manifest): declare CAMERA + POST_NOTIFICATIONS; request camera permission before QR scan |
| #54 | `fix/sqlcipher-enforce-all-platforms` | fix(db): enforce SQLCipher on all platforms (M8) |
| #4 | `security/sos-care-alert-consent-and-nested-rules-20261111` | security(draft): consent-gate SOS records and authorize bounded nested alerts |

## Key open decisions

- **Flutter D1 — monetize at all? OPEN.** Recovery is a free recovery
  companion; no paid tier exists. Billing is a product decision first,
  code second. (See `docs/decisions/masterbook-closeout-2026-12-06.md`.)
- **Flutter C9 — PARKED until D1.** Pack 6 subscription state machine
  misses `PENDING` / `PENDING_PURCHASE_CANCELED` (latter must map to
  access OFF).
- **QA D15 — ADOPTED 6 Dec 2026.** One JSON file per run at
  `docs/qa/runs/<date>_<sha>.json`; status `pass | fail | flaky |
  quarantined`; v1.2 M15 field list verbatim (`device_model`,
  `android_api`, `git_sha`, `cold_start_ms`, `peak_rss_mb`,
  `timestamp_utc`, `suite_name`).
- **Billing floor (verified live 6 Dec 2026):**
  `in_app_purchase_android` 0.5.5 wraps Billing 9.1.0; Billing 8
  enforcement deadline 31 Aug 2028. Pins still latest:
  `in_app_purchase` 3.3.1, Play Integrity 1.6.0,
  `asset-delivery-ktx` 2.3.0.

## Live catches / open gaps

- **QA-M15 device-result recording — still open in code.** No
  device-results log exists in this repo yet. The first hardware smoke
  run should land as `docs/qa/runs/<date>_<sha>.json` per D15.
- **Billing C9 state-machine gap** — parked until the D1 product call
  (see above).
- **Masterbook buildout CLOSED 6 Dec 2026** — 60 sets across 13 repos,
  zero book-sized Matrix gaps left. Glenn leads code builds from here;
  merge authority remains Glenn's alone.

## Notes

- `docs/` is gitignored in this repo (`.gitignore:194`). Files under
  `docs/` are force-added (`git add -f`), as with the handbook PRs
  (#85, #98, #101, #102, #105).
- App: Flutter, Android-first, offline-first addiction-recovery
  companion. Drift schema v18. `flutter analyze` must stay at zero
  issues; the Python gates (`verify_no_hardcoded_colors.py`,
  `verify_invariants.py`) are standing.
