// integration_test/dashboard_perf_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// P19 (X-M19) — dashboard-load device-perf harness.
//
// Traces ONE representative user action (dashboard load: initial pump plus
// bounded settle pumps) with the integration binding's VM timeline AND a
// SchedulerBinding frame-timings collector, then writes a p95 JSON report
// via perf_report.dart (D15 / QA-M15 shape).
//
// What this harness DOES:
//   * pumps the REAL DashboardScreen (in-memory DB, static dashboard-data
//     notifier — the same seams test/dashboard_navigation_test.dart uses),
//     so the traced frames are the shell's, not a stub's;
//   * records build/raster/total frame times and renders p50/p90/p95/p99;
//   * hands the report to the driver via binding.reportData (lands in
//     build/integration_response_data.json under `flutter drive`), prints
//     it, and best-effort writes it to a file.
//
// What it does NOT do (deliberately):
//   * assert any frame-time threshold — no Moto G baseline exists, and
//     Pack 8 forbids treating generic budgets as facts about this app;
//   * measure cold start (process launch) — that is tools/adb_smoke.sh;
//   * run in the CI gates — `flutter test` only runs test/; run this on a
//     device (see integration_test/README.md) or on host as a smoke check.
//
// Host vs device: on Android/iOS the app's real platform channels are used.
// Anywhere else (host `flutter test`) the in-memory prefs + test secure
// storage fakes are installed, mirroring the shell widget test — the host
// run proves the harness executes and the report pipeline works; its
// timings are NOT device timings.

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'package:recovery_for_all/core/motion/app_motion.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/dashboard_screen.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/dashboard_sections.dart';

import '../test/prefs_test_helper.dart';
import 'perf_report.dart';

/// The shell's data provider, pinned to a canned ready state — copied from
/// test/dashboard_navigation_test.dart, same rationale: the REAL
/// `DashboardDataNotifier.build()` subscribes to a live Drift watch stream,
/// which wedged CI teardown twice; nothing under test here (the shell's
/// load frames) depends on how the pet snapshot ARRIVES, only on what it
/// contains.
class _PerfDashboardDataNotifier extends DashboardDataNotifier {
  final RecoveryPet _pet;

  _PerfDashboardDataNotifier(this._pet);

  @override
  DashboardDataState build() =>
      DashboardDataState(pet: _pet, loading: false);

  @override
  Future<void> refreshPet() async {}

  @override
  Future<void> refreshProfile() async {}

  @override
  Future<void> setPet(RecoveryPet pet) async {}

  @override
  Future<void> setRaid(ActiveRaid raid) async {}
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('dashboard perf harness (X-M19)', () {
    late RecoveryDatabase db;
    RecoveryDatabase? previousDb;

    setUp(() async {
      db = RecoveryDatabase.forTesting(
        NativeDatabase.memory() as QueryExecutor,
      );
      previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      // Host-only fakes (see file header): on device the real channels run.
      if (!Platform.isAndroid && !Platform.isIOS) {
        setMockPrefsValues({});
        FlutterSecureStoragePlatform.instance =
            TestFlutterSecureStoragePlatform({});
      }
      AppMotion.debugReset();
    });

    tearDown(() async {
      AppMotion.debugReset();
      RecoveryPetService.bindDatabase(previousDb);
      // Backstop for a body that threw before reaching disposeShell;
      // closing an already-closed database throws, hence the guard.
      try {
        await db.close();
      } on Object {
        // Already closed by the test body.
      }
    });

    /// Pumps the REAL shell (same seams as the #75 shell test) and waits
    /// for the load with bounded pumps, NOT pumpAndSettle: the Companion
    /// tab's AvatarVisualLayer runs a continuous sprite/Lottie loop, so
    /// there is no settled frame and pumpAndSettle only times out (P16).
    Future<void> pumpShell(WidgetTester tester) async {
      // Phone-width surface: at the default 800dp test surface the shell
      // renders a NavigationRail, not a NavigationBar.
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // A real pet row mapped through the real service mapper, so the
      // shell renders against an actual pet rather than a null placeholder.
      final pet = RecoveryPetService.petFromRow(
        RecoveryPetRow(
          id: 'active_pet',
          name: 'Ash',
          speciesOrStyle: 'wolf',
          energy: 100,
          bond: 10,
          mood: 'content',
          sparks: 5,
          unlockedItems: '[]',
          equippedOutfit: '[]',
          lastFedAt: 0,
          createdAt: 0,
          equippedSlotsJson: '[]',
          pathLevel: 1,
          pathXp: 0,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            dashboardDataProvider.overrideWith(
              () => _PerfDashboardDataNotifier(pet),
            ),
          ],
          child: MaterialApp(
            theme: AppColors.themeDataFor(
              const ThemePreference(),
              Brightness.light,
            ),
            home: DashboardScreen(database: db),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    /// Unmounts the shell and only then closes the database, at the end of
    /// the test body. Unmounting first cancels every provider subscription
    /// the shell held; the close then has nothing left to wait on. The
    /// close is plain — no `.timeout()`: a `Future.timeout` timer runs on
    /// the test's fake clock, so without a later pump its 10 seconds never
    /// elapse and the backstop itself becomes the hang.
    Future<void> disposeShell(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      try {
        await db.close();
      } on Object catch (e) {
        debugPrint('[perf-harness] db.close() failed: $e');
      }
    }

    testWidgets('dashboard load records a p95 frame report', (tester) async {
      final collector = FrameTimingCollector()..start();
      var timelineCaptured = false;
      var loaded = false;

      Future<void> load() async {
        await pumpShell(tester);
        loaded = true;
      }

      try {
        // The raw VM timeline is a bonus artifact (it lands in
        // build/integration_response_data.json under `flutter drive`).
        // It needs a VM-service connection — `flutter drive` without
        // --no-dds, or a host run without one, fails here — so the
        // failure is recorded, not fatal: the timings collector is
        // independent of it and the p95 report is still produced.
        await binding.traceAction(load, reportKey: 'dashboard_load_timeline');
        timelineCaptured = true;
      } on Object catch (e) {
        if (!loaded) {
          // enableTimeline failed before the action ran: load without it.
          debugPrint(
            '[perf-harness] traceAction unavailable, loading without a '
            'VM timeline: $e',
          );
          await load();
        } else {
          // The load itself failed — do not mask it as a timeline miss.
          rethrow;
        }
      } finally {
        collector.stop();
      }

      // Load proof: the shell rendered. Not a threshold — the frames are
      // recorded, never gated.
      expect(
        find.byType(NavigationBar),
        findsOneWidget,
        reason: 'dashboard shell did not render',
      );
      expect(
        find.byType(SkyCrown).hitTestable(),
        findsOneWidget,
        reason: 'the Path body must be the visible one on open',
      );

      final report = buildPerfReport(
        suiteName: 'dashboard-perf',
        action: 'dashboard_load',
        timings: collector.timings,
        timelineCaptured: timelineCaptured,
        timelineReportKey: 'dashboard_load_timeline',
      );
      binding.reportData ??= <String, dynamic>{};
      binding.reportData!['dashboard_perf_report'] = report;
      final reportJson = encodeReport(report);
      debugPrint('[perf-harness] dashboard_perf_report: $reportJson');
      final reportPath = await writeReportFile(
        reportJson,
        'dashboard_perf_report.json',
      );
      debugPrint(
        '[perf-harness] report file: ${reportPath ?? 'not written (see printed JSON)'}',
      );

      // Shape assertions only: the report exists and carries the D15
      // fields. Frame counts are recorded, never gated — a host run may
      // legitimately record zero timings.
      expect(report['suite_name'], 'dashboard-perf');
      expect(report['status'], 'pass');
      expect((report['frames'] as Map)['action'], 'dashboard_load');
      expect(jsonDecode(reportJson), isA<Map<String, dynamic>>());

      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
