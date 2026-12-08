## Wave 2 test hygiene — Dart P16 + P17 + P18 PR B

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff before opening; CI is the backstop for the full gate evidence — see Notes).

### What it does
- **P16 — bounded pumps:** new `test/bounded_pump.dart` — shared helpers that pump fixed 100 ms frames until a caller-supplied condition holds, then fail loudly. `tester.pumpAndSettle()` never returns while a repeating animation is mounted (loader pulse/shimmer, blinking cursor, Lottie loop, 1 Hz ticker); the bare call only "works" when the async load happens to complete mid-settle — a race, not a settle. Follows the pattern already established in `avatar_dresser_text_scale_test.dart`, `journal_labels_wiring_test.dart`, and `accessibility_contracts_test.dart`.
- **P17 — goldens:** new `test/golden_screens_test.dart` + 8 golden PNGs (`avatar_dresser`, `avatar_visual_layer`, `constellation`, `dashboard`, `settings_palette_1.0x`/`2.0x`, `sky_crown`, `splash`).
- **P18 PR B — SOS-cluster widget tests:** new `test/sos_cluster_widget_test.dart` (8 `testWidgets`).

Also touched (bounded-pump adoption in existing widget tests): `gguf_download_cancel_test.dart`, `meeting_map_screen_walking_correction_test.dart`, `meeting_search_test.dart`, `rea_phase3_tactical_playbook_test.dart`, `rea_phase5_resilience_vignettes_test.dart`, `rea_phase6_lantern_walk_test.dart`, `resource_integration_test.dart`, `resource_web_screen_test.dart`, `splash_and_ui_polish_test.dart`, plus `lib/screens/settings_screen.dart` and `lib/widgets/raid_boss_card.dart`.

### Gates (builder, in-worktree — full report now received)
- `flutter analyze`: 0 issues (45.6 s)
- `flutter test` full suite in chunks: all green — every root test file (86) and every test subdirectory run at least once with all tests passing; ≈1,360 tests passed, 1 skipped
- `verify_invariants.py`: 14/14 PASS; `verify_no_hardcoded_colors.py`: PASS

### What the goldens exposed (P17)
Two minimal production fixes, both in this PR:
- `lib/widgets/raid_boss_card.dart`: contribution `Text` → `Expanded` + ellipsis — removes a 76 px overflow at 390 px.
- `lib/screens/settings_screen.dart:1435`: moderator-tile `TextButton('Refresh role')` → `IconButton` — fixes a 2.0× trailing-width assertion.
- **CI-job half NOT done** — the golden-verify CI job is a workflow change, for the coordinator's workflow-patch lane (token cannot touch `.github/workflows/*`). Device-font caveat stands: goldens pin layout under Ahem, not device typography.

### P16 / P18-B
- P16: 8 more loader-exposed sites converted in this continuation (3 `resource_web_screen_test`, 5 `resource_integration_test`); final count 30 real sites on `8288edf`, 22 left as no-loader-exposure.
- P18-B: 8/8 SOS screens have ≥1 widget test, all passing.

### Flakes (all load-induced, all re-run clean, zero assertion failures)
- `journal_crypto` "wrong key fails authentication" 30 s timeout + a compiler OOM load error → clean re-run 17/17.
- `play_store_upgrade_preservation` PIN 30 s timeouts at v15/v16 → clean re-run 66 passed + 1 skipped.
- Large `flutter test` invocations wedge under sibling load (tool loses compiler/tester children to OOM and waits forever); small chunks (≤6 files) are reliable. Full-suite evidence is chunked, not one invocation. A runtime restart mid-run wiped the ephemeral `libsqlite3.so` symlink (recreated; later runs used `LD_LIBRARY_PATH` explicitly).

### Base
Branch off main `8288edf`. Rebase onto current main if GitHub reports a conflict.

### CI diagnosis (coordinator, 7 Dec ~04:2x UTC) — baselines NOT stale; captures nondeterministic
CI run 47745321220 on head `7576d29`: 3 pixel-diff failures — Settings 2.0x 56.96%, AvatarDresser 62.54%, Splash mid-fade 94.58% (other 5 goldens pass in the same run). Local repro on the SAME head + same baselines, with the `libsqlite3.so` symlink restored: **8/8 PASS**. The baselines are not stale — they will NOT be regenerated. With the symlink missing, local failures were a *different* set (Dashboard 91.68% — the test image showed the skeleton/loading screen vs the loaded baseline — plus both Settings pump-timeouts), which is the known ephemeral-symlink issue, not a golden failure. CI's failures are genuine pixel diffs, so CI-vs-local sets differing proves the captures are timing/environment-dependent. **Fix in progress on this branch:** make the four timing-sensitive captures deterministic (Dashboard + Settings 2.0x wait for the loaded state via `pumpUntil`; Splash mid-fade pins the animation phase; AvatarDresser same treatment). Any residual real pixel diff will be reported with diff images, not blessed by regeneration. Do not merge until CI goes green on the fix head.

### CI run 2 (coordinator, 7 Dec ~05:3x UTC) — determinism fix did NOT move CI; 6 failures
CI run 47755887331 on fix head `ba64ef7`: "1452 tests passed, 6 failed, 2 skipped." Golden diffs are essentially IDENTICAL to run 1 (Settings 2.0x 56.94%, AvatarDresser 62.53%, Splash 94.58%) despite the fix passing 8/8 locally 3× + in isolation — local green does not transfer; the prior two-clock diagnosis is incomplete (its cold-cache dresser diff was 85.66% vs CI's 62.54%). New: AvatarVisualLayer standalone 0.05% (151px). NEW non-golden failures: rea5 `StoryVignetteScreen renders cleanly` at 1.0x + 2.0x ("Sanctuary Rest" not found) — cause: PR checks run the MERGE commit, which now includes #127's P20 secure-storage read, and rea5 has no secure-storage mock (same P20 regression as the P22 test; fix = the in-memory mock). Follow-up in progress on this branch: rebase onto current main first, fix rea5 with the mock, then solve the golden paradox with region analysis. Baselines still NOT regenerated. Do not merge until CI goes green on the new head.

### CI run 3 + the ±1 LSB residual (coordinator, 7 Dec ~06:0x UTC) — rea5 FIXED, goldens down to ±1 LSB; decision needed
Follow-up head `55b7307` (rebased onto main `fe86289`, pushed by the coordinator): **rea5 fixed** (secure-storage mock in setUp, 5/5 green × 2 runs). **Layer 1 real defect fixed:** the golden harness wrapped screens in a textScaler-only `MediaQueryData` (`Size.zero`), so the P21 bounded decode clamped the background JPG to 1×1 — and the precache warmed the bare `AssetImage` while the widget requests a `ResizeImage` (different cache key). Fixed: real surface size + DPR in `MediaQuery`, precache the exact `ResizeImage`. Diffs collapsed: Settings 2.0x 56.94%→**1.66%**, Dresser 62.53%→**2.94%**, Splash 94.58%→**15.01%**, AvatarVisual 0.05% unchanged. **Layer 2 residual: exclusively ±1 LSB differences in the photographic background layer** (Splash 49,389 px at delta 1, 0 above; visually identical; deterministic across 3 runs; capture-time/DPR/offset/PRs all ruled out). Most plausible cause: the engine build that generated the baselines differs by 1 LSB in JPEG decode. **Decision needed from Glenn:** (1) regenerate the 4 baselines from the current correct, visually-identical render (**coordinator recommends this** — keeps the goldens exact), (2) accept a ±1 LSB tolerance via custom comparator (weakens the goldens), or (3) hold the PR. Do not merge until CI is green + the call is made. CI run 47761146248 in progress on `55b7307`.

**CI run 3 confirms it bit-identically (run 47761146248, ~06:10 UTC):** "1454 tests passed, 4 failed, 2 skipped." rea5 BOTH green in CI. The 4 golden failures match the predicted numbers EXACTLY — Settings 2.0x 1.66%/5480px, Dresser 2.94%/9693px, AvatarVisual 0.05%/151px, Splash 15.01%/49404px. Nothing else in the suite fails. The decision above is now fully evidenced and awaits Glenn's call.
