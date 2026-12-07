// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/core/frame_telemetry.dart
//
// Frame telemetry (P6 / X-M6) — the measurement precondition for every
// other perf claim in the Dart/Flutter 10-pack audit. Without it, no
// frame-time number in the audit is measured; with it, P3/P4/P5/P7/P13/P24
// can be judged on device instead of on theory.
//
// Collects per-frame UI vs Raster durations from
// `SchedulerBinding.addTimingsCallback`, counts dropped frames against a
// 16.6 ms budget, and logs jank with the notes' corrected one-line
// `dev.log` form (the book's Pack 4 §2 snippet breaks the string literal
// across two lines, which is a Dart syntax error).
//
// Attached from `main.dart` in debug/profile builds only; release builds
// pay nothing. The overlay is debug-only. The export is a plain JSON
// snapshot — dev-only, never shipped or uploaded.

import 'dart:convert';
import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Frame-budget telemetry: UI vs Raster per frame, dropped-frame count.
///
/// Singleton; attach once from `main.dart`. All mutation happens on the UI
/// isolate inside the timings callback, so no synchronisation is needed.
class FrameTelemetry {
  FrameTelemetry._();

  static final FrameTelemetry instance = FrameTelemetry._();

  /// Default frame budget: one 60 Hz vsync interval.
  static const double defaultBudgetMs = 16.6;

  /// How many recent jank frames to keep for the dev export.
  static const int maxJankEvents = 120;

  double _budgetMs = defaultBudgetMs;
  bool _attached = false;

  int _frames = 0;
  int _dropped = 0;
  double _totalUiMs = 0.0;
  double _totalRasterMs = 0.0;
  double _worstUiMs = 0.0;
  double _worstRasterMs = 0.0;

  /// Recent over-budget frames, oldest first, capped at [maxJankEvents].
  final List<Map<String, double>> _recentJank = [];

  /// Notifies listeners (the debug overlay) whenever a timings batch lands.
  final ValueNotifier<int> version = ValueNotifier<int>(0);

  bool get isAttached => _attached;
  int get frames => _frames;
  int get droppedFrames => _dropped;
  double get budgetMs => _budgetMs;
  double get worstUiMs => _worstUiMs;
  double get worstRasterMs => _worstRasterMs;
  double get averageUiMs => _frames == 0 ? 0.0 : _totalUiMs / _frames;
  double get averageRasterMs => _frames == 0 ? 0.0 : _totalRasterMs / _frames;
  double get droppedPercent =>
      _frames == 0 ? 0.0 : _dropped / _frames * 100.0;
  List<Map<String, double>> get recentJank => List.unmodifiable(_recentJank);

  /// Registers the timings callback. Idempotent; safe to call twice.
  void attach({double budgetMs = defaultBudgetMs}) {
    if (_attached) return;
    _budgetMs = budgetMs;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _attached = true;
  }

  /// Unregisters the timings callback. Idempotent.
  void detach() {
    if (!_attached) return;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _attached = false;
  }

  /// Resets every counter. Does not detach.
  void reset() {
    _frames = 0;
    _dropped = 0;
    _totalUiMs = 0.0;
    _totalRasterMs = 0.0;
    _worstUiMs = 0.0;
    _worstRasterMs = 0.0;
    _recentJank.clear();
    version.value++;
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      ingest(t);
    }
    version.value++;
  }

  /// Records one frame. Split out of [_onTimings] so host tests can feed
  /// synthetic [FrameTiming]s without pumping frames.
  @visibleForTesting
  void ingest(FrameTiming timing) {
    final uiMs = timing.buildDuration.inMicroseconds / 1000.0;
    final rasterMs = timing.rasterDuration.inMicroseconds / 1000.0;
    final totalMs = timing.totalSpan.inMicroseconds / 1000.0;
    _frames++;
    _totalUiMs += uiMs;
    _totalRasterMs += rasterMs;
    if (uiMs > _worstUiMs) _worstUiMs = uiMs;
    if (rasterMs > _worstRasterMs) _worstRasterMs = rasterMs;
    if (totalMs > _budgetMs) {
      _dropped++;
      // Corrected one-line form (notes §21b): the book's printed snippet
      // breaks this string literal across two lines, which is a Dart
      // syntax error in a single-quoted string.
      dev.log('JANK ui=${uiMs.toStringAsFixed(1)}ms raster=${rasterMs.toStringAsFixed(1)}ms');
      _recentJank.add({'uiMs': uiMs, 'rasterMs': rasterMs, 'totalMs': totalMs});
      if (_recentJank.length > maxJankEvents) {
        _recentJank.removeAt(0);
      }
    }
  }

  /// Aggregate snapshot for the overlay and the dev export.
  Map<String, Object?> snapshot() => {
        'frames': _frames,
        'dropped': _dropped,
        'droppedPercent': droppedPercent,
        'averageUiMs': averageUiMs,
        'averageRasterMs': averageRasterMs,
        'worstUiMs': _worstUiMs,
        'worstRasterMs': _worstRasterMs,
        'budgetMs': _budgetMs,
      };

  /// Dev-only export: the aggregate snapshot plus the recent jank frames
  /// as a JSON string. Callers must gate on debug/profile; nothing in the
  /// app ships or uploads this.
  String exportJson() => jsonEncode({
        ...snapshot(),
        'recentJank': _recentJank,
      });

  /// Dev-only: dumps the export to the developer log (visible in DevTools
  /// Logging). Never called from release builds.
  void debugDump() {
    dev.log('FRAME_TELEMETRY ${exportJson()}');
  }
}

/// Debug-only live overlay: frames, dropped count, worst UI/Raster.
///
/// Rendered by `main.dart` above the navigator in debug builds only.
/// Pointer-transparent and excluded from semantics, so it can never
/// intercept a tap or be announced.
class FrameTelemetryOverlay extends StatefulWidget {
  const FrameTelemetryOverlay({super.key});

  @override
  State<FrameTelemetryOverlay> createState() => _FrameTelemetryOverlayState();
}

class _FrameTelemetryOverlayState extends State<FrameTelemetryOverlay> {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      top: 0,
      right: 0,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: ListenableBuilder(
            listenable: FrameTelemetry.instance.version,
            builder: (context, _) {
              final t = FrameTelemetry.instance;
              final dropped = t.droppedFrames;
              return Container(
                margin: const EdgeInsets.all(8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: dropped > 0
                        ? scheme.error.withValues(alpha: 0.6)
                        : scheme.outlineVariant,
                  ),
                ),
                child: Text(
                  'frames ${t.frames} · dropped $dropped '
                  '(${t.droppedPercent.toStringAsFixed(1)}%)\n'
                  'ui avg ${t.averageUiMs.toStringAsFixed(1)}ms '
                  'worst ${t.worstUiMs.toStringAsFixed(1)}ms\n'
                  'raster avg ${t.averageRasterMs.toStringAsFixed(1)}ms '
                  'worst ${t.worstRasterMs.toStringAsFixed(1)}ms',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 10,
                    fontFamily: 'monospace',
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
