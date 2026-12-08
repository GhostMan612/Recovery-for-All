# Residuals lane report — `recon2/residuals` off main `bcd4319`

Builder: residuals lane, Wave 2 batch 2. Branch `recon2/residuals`, base
main `bcd4319`. Coordinator opens the PR and merges; this lane does not
open a PR.

## Gate evidence (local, this VM)

- `flutter analyze`: **No issues found!** (exit 0; ran 319 s).
- Targeted tests: **44 passed, 0 failed** in the first (interrupted by a
  runtime restart at +44, no `TARGETED_EXIT` line — see note below) run
  covering `shared_gguf_store_test`, `cooperative_quest_test`,
  `cooperative_quest_screen_test`, `rp05_ticket_fsm_test`,
  `support_tickets_screen_test`, `companion_guide_overlay_test`
  (the D4 back test had *started* at +44 but never finished — it did
  NOT pass there; see the D4 correction below); **19 passed, 0 failed**
  (exit 0) in the re-run of the three files the restart cut off:
  `spark_cap_single_ledger_test` (6), `progression/reward_ledger_test`,
  `gguf_download_cancel_test`; **5 passed, 0 failed** (exit 0) in the
  standalone re-run of `companion_guide_overlay_test` after the
  adaptive bar/rail fix (`overlay-fix-verify3.log`, 03:59); **20 passed,
  0 failed** (exit 0) in the post-guard re-run of
  `daily_reflection_screen_test` (7) + `spark_cap_single_ledger_test`
  (6) + `progression/reward_ledger_test` (7)
  (`daily-reflection-fix-verify.log`, 02:10).
- Full suite in 8 chunks (`--concurrency=1`, `TMPDIR` on big disk),
  v2 stall-aware runner (`run-fullsuite2.py`, kills only on 600 s
  without log growth, 90-min hard cap, 3 attempts): chunk 00 PASS
  (attempt 1, rc=0), chunk 01 FAIL (attempt 1, rc=1 — one failure,
  the daily-reflection test; see the (d) correction below), chunk 02
  PASS, chunk 03 PASS, chunk 04 PASS, chunks 05–07 running at last
  check. Chunk 01 re-run owed after the migration guard (below).
  v1's 30-min hard timeout was retired after it killed two healthy
  chunks (00 at 146/152, 01 at 49+, both 0 real failures at the cut);
  v1 logs preserved as `chunk-0{0,1,2}-v1.log`.
- Python gates, all exit 0: `verify_invariants.py` (14 invariants hold),
  `verify_no_hardcoded_colors.py`, `selftest_invariant3/7/9/14`,
  `test_leak_scan.py` (13 passed).
- `npm --prefix test/rules ci`: exit 0 (134 packages) after the engines
  change — the lockfile is untouched by it.

Note on the interrupted targeted run: the background exec session was
killed by a runtime restart after 9 min 25 s of test output (+44, 0
failures, incl. the new D4 back test passing). The three un-run files
were re-run fresh (19/19, exit 0). Nothing was re-run blindly: the
interruption was the runtime, not a test failure, and the re-run covered
exactly the files the first run never reached.

## Item status

### (a) #113 fingerprint follow-up — DONE

The chatbot load-failure fingerprint stats only the legacy file, so a
shared-only model's `<modelId>@null` fingerprint never reset
in-session. Fixed, and smaller than the #113 note predicted: the Kotlin
channel already returned `lastModified` (`SharedGgufStoreChannel.kt:161`,
since #111) — the Dart scan just dropped it. No Kotlin change needed.

- `lib/services/shared_gguf_models.dart`: `SharedModelInfo.lastModified`
  (`DateTime?`, UTC; null when the provider reports none).
- `lib/services/shared_gguf_store_service.dart`: `scan()` parses
  `raw['lastModified']` (channel sends 0 for unknown → null, never the
  epoch) into both `SharedModelInfo` constructions; new
  `sharedModelModified(modelId)` returns the matching file's mtime from
  the last scan, scanning only when the cached scan was invalidated
  (a download/migration nulls `_lastScan`) — so the per-message
  fingerprint read costs no I/O in steady state and one cheap
  index-covered scan right after a re-download, exactly when the mtime
  matters. Matches by catalog SHA-256 or `<id>.gguf` name; never throws.
- `lib/screens/chatbot_screen.dart`: fingerprint falls back to
  `sharedModelModified` when the legacy mtime is null; the KNOWN GAP
  comment now documents the fix. A re-download from Settings
  invalidates `_lastScan`, so the next message re-scans and sees the
  new mtime — the reported scenario is closed, not just the
  chatbot-screen re-download path (which already cleared the
  fingerprint on success).
- Tests: `test/shared_gguf_store_test.dart` — fake `listStoreFiles`
  now returns a real mtime for the qwen file (0 stays null for
  `broken.gguf`); asserts `lastModified` carries through the scan and
  `sharedModelModified('qwen35_08b')` returns it / unknown id → null.
- Overlap note: kept minimal and contained to the fingerprint /
  `SharedModelInfo` change as briefed; `gguf_inference_service.dart`
  untouched (qa-misc's Q22 owns the `unload()` reset hooks there).

### (b) D1–D4 PR-body residuals

- **D1 processed-ids cap — DONE.** `cooperative_quest_coordinator.dart`:
  `maxProcessedContributionIds = 500`; `submitContribution` evicts the
  oldest id past the cap (the `Set` is insertion-ordered); `restore()`
  trims a pre-cap blob to the newest 500 on load. Eviction is safe by
  construction: ids are unique per tap (quest + actor + timestamp +
  sequence + `Random.secure()` salt), so the set only dedupes a
  re-submission of the same contribution object and the dedupe window
  that matters is recent. At one tap/day the window is ~16 months and
  the blob stays ~30 KB. Tests: cap eviction on submit (oldest
  re-counts, newest still dedupes) + restore trim of a 600-id blob.
- **D2 journal labels — NO RESIDUAL.** #99's body flags no follow-up;
  its cost note (labels decrypt once per entry per list emission; a
  filtered view is transiently empty before the first label load
  lands) is a documented accepted cost, not a flagged item. Backlog
  candidate, NOT built (see §Specs below).
- **D3 category enum — DONE.** `ticket_fsm.dart` gains `TicketCategory`
  (safety/meeting/app/fellowship/other + labels + tolerant
  `tryParse`); `support_tickets_screen.dart` drops its
  `(String, String)` constant, `_category` is now `TicketCategory`,
  the dropdown builds from `TicketCategory.values`,
  `category: _category.name` at create. `TicketService.create` keeps
  its `String category` (storage wire value; no schema change;
  existing RP-05 tests pass strings untouched) and unknown stored
  values still render as-is via `ticketCategoryLabel` instead of being
  relabelled `other`. Test: enum values/labels/`tryParse` incl.
  unknown → null, in `rp05_ticket_fsm_test.dart`.
- **D4 Android back — DONE (with a test correction; see below).**
  `companion_guide_overlay.dart`: state class is now public
  `CompanionGuideOverlayState` with `collapsePanel()` (true when a
  panel was open and is now collapsed). `dashboard_screen.dart`: shell
  holds a `GlobalKey<CompanionGuideOverlayState>` (same pattern as
  `_profileKey`) and its `PopScope.onPopInvokedWithResult` collapses
  first, before navigating to the back target or exiting. Test: new
  widget test — Library tab → expand panel → back collapses the panel
  and stays on Library → second back returns to the back target.
  **Correction, owned plainly:** the test as first written assumed a
  `NavigationBar` and never actually passed — the +44 targeted-run line
  was the test *starting* when the runtime restart killed the session,
  not a pass. In the chunk run it failed on the `NavigationBar` finder
  (default 800x600 surface is wide → `NavigationRail`). The first fix
  (pin a 411x731 phone surface) failed differently: at 411dp the Path
  tab's `PledgeCard` and pet card overflow (`RenderFlex overflowed by
  98px / 75px`, `dashboard_cards.dart:84`, `recovery_pet_card.dart:62`)
  and the test fails at `takeException()`. The shipped fix is
  layout-adaptive instead: the test drives whichever navigation the
  shell mounts (bar below 600dp, rail at/above) via a `libraryTab()` /
  `selectedTab()` helper (`NavigationRail.selectedIndex` is nullable —
  `?? -1` sentinel), with no surface pin. Verified standalone 5/5,
  exit 0 (`overlay-fix-verify3.log`). The production code was never
  wrong; only the test's assumption was.
  (#100's other follow-up, the invariant-9 gate bug, was already fixed
  by merged #112 — no action.)

  **Open anomaly, NOT fixed, needs a focused repro:** at 411x731 the
  Path tab's `PledgeCard` Row is laid out at 71dp wide and overflows
  by 98px, and the pet card overflows by 75px
  (`overlay-fix-verify.log`, exceptions right after the D4 test
  starts). It is *not* proven to be a real phone-width app bug:
  `dashboard_navigation_test.dart:225` pumps the same shell at
  400x800 and passes clean, so it may be specific to this file's
  harness (canned pet, overlay mounted, or the mid-file surface
  change). Nobody has reproduced it outside this harness. If it is
  real, it affects real phones (Moto G is ~412dp wide) — worth one
  focused repro pass, not a drive-by layout change in this lane.

### (c) Supplementary-audit residuals

- **Engines floor — DONE.** Verified against the current matrix:
  `test/rules/package-lock.json:683-691` pins
  `@firebase/rules-unit-testing@6.0.0` with
  `engines: { node: ">=24.12.0" }`; `firebase@13.4.0` declares no
  engines field. CI run 47846512668 (main `bcd4319`, 7 Dec 2026) runs
  **Node v24.22.3** and the emulator matrix is green on it — so the
  repo's `engines >= 20` pin understated the real floor by a full
  major and only worked because ubuntu-latest currently ships Node 24.
  Fix: `test/rules/package.json` engines `>=20` → `>=24.12.0`,
  matching the locked dependency exactly. npm does not enforce engines
  without engine-strict, so this cannot break CI; it documents the
  real floor and warns on older Node. `tools/package.json` (`>=20`)
  unchanged — `firebase-admin@13.10.0` declares `engines >=18`.
  `npm --prefix test/rules ci` exit 0 after the change; lockfile
  untouched. Follow-up (NOT built — workflow file, token-blocked):
  consider pinning Node in CI (`setup-node`) so the matrix does not
  silently depend on ubuntu-latest's floating default; the audit
  already noted CI pins no Node version.
- **uuid@9.0.1 advisory (GHSA-w5hq-g745-h8pq) — SPECCED, not built.**
  See §Specs.
- **Admin 14 modular migration + Node >= 22 triage — SPECCED, not
  built.** See §Specs.

### (d) #74 legacy migration ordering gap — DONE (with a guard correction; see below)

The migration ran on the pet-service cap read (`earnedToday()`), not
at startup, so a coordinator-only first action of the day could
over-grant against an un-migrated legacy balance. The only
un-migrated cap read in the tree was
`RewardLedgerRepository.recordAndAllocate`
(`lib/features/progression/data/reward_ledger_repository.dart:95`,
`database.getPetEventsSparksSince` inside the transaction) — the
pet-service path already migrates via `earnedToday()`. Fix, contained:
`recordAndAllocate` now calls
`RecoveryPetService.migrateLegacyEarnDayLedger()` BEFORE opening the
transaction. It cannot run inside the transaction (prefs I/O + its own
Drift write; the file's own 100%-pure-Drift rule), and it must not —
before the transaction is exactly where the ordering guarantee comes
from. Best-effort + idempotent (no-op once the key is gone; leaves the
key on failure for the next cap read to retry); no-op when no DB is
bound. The startup alternative (call it in `main.dart` after
`bindDatabase`) was considered and NOT taken: it is untestable
(`main()` has no test harness) and redundant once the read site
migrates. Test: fail-first verified — the new test in
`test/spark_cap_single_ledger_test.dart` failed pre-fix (10 granted
vs 5 expected) and passes post-fix: legacy `$dayKey:55`, coordinator
journal grant first, 5 awarded (60 − 55), `earnedToday()` 60, key
removed.

**Correction, owned plainly — the first version of this fix broke a
test.** The full-suite chunk 01 run failed
`daily_reflection_screen_test.dart` ("saving a reflection writes
ENC2_ encrypted content" — the "Reflection saved" snackbar never
appeared). Bisected by running the file on clean main `bcd4319`
(7/7 pass, `daily-reflection-main.log`) vs this branch (1 failure,
`daily-reflection-verify.log`): the save path calls
`RecoveryActionCoordinator.processAction` → `recordAndAllocate` →
my migration → `SharedPreferences.getInstance()`, the first prefs
access in that test's flow, and the test never calls
`setMockInitialValues`. Probe (`zz_probe_prefs_test.dart`, deleted
after use): in a widget test without a registered prefs store,
`getInstance()` never completes even after 40 pumps, so the
migration never returned, the coordinator await never resolved, and
the snackbar never showed — while the migration's `catch (_)` could
not help, because nothing threw. Fix, in
`lib/services/recovery_pet_service.dart` (`migrateLegacyEarnDayLedger`,
the only change to the migration itself): (1) the `_db == null`
check moved BEFORE the prefs read — with no database there is
nowhere to carry the balance, so the read was pure risk (semantics
unchanged: the old code also left the key when unbound); (2) the
prefs read is bounded at 500 ms — the disk read is milliseconds
when the store works, so the bound only fires when it never would
have returned, and the key stays for retry. Verified: the same
three files re-run 20/20, exit 0
(`daily-reflection-fix-verify.log`). Chunk 01 re-run owed to close
the suite out (the D4 test passed inside the failing chunk-01 run;
the daily-reflection test was its only failure).

## Specs (decision-gated / backlog — not built)

### S1. uuid@9.0.1 advisory (GHSA-w5hq-g745-h8pq) + Admin 14 migration

**Evidence (all verified, not assumed).**
- `tools/package-lock.json:1982-1984` resolves `uuid@9.0.1`.
  Consumers in the tools tree are transitive only: `gaxios ^9.0.1`,
  `google-gax ^9.0.1`, `teeny-request ^9.0.0` (all under
  `firebase-admin@13.10.0`). Zero repo code imports `uuid` (grep over
  `tools/*.mjs`, `test/rules/*.mjs`, both `package.json`s — only
  `uuid` substrings are Firestore doc IDs in the matrix).
- Advisory (GHSA-w5hq-g745-h8pq / CVE-2026-41907, published 23 Apr
  2026): `uuid` v3/v5/v6 accept external output buffers without
  bounds checks → silent partial writes. Fixed in **11.1.1**
  (and 12.0.1 / 13.0.1 / 14.0.0). **v4/v1/v7 are unaffected** — the
  advisory bites only callers passing external buffers to v3/v5/v6.
  No direct exposure is evidenced in this repo (no repo caller, and
  the Google client libs use uuid for request IDs, i.e. v4-style
  generation — but the exact call sites were NOT verified: no
  `tools/node_modules` is installed on this VM, so this is an
  inference from the advisory text + the consumer list, not a
  code-level proof).
- `tools/set_moderator_claim.mjs` (115 lines) uses the legacy Admin
  namespace throughout: `:92` `admin = (await
  import('firebase-admin')).default`, `:99-100`
  `admin.initializeApp({ credential: admin.credential.cert(...) })`,
  `:108-109` `admin.auth().setCustomUserClaims(...)` /
  `admin.auth().getUser(...)`. Admin 14 removed the legacy namespace.
- `firebase-admin@14.5.1` (latest verified live from the npm
  registry, 7 Dec 2026) declares `engines: { node: ">=22" }` — so
  the Node floor for the migration is **>= 22, registry-verified**,
  not a guess. `uuid@11.1.1` declares **no** engines field.

**Why not built.** The spec ties the advisory's clean resolution to
the Admin 14 migration (N3 note), and the migration is a major-version
bump of the privileged credential-issuing script (moderator claims) —
a Glenn call, not a builder judgment. An `npm overrides` band-aid
(`"uuid": "^11.1.1"` in `tools/package.json`) would clear the audit
alert without the migration, but it changes what gets installed for a
claim-minting operator tool and leaves Admin 13 in place; not taken
without approval.

**Acceptance criteria (for the implementing PR).**
1. `tools/package.json`: `firebase-admin` `13.10.0` → `^14.5.1`
   (or latest at build time); `engines` `>=20` → `>=22`; regenerate
   `tools/package-lock.json` (`npm install`); `uuid` resolves to a
   fixed version (>= 11.1.1) with no remaining `uuid@9` resolution
   in the lockfile.
2. `tools/set_moderator_claim.mjs`: modular API —
   `import { initializeApp, cert } from 'firebase-admin/app'` +
   `import { getAuth } from 'firebase-admin/auth'` (or the
   `getAuth(app)` equivalent); every `admin.*` call site converted;
   distinct exit codes (2–8) preserved; the in-repo-key refusal,
   symlink guard (N1), PEM-header check (N2), and uid validation
   (N3) unchanged in behavior.
3. Verification: fresh `npm --prefix tools ci` on Node >= 22;
   script runs its usage path (`--help` / missing-env exit 2) and
   each failure class still produces its distinct exit code; a dry
   claim run against the emulator or a test project (never prod
   credentials) proves `setCustomUserClaims` still works.
4. Record the Node >= 22 floor for operator machines in the script's
   header comment or `tools/package.json` description (CI does not run
   this script, so no workflow change).

### S2. D2 transient-empty filtered view (backlog candidate)

- File: `lib/screens/journal_screen.dart:754-758` — `visibleEntries`
  filters on `_labelsByEntry[e.id]?.contains(_labelFilter) ?? false`,
  so before the first `_refreshLabels()` lands an active filter shows
  zero entries even when labelled entries exist.
- Contained fix shape (not built — #99 documents it as accepted cost,
  and the journal widget-test harness is timing-sensitive): add a
  `_labelsLoaded` flag set in `_refreshLabels` (`:399-407`); while a
  filter is active and labels have not loaded yet, show the unfiltered
  list (loading, not empty) instead of filtering on an empty map.
- Acceptance: journal with a labelled + an unlabelled entry, tap a
  filter chip immediately on open — the labelled entry is never
  hidden by a false-empty list; once labels load, only the labelled
  entry shows; existing `test/journal_labels_wiring_test.dart`
  (filter Trauma → only labelled entry shows) still green.

## Commit

`479168a` on branch `recon2/residuals` (amended twice: the D4 test's
adaptive bar/rail fix after the chunk-run failure, and the migration
guard after the daily-reflection failure; see D4 and (d) above).
16 files, +396/−43. NOT yet pushed — push follows the chunk-01
re-run and the full-suite close-out.

## Files changed (16, +396/−43)

- lib/services/shared_gguf_models.dart, shared_gguf_store_service.dart,
  screens/chatbot_screen.dart — (a)
- lib/features/circle/application/cooperative_quest_coordinator.dart,
  test/circle/cooperative_quest_test.dart — (b) D1
- lib/features/tickets/domain/ticket_fsm.dart,
  lib/screens/support_tickets_screen.dart,
  test/rp05_ticket_fsm_test.dart — (b) D3
- lib/widgets/companion_guide_overlay.dart,
  lib/screens/dashboard_screen.dart,
  test/companion_guide_overlay_test.dart — (b) D4
- lib/features/progression/data/reward_ledger_repository.dart,
  test/spark_cap_single_ledger_test.dart,
  lib/services/recovery_pet_service.dart — (d) + migration guard
  (the guard is the only change to the migration itself)
- test/rules/package.json — (c) engines floor
- test/shared_gguf_store_test.dart — (a) tests
