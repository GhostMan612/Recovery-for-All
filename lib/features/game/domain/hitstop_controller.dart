// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/features/game/domain/hitstop_controller.dart
//
// RP-03. Space Grunts' `setSplitSecond` sets a delay plus a two-frame lead-in;
// during the freeze the world is not updated. This is the same idea as a pure,
// tick-driven controller: no Timer, no wall clock, so frame counts are
// deterministic in a host test. The screen translates ticks into frames and
// disables the whole effect when motion is reduced or the device is low-end.

class HitstopController {
  int _leadFrames = 0;
  int _freezeFrames = 0;

  int get leadFrames => _leadFrames;
  int get freezeFrames => _freezeFrames;

  /// True only during the frozen window, after the lead-in has elapsed.
  bool get active => _leadFrames == 0 && _freezeFrames > 0;

  /// True while there is any lead-in or freeze still to run.
  bool get pending => _leadFrames > 0 || _freezeFrames > 0;

  /// Frames <= 0 disable hitstop entirely (the reduced-motion path).
  void trigger(int frames) {
    if (frames <= 0) {
      reset();
      return;
    }
    _leadFrames = frames + 2;
    _freezeFrames = frames;
  }

  void tick() {
    if (_leadFrames > 0) {
      _leadFrames--;
      return;
    }
    if (_freezeFrames > 0) _freezeFrames--;
  }

  void reset() {
    _leadFrames = 0;
    _freezeFrames = 0;
  }
}
