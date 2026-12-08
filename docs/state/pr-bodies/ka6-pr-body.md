## KA-6 + SG-18 (VM half) — `VerifiedLandChainViewModel` as a real ViewModel + `SavedStateHandle`

Base: `main` `22c4db2` (#88). Wave 1 row 1.3. Size M. Files: `ResearchActivity.kt`, `VerifiedLandChainViewModel.kt` only.

### What changed

**1. Real activity-scoped ViewModel.** `ResearchActivity` hosted the chain model in `remember { VerifiedLandChainViewModel(...) }` inside `setContent`, so every rotation rebuilt it and dropped `candidates` / `features` / `placedCommands`, and it had no `SavedStateHandle` at all. It is now obtained via `by viewModels()` with a factory (same hosting pattern as `MainActivity`'s `registryViewModel` factory), so rotation keeps its `StateFlow`. Manual DI per the current convention — no Hilt (KA-13 is Glenn's call); the resolver is a cheap synchronous construction, unlike `DatabaseInitViewModel`'s off-main-thread build (KA-2), so the factory stays synchronous. No new dependency: `SavedStateHandle` / `CreationExtras` come from `lifecycle-viewmodel-ktx` 2.8.7, already on the classpath.

**2. `SavedStateHandle` keys for the last submitted PLSS query.** Recorded at the `resolve()` dispatch point (after every REFUSED gate passes, so a recorded query always means a real request went out), exposed as `SavedQuery` for KA-4's follow-up to consume:

| Key | Value |
|---|---|
| `verified_land_plss_state` | `PlssLegalDescription.state` |
| `verified_land_plss_meridian` | `meridian` |
| `verified_land_plss_township` | `township` |
| `verified_land_plss_range` | `range` |
| `verified_land_plss_section` | `section` (Int) |
| `verified_land_plss_aliquot` | `aliquot` (nullable) |
| `verified_land_require_document` | `requireDocument` (Boolean) |
| `verified_land_patent_acres` | `patentAcres` (nullable Double) |
| `verified_land_iim_acres` | `iimAcres` (nullable Double) |
| `verified_land_nara_naid` | `naraNaId` (nullable String) |

Only Bundle-safe primitives are stored — the description is flattened to its fields, never the `Candidate` / geometry / document objects (not Parcelable). The whitelisted (submitted) projection is recorded, not the raw input. `clear()` / `discardCandidate()` drop the keys, so a cleared or superseded query can never restore after process death. A restored ViewModel reports honestly — status `Query restored after process death — run Resolve again to reload results` — instead of showing "Not queried" for a query the operator did submit.

**3. Two guard changes the conversion forced (both documented in code):**
- `canPublish` is epoch-dynamic now (`!isLocked` only). The ViewModel outlives a single `contentEpoch`, so capturing the epoch at creation would permanently refuse publishes after the first lock/unlock. Epoch safety is carried by the ViewModel's revision guard (`clear()` bumps it) plus `clearWhenEpochChanges`.
- The `DisposableEffect(chainModel) { onDispose { chainModel.clear() } }` is gone: it fired on rotation too and would have wiped exactly the state the ViewModel is supposed to preserve. Lock clearing stays via `clearWhenEpochChanges` and `onCleared()` on Activity finish.

### Deliberately NOT changed
- **Re-query half — KA-4 follow-up (Wave 1 row 1.20).** No re-query on restore; nothing re-resolves from Room. This PR records the keys and exposes `savedQuery()`; KA-4 consumes it.
- Chain verification logic, the resolver, the promote / `placeReviewed` flow, the acreage gate, the session attempt budget (stays in-memory only).
- No other files. No workflow files. No test changes needed: the constructor gained a defaulted `SavedStateHandle` parameter, so all existing `CadNsdiProductionPathTest` call sites compile unchanged.

### Glenn-side device verification (Moto G)
1. Open Research → Verified Land, resolve a PLSS query to a candidate (NEEDS_REVIEW).
2. Rotate the phone: the candidate, status, and any promoted feature / placed command must still be on screen.
3. Kill the app from Recents (or `adb shell am kill`), relaunch to Research → Verified Land: the status must read `Query restored after process death — run Resolve again to reload results` (results themselves restore with KA-4, not this PR).

### Verification
- **CI-only.** No Android SDK / Java / Gradle on this VM, so no local build or test run was possible and none is claimed. `testDebugUnitTest` + `assembleDebug` on this PR are the compile check — the APIs used (`by viewModels { Factory }`, `create(modelClass, extras)`, `extras.createSavedStateHandle()`, `SavedStateHandle()` default) are the standard lifecycle 2.8.7 surface and match the existing `MainActivity` factory pattern.
- No credential-shaped literals added; the new strings are `verified_land_*` key names and a user-visible status line.
