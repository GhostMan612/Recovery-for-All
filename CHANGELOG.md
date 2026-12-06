# Changelog

All notable changes to Recovery for All are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Each release is one entry, named by `versionName` with its `versionCode` and
the commit that set it. The version lives in `pubspec.yaml` and flows into
Gradle automatically; never hardcode it in `build.gradle.kts`.

## VersionCode rule (P-PB-7, Play Billing audit 2026-12-04)

`versionCode = major*10000 + minor*100 + patch`, computed from the
`versionName` (Pack 6). A versionCode is spent **per track, not per project**;
promotion between tracks reuses it; never renumber downwards (see AGENTS.md).

**Transition:** the current versionCode is `13`, but the rule yields `10003`
for `1.0.3`. The rule governs the NEXT release, and versionCodes never
decrease, so the next release takes `max(current + 1, rule) = max(14, 10003)
= 10003`. (The rule value is computed from that release's own versionName, so
a `1.0.4` release would yield `10004`.)

## Provenance and uncertainty

This file was seeded on 2026-12-06 from the git log (no git tags exist in this
repo — verified: `git tag` returns 0 tags, so commit SHAs and dates are the
provenance, not tags) and from `SESSION_HANDOFF.md`. Entry contents come from
the version-bump commit subjects and the handoff; anything not recorded in
either source is marked **UNCERTAIN** rather than invented. In particular,
which builds were actually uploaded to which Play track is only recorded for
`1.0.0+10` (Open Testing); every other upload/track claim below is marked
**UNCERTAIN** until checked against Play Console.

## [Unreleased]

Work landed on `main` since `1.0.3+13` (head `1226aec`, 2026-12-05) has no
release entry yet. Fill this section from the commit log at release time;
the next release takes versionCode `10003` under the rule above, and its
Play notes go in `fastlane/metadata/en-US/changelogs/10003.txt`.

## [1.0.3] - 2026-10-13 — versionCode 13 (`17ab9a9`)

Current version in `pubspec.yaml` at `main` `1226aec`. Play notes for this
build: `fastlane/metadata/en-US/changelogs/13.txt`.

### Fixed

- Fail-closed encryption key handling and Play Store upgrade preservation
  (`17ab9a9`).
- Journal PIN gate enforced on Daily Reflections; SQLCipher encryption at rest
  verified; plaintext journal fallbacks eliminated; PIN enrollment required
  for historical entries; lifecycle auto-lock (`38d9838`, `1db57f9`,
  `b96441f`).
- Encrypted daily reflections, Android 12+ backup exclusions, authentic
  SQLCipher upgrade validation (`0697a6a`).
- Linux libsqlcipher dynamic-library loading probed and loaded safely
  (`72297ce`).

### Upload status

- **UNCERTAIN:** no record in `SESSION_HANDOFF.md` of this build being
  uploaded to any Play track. Check Play Console before assuming it shipped.

## [1.0.2] - 2026-10-07 — versionCode 12 (`392981a`)

### Fixed

- Stripped the blanket R8 `-keep` rules that crippled Play's optimization
  rates (~30% optimization/obfuscation/shrinking); device-verified on the
  B160V (`392981a`; see `SESSION_HANDOFF.md` "R8 optimization fixed").

### Upload status

- **UNCERTAIN which track:** Play's pre-launch report for this build is
  recorded in `SESSION_HANDOFF.md`, which implies an upload happened, but the
  track is not recorded. Check Play Console.

## [1.0.1] - 2026-10-05 — versionCode 11 (`1fe368d`)

### Added

- Signed release AAB built and signature-verified (129.5 MB) at
  `build/app/outputs/bundle/release/app-release.aab`; the upload candidate at
  the time (`SESSION_HANDOFF.md`).

### Fixed

- **The SOS lifeline had never worked.** Its notification setup failed
  silently at startup, so the SOS button and daily check-in reminders never
  reached the phone. SOS now initialises correctly (`b4a45de`; draft
  production release notes in `SESSION_HANDOFF.md`).
- Release builds refuse to sign with the debug key — fail-closed
  (`25807b7`).
- UI/UX Themes and Recovery Companion visuals redone; layout problems at
  larger font sizes fixed; Meeting Finder (filtering, detail views) and
  Recovery Constellation (star drawing/layout) fixed; R8 minification
  shrinking unused code (draft production release notes in
  `SESSION_HANDOFF.md`).

### Upload status

- **UNCERTAIN:** built and signature-verified as the upload candidate; no
  upload confirmation is recorded in `SESSION_HANDOFF.md`. Check Play Console.

## [1.0.0] - 2026-09-02 to 2026-10-01 — versionCodes 1–10

One `versionName`, ten hand-bumped build numbers. Entries below are per build
number, each with the commit that set it.

### 1.0.0+10 — 2026-10-01 (`0935e28`)

- Constellation fixes: zoom slider cleared from the Add Star FAB, 3D view
  labelled for screen readers, pan verified on device.
- **Uploaded to the Open Testing track** (`SESSION_HANDOFF.md`).

### 1.0.0+9 — 2026-09-23 (`abe8ce7`)

- Localized meeting radius filtering (`7c58e52`).

### 1.0.0+8 — 2026-09-11 (`1665d3a`)

- Central `IconRegistry` anchors the string-to-icon seams.

### 1.0.0+7 — 2026-09-11 (`6f0abea`)

- Journal PIN empty-state lockout + biometric Forgot-PIN reset.

### 1.0.0+6 — 2026-09-09 (`f148a2d`)

- Icon fix: resource-shrunk `gps_fixed` swapped for `my_location`.

### 1.0.0+5 — 2026-09-09 (`6047731`)

- One-shot `POST_NOTIFICATIONS` runtime prompt on SOS sheet open.

### 1.0.0+4 — 2026-09-07 (`4e41c7a`)

- VersionCode-only bump: code 3 was already used on Play (per the commit
  subject). No feature change.

### 1.0.0+3 — 2026-09-07 (`ccd44d4`)

- Step-counter offset/cadence/Stop-Walk fixes; splash boot timeouts.

### 1.0.0+2 — 2026-09-02 (`d1773b7`)

- Android 14 health foreground-service compliance; phantom step-delta clamp.

### 1.0.0+1 — 2026-09-02 (`8a915df`)

- First versioned build; publication unblocked, MIT copyright established.
  (Initial `version: 1.0.0+1` in `pubspec.yaml` at this commit.)

### Upload status (1.0.0+1 through +9)

- **UNCERTAIN:** no upload/track record for these builds in
  `SESSION_HANDOFF.md`. The Fastfile header records that versionCode 8
  already exists on the `closed` track, which implies at least one `1.0.0`
  build reached `closed`, but the exact build is not recorded. Check Play
  Console.
