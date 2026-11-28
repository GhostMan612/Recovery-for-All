// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/hitstop_and_fx_pool_test.dart
//
// RP-03 contract. Both helpers are pure Dart so frame counts and pool reuse
// are checked without a widget, a Timer, or a device.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/game/domain/fx_pool.dart';
import 'package:recovery_for_all/features/game/domain/hitstop_controller.dart';

class _Slot {
  int value;
  _Slot(this.value);
  void reset() => value = 0;
}

void main() {
  group('hitstop controller', () {
    test('two-frame lead-in followed by the requested frozen frames', () {
      final controller = HitstopController();
      controller.trigger(6);

      expect(controller.leadFrames, 8);
      expect(controller.freezeFrames, 6);
      expect(controller.active, isFalse);

      for (var i = 0; i < 7; i++) {
        controller.tick();
        expect(controller.active, isFalse);
      }
      controller.tick(); // lead-in consumed: freeze starts now
      expect(controller.active, isTrue);

      for (var i = 0; i < 6; i++) {
        controller.tick();
      }
      expect(controller.pending, isFalse);
      expect(controller.active, isFalse);
    });

    test('non-positive frames disable hitstop entirely', () {
      final controller = HitstopController();
      controller.trigger(0);
      expect(controller.pending, isFalse);
      controller.trigger(-3);
      expect(controller.pending, isFalse);
    });
  });

  group('fx pool', () {
    test('fixed capacity, no hot-path allocation, identity recycling', () {
      var created = 0;
      final pool = FxPool<_Slot>(
        2,
        () {
          created++;
          return _Slot(0);
        },
        (slot) => slot.reset(),
      );

      expect(created, 2);
      final first = pool.acquire()!..value = 7;
      final second = pool.acquire()!..value = 9;
      expect(identical(first, second), isFalse);
      expect(pool.acquire(), isNull);
      expect(pool.available, 0);

      pool.release(first);
      final reused = pool.acquire();
      expect(identical(reused, first), isTrue);
      expect(reused!.value, 0, reason: 'acquire must reset a recycled slot');
      expect(created, 2, reason: 'acquire must never call the factory');
    });

    test('releaseAll frees and resets every slot', () {
      final pool = FxPool<_Slot>(
        3,
        () => _Slot(0),
        (slot) => slot.reset(),
      );
      pool.acquire()!.value = 1;
      pool.acquire()!.value = 2;
      pool.releaseAll();

      expect(pool.available, 3);
      expect(pool.acquire()!.value, 0);
    });
  });
}
