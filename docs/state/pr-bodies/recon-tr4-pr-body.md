## TR-4 — two-phase WELSA interest function + `WelsaAllotmentRecord` (Federal D11)

Implements the Federal D11 decision from the 6 Dec 2026 closeout
(`docs/decisions/masterbook-closeout-2026-12-06.md`, PR #64): implement the
two-phase WELSA interest function fresh in code, tests pinned to 76 FR 43699
and 78 FR 11160. Closes the TR-4 plan (Federal Trust Accounting / Probate
10-pack audit, TR-F3 + TR-F13 + TR-F26). Spec:
`~/workspace/recovery-prs/scope/tr4-spec.md`.

### What this builds

- **`WelsaInterestCalculator`** (new, pure Kotlin — `java.math.BigDecimal` +
  `java.time.LocalDate` only, no Android APIs, no Room, no I/O): the C2
  two-phase Sec. 8(a) rule. Principal = FMV at taking minus consideration
  actually received, integer cents. Phase 1: 5% compounded annually from the
  taking date until **1986-03-24**. Phase 2: the caller-supplied DOI general
  rate thereafter. **No numeric DOI rate is hardcoded anywhere** — no verified
  numeric DOI rate exists in the cited sources.
- **`WelsaAllotmentRecord`** (new, pure Kotlin): `recordId`, `allotmentNo`
  (MUST-MATCH key, always scoped by `agencyCode`, default `"WHITE_EARTH"`),
  statutory section `4(a)` | `4(b)` | `5(c)`, `takingDateIso`, FMV /
  consideration in integer cents, `fedRegCitation`, the Sec. 8(c) WAU leg
  (`wau` + `wauLastCheckedIso`, manual check — no live source is queried),
  `doiRateApplied` / `doiRateSource` provenance, `determinationSha256`.
  Derived `principalCents` and `totalDueCents(payDateIso, doiRate)`. An amended
  determination is a NEW row; never overwrite one. Fail-closed validation
  (`IllegalArgumentException` on blank keys, malformed dates, negative amounts,
  consideration > FMV).
- **Room**: `welsa_allotment_records` entity + DAO mirroring `LandInterestDao`,
  `MIGRATION_13_14` (purely additive `CREATE TABLE` + both indexes),
  `SCHEMA_VERSION` 13 → 14 in lockstep with `@Database(version)`. Cache/research
  model like `LandInterestEntity` — written by direct DAO upsert, OUTSIDE the
  CBOR ledger, not reconstructible by LedgerReplay; a fresh install gets rows
  back only via re-entry, never by replay.
- **Tests T1–T11** in the existing `data/` test layout. Expected values were
  computed independently with Python `Decimal` (HALF_UP) during scoping and
  re-verified by the builder: T1 1,340,096¢; T2 1,169,859¢; T3 1,567,723¢;
  T4 1,325,584¢; T5 1,216,653¢. All fixtures synthetic (`"TEST-0001"`); no real
  allotment numbers, no real IIM numbers, no real-person PII.

### Pinned test conventions (spec choices, not source text)

- Partial-year stubs earn **simple interest pro-rata at actual/365** (T4).
- Rounding to integer cents (**HALF_UP**) happens **once per phase**; the
  phase-1 rounded balance is the phase-2 opening balance. T3 pins this: without
  intermediate phase-end rounding the answer would be 1,567,722¢ — a 1¢
  difference. If either convention is ever corrected, the tests change visibly,
  not silently.
- T10 is a tripwire: exactly one `BigDecimal` rate constant
  (`PHASE_ONE_ANNUAL_RATE == 0.05`) and no `totalDueCents` overload without the
  DOI-rate parameter, so a future builder cannot silently bake in a DOI rate.

### TR-2 independence

TR-4 is INDEPENDENT of TR-2. Its money math is integer cents (`Long`) +
`BigDecimal` rate multiplication; it never parses a fraction, never sums
shares, never stores a rational. The Long-pair share path
(`LandInterest.parseRationalString`) is untouched, and `LandInterest.kt` /
`LandInterestEntity.kt` / `RecordImporter.kt` are not modified. The only
sequencing link was Room-version coordination: at build time (6 Dec 2026,
head `2575092`) `SCHEMA_VERSION` was still 13 and v14 was free, so TR-4
claims `MIGRATION_13_14`.

### T12 outcome (FR-notice read, 6 Dec 2026)

The builder read both notices before opening this PR:

- **76 FR 43699** (21 Jul 2011, govinfo `2011-18434`, p. 43699): the rule text
  is confirmed verbatim — FMV at taking less consideration actually received,
  "interest compounded annually at 5 percent from the date of the questionable
  taking or transfer, until March 24, 1986, and at the general rate of interest
  earned by Department of the Interior funds thereafter." The rest of the notice
  is a list of additional allotments; it states no numeric DOI rate, no worked
  determination amount, and nothing about stub days, day-count basis, or
  rounding.
- **78 FR 11160** (14 Feb 2013, FR Doc. 2013-03457): the Sec. 8(c)
  whereabouts-unknown list. It repeats the same Sec. 8(a) rule text; the
  remainder is a list of named individuals with issue numbers and heirship
  levels (no names or issue numbers are used in any test). It likewise states
  no numeric DOI rate and no worked determination amount.

So: the rule text is confirmed, and **no worked figure was found in either
notice; the tests assert synthetic computations of the stated rule.** The two
spec-choice conventions above (stub, rounding) remain spec choices — neither
notice specifies them.

### Schema JSONs (not added)

Only `android/app/schemas/com.sovereign.mantle.data.SovereignDatabase/11.json`
is in the tree — no `12.json` / `13.json` — so per-version schema exports are
not the repo's live convention (SG-31: missing schema JSONs, out of scope for
this PR). No `14.json` is added; Room regenerates the export at build time.

### Out of scope / follow-ups (not fixed here)

- **SG-31** (missing Room schema JSONs for v12/v13) — not fixed here.
- **TR-2** (exact rationals / `BigInteger`) — untouched, independent.
- `spiders/spiders_lib/white_earth_probate.py` left exactly as is (TR-18 owns
  it); its 78 FR 11160 URL is cited in T7/T11, not imported.
- `'WELSA'` appears in no IIM `account_type` enum (C6 guardrail holds — no
  such enum exists in app main code).

### Spec deviations (two small additions, both required by the spec's own tests)

1. **Mapping helpers**: the spec's T7 requires an entity ↔ record round-trip
   but §4 spells out no mapping functions, so `WelsaAllotmentRecord.toEntity()`
   and `WelsaAllotmentRecordEntity.toRecord()` (via
   `WelsaStatutorySection.fromCode`, fail-loud on unknown codes) were added.
2. **Date validation**: §4.1 shows bare `LocalDate.parse`, which throws
   `DateTimeParseException` — but T8 requires every validation failure to be
   `IllegalArgumentException`, so malformed dates are wrapped into
   `IllegalArgumentException` (cause preserved), matching
   `parseRationalString`'s fail-loud posture.

### Verification

- **CI-only.** No Android SDK / Java / Gradle exists on the build VM, so the
  Kotlin tests could not be run locally and no local test success is claimed.
  Verification is `testDebugUnitTest` (+ `assembleDebug`) on this PR via the
  existing `.github/workflows/android.yml` job. No workflow change, no new CI
  job.
- **Device acceptance: N/A.** The interest function is pure Kotlin (no Android
  APIs, no sensors, no radio, no UI); the migration SQL is JVM-tested with the
  existing proxy pattern (T9). Nothing in TR-4 requires the Moto G, a Termux
  spider round-trip, or any Glenn-side step.

> **Rate provenance — read before relying on this computation.** The two-phase WELSA
> interest rule implemented here (5% compounded annually from the taking date until
> March 24, 1986, then the Department of the Interior general rate thereafter;
> principal = fair market value at taking minus consideration actually received) is
> **notes-sourced, NOT live-verified against the Federal Register by this audit
> program.** The rule text was recorded in the Federal Trust Accounting / Probate
> master-handbook notes as verified live on 5 Dec 2026 against 76 FR 43699 (21 Jul
> 2011) and 78 FR 11160 (14 Feb 2013); the v1.0 audit (TR-F13 / C2) and the v1.1
> delta (D11) both record that **no audit track independently re-verified the rate
> against the Federal Register**, and this PR must not be cited as the verification
> for the rate. [T12 outcome: The builder read both notices before opening
> this PR and confirmed the rule text (76 FR 43699, p. 43699; 78 FR 11160, FR Doc.
> 2013-03457). No worked figure was found in either notice — neither states a
> numeric DOI general rate or a worked determination amount, so the tests assert
> synthetic computations of the stated rule.]
> The DOI general rate is supplied by the caller as a parameter — **no numeric DOI
> rate is hardcoded in this PR**, because no verified numeric DOI rate exists in the
> cited sources. Two conventions in the calculator are spec choices, not source text,
> and are pinned by tests so any correction is visible: partial-year stubs earn
> simple interest pro-rata at actual/365, and rounding to integer cents (HALF_UP)
> happens once per phase. Do not use a computed total as a legal determination;
> treat it as a research-model figure until the underlying determination is checked
> against the determination letter and the governing Federal Register notice.
