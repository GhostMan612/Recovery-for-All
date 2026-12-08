// test/perf_report_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// P19 (X-M19): the p95 math + D15 report shape behind the integration-test
// harness. The harness itself runs on device / host integration runs; this
// file proves the arithmetic in CI (`flutter test` runs test/ only, so the
// integration_test/ directory is never executed there — only analyzed).

import 'dart:ui' show FrameTiming;

import 'package:flutter_test/flutter_test.dart';

import '../integration_test/perf_report.dart';

/// Synthetic frame: build and raster durations in microseconds, starting
/// at [startUs] so totalSpan is exactly build + raster. Same shape as
/// test/frame_telemetry_test.dart.
FrameTiming _timing({
  required int startUs,
  required int buildUs,
  required int rasterUs,
}) {
  final buildStart = startUs;
  final buildFinish = buildStart + buildUs;
  final rasterStart = buildFinish;
  final rasterFinish = rasterStart + rasterUs;
  return FrameTiming(
    vsyncStart: startUs,
    buildStart: buildStart,
    buildFinish: buildFinish,
    rasterStart: rasterStart,
    rasterFinish: rasterFinish,
    rasterFinishWallTime: rasterFinish,
  );
}

void main() {
  group('percentileMs (nearest-rank)', () {
    test('p95 of 1..10 ms is the worst value (rank 10 of 10)', () {
      final ms = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0];
      expect(percentileMs(ms, 95), 10.0);
      expect(percentileMs(ms, 50), 5.0);
      expect(percentileMs(ms, 90), 9.0);
      expect(percentileMs(ms, 99), 10.0);
    });

    test('a single frame is its own percentile', () {
      expect(percentileMs([7.5], 95), 7.5);
    });

    test('an empty list is null, never zero', () {
      expect(percentileMs([], 95), isNull);
    });
  });

  group('summarizeDurations', () {
    test('counts, averages, and counts missed frames against 16.6 ms', () {
      final summary = summarizeDurations([
        const Duration(milliseconds: 5),
        const Duration(milliseconds: 10),
        const Duration(milliseconds: 15),
        const Duration(milliseconds: 20),
      ]);
      expect(summary['count'], 4);
      expect(summary['average_ms'], closeTo(12.5, 1e-9));
      expect(summary['p95_ms'], 20.0);
      expect(summary['worst_ms'], 20.0);
      // Only the 20 ms frame exceeds the 16.6 ms budget.
      expect(summary['missed_budget_count'], 1);
    });

    test('an empty list reports nulls, not zeros', () {
      final summary = summarizeDurations([]);
      expect(summary['count'], 0);
      expect(summary['average_ms'], isNull);
      expect(summary['p95_ms'], isNull);
      expect(summary['worst_ms'], isNull);
      expect(summary['missed_budget_count'], 0);
    });
  });

  group('buildPerfReport (D15 shape)', () {
    test('carries the eight D15 fields verbatim plus the frames object', () {
      final timings = [
        _timing(startUs: 0, buildUs: 5000, rasterUs: 3000),
        _timing(startUs: 20000, buildUs: 10000, rasterUs: 6000),
      ];
      final report = buildPerfReport(
        suiteName: 'dashboard-perf',
        action: 'dashboard_load',
        timings: timings,
        timelineCaptured: true,
        timelineReportKey: 'dashboard_load_timeline',
      );
      // The eight D15 fields, verbatim.
      expect(
        report.keys,
        containsAll([
          'timestamp_utc',
          'suite_name',
          'device_model',
          'android_api',
          'git_sha',
          'cold_start_ms',
          'peak_rss_mb',
          'status',
        ]),
      );
      expect(report['suite_name'], 'dashboard-perf');
      // Nothing measured here: null, never invented.
      expect(report['cold_start_ms'], isNull);
      expect(report['peak_rss_mb'], isNull);
      expect(
        report['git_sha'],
        isNull,
        reason: 'no --dart-define=RFA_GIT_SHA in a host test run',
      );
      // "pass" means the harness ran and produced this report — see the
      // perf_report.dart header, not "the frames were fast enough".
      expect(report['status'], 'pass');
      final frames = report['frames'] as Map;
      expect(frames['action'], 'dashboard_load');
      expect(frames['frame_count'], 2);
      expect(frames['frames_recorded'], isTrue);
      expect(frames['timeline_captured'], isTrue);
      final build = frames['build_ms'] as Map;
      expect(build['count'], 2);
      expect(build['average_ms'], closeTo(7.5, 1e-9));
      expect(build['p95_ms'], 10.0);
      final total = frames['total_ms'] as Map;
      expect(total['average_ms'], closeTo(12.0, 1e-9));
      expect(total['missed_budget_count'], 0);
    });

    test('zero timings is a well-formed report with nulls, not a failure', () {
      final report = buildPerfReport(
        suiteName: 'dashboard-perf',
        action: 'dashboard_load',
        timings: [],
        timelineCaptured: false,
      );
      final frames = report['frames'] as Map;
      expect(frames['frames_recorded'], isFalse);
      expect(frames['frame_count'], 0);
      expect((frames['build_ms'] as Map)['p95_ms'], isNull);
      expect(report['status'], 'pass');
    });
  });
}
