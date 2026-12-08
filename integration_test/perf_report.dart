// integration_test/perf_report.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// P19 (X-M19) — device-perf report helper for the integration-test harness.
//
// Records per-frame build/raster/total durations during a traced user action
// and renders them as a p95 JSON report in the D15 (QA v1.2 QA-M15) shape:
// the eight D15 fields verbatim at the top level, plus one additive `frames`
// object carrying the frame statistics.
//
// RECORD-ONLY. This helper asserts no threshold and invents no baseline:
// Pack 8 says "never treat generic benchmark ranges as facts about your app"
// and "record your own baseline on target hardware". The 16.6 ms budget is
// reported against (missed_budget_count) but never gated on — no Moto G
// baseline exists yet, so there is nothing honest to gate against.
// `status: pass` in the report means "the harness ran and produced this
// report", not "the frames were fast enough".
//
// Environment values come from --dart-define so the same test binary works
// on host and on device:
//   RFA_GIT_SHA       full SHA of the source the build came from (null when unset)
//   RFA_DEVICE_MODEL  e.g. "Moto G 2025" (defaults to the OS name)
//   RFA_ANDROID_API   e.g. "36" (null when unset / not Android)

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:path_provider/path_provider.dart';

/// One 60 Hz vsync interval, the frame budget the report counts against.
/// Same value as `FrameTelemetry.defaultBudgetMs` (P6 / X-M6).
const double perfFrameBudgetMs = 16.6;

/// Nearest-rank percentile over an ascending-sorted list of milliseconds.
///
/// Returns null for an empty list. [p] is 0..100. Nearest-rank, not
/// interpolated: for n frames, p95 is the value at index ceil(0.95 * n) - 1,
/// so with 7 frames p95 is the worst frame — the report always carries
/// `frame_count`, so a reader can see how thin that is.
double? percentileMs(List<double> sortedMs, double p) {
  if (sortedMs.isEmpty) return null;
  final n = sortedMs.length;
  var rank = (p / 100.0 * n).ceil() - 1;
  if (rank < 0) rank = 0;
  if (rank >= n) rank = n - 1;
  return sortedMs[rank];
}

/// Summary statistics for one list of frame durations (build, raster, or
/// total). All times are milliseconds; nulls mean "no frames recorded",
/// never zero — a zero would read as a measured instant frame.
Map<String, Object?> summarizeDurations(
  List<Duration> durations, {
  double budgetMs = perfFrameBudgetMs,
}) {
  final ms = durations.map((d) => d.inMicroseconds / 1000.0).toList()..sort();
  final count = ms.length;
  double? average;
  if (count > 0) {
    var total = 0.0;
    for (final v in ms) {
      total += v;
    }
    average = total / count;
  }
  var missed = 0;
  for (final v in ms) {
    if (v > budgetMs) missed++;
  }
  return <String, Object?>{
    'count': count,
    'average_ms': average,
    'p50_ms': percentileMs(ms, 50),
    'p90_ms': percentileMs(ms, 90),
    'p95_ms': percentileMs(ms, 95),
    'p99_ms': percentileMs(ms, 99),
    'worst_ms': count == 0 ? null : ms.last,
    'missed_budget_count': missed,
  };
}

/// Collects `FrameTiming`s via the scheduler timings callback for the
/// duration of a traced action. Independent of the VM-service timeline
/// (`traceAction`): if the timeline is unavailable, the p95 report is
/// still produced from these timings.
class FrameTimingCollector {
  final List<FrameTiming> _timings = [];
  bool _attached = false;

  List<FrameTiming> get timings => List.unmodifiable(_timings);

  void start() {
    if (_attached) return;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _attached = true;
  }

  void stop() {
    if (!_attached) return;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _attached = false;
  }

  void _onTimings(List<FrameTiming> timings) => _timings.addAll(timings);
}

/// Builds the perf report: the eight D15 fields verbatim, plus the additive
/// `frames` object. `cold_start_ms` / `peak_rss_mb` are null — this harness
/// does not measure them (cold start is `tools/adb_smoke.sh`); null, never
/// an invented number.
Map<String, Object?> buildPerfReport({
  required String suiteName,
  required String action,
  required List<FrameTiming> timings,
  required bool timelineCaptured,
  String? timelineReportKey,
}) {
  final gitSha = const String.fromEnvironment('RFA_GIT_SHA', defaultValue: '');
  final deviceModel = const String.fromEnvironment(
    'RFA_DEVICE_MODEL',
    defaultValue: '',
  );
  final androidApi = const String.fromEnvironment(
    'RFA_ANDROID_API',
    defaultValue: '',
  );
  return <String, Object?>{
    'timestamp_utc': DateTime.now().toUtc().toIso8601String(),
    'suite_name': suiteName,
    // No dart-define on a device run: the OS name, not a model — the
    // operator passes the real model (see integration_test/README.md).
    'device_model': deviceModel.isEmpty
        ? Platform.operatingSystem
        : deviceModel,
    'android_api': int.tryParse(androidApi),
    'git_sha': gitSha.isEmpty ? null : gitSha,
    'cold_start_ms': null,
    'peak_rss_mb': null,
    // "pass" means the harness ran and produced this report. It asserts
    // nothing about frame budgets — see the file header.
    'status': 'pass',
    'frames': <String, Object?>{
      'action': action,
      'frames_recorded': timings.isNotEmpty,
      'frame_count': timings.length,
      'budget_ms': perfFrameBudgetMs,
      'build_ms': summarizeDurations(
        timings.map((t) => t.buildDuration).toList(),
      ),
      'raster_ms': summarizeDurations(
        timings.map((t) => t.rasterDuration).toList(),
      ),
      'total_ms': summarizeDurations(timings.map((t) => t.totalSpan).toList()),
      'timeline_report_key': timelineReportKey,
      'timeline_captured': timelineCaptured,
      'notes':
          'Record-only harness (X-M19). No threshold asserted; no '
          'device baseline exists. Host-run timings are not device timings. '
          'Cold start is measured by tools/adb_smoke.sh, not here.',
    },
  };
}

/// Best-effort report write. Preferred: the app documents directory (works
/// on device). Fallback: `build/<fileName>` relative to the package root
/// (works on host `flutter test` runs, where the documents channel is
/// unimplemented). Returns the path written, or null when neither worked —
/// the caller always prints the JSON too, so the report is never lost to a
/// failed write.
Future<String?> writeReportFile(String json, String fileName) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(json);
    return file.path;
  } on Object catch (e) {
    debugPrint('[perf-report] documents-dir write failed: $e');
  }
  try {
    final file = File('build/$fileName');
    await file.create(recursive: true);
    await file.writeAsString(json);
    return file.path;
  } on Object catch (e) {
    debugPrint('[perf-report] build-dir write failed: $e');
    return null;
  }
}

/// Pretty-encodes a report map. Kept here so the drive test and any future
/// harness share one encoding (2-space indent, matching the D15 run files).
String encodeReport(Map<String, Object?> report) =>
    const JsonEncoder.withIndent('  ').convert(report);
