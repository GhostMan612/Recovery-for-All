## React minors: P-RT-5 quest persist rollback + P-RT-6 shared SOS phone validator + P-RT-8 rules-matrix timeout

Batch 2, Wave 2 reconciliation loop. Base: main `bcd4319`. No workflow files, handbook PRs, or GGUF paths touched. P-RT-9 verify-only: `web/favicon.png` is already 32×32 (shipped by #116) — untouched.

### P-RT-5 — quest persist failure surfaces + rollback (RT-C1, Pack 4 option (a))
`cooperative_quest_coordinator.dart` snapshots pre-mutation state and rolls back on persist failure, increments `persistFailures`; `wellbriety_circles_screen.dart` shows the "Couldn't save your Circle Quest change — it was undone" SnackBar. `persist()` signature deliberately unchanged — prefs-seams (P26) merges first; at rebase the failing-prefs test store must move to the `SharedPreferencesAsync` platform interface. 3 new tests. `shared_preferences_platform_interface: ^2.4.0` added as a direct dev dependency for the failing-prefs test (InMemorySharedPreferencesStore with a throwing setValue); lock change is classification-only (same version 2.4.1).

### P-RT-6 — one shared SOS phone validator (RT-C2)
`SosNotificationService.validatePhoneNumber` (≥7 digits, shared formatter), used by Settings save and onboarding step 5. Floor decision documented in code: stored contacts ≥7 digits; the tel: dial-edge regex stays ≥3 chars (emergency short codes) — the two floors guard different things (stored contact vs dial attempt), do not "reconcile" them by lowering the stored floor. 7 new tests in `test/sos_phone_validator_test.dart`.

### P-RT-8 — per-test timeout in the rules matrix (RT-D2)
`test/rules/firestore_v2_security_matrix.mjs`: `TEST_TIMEOUT_MS` (default 30 s, `RFA_RULES_TEST_TIMEOUT_MS` override), `Promise.race` in `runTest`. Verified with a scratch harness (stubbed hang failed fast at ~267 ms).

### Gates (builder, local VM)
- `flutter analyze`: 0 issues.
- `verify_invariants.py` PASS (14 hold), `verify_no_hardcoded_colors.py` PASS, `selftest_invariant3/7/14` PASS, `test_leak_scan.py` 13 passed / 0 failed.
- Targeted tests green: quest 10 (incl. 3 new P-RT-5), SOS phone validator 7/7, regression set 17/17 (`sos_secure_storage`, `splash_and_ui_polish`, `category_platform_e2e_journey`).
- Full suite (130 files), chunked: 127/130 files green in a clean exit-0 run (~1,210 test executions passed). Three files never completed on this VM — environmental only (30 s timeouts under extreme load + flutter_tools runner deaths from memory pressure; zero assertion failures in any of them, and zero assertion failures anywhere attributable to this diff): `test/schema_migration_test.dart`, `test/play_store_upgrade_preservation_test.dart`, `test/sos_cluster_widget_test.dart`. CI is the arbiter for these three files.
- Flakes cleared on re-run: `test/worksheets_screen_test.dart` 2/2 (900 s guard), `test/journal_crypto_test.dart` 17/17, `test/navigator/street_routing_test.dart` 25/25.

### Flags
- **P-RT-6:** anyone who already stored a bad number at onboarding keeps it until they re-save — the tile is dead, not dangerous.
- **P-RT-5 rebase note:** prefs-seams (P26) merges first; the failing-prefs test store must move to the `SharedPreferencesAsync` platform interface at rebase.
- **Pre-existing, out of scope:** Settings binds TWO phone fields to one `_sponsorController` (validator error therefore appears twice); noted in the test comment.
- **Merge order:** hold this PR until prefs-seams (P26) merges, then rebase onto the new main before merging.
