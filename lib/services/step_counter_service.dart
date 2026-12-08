// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'recovery_pet_service.dart';

/// Injectable seam over the step counter (P28, x-m20).
///
/// The service was a static singleton wired straight to the `pedometer`
/// streams and a `MethodChannel`, so no test could drive a walk without a
/// device. Callers go through [StepCounterService.instance], which is typed
/// as this interface; tests swap in a fake (see
/// `test/step_counter_service_test.dart`). The walk constants stay static
/// on [StepCounterService] because widgets read them as
/// `StepCounterService.minStepsForWalk`.
abstract interface class StepCounterServiceInterface {
  Future<void> initialize();
  int getDailySteps();
  Future<int> getDailyStepsAsync();
  Future<bool> hasPermissionBeenRequested();
  Future<void> markPermissionRequested();
  void setAutoVerify(bool enabled);
  Future<void> startWalkTracking();
  Future<bool> stopWalkTracking();
  Future<void> manuallyVerifyWalk();
  int getCurrentWalkSteps();
  Duration? getCurrentWalkElapsed();
  bool get isTrackingWalk;
  void dispose();
}

class StepCounterService implements StepCounterServiceInterface {
  StepCounterService._();

  static StepCounterServiceInterface _instance = StepCounterService._();
  static StepCounterServiceInterface get instance => _instance;

  /// Test seam: swaps the process-wide instance for a fake. Production
  /// code never calls this.
  @visibleForTesting
  static set instance(StepCounterServiceInterface value) => _instance = value;

  static const int minStepsForWalk = 500;
  static const Duration walkTimeWindow = Duration(minutes: 30);

  static const List<int> stepMilestones = [1000, 2500, 5000, 7500, 10000, 12500, 15000];
  static const int sparksPerMilestone = 5;

  static const MethodChannel _foregroundChannel =
      MethodChannel('com.recoveryforall/step_counter');

  StreamSubscription<StepCount>? _stepCountSubscription;
  StreamSubscription<PedestrianStatus>? _pedestrianStatusSubscription;
  int _lastStepCount = 0;
  int _walkStartSteps = 0;
  DateTime? _walkStartTime;
  bool _isTrackingWalk = false;
  bool _autoVerifyEnabled = true;

  int? _initialSensorSteps;
  int? _sensorOffset;
  int? _rawSensorValue;
  int? _lastRawStep;
  DateTime? _lastValidatedTime;
  bool _initialized = false;

  static const Duration _stepDebounce = Duration(milliseconds: 380);
  static const int _minStepIntervalMs = 380;

  @override
  Future<void> initialize() async {
    // No double-init guard existed. A second call overwrote both subscription
    // fields WITHOUT cancelling the previous pair, so the first leaked for the
    // process lifetime and both ran _onStepCount — doubling every step event
    // and racing each other on _lastRawStep/_sensorOffset across their awaits.
    if (_initialized) return;
    _initialized = true;
    final prefs = SharedPreferencesAsync();
    _lastStepCount = await prefs.getInt('last_step_count') ?? 0;

    try {
      final status = await Permission.activityRecognition.status;
      if (!status.isGranted) {
        developer.log('[step_counter] Activity recognition not granted: $status — deferred until walk');
        await _resetDailyStepsIfNewDay();
        await _checkAndAwardMilestones();
        developer.log('[step_counter] Initialized (no pedometer) with $_lastStepCount steps');
        return;
      }
    } catch (e) {
      developer.log('[step_counter] Permission check failed: $e');
    }

    try {
      _stepCountSubscription = Pedometer.stepCountStream.listen(_onStepCount);
      _pedestrianStatusSubscription = Pedometer.pedestrianStatusStream.listen(_onPedestrianStatus);
      developer.log('[step_counter] Pedometer streams started');
    } on MissingPluginException catch (e) {
      // No pedometer plugin on this build (unit tests, web): the service
      // still tracks the daily reset and milestones from stored state.
      developer.log('[step_counter] Pedometer plugin missing: $e');
    } catch (e) {
      developer.log('[step_counter] Pedometer not available: $e');
    }

    await _resetDailyStepsIfNewDay();
    await _checkAndAwardMilestones();
    
    developer.log('[step_counter] Initialized with $_lastStepCount steps');
  }

  // `void … async` with no try/catch: any throw from SharedPreferences inside
  // became an unhandled async error, and the auto-verify call at the end was
  // fire-and-forget out of the same body.
  void _onStepCount(StepCount event) async {
    try {
      await _handleStepCount(event);
    } catch (e, st) {
      developer.log('[step_counter] step handling failed: $e\n$st');
    }
  }

  Future<void> _handleStepCount(StepCount event) async {
    final now = DateTime.now();
    final incoming = event.steps;
    _rawSensorValue = incoming;

    if (_lastRawStep != null) {
      final rawDelta = incoming - _lastRawStep!;
      if (rawDelta <= 0) {
        if (incoming < (_sensorOffset ?? incoming)) {
          _sensorOffset = incoming;
          final prefsReboot = SharedPreferencesAsync();
          await prefsReboot.setInt('step_sensor_offset_v1', _sensorOffset!);
          _lastStepCount = 0;
          await _updateDailySteps(0);
          if (_isTrackingWalk) {
            _initialSensorSteps = incoming;
          }
        }
        _lastRawStep = incoming;
        _lastValidatedTime = now;
        return;
      }
      final timeDeltaMs = _lastValidatedTime == null
          ? _stepDebounce.inMilliseconds
          : now.difference(_lastValidatedTime!).inMilliseconds;
      if (timeDeltaMs < 0) {
        _lastRawStep = incoming;
        _lastValidatedTime = now;
        return;
      }
      final avgInterval = timeDeltaMs / rawDelta;
      if (avgInterval < _minStepIntervalMs) {
        final allowed = (timeDeltaMs / _minStepIntervalMs).floor().clamp(0, rawDelta);
        if (allowed == 0) {
          return;
        }
        if (allowed < rawDelta) {
          final extra = rawDelta - allowed;
          _sensorOffset = (_sensorOffset ?? incoming) + extra;
          final prefsAdjust = SharedPreferencesAsync();
          await prefsAdjust.setInt('step_sensor_offset_v1', _sensorOffset!);
          if (_isTrackingWalk && _initialSensorSteps != null) {
            _initialSensorSteps = _initialSensorSteps! + extra;
          }
          _lastRawStep = incoming;
          _lastValidatedTime = now;
          final today = DateTime.now();
          final todayKey = '${today.year}-${today.month}-${today.day}';
          final storedDate = await prefsAdjust.getString('daily_steps_date_v1');
          if (storedDate == todayKey) {
            final computedDaily = (incoming - _sensorOffset!).clamp(0, 1 << 30);
            final previousDaily = _lastStepCount;
            _lastStepCount = computedDaily;
            await _updateDailySteps(_lastStepCount);
            await _checkAndAwardMilestones(previousSteps: previousDaily);
          }
          return;
        }
      }
    }
    _lastRawStep = incoming;
    _lastValidatedTime = now;
    final prefs = SharedPreferencesAsync();
    final today = DateTime.now();
    final todayKey = '${today.year}-${today.month}-${today.day}';
    final storedDate = await prefs.getString('daily_steps_date_v1');

    _sensorOffset ??= await prefs.getInt('step_sensor_offset_v1');

    if (storedDate != todayKey) {
      _sensorOffset = incoming;
      await prefs.setInt('step_sensor_offset_v1', _sensorOffset!);
      await prefs.setString('daily_steps_date_v1', todayKey);
      await prefs.setInt('daily_steps_v1', 0);
      await prefs.setInt('daily_sparks_awarded_v1', 0);
      await prefs.setInt('last_sparks_award_step_v1', 0);
      _lastStepCount = 0;
      if (_isTrackingWalk && _initialSensorSteps == null) {
        _initialSensorSteps = incoming;
      }
      await _updateDailySteps(0);
      return;
    }

    if (_sensorOffset == null) {
      _sensorOffset = incoming;
      await prefs.setInt('step_sensor_offset_v1', _sensorOffset!);
      _lastStepCount = 0;
      await _updateDailySteps(0);
      if (_isTrackingWalk && _initialSensorSteps == null) {
        _initialSensorSteps = incoming;
      }
      return;
    }

    if (incoming < _sensorOffset!) {
      _sensorOffset = incoming;
      await prefs.setInt('step_sensor_offset_v1', _sensorOffset!);
      _lastStepCount = 0;
      await _updateDailySteps(0);
      if (_isTrackingWalk) {
        _initialSensorSteps = incoming;
      }
      return;
    }

    if (_isTrackingWalk && _initialSensorSteps == null) {
      _initialSensorSteps = incoming;
    }

    final previousDaily = _lastStepCount;
    final computedDaily = (incoming - _sensorOffset!).clamp(0, 1 << 30);
    _lastStepCount = computedDaily;

    await _updateDailySteps(_lastStepCount);
    await _checkAndAwardMilestones(previousSteps: previousDaily);

    if (_isTrackingWalk && _initialSensorSteps != null) {
      final currentWalk = (incoming - _initialSensorSteps!).clamp(0, 1 << 30);
      if (currentWalk >= minStepsForWalk && _autoVerifyEnabled) {
        // Awaited, not fire-and-forget.
        await _autoVerifyWalk();
      }
    }
  }

  void _onPedestrianStatus(PedestrianStatus status) {
    developer.log('[step_counter] Pedestrian status: ${status.toString()}');
  }

  Future<void> _updateDailySteps(int steps) async {
    final prefs = SharedPreferencesAsync();
    await prefs.setInt('daily_steps_v1', steps);
    await prefs.setInt('last_step_count', steps);
  }

  @override
  int getDailySteps() => _lastStepCount;

  @override
  Future<int> getDailyStepsAsync() async {
    await _resetDailyStepsIfNewDay();
    final prefs = SharedPreferencesAsync();
    return await prefs.getInt('daily_steps_v1') ?? _lastStepCount;
  }

  Future<void> _resetDailyStepsIfNewDay() async {
    final prefs = SharedPreferencesAsync();
    final today = DateTime.now();
    final todayKey = '${today.year}-${today.month}-${today.day}';
    final storedDate = await prefs.getString('daily_steps_date_v1');

    if (storedDate != todayKey) {
      await prefs.setString('daily_steps_date_v1', todayKey);
      await prefs.setInt('daily_steps_v1', 0);
      await prefs.setInt('daily_sparks_awarded_v1', 0);
      await prefs.setInt('last_sparks_award_step_v1', 0);
      _lastStepCount = 0;
      if (_rawSensorValue != null) {
        _sensorOffset = _rawSensorValue;
        await prefs.setInt('step_sensor_offset_v1', _sensorOffset!);
      } else {
        final storedOffset = await prefs.getInt('step_sensor_offset_v1');
        if (storedOffset != null) {
          _sensorOffset = storedOffset;
        }
      }
      developer.log('[step_counter] New day - steps reset');
    } else {
      _lastStepCount = await prefs.getInt('daily_steps_v1') ?? 0;
      _sensorOffset = await prefs.getInt('step_sensor_offset_v1');
      if (_rawSensorValue != null && _sensorOffset != null) {
        final recomputed = (_rawSensorValue! - _sensorOffset!).clamp(0, 1 << 30);
        if (recomputed != _lastStepCount) {
          _lastStepCount = recomputed;
          await prefs.setInt('daily_steps_v1', _lastStepCount);
        }
      }
    }
  }

  Future<void> _checkAndAwardMilestones({int previousSteps = 0}) async {
    final prefs = SharedPreferencesAsync();
    final lastAwardStep = await prefs.getInt('last_sparks_award_step_v1') ?? 0;
    
    for (final milestone in stepMilestones) {
      if (previousSteps < milestone && _lastStepCount >= milestone && lastAwardStep < milestone) {
        await _awardStepMilestoneSparks(milestone);
        await prefs.setInt('last_sparks_award_step_v1', milestone);
      }
    }
  }

  Future<void> _awardStepMilestoneSparks(int milestone) async {
    // A dedicated stream. This used to call logWalk(), which is (a) CAP-EXEMPT
    // — so crossing 1000 steps paid the full 15-Spark walk award instead of
    // the 5 this log line claims — and (b) walk-counted, so it consumed one of
    // the 2 walks/day. On top of that, stopWalkTracking paid ANOTHER 15 for the
    // same steps, and initialize() re-fired every milestone at or below the
    // current count in one pass (previousSteps defaults to 0).
    await RecoveryPetService.logStepMilestone(milestone);
    developer.log('[step_counter] Awarded $sparksPerMilestone Sparks for $milestone steps milestone');
  }

  @override
  Future<bool> hasPermissionBeenRequested() async {
    final prefs = SharedPreferencesAsync();
    return await prefs.getBool('pedometer_permission_requested_v1') ?? false;
  }

  @override
  Future<void> markPermissionRequested() async {
    final prefs = SharedPreferencesAsync();
    await prefs.setBool('pedometer_permission_requested_v1', true);
  }

  @override
  void setAutoVerify(bool enabled) {
    _autoVerifyEnabled = enabled;
  }

  @override
  Future<void> startWalkTracking() async {
    final status = await Permission.activityRecognition.request();
    if (!status.isGranted) {
      developer.log('[step_counter] startWalkTracking denied: $status');
      return;
    }
    await markPermissionRequested();
    _isTrackingWalk = true;
    _initialSensorSteps = _rawSensorValue;
    _walkStartSteps = _lastStepCount;
    _walkStartTime = DateTime.now();

    final prefs = SharedPreferencesAsync();
    await prefs.setInt('walk_verification_steps_v1', _walkStartSteps);
    await prefs.setInt('walk_start_time_v1', _walkStartTime!.millisecondsSinceEpoch);
    await prefs.setBool('walk_verified_v1', false);
    if (_rawSensorValue != null && _initialSensorSteps == null) {
      _initialSensorSteps = _rawSensorValue;
    }

    try {
      await _foregroundChannel.invokeMethod('startForegroundService');
      developer.log('[step_counter] foreground health service started — Walk Tracking Active');
    } on MissingPluginException catch (e) {
      // No native step-counter plugin on this build: walk tracking still
      // records steps; only the foreground-service notification is absent.
      developer.log('[step_counter] foreground plugin missing: $e');
    } catch (e) {
      developer.log('[step_counter] foreground start failed: $e');
    }
  }

  @override
  Future<bool> stopWalkTracking() async {
    // Capture the evidence BEFORE clearing the tracking flag. The old order
    // set `_isTrackingWalk = false` first, and every fallback below called
    // getCurrentWalkSteps(), which short-circuits to 0 once that flag is
    // false — so both fallback branches produced 0 steps and `verified` was
    // effectively always false. The `if (stepsSinceStart < 0)` guard was also
    // unreachable, because .clamp(0, …) had already forced the value >= 0.
    final initialSteps = _initialSensorSteps;
    final startTime = _walkStartTime;
    final wasTracking = _isTrackingWalk;
    _isTrackingWalk = false;

    try {
      await _foregroundChannel.invokeMethod('stopForegroundService');
    } on MissingPluginException catch (_) {
      // No native step-counter plugin on this build: nothing to stop.
    } catch (_) {}

    final prefs = SharedPreferencesAsync();
    int stepsSinceStart = 0;
    if (_rawSensorValue != null && initialSteps != null) {
      // The only sound basis: both values are raw cumulative sensor readings.
      stepsSinceStart = (_rawSensorValue! - initialSteps).clamp(0, 1 << 30);
    } else if (initialSteps != null && wasTracking) {
      // Fallback mixes a since-midnight daily count with a since-boot sensor
      // baseline; clamp and accept that it can under-report rather than
      // pretending to a precision it does not have.
      stepsSinceStart = (_lastStepCount - initialSteps).clamp(0, 1 << 30);
    }
    // A walk with no start timestamp cannot satisfy the 30-minute window, so
    // `elapsed` must not silently be Duration.zero (which always passed).
    final elapsed = startTime == null
        ? walkTimeWindow + const Duration(seconds: 1)
        : DateTime.now().difference(startTime);

    final verified = stepsSinceStart >= minStepsForWalk && elapsed <= walkTimeWindow;
    await prefs.setBool('walk_verified_v1', verified);
    await prefs.setInt('last_step_count', _lastStepCount);
    await prefs.setInt('daily_steps_v1', _lastStepCount);

    if (verified) {
      await RecoveryPetService.logWalk(requireVerification: false);
      developer.log('[step_counter] Walk verified - awarded 15 Sparks');
    }

    _initialSensorSteps = null;
    return verified;
  }

  Future<void> _autoVerifyWalk() async {
    if (!_isTrackingWalk || !_autoVerifyEnabled) return;
    
    _autoVerifyEnabled = false;
    
    await stopWalkTracking();
    await Future.delayed(const Duration(seconds: 2));
    _autoVerifyEnabled = true;
  }

  @override
  Future<void> manuallyVerifyWalk() async {
    final prefs = SharedPreferencesAsync();
    await prefs.setBool('walk_verified_v1', true);
  }

  @override
  int getCurrentWalkSteps() {
    if (!_isTrackingWalk) return 0;
    if (_rawSensorValue != null && _initialSensorSteps != null) {
      return (_rawSensorValue! - _initialSensorSteps!).clamp(0, 1 << 30);
    }
    if (_initialSensorSteps != null) {
      return (_lastStepCount - _initialSensorSteps!).clamp(0, 1 << 30);
    }
    return 0;
  }

  @override
  bool get isTrackingWalk => _isTrackingWalk;

  @override
  Duration? getCurrentWalkElapsed() {
    if (!_isTrackingWalk || _walkStartTime == null) return null;
    return DateTime.now().difference(_walkStartTime!);
  }

  @override
  void dispose() {
    _stepCountSubscription?.cancel();
    _pedestrianStatusSubscription?.cancel();
  }
}