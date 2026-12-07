// test/step_counter_service_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// P28 (x-m20): the first step-counter test, against the injectable seam.
// The real service is a static singleton wired to the pedometer streams
// and a MethodChannel, so the walk flow is driven through a fake
// [StepCounterServiceInterface] swapped in via `StepCounterService.instance`.
// A second test proves the REAL service degrades gracefully when the
// native plugin is absent (a unit test has no plugin): stopping a walk
// returns false instead of throwing MissingPluginException.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/step_counter_service.dart';

import 'prefs_test_helper.dart';

/// Fake step counter: the test controls the sensor reading and the clock,
/// so a walk can cross the 500-step / 30-minute verification window
/// without a device. Mirrors the production rule (minStepsForWalk steps
/// inside walkTimeWindow) without re-implementing the sensor debounce.
class FakeStepCounterService implements StepCounterServiceInterface {
  int sensorSteps = 0;
  DateTime now = DateTime(2026, 12, 6, 12);

  bool _tracking = false;
  int? _startSteps;
  DateTime? _startTime;
  int _dailySteps = 0;
  bool _permissionRequested = false;

  int startCalls = 0;
  int stopCalls = 0;

  @override
  Future<void> initialize() async {}

  @override
  int getDailySteps() => _dailySteps;

  @override
  Future<int> getDailyStepsAsync() async => _dailySteps;

  @override
  Future<bool> hasPermissionBeenRequested() async => _permissionRequested;

  @override
  Future<void> markPermissionRequested() async {
    _permissionRequested = true;
  }

  @override
  void setAutoVerify(bool enabled) {}

  @override
  Future<void> startWalkTracking() async {
    startCalls++;
    _tracking = true;
    _startSteps = sensorSteps;
    _startTime = now;
  }

  @override
  Future<bool> stopWalkTracking() async {
    stopCalls++;
    final start = _startSteps;
    final startedAt = _startTime;
    _tracking = false;
    if (start == null || startedAt == null) return false;
    final steps = sensorSteps - start;
    final elapsed = now.difference(startedAt);
    final verified =
        steps >= StepCounterService.minStepsForWalk &&
            elapsed <= StepCounterService.walkTimeWindow;
    if (verified) _dailySteps += steps;
    return verified;
  }

  @override
  Future<void> manuallyVerifyWalk() async {}

  @override
  int getCurrentWalkSteps() {
    if (!_tracking || _startSteps == null) return 0;
    return (sensorSteps - _startSteps!).clamp(0, 1 << 30);
  }

  @override
  Duration? getCurrentWalkElapsed() {
    if (!_tracking || _startTime == null) return null;
    return now.difference(_startTime!);
  }

  @override
  bool get isTrackingWalk => _tracking;

  @override
  void dispose() {}
}

void main() {
  late StepCounterServiceInterface realInstance;

  setUp(() {
    setMockPrefsValues({});
    realInstance = StepCounterService.instance;
  });

  tearDown(() {
    // Restore the real singleton: the instance is process-wide, and a
    // leaked fake would make every later test in this file see fake steps.
    StepCounterService.instance = realInstance;
  });

  group('FakeStepCounterService through the instance seam', () {
    test('walk below 500 steps is not verified', () async {
      final fake = FakeStepCounterService();
      StepCounterService.instance = fake;
      await StepCounterService.instance.startWalkTracking();
      fake.sensorSteps = 499;
      expect(StepCounterService.instance.getCurrentWalkSteps(), 499);
      expect(await StepCounterService.instance.stopWalkTracking(), isFalse);
      expect(fake.stopCalls, 1);
    });

    test('walk of 500 steps inside 30 minutes is verified', () async {
      final fake = FakeStepCounterService();
      StepCounterService.instance = fake;
      await StepCounterService.instance.startWalkTracking();
      fake.sensorSteps = 1200;
      fake.now = fake.now.add(const Duration(minutes: 12));
      expect(StepCounterService.instance.getCurrentWalkSteps(), 1200);
      expect(
        StepCounterService.instance.getCurrentWalkElapsed(),
        const Duration(minutes: 12),
      );
      expect(await StepCounterService.instance.stopWalkTracking(), isTrue);
      expect(StepCounterService.instance.getDailySteps(), 1200);
    });

    test('walk over 30 minutes is not verified', () async {
      final fake = FakeStepCounterService();
      StepCounterService.instance = fake;
      await StepCounterService.instance.startWalkTracking();
      fake.sensorSteps = 5000;
      fake.now = fake.now.add(const Duration(minutes: 31));
      expect(await StepCounterService.instance.stopWalkTracking(), isFalse);
    });

    test('permission-requested flag round-trips through the fake', () async {
      final fake = FakeStepCounterService();
      StepCounterService.instance = fake;
      expect(
        await StepCounterService.instance.hasPermissionBeenRequested(),
        isFalse,
      );
      await StepCounterService.instance.markPermissionRequested();
      expect(
        await StepCounterService.instance.hasPermissionBeenRequested(),
        isTrue,
      );
    });
  });

  group('real service — plugin absent', () {
    test('stopWalkTracking returns false instead of throwing', () async {
      // No native step-counter plugin exists in a unit test: the
      // foreground-channel invokeMethod throws MissingPluginException,
      // which the service names and swallows. A walk that never started
      // has no evidence, so the answer is false, not a crash.
      final real = StepCounterService.instance;
      expect(real, isA<StepCounterService>());
      expect(await real.stopWalkTracking(), isFalse);
    });
  });
}
