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
