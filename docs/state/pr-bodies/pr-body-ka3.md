## Summary

`CancellationException` rethrow sweep across the 36 sites of F2-1 (KA-3 / SG-14),
with the failing-first cancel-path test suite (QA-11). Every site wrapped a suspend
call in `runCatching` / a broad `catch` with no rethrow, so a cancelled coroutine
reported failure (or "success") instead of propagating cancellation: a cancelled Hub
sync returned `false`/`null`, a cancelled register load rendered empty with
`_hasLoaded = true`, a cancelled `evaluate()` returned `emptyList()`.

Fix idiom (audit-sanctioned, KA-3): `.onFailure { if (it is CancellationException) throw it }`
on every fixed `runCatching` site, and an explicit `catch (e: CancellationException) { throw e }`
before the broad catch at the one site that is already `try`/`catch`. One identical line
per site; no other exception handling and no business logic changed. Genuine IO failure
still fails closed exactly as before (companion tests pin this).

## Sites fixed per file (live-verified against main `f58d6a4`; audit line numbers shifted)

| File | Fixed | Audit | Notes |
|---|---|---|---|
| `HubSyncBridge.kt` | 7 | 7 | backupLedger, checkIn, publishLegacyBundle, reconstituteLedger, revokeLegacy, publishInheritanceFrame, pollDeclaration |
| `service/SovereignNodeService.kt` | 16 | 15 | 3 UDP broadcast floods, revocation-burst send, 2 Room `Flow.first()` loads, 3 Hub-ingest seams, return-leg injection `catch`, Hub-sync pipeline block + sync-want leg, legacy-bundle loop, revokeLegacy, publishInheritanceFrame — **plus 1 additional site found live**: the spider-frame UDP broadcast (~L7131), same pattern, not in the audit's 36 |
| `comms/RendezvousClient.kt` | 3 | 3 | resolve register/lookup, registerSelf |
| `comms/RealTimeTransportRouter.kt` | 1 | 1 | probe `async` in `evaluate()` |
| `transport/SovereignTransport.kt` | 1 | 1 | dispatch-loop broadcast |
| `service/LocalTermuxIngester.kt` | 5 | 5 | `start()` poll loop, onBlueprints, onParcelGeometry, ingest, ingestLandInterests |
| `LandSectorView.kt` | 6 | 1 | TilePack.prefetch — **plus 5 additional sites found live**: the `suspend` loadParcelGeometry / loadBlueprints / loadParcels / loadFlows / loadPeerLocations lambdas, which the audit's sweep missed (its method notes false negatives) |
| `data/NaraIndexInitializer.kt` | 1 | 1 | `NaraIndexImporter.import` |
| `ui/WealthViewModel.kt` | 1 | 1 | `landInterestSummary()` load |
| `ui/SovereignViewModel.kt` | 0 | 1 | already correct — see below |
| **Total** | **41** | **36** | 35 of the audit's 36 fixed + 6 additional same-pattern sites found live + 1 already correct |

## `SovereignViewModel.kt:44–47` handling

**Left untouched.** The audit's C10 site 1 (`loadAllLandInterests`) was already fixed by
merged PR #39: the current code catches `CancellationException` and rethrows it before
`catch (e: Throwable)`, with a KDoc comment citing C10. Per the build queue's
"do not re-touch in parallel" rule and the audit's own sequencing note, no second edit
was made to those lines. A regression-lock test is included instead
(`SovereignViewModelCancelTest` + the guard's exact-count assertion), and this site is
counted above as the 1 already-correct site. `VaultViewModel.kt` was not touched either
(F2-2: latent, no suspension point; PR #39's scope).

## Failing-first tests (QA-11)

Two commits: tests first (`35be6d8`), then the sweep (`d3fd8b4`). Each cancel test
launches the call against a seam that suspends forever (`awaitCancellation()` behind the
injected push/pull/signaling/probe/callback/repository/DAO seam), cancels the job, and
asserts `CancellationException` propagates — before the fix the same test fails because
the call returns the swallow value (`false` / `null` / unchanged height / `emptyList` /
`0` / `Unavailable`). Every cancel test has a genuine-IO-failure companion asserting the
old fail-closed value still holds.

- `HubSyncBridgeCancelTest` (new): all 7 sites + 5 IO companions.
- `RendezvousCancelTest` (new): resolve, registerSelf, router `evaluate()` + companions.
- `SovereignViewModelCancelTest` (new): cancelled `loadAllLandInterests` completes the
  load child as cancelled (passes on base — locks in PR #39) + IO companion.
- `LocalTermuxIngesterTest` (extended): `drainOnce` cancelled mid-ingest / parcel
  geometry / blueprints / land interests + ingest-failure companion.
- `NaraIndexInitializerTest` (extended): cancelled load stays `Loading`, never
  `Unavailable`; `RecordingDao` gains a suspend-forever `replaceIndex` seam.
- `CancellationRethrowGuardTest` (new, `SourceScan`-style): exact per-file rethrow
  counts for all 10 touched files, plus shape-specific assertions for the sync-want leg,
  the return-leg `catch`, the poll loop, and the `SovereignViewModel` lock-in.

Not JVM-testable, guard-covered only (documented in the guard + test KDocs):
`SovereignNodeService`'s 15 sites (Android Service, no JVM instantiation path — its
Hub-delegated calls are covered behaviorally via `HubSyncBridgeCancelTest`);
`WealthViewModel.refresh` (takes a concrete `SovereignNodeService` with a non-open
suspend `landInterestSummary()`; no Robolectric in this module);
`LandSectorView` (composable) and the `SovereignTransportManager` dispatch loop
(private `Dispatchers.IO` scope). Device cancel-path verification for those legs can use
explicit service start; no device work was done here.

## Deliberately NOT changed

- `runCatching` / broad catches with **no suspension point** inside the guard (plain file
  IO, decode, `link.start()/stop()`, custody/plain-fun callbacks, `HubSyncBridge.readLedgerTail`,
  `RendezvousClient.holePunch`, the `SovereignNodeService` ingest-credential/guide-pack
  seams, `LandSectorView` share/dispatch callbacks, `NaraIndexInitializer`'s asset-read
  `runCatching`): a `CancellationException` cannot be thrown there. The guard counts stay
  exact because of this adjudication.
- `SovereignNodeService.evaluateBootCustody`'s `catch (e: Exception)`: deliberate,
  documented CE→`Pending` classification (tested in `BootCustodyVerdictTest`), not a swallow.
- `VaultViewModel.kt` (F2-2 latent; PR #39's scope), any other exception handling, any
  business logic, `.github/workflows/*`.

## Verification

- No Android SDK / Java / Gradle on this VM — **no local build or test run was possible
  and none is claimed**. Verification is CI-only: `testDebugUnitTest` + `assembleDebug`
  on this PR.
- Static checks done here: per-file rethrow counts match the guard's expectations
  (7 / 14+2 shape assertions / 3 / 1 / 1 / 4+1 / 6 / 1 / 1); brace balance unchanged
  vs base; diff reviewed line by line; no credential-shaped literals added.
- Base: `origin/main` `f58d6a4` (post-#85). Does not touch open PRs #86/#87/#88 or
  their files.
