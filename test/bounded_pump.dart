// test/bounded_pump.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Bounded-pump helpers shared by widget tests (P16, X-M16).
//
// `tester.pumpAndSettle()` never returns while a repeating animation is
// mounted: the `AppLoadingState` pulse/shimmer (`AppScreenLoader`), a
// focused text field's blinking cursor, a Lottie loop, or a 1 Hz ticker
// all reschedule frames forever. On a loader-bearing screen the bare call
// only "works" because the async load happens to complete and unmount the
// loader mid-settle — a race, not a settle. These helpers bound the wait
// instead: pump fixed 100 ms frames until a caller-supplied condition
// holds, then fail loudly if it never does.
//
// Follows the pattern already established locally in
// `avatar_dresser_text_scale_test.dart` (bounded pumps, never bare
// `pumpAndSettle` on a continuously-animating screen),
// `journal_labels_wiring_test.dart` (`pumpUntil`), and
// `accessibility_contracts_test.dart` (`_pumpUntil`).
//
// GOLDEN DETERMINISM (PR #130, Wave 2 test-hygiene lane) — two separate
// clocks, two separate fixes. Do not conflate them:
//
// 1. Fake clock (animation phase). A golden is phase-sensitive to a
//    single 100 ms step: the splash's Ken Burns pan of a photographic
//    background changes nearly every pixel for one missed pump (99.98%
//    diff). So a golden capture must happen at one EXACT fake time —
//    [pumpToElapsed] — never "after about N pumps". Waits for loaded
//    state must therefore not consume fake time: [pumpUntilZero] and
//    [pumpZeroFrames] pump zero-duration frames, so the wait is free and
//    the pin is exact.
//
// 2. Real clock (engine asset loads). Image bytes are decoded on the
//    engine thread and only delivered on a real event-loop turn, which
//    `tester.pump` (FakeAsync) never takes — so whether an `Image.asset`
//    has decoded by capture time depends on machine speed and load, not
//    on the pump count. [precacheGoldenAsset] forces one asset to decode
//    inside `tester.runAsync` (completion-gated, not time-gated) BEFORE
//    the screen that renders it is pumped, so the capture has the asset
//    by construction. Assets that must stay UNLOADED in a baseline (the
//    splash's app icon, the dashboard's dawn background) are never
//    warmed, and are warmed by nothing else either: their load chains
//    only start when their screen pumps, and no real turn happens between
//    that pump and the capture.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps until [condition] holds, bounded to [maxPumps] frames of [step].
///
/// Fails the test (instead of hanging or silently passing) when the
/// condition never holds within the bound.
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxPumps = 60,
  Duration step = const Duration(milliseconds: 100),
}) async {
  for (var i = 0; i < maxPumps; i++) {
    await tester.pump(step);
    if (condition()) return;
  }
  expect(
    condition(),
    isTrue,
    reason:
        'bounded pump timed out: condition never held after $maxPumps pumps '
        'of $step',
  );
}

/// Pumps a fixed number of frames — the bounded replacement for a bare
/// `pumpAndSettle()` on a tree that is already loaded, where only a
/// finishing animation (sheet dismiss, switch toggle, route push) needs
/// frames. Five 100 ms pumps cover a ~300 ms sheet animation with margin.
Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 5,
  Duration step = const Duration(milliseconds: 100),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

/// Pumps until [condition] holds WITHOUT advancing the fake clock.
///
/// Same bound/fail-loud contract as [pumpUntil], but every frame is a
/// zero-duration pump. Microtask-driven state (Drift reads, mock
/// SharedPreferences, provider rebuilds) still settles — each pump
/// flushes microtasks and runs a frame when one is scheduled — while
/// ticker-driven animations (Ken Burns pan, spinners, fades) do not move
/// at all, because the fake clock never advances.
///
/// Use this for the "wait for the LOADED state" step in a golden test,
/// then pin the capture to an exact fake time with [pumpToElapsed]. The
/// 100 ms-step [pumpUntil] cannot do that job: the number of steps it
/// takes varies with machine speed, so the fake time at capture varies
/// with it — and these goldens are phase-sensitive to a single 100 ms
/// step (splash: 99.98% diff for one step).
Future<void> pumpUntilZero(
  WidgetTester tester,
  bool Function() condition, {
  int maxPumps = 60,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    await tester.pump(Duration.zero);
    if (condition()) return;
  }
  expect(
    condition(),
    isTrue,
    reason:
        'bounded zero pump timed out: condition never held after $maxPumps '
        'zero-duration pumps',
  );
}

/// Pumps [frames] zero-duration frames: lets pending microtask work and
/// follow-on rebuilds settle without moving the fake clock. Use after a
/// [pumpUntilZero] wait to drain late setStates (a section that re-reads
/// after the profile load, a stream's first emission) before the capture
/// is pinned with [pumpToElapsed].
Future<void> pumpZeroFrames(
  WidgetTester tester, {
  int frames = 5,
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(Duration.zero);
  }
}

/// Pumps 100 ms frames until the fake clock reads exactly [target] after
/// [anchor] (the clock reading taken right after `pumpWidget`, before any
/// timed pumps), then asserts it landed exactly — never silently
/// overshooting.
///
/// The goldens are phase-sensitive to the fake clock (a photographic
/// background panned by a Ken Burns transform changes nearly every pixel
/// for a 100 ms shift), so the capture must happen at one exact fake
/// time, not "after about N pumps". [anchor] is the clock reading at the
/// moment the screen's animations started; [target] is the elapsed fake
/// time the committed baseline was captured at. Steps are 100 ms like the
/// baseline run's pumps; a non-100 ms remainder (which cannot occur when
/// every timed pump is a 100 ms step) is covered by one exact pump
/// rather than an overshoot.
Future<void> pumpToElapsed(
  WidgetTester tester,
  DateTime anchor,
  Duration target,
) async {
  var remaining =
      target - tester.binding.clock.now().difference(anchor);
  while (remaining > const Duration(milliseconds: 100)) {
    await tester.pump(const Duration(milliseconds: 100));
    remaining =
        target - tester.binding.clock.now().difference(anchor);
  }
  if (remaining > Duration.zero) {
    await tester.pump(remaining);
  }
  expect(
    tester.binding.clock.now().difference(anchor),
    target,
    reason:
        'fake clock overshot the golden capture time $target (these '
        'goldens are phase-sensitive to a single 100 ms step; see the '
        'file doc comment)',
  );
}

/// Precaches one image asset so a golden capture does not depend on
/// engine decode timing.
///
/// Image bytes are decoded on the engine thread and only delivered on a
/// real event-loop turn, which `tester.pump` (FakeAsync) never takes — so
/// whether an `Image.asset` has decoded by capture time depends on
/// machine speed and load, not on the pump count. That is the flake
/// behind PR #130: the same test passed locally (decode finished during
/// earlier tests) and failed in CI (it had not). `precacheImage` inside
/// `tester.runAsync` completes only once the image is decoded and in the
/// image cache, so after this returns the asset is present by
/// construction — completion-gated, not time-gated.
///
/// The asset is precached as the exact [ResizeImage] the widget
/// requests, not the bare [AssetImage]: `Image.asset(...,
/// cacheWidth: w, cacheHeight: h)` wraps the provider in
/// `ResizeImage(..., width: w, height: h)`, and the resize dimensions
/// are part of the image-cache key — precaching the bare asset warms a
/// different entry and the widget's own decode still needs a real turn.
/// The widget's size comes from `ThemedBackground`'s P21 bounded decode
/// (`MediaQuery.sizeOf * devicePixelRatio * 1.08`), computed here from
/// the test surface the same way, so the two agree exactly. That is also
/// why the golden tests must hand the screen a [MediaQuery] with a REAL
/// size: the old textScaler-only `MediaQueryData` reported `Size.zero`,
/// which clamped the decode to 1x1 and rendered the photographic
/// backgrounds as a flat averaged colour — the whole of PR #130's
/// golden failures (splash 94.58%, dresser 62.53%, settings 2.0x
/// 56.94% against baselines that encode the full photo; the bare-asset
/// precache the previous fix used warmed the wrong cache key, so it
/// changed nothing in CI).
///
/// Must be called AFTER the surface is set (so `tester.view` reports the
/// golden surface) and BEFORE pumping the screen that renders the asset, and
/// before pumping any screen that renders an asset that must stay
/// UNLOADED in its baseline (the splash's app icon, the dashboard's dawn
/// background). The `runAsync` real turns advance every in-flight asset
/// load, so warming after a screen is pumped would also warm the assets
/// that are supposed to stay cold. The throwaway pump only provides a
/// BuildContext; it advances the fake clock by zero, so the screen's
/// animations still start at the anchor.
Future<void> precacheGoldenAsset(
  WidgetTester tester,
  String assetPath,
) async {
  // P21 bounded-decode size for this surface (must match what
  // ThemedBackground computes from the screen's MediaQuery).
  final physicalSize = tester.view.physicalSize;
  final decodeWidth = (physicalSize.width * 1.08).ceil();
  final decodeHeight = (physicalSize.height * 1.08).ceil();
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (ctx) {
          context = ctx;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  await tester.runAsync(
    () => precacheImage(
      ResizeImage(
        AssetImage(assetPath),
        width: decodeWidth,
        height: decodeHeight,
      ),
      context,
    ),
  );
}
