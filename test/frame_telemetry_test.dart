// test/frame_telemetry_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// P6 (X-M6) frame telemetry: aggregation, dropped-frame counting, the
// dev-only JSON export, attach/detach idempotency, and the debug overlay.

import 'dart:convert';
import 'dart:ui' show FrameTiming;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/core/frame_telemetry.dart';

/// Synthetic frame: build and raster durations in microseconds, starting
/// at [startUs] so totalSpan is exactly build + raster.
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
  late FrameTelemetry telemetry;

  setUp(() {
    telemetry = FrameTelemetry.instance;
    telemetry.detach();
    telemetry.reset();
  });

  tearDown(() {
    telemetry.detach();
    telemetry.reset();
  });

  group('FrameTelemetry aggregation', () {
    test('counts frames and averages UI vs Raster separately', () {
      telemetry.ingest(_timing(startUs: 0, buildUs: 5000, rasterUs: 3000));
      telemetry.ingest(_timing(startUs: 20000, buildUs: 10000, rasterUs: 6000));

      expect(telemetry.frames, 2);
      expect(telemetry.averageUiMs, closeTo(7.5, 1e-9));
      expect(telemetry.averageRasterMs, closeTo(4.5, 1e-9));
      expect(telemetry.worstUiMs, closeTo(10.0, 1e-9));
      expect(telemetry.worstRasterMs, closeTo(6.0, 1e-9));
      expect(telemetry.droppedFrames, 0);
      expect(telemetry.droppedPercent, 0.0);
    });

    test('counts a frame dropped when total span exceeds the 16.6 ms budget',
        () {
      // 10 ms UI + 10 ms Raster = 20 ms total > 16.6 ms budget.
      telemetry.ingest(_timing(startUs: 0, buildUs: 10000, rasterUs: 10000));
      // 5 ms + 5 ms = 10 ms total: on budget.
      telemetry.ingest(_timing(startUs: 30000, buildUs: 5000, rasterUs: 5000));

      expect(telemetry.frames, 2);
      expect(telemetry.droppedFrames, 1);
      expect(telemetry.droppedPercent, closeTo(50.0, 1e-9));
      expect(telemetry.recentJank, hasLength(1));
      expect(telemetry.recentJank.single['totalMs'], closeTo(20.0, 1e-9));
      expect(telemetry.recentJank.single['uiMs'], closeTo(10.0, 1e-9));
      expect(telemetry.recentJank.single['rasterMs'], closeTo(10.0, 1e-9));
    });

    test('a frame exactly on budget is not dropped', () {
      // 8.3 ms + 8.3 ms = 16.6 ms total == budget: not over budget.
      telemetry.ingest(_timing(startUs: 0, buildUs: 8300, rasterUs: 8300));
      expect(telemetry.droppedFrames, 0);
    });

    test('recent jank is capped so a long janky session cannot grow it',
        () {
      for (var i = 0; i < FrameTelemetry.maxJankEvents + 10; i++) {
        telemetry.ingest(
            _timing(startUs: i * 30000, buildUs: 20000, rasterUs: 20000));
      }
      expect(telemetry.recentJank.length, FrameTelemetry.maxJankEvents);
      expect(telemetry.droppedFrames, FrameTelemetry.maxJankEvents + 10);
    });

    test('reset clears every counter', () {
      telemetry.ingest(_timing(startUs: 0, buildUs: 20000, rasterUs: 20000));
      expect(telemetry.frames, 1);
      telemetry.reset();
      expect(telemetry.frames, 0);
      expect(telemetry.droppedFrames, 0);
      expect(telemetry.averageUiMs, 0.0);
      expect(telemetry.worstRasterMs, 0.0);
      expect(telemetry.recentJank, isEmpty);
    });
  });

  group('FrameTelemetry export', () {
    test('exportJson carries the snapshot plus the jank frames', () {
      telemetry.ingest(_timing(startUs: 0, buildUs: 20000, rasterUs: 5000));
      final decoded = jsonDecode(telemetry.exportJson()) as Map<String, dynamic>;

      expect(decoded['frames'], 1);
      expect(decoded['dropped'], 1);
      expect(decoded['droppedPercent'], closeTo(100.0, 1e-9));
      expect(decoded['averageUiMs'], closeTo(20.0, 1e-9));
      expect(decoded['worstRasterMs'], closeTo(5.0, 1e-9));
      expect(decoded['budgetMs'], FrameTelemetry.defaultBudgetMs);
      final jank = decoded['recentJank'] as List;
      expect(jank, hasLength(1));
      expect((jank.single as Map)['totalMs'], closeTo(25.0, 1e-9));
    });

    test('snapshot is empty-safe before any frame arrives', () {
      final snap = telemetry.snapshot();
      expect(snap['frames'], 0);
      expect(snap['droppedPercent'], 0.0);
      expect(snap['averageUiMs'], 0.0);
    });
  });

  group('FrameTelemetry attach/detach', () {
    test('attach is idempotent and detach removes the callback', () {
      telemetry.attach();
      expect(telemetry.isAttached, isTrue);
      telemetry.attach();
      expect(telemetry.isAttached, isTrue);
      telemetry.detach();
      expect(telemetry.isAttached, isFalse);
      telemetry.detach();
      expect(telemetry.isAttached, isFalse);
    });

    testWidgets('attach/detach around pumped frames does not throw',
        (tester) async {
      // NOTE: this deliberately does NOT assert `frames > 0`. In a host
      // test the engine never reports raster timings, so
      // `addTimingsCallback` callbacks never fire for pumped frames —
      // that path is only observable on device in --profile (see the
      // runbook). What the host test pins is the aggregation itself
      // (above, via synthetic FrameTimings) and that attach/detach are
      // safe to call around real widget pumps.
      telemetry.attach();
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('telemetry probe'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      telemetry.detach();
      expect(telemetry.isAttached, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('FrameTelemetryOverlay', () {
    testWidgets('pumps in debug and shows live counters', (tester) async {
      telemetry.ingest(_timing(startUs: 0, buildUs: 20000, rasterUs: 5000));
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [FrameTelemetryOverlay()],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('frames 1'), findsOneWidget);
      expect(find.textContaining('dropped 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
