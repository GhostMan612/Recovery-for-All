// test/navigator/meeting_journey_planner_clock_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q14 (QA-A5 / QA-A12): the meeting journey planner reads the injected
// clock for request ids and leave-now departure stamps, and the plan
// timeout is created through the injected timer factory — so a test can
// fire the timeout on demand instead of waiting out a wall-clock duration
// against a slow native bridge.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/navigator/application/meeting_journey_planner.dart';
import 'package:recovery_for_all/features/navigator/data/atlas_bridge.dart';
import 'package:recovery_for_all/features/navigator/data/atlas_dtos.dart';
import 'package:recovery_for_all/features/navigator/data/navigator_repository.dart';
import 'package:recovery_for_all/features/navigator/domain/meeting_destination.dart';

/// A one-shot timer whose callback the test fires by hand.
class _FakeTimer implements Timer {
  final void Function() _callback;
  bool _active = true;
  int cancelCount = 0;

  _FakeTimer(this._callback);

  /// Fires the callback once, as the real timer would.
  void fire() {
    if (!_active) return;
    _active = false;
    _callback();
  }

  @override
  void cancel() {
    _active = false;
    cancelCount++;
  }

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}

/// A bridge that answers immediately and records the departure stamp it
/// was asked to plan from.
class _CapturingBridge extends AtlasBridge {
  int? lastDepartAtUtcMs;

  @override
  Future<JourneyPreview> planJourney({
    required String requestId,
    required String meetingId,
    required double originLat,
    required double originLon,
    required double destinationLat,
    required double destinationLon,
    required int departAtUtcMs,
    int? arriveBeforeUtcMs,
    int maxWalkMeters = 1500,
    bool allowRemote = false,
    List<String> transitModes = const ['bus', 'rail'],
    int? timeoutMs,
    int apiVersion = AtlasBridge.currentApiVersion,
  }) async {
    lastDepartAtUtcMs = departAtUtcMs;
    return JourneyPreview(
      version: 1,
      requestId: requestId,
      meetingId: meetingId,
      providerId: 'metro_transit_mn',
      dataSource: 'static_gtfs',
      isSynthetic: false,
      fetchedAtUtcMs: 1791750000000,
      freshness: 'fresh',
      options: [
        JourneyOption(
          journeyId: 'j-01',
          departUtcMs: departAtUtcMs + 300000,
          arriveUtcMs: departAtUtcMs + 1800000,
          walkMeters: 450,
          transferCount: 0,
          transferConfidence: 'high',
          legs: [
            JourneyLeg(
              mode: 'bus',
              fromLabel: 'Origin Stop',
              toLabel: 'Alano Stop',
              startUtcMs: departAtUtcMs + 300000,
              endUtcMs: departAtUtcMs + 1800000,
              routeLabel: 'Route 6',
            ),
          ],
        ),
      ],
    );
  }

  @override
  Future<bool> cancelRequest({
    required String requestId,
    int apiVersion = AtlasBridge.currentApiVersion,
  }) async {
    return true;
  }
}

/// A bridge that never answers, so the only way the plan completes is the
/// planner's own timeout firing.
class _NeverBridge extends AtlasBridge {
  final List<String> cancelledRequestIds = <String>[];

  @override
  Future<JourneyPreview> planJourney({
    required String requestId,
    required String meetingId,
    required double originLat,
    required double originLon,
    required double destinationLat,
    required double destinationLon,
    required int departAtUtcMs,
    int? arriveBeforeUtcMs,
    int maxWalkMeters = 1500,
    bool allowRemote = false,
    List<String> transitModes = const ['bus', 'rail'],
    int? timeoutMs,
    int apiVersion = AtlasBridge.currentApiVersion,
  }) {
    return Completer<JourneyPreview>().future;
  }

  @override
  Future<bool> cancelRequest({
    required String requestId,
    int apiVersion = AtlasBridge.currentApiVersion,
  }) async {
    cancelledRequestIds.add(requestId);
    return true;
  }
}

void main() {
  group('MeetingJourneyPlanner clock seam (Q14)', () {
    test('allocateRequestId uses the injected clock', () {
      final fixed = DateTime.utc(2026, 12, 4, 12, 0);
      final planner = MeetingJourneyPlanner(clock: () => fixed);
      expect(
        planner.allocateRequestId('101'),
        'req-${fixed.millisecondsSinceEpoch}-1-101',
      );
      expect(
        planner.allocateRequestId('101'),
        'req-${fixed.millisecondsSinceEpoch}-2-101',
      );
    });

    test('leave-now planning stamps departUtcMs from the injected clock',
        () async {
      final fixed = DateTime.utc(2026, 12, 4, 12, 0);
      final bridge = _CapturingBridge();
      final repo = NavigatorRepository(bridge: bridge);
      final planner = MeetingJourneyPlanner(repository: repo, clock: () => fixed);

      const destination = MeetingDestination(
        sourceId: 'tsml_aa_minnesota',
        sourceMeetingId: '101',
        name: 'Nicollet Avenue Group',
        fellowship: 'AA',
        meetingType: 'Open',
        latitude: 44.9720,
        longitude: -93.2590,
        address: 'Nicollet Ave, Minneapolis',
        dayOfWeek: 1,
        minuteOfDay: 19 * 60,
        fetchedAtUtcMs: 1791750000000,
      );

      final result = await planner.planJourneyForMeeting(
        destination: destination,
        originLat: 44.9700,
        originLon: -93.2600,
        planningMode: JourneyPlanningMode.leaveNow,
      );

      expect(result.isRouteAvailableInApp, isTrue);
      expect(bridge.lastDepartAtUtcMs, fixed.millisecondsSinceEpoch);
    });

    test('the plan timeout fires through the injected timer factory',
        () async {
      final bridge = _NeverBridge();
      final repo = NavigatorRepository(bridge: bridge);

      Duration? capturedTimeout;
      _FakeTimer? capturedTimer;
      Timer fakeTimer(Duration duration, void Function() callback) {
        capturedTimeout = duration;
        capturedTimer = _FakeTimer(callback);
        return capturedTimer!;
      }

      final fixed = DateTime.utc(2026, 12, 4, 12, 0);
      final planner = MeetingJourneyPlanner(
        repository: repo,
        clock: () => fixed,
        timerFactory: fakeTimer,
      );

      const destination = MeetingDestination(
        sourceId: 'tsml_aa_minnesota',
        sourceMeetingId: '103',
        name: 'Distant Meeting',
        fellowship: 'AA',
        meetingType: 'Open',
        latitude: 45.0500,
        longitude: -93.1500,
        address: 'White Bear Ave, St Paul',
        dayOfWeek: 1,
        minuteOfDay: 19 * 60,
        fetchedAtUtcMs: 1791750000000,
      );

      final future = planner.planJourneyForMeeting(
        destination: destination,
        originLat: 44.9700,
        originLon: -93.2600,
        planTimeout: const Duration(seconds: 12),
      );

      // Let the planner reach the timer creation (microtask turns only —
      // no wall-clock waiting for the 12 s timeout).
      for (var i = 0; i < 10 && capturedTimer == null; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(capturedTimer, isNotNull,
          reason: 'the planner must create its timeout through the factory');
      expect(capturedTimeout, isNotNull);
      expect(capturedTimeout!.inMilliseconds, lessThanOrEqualTo(12000));
      expect(capturedTimeout!.inMilliseconds, greaterThan(11000));

      capturedTimer!.fire();
      final result = await future;

      expect(result.isRouteAvailableInApp, isFalse);
      expect(result.inAppPreview, isNull);
      expect(result.fallbackExternalDirectionsUrl, isNotNull);
      expect(result.failureCode, AtlasErrorCode.timeout);
      expect(result.statusMessage, contains('timed out'));
      expect(bridge.cancelledRequestIds, hasLength(1));
      expect(capturedTimer!.cancelCount, 1,
          reason: 'the planner cancels its timer once the plan settles');
    });
  });
}
