# Masterbook buildout — closeout decisions (Glenn, 6 Dec 2026)

60 sets across all 13 repos. Zero book-sized Matrix gaps left. Buildout closed.

Source of record: `~/workspace/your_files/masterbook-closeout-decisions-2026-12-06.md`
(Glenn's six calls, 6 Dec 2026). This file records them in full, with the
repo-relevant ones flagged first.

## Repo-relevant decisions — Recovery-for-All

### Flutter D1 / C9 — PRIMARY for this repo

Recovery-for-All is the only Flutter app in the program with a user base, so
the monetization call lands here first.

- **D1 — monetize at all? OPEN.** Recovery is a free recovery companion;
  no paid tier exists today. Billing is a product decision first, code
  second. If Glenn says no, Packs 1–4 of the Flutter Play Billing 10-pack
  are reference-only.
- **C9 — PARKED until the D1 product call.** Pack 6's subscription state
  machine still misses `PENDING` and `PENDING_PURCHASE_CANCELED` (the
  latter must map to access OFF). Highest-value open fix from the Billing
  book, but it only matters once billing exists.
- **If D1 is yes, D2 follows:** a one-time lifetime unlock (Pack 2/3 only,
  no backend) fits the offline-first ethos; subscriptions drag in the full
  RTDN backend (Packs 5–6). D3 (RTDN stack), D6 (Integrity gate scope),
  D8 (HMAC-signed offline entitlement cache) are downstream of D1/D2.
- **Billing floor (verified live 6 Dec 2026):** `in_app_purchase_android`
  0.5.5 wraps **Billing 9.1.0**; the Billing 8 enforcement deadline moved
  to **31 Aug 2028**. Pins re-verified live 6 Dec 2026 and still latest:
  `in_app_purchase` 3.3.1, Play Integrity 1.6.0, `asset-delivery-ktx`
  2.3.0. This is the only 10-pack in the program with zero stale version
  pins. Verify the floor live again before citing it in code.
- Source: Flutter Play Billing / RTDN / Integrity / PAD 10-Pack
  Masterbook v1.1, draft PR #105.

### QA D15 — PRIMARY for this repo

- **D15 — adopt the v1.2 M15 field list verbatim, one JSON file per run.**
  Storage path: `docs/qa/runs/<date>_<sha>.json` (one file per run avoids
  git merge conflicts across PR branches). This overrides the audit's
  "single accumulating file is fine" recommendation — Glenn chose
  one-file-per-run — and overrides the book's printed path
  (`docs/qa/device_results.json`).
- **Status enum:** `pass | fail | flaky | quarantined`.
- **v1.2 M15 field list (verbatim):** `device_model`, `android_api`,
  `git_sha`, `cold_start_ms`, `peak_rss_mb`, `timestamp_utc`,
  `suite_name`. The v1.2 patch adds `timestamp_utc` and `suite_name`
  to the v1.1 list; a result without a time field is unauditable across
  runs.
- **Still open in code:** no device-results log exists in this repo yet;
  the QA-M15 gap (physical-device result recording) is a process gap,
  not a code fix — the first hardware smoke run should land as
  `docs/qa/runs/<date>_<sha>.json` per D15.
- Source: Testing / QA 10-Pack Masterbook v1.2, draft PR #102.

## The six calls in full

### QA D15

Adopt the v1.2 M15 fields verbatim. One JSON file per run:
`docs/qa/runs/<date>_<sha>.json` (avoids git merge conflicts across PR
branches). Status enum: pass | fail | flaky | quarantined.

### Geo D14

Pin the glyph builder to an exact version in package.json (never bare
npx). Build Latin + extended ranges 0-255 through 768-1023 for one
compact fontstack (Noto Sans Regular/Bold). Extend the Pack 9 §4 CI
check to fail if assets/glyphs/ contains only .keep stubs.

*Repo relevance: none directly — no map/glyph surface in this app.
Recorded here for the program-wide record.*

### TS MCP D12

Pin floor = `@modelcontextprotocol/server@^2.4.0` AND
`@modelcontextprotocol/node`. Flag the v1.1 `toNodeHandler` import line
as do-not-paste.

*Repo relevance: none directly — no MCP server surface in this app.
Recorded here for the program-wide record.*

### Godot D11

Adopt the v1.1 in-frustum warmup wording. Require an active 3D camera
frustum; skip on pure-2D gl_compatibility loading screens.

*Repo relevance: none — no Godot surface in this app. Recorded here
for the program-wide record.*

### Federal D11

The v1.1 table row IS the spec — 5% compounded annually to Mar 24,
1986, then DOI general rate. Implement the two-phase function fresh in
code, with tests pinned to both Federal Register notices (76 FR 43699;
78 FR 11160).

*Repo relevance: none — no WELSA interest surface in this app.
Recorded here for the program-wide record.*

### Flutter D1 / C9

C9 stays parked until the D1 product call — which Flutter apps, if
any, to monetize. See the repo-relevant section above.

## Notes

- QA D15 overrides the audit's "single accumulating file is fine"
  recommendation — Glenn chose one-file-per-run.
- Pivot queued after closeout (not yet authorized as builds): merging
  PRs and fixing the live code catches — Pathfinder/Vault DNS-rebinding
  403, API 31+ `data_extraction_rules.xml`, IndiOSINT's inbound drop.
- Glenn leads code builds from here. Nothing in this file authorizes a
  code change or a merge; Glenn is the sole merge authority.
