// lib/core/clock.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q14 clock seam (QA-A5, QA-A12, C-m3, C-m4, D-m4).
//
// A clock is a constructor-injected `DateTime Function()` — a 10-line
// local abstraction, NOT the `clock` package (coordinator decision 8 Dec
// 2026: no new dependency). Production code passes nothing and gets the
// wall clock; tests pass `() => fixed` and time freezes.
//
// The same file carries the one-shot timer seam ([TimerFactory]): the two
// `Timer(` sites in business logic (meeting journey planner timeout,
// GGUF generation timeout) go through it so a test can fire the timeout
// without waiting out a wall-clock duration. `Timer.periodic` UI ticks
// (e.g. the sobriety 1 Hz refresh) are NOT seamed — they only re-read
// the injected clock, and `flutter_test` already drives them on fake
// async time.
import 'dart:async';

/// Returns the current time. Inject a fixed function in tests to freeze it.
typedef Clock = DateTime Function();

/// The production clock: the wall clock.
DateTime systemClock() => DateTime.now();

/// Creates a one-shot timer that fires [callback] after [duration].
/// Inject a fake in tests to fire (or never fire) the timeout on demand.
typedef TimerFactory = Timer Function(
  Duration duration,
  void Function() callback,
);

/// The production timer factory: the real [Timer].
Timer systemTimer(Duration duration, void Function() callback) =>
    Timer(duration, callback);
