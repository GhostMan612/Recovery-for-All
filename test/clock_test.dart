// test/clock_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q14 seam tests: the production clock/timer behave like the wall clock
// and a real timer, and a fixed clock returns the frozen instant.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/core/clock.dart';

void main() {
  test('systemClock returns the wall clock', () {
    final before = DateTime.now();
    final now = systemClock();
    final after = DateTime.now();
    expect(now.isAfter(before) || now.isAtSameMomentAs(before), isTrue);
    expect(now.isBefore(after) || now.isAtSameMomentAs(after), isTrue);
  });

  test('a fixed clock always returns the frozen instant', () {
    final fixed = DateTime.utc(2026, 12, 4, 12, 0);
    DateTime clock() => fixed;
    expect(clock(), fixed);
    expect(clock().millisecondsSinceEpoch, fixed.millisecondsSinceEpoch);
    // Calling it again does not advance time.
    expect(clock(), fixed);
  });

  testWidgets('systemTimer fires its callback after the duration',
      (tester) async {
    // Pumps advance the test binding's fake async time, so the real
    // timer fires without any wall-clock waiting.
    await tester.pumpWidget(const SizedBox.shrink());
    var fired = false;
    final timer =
        systemTimer(const Duration(seconds: 30), () => fired = true);
    await tester.pump(const Duration(seconds: 29));
    expect(fired, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(fired, isTrue);
    expect(timer.isActive, isFalse);
  });

  testWidgets('systemTimer can be cancelled before it fires',
      (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var fired = false;
    final timer =
        systemTimer(const Duration(seconds: 30), () => fired = true);
    timer.cancel();
    await tester.pump(const Duration(minutes: 1));
    expect(fired, isFalse);
  });
}
