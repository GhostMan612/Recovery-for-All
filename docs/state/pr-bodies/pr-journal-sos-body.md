## Wave 2 journal + SOS — Dart P13 + P20 + P29a

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff + gates before opening).

### What it does
- **P13 — journal decrypt cache:** decrypt futures cached per entry in `journal_screen.dart` (`_decryptedByEntryId`, cleared on re-lock/PIN reset); `@visibleForTesting decryptCallCount` seam in `journal_crypto_service.dart`. Cache key is id+ciphertext, not id alone — avoids a remove-timing race on edit; edited entries re-decrypt exactly once.
- **P20 — SOS trio to secure storage:** `sos_sponsor_phone`, `sos_custom_help_phone`, `sos_safety_plan` moved to `flutter_secure_storage` with prefs→secure migration + prefs deletion; `saveSettings`/`getStoredSettings`; `setProfileSosPhones` in Drift; settings/onboarding/SOS hub/worksheet call sites updated; three keys removed from invariant 3's `REQUIRED_KEYS`; zero production readers of the old prefs constants remain (grep-verified).
- **P29a — `screenFor` default:** unknown tool now logs and shows `_UnknownToolScreen` ("Tool unavailable") instead of silently returning the Journal.

### Headline finding: P20 introduced a real regression — found, diagnosed, fixed
The full suite caught it: both `rea_phase5_resilience_vignettes_test.dart` "renders cleanly" tests timed out in `pumpAndSettle` (3/3 runs on the branch, 0/2 on baseline `8288edf`). Bisection with probe tests proved the mechanism:
1. `StoryVignetteScreen._loadContext` → `ResilienceModifierService.buildContext` → `EncryptedWorksheetService.loadRelapsePlan` → changed code now calls `SosNotificationService.getStoredSettings()` → `FlutterSecureStorage.read()`.
2. That test installs no secure-storage platform mock. Under **real async** the unmocked channel throws `MissingPluginException` immediately (caught, harmless). Under **`testWidgets` FakeAsync it never settles at all** — no completion, no error — so the loader's shimmer animation spins forever and `pumpAndSettle` hits the 30s test timeout.
3. **Fix (in `sos_notification_service.dart`):** every secure-storage call is now bounded by a 5s `_secureTimeout` — reads degrade to the prefs fallback, migration writes treat a timeout as a failed write (legacy prefs entry kept, never deleted before the write lands), and `saveSettings` routes through a best-effort `_writeSecure` so one dead key can't block the other writes or the caller's Drift write. This also protects production against a dead keychain freezing the SOS/settings screens.
4. **Regression test added** to `sos_secure_storage_test.dart`: drops the mock platform, pumps fake time, asserts `getStoredSettings` completes. Post-fix, rea5 passes **2/2 on the branch** (6s) and touched tests are 21/21.

### Deviations from the plans
1. **P20 reconciliation is disagreement-aware, not literal "prefer Drift".** Settings previously wrote prefs-only, so Drift can hold a stale onboarding number while secure/prefs holds the latest edit or an explicit clear. Effective value = secure value when ever written, else profile copy; differences are backfilled into the profile via `setProfileSosPhones`, so Drift becomes canonical going forward.
2. **REQUIRED_KEYS was 83, not 79** (brief's "true count" was stale); after removing the 3 SOS keys it is **80**, and AGENTS.md prose now says "eighty". `selftest_invariant3.py` does not pin the count.
3. **P29a test uses `ensureVisible`, not `scrollUntilVisible`** (the shell's IndexedStack holds several Scrollables; the finder is scoped to the first `ToolGrid`).
4. **New: 5s bound on all secure-storage calls** (above) + regression test. `main.dart` boot restore already wraps `getStoredSettings()` in its own 4s timeout — the source-level bound now covers every other caller too.

### Gates (builder, in-worktree)
- `flutter analyze`: 0 issues
- Touched areas: **21/21 passed** (journal cache 2, SOS 6 incl. new regression test, dashboard nav 13 incl. new P29a test)
- Full suite in chunks + per-file remainder (all 115 on-disk test files covered exactly once): **1345 passed, 1 skipped, 5 failed** — of which 2 were the rea5 regression above (fixed) and 3 are pre-existing PIN flakes
- `verify_invariants.py`: 14/14 PASS; `verify_no_hardcoded_colors.py`: PASS; `selftest_invariant3/7/14`: PASS; `test_leak_scan.py`: exit 0; `generate_code_package.py`: exit 0

### Baseline verdicts (proven, not assumed)
- **3 PIN timeouts** (`play_store_upgrade_preservation_test.dart`, v13/v14/v16 on branch): **pre-existing flake** — v16 fails identically on pristine `8288edf` (same 30s `TimeoutException`, 4 pass / 1 fail), versions vary run to run.
- **2 rea5 failures: NOT pre-existing** — they were this lane's regression, fixed as above.

### Notes
- **Glenn-side device check (owed):** SOS hub still shows contacts after migration.
- P29b (SHA-pinning) was not touched — still decision-gated.

### Base
Branch off main `8288edf`. Rebase onto current main if GitHub reports a conflict (likely in `journal_screen.dart` vs merged #123 and in `tools/verify_invariants.py` vs the perf-core lane's needle fix — both changes must survive).
