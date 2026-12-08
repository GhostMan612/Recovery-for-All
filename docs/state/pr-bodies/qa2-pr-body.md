## QA-2 — testTags on reachable Rosetta / Verified Land / Browser controls

### Finding (Dec 4 QA audit, QA-P3-1 / QA-P1-3, HIGH)

- 77 `onNodeWithText` queries in the test corpus, zero Compose UI tests, and only **7 `testTag` call sites** in `src/main` — 0 of 39 text fields tagged. UI tests can only query by copy text (Pack 3 §3.2, Golden Rule 6: stable selectors, never copy text).
- This PR adds stable tags to every interactive control on the four screens reachable from the live path. It unblocks **QA-3** (first Compose UI test suite, Rosetta resolve→promote flow). It writes **no UI tests itself**.

### Tag convention established

- Lowercase `snake_case`, namespaced by screen: `rosetta_*`, `plss_*` (PlssResolutionPanel, shared by both Rosetta and Verified Land), `verified_*`, `browser_*`.
- One tag per control; no tag string is reused anywhere in the repo (verified by `git grep`).
- Pre-existing tags (`rosetta_import`, `resolve_plss_live`, `promote_verified`, `place_reviewed_tract`, `import_verified_bundle`, `clear_verified_map`, `death_attach`) are kept verbatim — no renames, no churn.
- `plss_*` fields are tagged on the `OutlinedTextField` itself (not the label), so `performTextInput` targets the field; checkboxes are tagged on the `Checkbox` itself.

### Tags added (30 new; 7 → 37 call sites in these four files)

**`ui/viewer/RosettaOperatorScreen.kt`** (+4; was 1, now 5)
- `rosetta_close` — "← Viewer"
- `rosetta_inspect_image` — "Inspect / zoom image"
- `rosetta_open_parcel_map` — "Open Parcel Map (n)"
- `rosetta_clear` — "Clear local document and review state"

**`ui/viewer/PlssResolutionPanel.kt`** (+17; was 3, now 20)
- Fields: `plss_state`, `plss_meridian`, `plss_township`, `plss_range`, `plss_section`, `plss_aliquot`, `plss_patent_acres`, `plss_iim_acres`, `plss_nara_naid`, `plss_accession`, `plss_patent_number`, `plss_document_id`, `plss_locator`, `plss_review_note` (all 14 text fields — the plan's "7 PLSS text fields" undercounts; the remaining 8 are the cited-context and NEEDS_REVIEW fields QA-3 must fill to drive the promote flow)
- `inspect_glo_patent` — "Inspect cited GLO patent" (shown only when the GLO document ID is numeric)
- `plss_inspected` — "I inspected the cited patent…" checkbox; `plss_acreage_override` — acreage-gate override checkbox

**`ui/viewer/VerifiedLandMapView.kt`** (+3; was 2, now 5)
- `verified_close` — "← Viewer"
- `verified_toggle_resolver` — "Resolve public PLSS / review" toggle
- `verified_open_patent` — "Open cited patent" (citation drawer)

**`ui/browser/InAppBrowser.kt`** (+7; was 0, now 7 — also adds the missing `import androidx.compose.ui.platform.testTag`)
- `browser_close` — header "✕ Close"; `browser_back`, `browser_forward`, `browser_reload` — footer nav
- `browser_close_footer` — footer "Close". Extra tag beyond the plan's named four: the header and footer close buttons are distinct nodes, so they need distinct tags (`onNodeWithTag` fails on duplicates).
- `browser_dialog_primary`, `browser_dialog_secondary` — the shared `LensMessageState` dialog buttons (error / blocked / OAuth / renderer-gone / unavailable states), the audit's "dialog confirm / secondary" pair.

### Reachability

All four screens are hosted by `ResearchActivity` (the live path: Splash → ResearchActivity): `RosettaOperatorScreen` (:222), `VerifiedLandMapView` (:235), `InAppBrowserScreen` (:269). `PlssResolutionPanel` is embedded in both Rosetta and Verified Land.

### Deferred — audit-named controls NOT tagged (unreachable from the live path)

KA-1 (#68) merged the manifest declarations for the 9 activities + 2 services, but **declared ≠ reachable**: Splash still forwards to `ResearchActivity`, and the launch-path re-point back to `MainActivity` is a separate Glenn decision that has not been made. MainActivity-hosted shell screens are therefore still unreachable, so nothing on them is tagged here — tagging dead UI would repeat the QA-P3-2 mistake (`death_attach` is the one existing tag on an unreachable screen). Deferred until the launch-path decision lands:

- `KycOnboardingCard` / `KycOnboarding.kt` — "Attach document for operator-attested claim", "Endorse", "Reject" (+ 1 text field)
- `InheritanceControlPanel.kt` — "Report Missing", "Report Incarcerated", "Report Deceased…", death-report confirm, "Veto — Operator Alive", "Submit Death Report", "Cancel", `RadioButton` (existing `death_attach` left untouched)
- `MainActivity.kt` (12 buttons), `SecuritySettingsActivity.kt` (20 buttons), `SectorRecoveryActivity.kt` (9), `HubPairingActivity.kt` (7), `PeerEscrowActivity.kt` (4 + 4 fields), `MedicalComposables.kt` (4 + 3 fields + 3 clickables)
- Also out of scope for this PR (reachable but not named in the QA-2 plan — follow-up candidates, not this diff): `RosettaViewport.kt` (3 buttons), `ArkViewerScreen.kt` (36 buttons + 6 fields), `HistoricalParcelMapView.kt` (2 buttons), `ResearchActivity`/`VaultActivity`/`ResearchSettingsActivity` controls.

### Change shape

`Modifier.testTag(...)` additions only. No behavior, layout, copy-text, or navigation change. No workflow files touched. No UI tests written (QA-3).

### Verification

- **CI-only.** No Android SDK / Java / Gradle on this VM, so nothing was compiled or run locally and no local build/test success is claimed. Verification is the PR CI run (`testDebugUnitTest` + `assembleDebug`).
- Hand-checked before push: every touched `Modifier` chain uses the existing `Modifier` receiver and the `androidx.compose.ui.platform.testTag` import (already present in the three viewer files; added to `InAppBrowser.kt`); bracket balance verified per file; no tag string duplicated repo-wide; `git grep -c testTag` on the four files goes 7 → 37 (acceptance was ≥20).
- PR diff read back after push; no empty blobs.
