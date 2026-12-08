## PP-2 (HIGH) — backup export must not close the shared singleton

### The defect
`DatabaseBackupExporter.export()` called `SovereignDatabase.build(app)` and then closed the result unconditionally in `finally` (`DatabaseBackupExporter.kt:70,101` pre-fix). `build()` does not build a fresh instance — it returns the memoized process-wide Room singleton (`SovereignDatabase.kt:664`, double-checked locking). The exporter's own header ("builds its own short-lived instance… This instance never joins that set: it is opened, used once… and closed") was false under that factory. After any operator-initiated backup export, the next Hub ingest (`SovereignNodeService.ingestLandInterests`) or any DAO call on the service's held `by lazy` reference threw on a closed database. Secondary effect: `SovereignDatabase.close()` zeroes `passphraseBytes` (recoverable — a later rebuild re-derives them via `DatabaseKeyProvider`).

### The guard
Exact audit shape, mirroring `DatabaseInitViewModel.createdHere` (`DatabaseInitViewModel.kt:130-147,195`):
- Snapshot `SovereignDatabase.peekInstance()` **before** `build()`.
- `createdHere = preExisting !== db`.
- `finally` closes only `if (createdHere)` — i.e. never while a singleton is already open, and still closes an instance this call genuinely created (e.g. export before anything else built the singleton, or after the ViewModel's cancel path closed it).

Also corrected, as part of the same defect: the exporter's header (no longer claims a private short-lived instance) and the `SovereignDatabase.close()` KDoc, which listed only the ViewModel's close sites and omitted the exporter's.

### What was deliberately NOT changed
- Export format, destination, and scheduling: still `VACUUM INTO` → `quick_check` on the copy → SAF `CreateDocument` copy; same temp file, same `busy_timeout = 5000`, same result type.
- Restore path: untouched. BK-9 sequences after this PR and must use a genuinely separate open, not the exporter's old `build()`+`close()` shape.
- No workflow files touched; no other files touched (PRs #82 CV-11 and #83 OE-1 are untouched and unbased-on).

### New JVM test
`android/app/src/test/java/com/sovereign/mantle/data/DatabaseBackupExporterTest.kt` (3 cases, `SourceScan` pattern — the same pattern `SovereignDatabaseConnectionTest` uses for the singleton discipline): peek-before-build order + `createdHere` from referential inequality; the `finally` close reachable only behind the guard with exactly one `database?.close()` in `export()`; the header no longer carries the false short-lived-instance claim. The test assertions were simulated against the edited source on the build VM (no Android SDK/Java/Gradle here); CI is the real run.

Why a source scan, not a behavioural test: `export()` cannot run on the JVM at all — it needs a real SQLCipher-backed Room instance, a `Context`, and a SAF destination. There is no JVM seam on which to assert "still open after `export()`", and no untestable assertion was invented. The behavioural leg is device-only (below).

### Glenn-side device verification (required before merge call)
On the Moto G, debug build of this branch:
1. Open the app, confirm the land registry / Hub ingest works (baseline).
2. `SecuritySettingsActivity` → DATABASE BACKUP → EXPORT DATABASE BACKUP; confirm the success line shows bytes and the `.db` exists at the chosen destination.
3. Immediately run a second export, then trigger a Hub ingest / open the land registry: **the app database must still answer — no "database is closed" crash on the next query.** Before this fix, step 3 threw on the closed singleton; that is the PP-2 check (audit Track 2 §8 step 4).
4. Confirm the exported file still opens / passes its own integrity check (unchanged behaviour).

### Verification
- CI-only on this VM: no local compile or test run was possible (no Android SDK / Java / Gradle on this VM) — **no local build/test success is claimed**. CI must run `testDebugUnitTest` + `assembleDebug` on this PR head.
- Diff read back after push; no empty blobs (see below).
- No credential-shaped literals in the diff (leak-scan grep clean).
