## Wave 2 perf cluster — Dart P6 + P3 + P4 (telemetry first)

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff + gates before opening).

### What it does
- **P6 — frame telemetry:** new `lib/core/frame_telemetry.dart` (debug-only overlay + aggregation) + `docs/frame-telemetry-runbook.md` (force-added; `docs/` is gitignored) + `test/frame_telemetry_test.dart`.
- **P3 — saveLayer removal:** `themed_background.dart`, `avatar_visual_layer.dart`. Mood-Lottie 0.9 landed as `ValueDelegate.transformOpacity(['*'], …)` multiplying each layer's animated opacity by 0.9 — `ValueDelegate.opacity(['**'], value: 230)` throws at runtime in lottie 3.5.1 (`content.name!` null-check on unnamed shapes) and `['**', 'fill']` would silently no-op. Verified against all four mood compositions; P3 test green.
- **P4 — repaint isolation:** `constellation_canvas_3d.dart`, `constellation_screen.dart`, `pet_trials_screen.dart`, `wellness_wheel_widget.dart`, `companion_guide_overlay.dart`, `celestial_artwork.dart`, `trial_monster_painter.dart`.
- **Gate fix (forced by P4):** `tools/verify_invariants.py` — invariant 10's needle updated `value: _zoom,` → `value: zoom,` (P4 renamed the slider to read the `_zoomN` notifier's builder param; the old needle no longer existed and the gate failed closed). 6 lines, verified unique.

### Flags for the reviewer
- **`imageCache` cap is 50 MiB in this branch** (`lib/main.dart`). Wave 2 hygiene (#123, merged) set 32 MiB. **P6 owns the cap value** — this PR's 50 MiB supersedes the merged 32 MiB placeholder; expect a `main.dart` conflict at rebase/merge and keep 50.
- **Frame-timings host test is a documented non-assertion:** the host-test binding never reports engine frame timings, so `addTimingsCallback` never fires for pumped frames. Aggregation is covered by synthetic-`FrameTiming` unit tests; the live path is device-only (runbook).
- **Glenn-side `--profile` device run** per `docs/frame-telemetry-runbook.md` (DevTools UI vs Raster bars, Perfetto before/after for P3/P4) — the telemetry overlay is debug-only; the device run is the real measurement.
- **P17 golden lane** should visually confirm the two P3 screens (Ken Burns backdrop, mood Lottie at 0.9) — no goldens built here by design.
- Aurora-layer premise was wrong on `8288edf` (no `Opacity`/saveLayer; cost is per-paint allocation, handled under P4).
- Play Store upgrade PIN tests hit the 30 s default timeout under load (pre-existing, pass with `--timeout 180s`). Splash `pumpAndSettle` flake seen once, passes alone and on baseline — flake, not a regression.

### Gates (builder, in-worktree)
- `flutter analyze`: 0 issues
- `flutter test`: full suite green in chunks (all 115 test files ran to pass; ~1,300 tests)
- `verify_invariants.py`: 14/14 PASS; `verify_no_hardcoded_colors.py`: PASS

### Base
Branch off main `8288edf`. Rebase onto current main if GitHub reports a conflict (likely in `lib/main.dart` — keep this branch's 50 MiB cap).
