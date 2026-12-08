## KA-9 + SG-29 + KP-20 (catalog half)

Base: `origin/main` 22c4db2. Draft; CI-only verification (no Android SDK on the build VM).

### What this does

**1. Persist `NaraQuotaGuard` counters (KA-9 / SG-29) — `NaraQuotaGuard.kt`**
- New `NaraQuotaStore` seam (`load` / `save` / `clear`) + `NaraQuotaSnapshot` (day, month, day/month counts, last-dispatch millis, backoff-until millis).
- Production store is `SharedPreferencesNaraQuotaStore`: private file `nara_quota_guard`, six keys (`quota_day`, `quota_month`, `quota_day_used`, `quota_month_used`, `quota_last_dispatched_millis`, `quota_backoff_until_millis`). Counts + timestamps only — no query text, no record content, no API key — so this is usage metadata, NAR-RET-1-safe (the audit's own note on A6).
- The guard loads the snapshot in `init` and persists on every charged dispatch (`recordDispatch`) and every server backoff (`recordServerBackoff`). A stale day/month in the snapshot is harmless: `checkAllowance()` rolls the periods over on first use, so a snapshot from yesterday restores the month count and zeroes the day count, exactly as a live guard crossing midnight would. Rollover itself is deliberately not persisted (a stale snapshot re-triggers it on next load).
- Store choice, stated plainly: the audit allows Room or DataStore. Neither is reachable inside this PR's four-file scope — DataStore is not an app-module dependency (it only appears in the vendored llama.cpp example) and Room would need a new entity/DAO plus a database version bump. SharedPreferences is the durable key-value store this tree already uses for the same kind of small metadata (`ThemeRepository`, `SharedGgufStore`), so the guard follows that convention. Writes use `commit()`, not `apply()`: six keys, one write per dispatch/backoff, on `Dispatchers.IO` from `NaraCatalogRepository.search` — `commit()` guarantees the counters reach disk before the call returns, where an `apply()` still queued at process kill would silently lose the dispatch just charged.
- Without a store the guard is exactly as before (pure in-memory): `NaraQuotaGuard()` with no store keeps the old behaviour, so `NaraLadderWalk` and the existing unit tests are unaffected. `resetForTesting()` now also clears the store.

**2. Hoist the repository out of `remember` (KA-9 / SG-29) — `NaraCatalogRepository.kt`, `ResearchActivity.kt`**
- `NaraCatalogRepository` takes the durable guard by default (`NaraQuotaGuard(store = SharedPreferencesNaraQuotaStore(context))`); a test can inject its own in-memory guard via the new third constructor parameter.
- `ResearchActivity` holds it as an activity-scoped `by lazy` property built from the application context only (never the Activity, so rotation cannot leak it), replacing the `remember { NaraCatalogRepository(appContext) }` inside `setContent` — which also sat inside `key(contentEpoch)`, so lock/unlock rebuilt it too. One repository (one guard, one credential store) per Activity lifetime now; even a fresh repository reloads the durable counters.

**3. Catalog auto re-run on restore (KP-20, catalog half) — `NaraCatalogScreen.kt`**
- The query string is `rememberSaveable` now (was `remember`), so it survives rotation and process death.
- `LaunchedEffect(Unit)` re-runs the restored query automatically when the screen first composes with a non-empty query. Every composition entry with a non-empty query re-runs: entries only happen when the results were dropped (rotation, process death, tab re-entry), and `run()` is busy-guarded, so this cannot double-dispatch. The re-run is quota-counted exactly like a manual search; a fresh launch (empty query) is a no-op. Deliberately NOT a manual refresh button. The stale "nothing is auto-loaded" subtitle now reads "A restored search re-runs automatically; pagination stays explicit."

### Deliberately NOT changed
- Results, cursor, page depth, and the selected record stay `remember` (memory-only, re-fetched by the auto re-run, never persisted — NAR-RET-1). The KP-20 map half (`VerifiedLandMapView` `selectedId`) is out of scope for this catalog-half PR.
- `NaraLadderWalk`'s in-memory guard is untouched (same constructor, `store = null`).
- No `.github/workflows/*`, no `build.gradle`, no Room/DB version change, no new production file (the store lives in `NaraQuotaGuard.kt`).
- No manual refresh button added (see above).

### #90 coordination (KA-6 / SG-18, unmerged — read, not based on)
- This PR is based on `main` 22c4db2 only; it does not contain #90's code and does not touch `VerifiedLandChainViewModel.kt`.
- No shared state and no shared keys: the catalog query lives in `NaraCatalogScreen`'s `rememberSaveable`, not in `VerifiedLandChainViewModel`, and no `SavedStateHandle` key is shared with #90's `verified_land_plss_*` keys. The catalog state does not belong in that ViewModel — different domain (transient search tab vs PLSS review boundary), different lifecycle. Both PRs touch `ResearchActivity.kt` (different regions: #90 adds the `chainModel` property, this one adds `catalogRepository` + removes the `remember` block), so a textual merge conflict there is expected and trivial (keep both properties).
- #90's hosting pattern was followed in spirit: activity-scoped, manual DI, no Hilt (KA-13 is Glenn's call).

### Tests
- New pure-JVM `NaraQuotaGuardPersistenceTest` (7 tests, fake in-memory store): dispatch counts survive a fresh guard; server backoff survives a fresh guard; stale-day snapshot rolls the day count but keeps the month count; stale-month snapshot rolls both; a refused dispatch persists nothing; no-store behaviour unchanged; `resetForTesting()` clears the store.
- The `SharedPreferences` implementation itself is a thin `getString`/`putString` wrapper over that interface (same pattern as `ThemeRepository`) and is exercised on device, below — there is no Robolectric in this repo to unit-test it on the JVM.

### Verification
- **CI-only (this VM has no Android SDK / Java / Gradle):** `testDebugUnitTest` + `assembleDebug` on this PR. No local build/test success is claimed.
- **Glenn-side device check (Moto G):** (1) Catalog tab, run a search, note "Requests today N/20". (2) Force-stop the app (or `adb shell am force-stop com.indiosint.app`), relaunch, open Catalog — the counter must still read N, not 0. (3) Rotate with a search query + results on screen — results must come back automatically without tapping Search. (4) Kill the app from recents with a query entered, relaunch, open Catalog — the query must be there and the search must re-run by itself. A restored search consumes one quota dispatch, exactly like a manual search.

### Acceptance mapping
- KA-9 / SG-29: rotation/process death preserves day/month counts and backoff; query survives rotation. ✓ (device steps 2–4 above; unit tests cover the guard half.)
- KP-20 catalog half: rotate with catalog results → results intact without manual re-search/re-tap (via auto re-run). ✓ (device step 3.)
