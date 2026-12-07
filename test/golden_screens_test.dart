// test/golden_screens_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Visual goldens (P17, X-M17) — the first pixel coverage in the repo.
//
// Baselines live in `test/goldens/` and are committed. Regenerate them
// deliberately with `flutter test --update-goldens` after an intentional
// visual change; never blindly accept a diff.
//
// BASELINE CAVEATS (recorded, not hidden):
// - `flutter_test` renders text with the bundled Ahem font, not the
//   device/system font, so these goldens pin layout, composition, and
//   palette — not device typography. A golden passing here does not prove
//   the same pixels on a phone; a device screenshot pass is still the
//   typography check.
// - Screens with repeating animations (Constellation twinkle, AvatarVisual
//   Lottie aura, Splash fade) are captured after a FIXED number of bounded
//   pumps, so the captured frame is deterministic under the fake clock.
//   Never `pumpAndSettle` here — those screens never settle.
// - The CI job that runs these goldens is a WORKFLOW change and is NOT
//   part of this lane: harness + baselines + tests only. See the lane
//   report for the coordinator's workflow-patch follow-up.
//
// DETERMINISM, TWO CLOCKS (PR #130, Wave 2 test-hygiene lane — read this
// before touching the pump sequence; the previous version of this comment
// claimed fixed pumps made the captures deterministic, and CI run
// 47745321220 proved that claim wrong with three pixel-diff failures
// that pass locally):
//
// 1. Fake clock (animation phase). The captures are phase-sensitive to a
//    single 100 ms step: the splash at 700 ms instead of 800 ms fails at
//    99.98%. So every capture is pinned to one EXACT fake time with
//    `pumpToElapsed` (see `bounded_pump.dart`), and waits for loaded
//    state use zero-duration pumps (`pumpUntilZero`) so the wait cannot
//    move the capture time. Capture times, measured from `pumpWidget`:
//    settings 1400 ms, everything else 800 ms, SkyCrown 500 ms.
//
// 2. Real clock (engine asset loads). Image bytes are decoded on the
//    engine thread and only delivered on a real event-loop turn, which
//    `tester.pump` never takes — so whether a background `Image.asset`
//    has decoded by capture time depends on machine speed and load, not
//    on the pump count. The committed baselines encode the FULL photo
//    backgrounds, so each test that needs one must reproduce exactly
//    that decode before its screen pumps:
//      * the screen's [MediaQuery] carries the REAL surface size (see
//        `pumpScreen`): `ThemedBackground`'s P21 bounded decode derives
//        cacheWidth/cacheHeight from it, and the old textScaler-only
//        `MediaQueryData` reported `Size.zero`, clamping the decode to
//        1x1 — a flat averaged colour where the baseline has the photo.
//        That single defect is the whole of PR #130's golden failures
//        (splash 94.58%, dresser 62.53%, settings 2.0x 56.94% in CI run
//        47755887331; reproduced locally bit-for-bit, and unchanged by
//        the previous agent's pump-timing fix because the pixels were
//        never a timing problem).
//      * the photo is warmed with `precacheGoldenAsset` BEFORE the
//        screen pumps, as the exact [ResizeImage] the widget requests
//        (resize dimensions are part of the image-cache key — warming
//        the bare asset warms a different entry and changes nothing).
//      * assets that must stay UNLOADED in a baseline (the splash's app
//        icon, the dashboard's dawn background) are never warmed, and
//        are warmed by nothing else either: their load chains only start
//        when their screen pumps, and no real turn happens between that
//        pump and the capture. Do NOT "fix" a cold baseline by warming
//        it — that is exactly the failure above.
//    The Lottie compositions are small asset bytes delivered as
//    microtasks, so they mount during the pumps at a deterministic fake
//    time; the tests assert their presence (`findsNWidgets(2)` — the
//    default-equipped aura + the mood underlay for the starter pet)
//    so a load failure is loud instead of a golden diff.
//
//    Load states the committed baselines encode (all photo backgrounds
//    PRESENT where the screen has one, at the full P21 decode size):
//      settings 1.0x   night JPG ABSENT (first test; decode had not run)
//      settings 2.0x   night JPG PRESENT (precached, resized)
//      avatar_dresser  night JPG PRESENT (precached, resized); aura+mood
//                      Lotties present
//      avatar_visual   no background image; aura+mood Lotties present
//      dashboard       dawn JPG ABSENT (warming it breaks the baseline)
//      sky_crown       no background image
//      constellation   no ThemedBackground, no background image
//      splash          night JPG PRESENT (precached, resized); app icon
//                      ABSENT

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/providers.dart' show databaseProvider;
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/avatar_dresser_screen.dart';
import 'package:recovery_for_all/screens/constellation_screen.dart';
import 'package:recovery_for_all/screens/dashboard_screen.dart';
import 'package:recovery_for_all/screens/settings_screen.dart';
import 'package:recovery_for_all/screens/splash_screen.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/app_primitives.dart';
import 'package:recovery_for_all/widgets/avatar_visual_layer.dart';
import 'package:recovery_for_all/widgets/dashboard_sections.dart';
import 'package:recovery_for_all/screens/constellation_canvas_3d.dart';

import 'bounded_pump.dart';

RecoveryPet _testPet({int sparks = 120, String name = 'Ash'}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return RecoveryPetService.petFromRow(RecoveryPetRow(
    id: 'active_pet',
    name: name,
    speciesOrStyle: 'wolf',
    energy: 80,
    bond: 40,
    mood: 'content',
    sparks: sparks,
    unlockedItems: '[]',
    equippedOutfit: '[]',
    lastFedAt: now,
    createdAt: now,
    equippedSlotsJson: '[]',
    pathLevel: 1,
    pathXp: 0,
  ));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  /// Fixed phone surface for every golden: 390x844 logical at 3x.
  void setSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3.0, 844 * 3.0);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// Pumps [screen] inside the real provider scope at [scale], with
  /// bounded pumps only (see the file doc comment). Returns the fake-clock
  /// reading taken right after `pumpWidget` — the anchor every capture
  /// time is measured from (`pumpToElapsed`).
  ///
  /// [precacheAssets] lists the image assets the committed baseline was
  /// captured WITH (see the file doc comment's load-state table). They are
  /// warmed with [precacheGoldenAsset] BEFORE the screen pumps, so the
  /// warm cannot also load an asset the baseline captured WITHOUT. An
  /// asset absent from this list stays unloaded: its load chain only
  /// starts when the screen pumps, and no real turn happens before the
  /// capture.
  Future<DateTime> pumpScreen(
    WidgetTester tester,
    Widget screen, {
    required double scale,
    Brightness brightness = Brightness.dark,
    List<String> precacheAssets = const [],
  }) async {
    setSurface(tester);
    for (final asset in precacheAssets) {
      await precacheGoldenAsset(tester, asset);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppColors.themeDataFor(
            const ThemePreference(),
            brightness,
          ),
          home: MediaQuery(
            // REAL size + devicePixelRatio from the golden surface, not a
            // textScaler-only MediaQueryData: ThemedBackground's P21
            // bounded decode derives cacheWidth/cacheHeight from these,
            // and the old size-zero MediaQuery clamped the background
            // decode to 1x1 (flat averaged colour) — the whole of PR
            // #130's golden failures. See bounded_pump.dart.
            data: MediaQueryData(
              size: tester.view.physicalSize /
                  tester.view.devicePixelRatio,
              devicePixelRatio: tester.view.devicePixelRatio,
              textScaler: TextScaler.linear(scale),
            ),
            child: screen,
          ),
        ),
      ),
    );
    final anchor = tester.binding.clock.now();
    await pumpFrames(tester, frames: 8);
    return anchor;
  }

  /// Unmounts the pumped tree before `tearDown` closes the DB (Drift watch
  /// streams; see `theme_matrix_test.dart`).
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('SettingsScreen theme matrix', () {
    for (final scale in <double>[1.0, 2.0]) {
      testWidgets('palette at ${scale}x', (tester) async {
        // Load state differs by scale in the committed baselines (see the
        // file doc comment): the 1.0x baseline was captured with the night
        // background still undecoded, the 2.0x baseline with it decoded.
        // Warm only the 2.0x run; warming 1.0x breaks it (66% diff).
        final anchor = await pumpScreen(
          tester,
          SettingsScreen(database: db),
          scale: scale,
          precacheAssets: scale == 2.0
              ? const ['assets/images/bg_celestial_night.jpg']
              : const [],
        );
        try {
          // Wait out the branded loader with zero-duration pumps, so the
          // wait cannot move the capture time, then scroll the palette
          // cards into the captured viewport and pin the capture to the
          // exact fake time the baseline was taken at (1400 ms).
          await pumpUntilZero(
            tester,
            () => find.text('Midnight Slate').evaluate().isNotEmpty,
          );
          await pumpZeroFrames(tester);
          await tester.ensureVisible(find.text('Midnight Slate'));
          await pumpToElapsed(
            tester,
            anchor,
            const Duration(milliseconds: 1400),
          );
          await expectLater(
            find.byType(SettingsScreen),
            matchesGoldenFile(
              'goldens/settings_palette_${scale}x.png',
            ),
          );
        } finally {
          await unmount(tester);
        }
      });
    }
  });

  group('AvatarDresser + AvatarVisualLayer', () {
    testWidgets('AvatarDresserScreen at 1.0x', (tester) async {
      // Baseline has the night background decoded (see the file doc
      // comment), so warm it before pumping. The aura + mood Lotties
      // mount during the pumps (small asset bytes arrive as microtasks);
      // assert they are there rather than letting a missing loop surface
      // as a golden diff.
      final anchor = await pumpScreen(
        tester,
        AvatarDresserScreen(initialPet: _testPet()),
        scale: 1.0,
        precacheAssets: const ['assets/images/bg_celestial_night.jpg'],
      );
      try {
        expect(
          find.byType(Lottie),
          findsNWidgets(2),
          reason: 'aura + mood Lottie loops must be mounted before capture',
        );
        await pumpToElapsed(
          tester,
          anchor,
          const Duration(milliseconds: 800),
        );
        await expectLater(
          find.byType(AvatarDresserScreen),
          matchesGoldenFile('goldens/avatar_dresser.png'),
        );
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('AvatarVisualLayer standalone', (tester) async {
      setSurface(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppColors.themeDataFor(
            const ThemePreference(),
            Brightness.dark,
          ),
          home: Scaffold(
            body: Center(
              child: AvatarVisualLayer(pet: _testPet(), size: 320),
            ),
          ),
        ),
      );
      final anchor = tester.binding.clock.now();
      await pumpFrames(tester, frames: 8);
      expect(
        find.byType(Lottie),
        findsNWidgets(2),
        reason: 'aura + mood Lottie loops must be mounted before capture',
      );
      await pumpToElapsed(
        tester,
        anchor,
        const Duration(milliseconds: 800),
      );
      await expectLater(
        find.byType(AvatarVisualLayer),
        matchesGoldenFile('goldens/avatar_visual_layer.png'),
      );
    });
  });

  group('Dashboard + SkyCrown', () {
    testWidgets('DashboardScreen', (tester) async {
      RecoveryPetService.bindDatabase(db);
      final anchor = await pumpScreen(
        tester,
        DashboardScreen(database: db),
        scale: 1.0,
        brightness: Brightness.light,
      );
      try {
        // Capture the LOADED dashboard, never the skeleton: the branded
        // loader is gone and the app bar title is up. Zero-duration
        // pumps, so the wait cannot move the capture time; then pin the
        // capture to the exact fake time the baseline was taken at.
        // (With the libsqlite3.so symlink missing, the Drift open can
        // never succeed and this wait times out loudly instead of
        // capturing the skeleton — that is an environment failure, not a
        // golden failure. See the lane report.)
        //
        // Deliberately NOT waited on: the meeting spotlight. Its future
        // reads the file-backed meeting cache (`path_provider` + dart:io),
        // which never completes inside a widget test — the spotlight
        // still shows "Checking today's meetings…" after +2000 ms of
        // fake time. The committed baseline was captured with it waiting,
        // so waiting for it here would time out, not settle.
        await pumpUntilZero(
          tester,
          () =>
              find.byType(AppScreenLoader).evaluate().isEmpty &&
              find.textContaining('Welcome').evaluate().isNotEmpty,
        );
        await pumpZeroFrames(tester);
        await pumpToElapsed(
          tester,
          anchor,
          const Duration(milliseconds: 800),
        );
        await expectLater(
          find.byType(DashboardScreen),
          matchesGoldenFile('goldens/dashboard.png'),
        );
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('SkyCrown standalone', (tester) async {
      setSurface(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppColors.themeDataFor(
            const ThemePreference(),
            Brightness.dark,
          ),
          home: Scaffold(
            body: Center(
              child: SkyCrown(
                nodes: [
                  ConstellationNode3D(
                    id: 'n1',
                    title: 'First Step',
                    category: 'spiritual',
                    timestamp: DateTime(2026, 1, 1),
                    x: 0.2,
                    y: 0.3,
                    z: 0.0,
                  ),
                  ConstellationNode3D(
                    id: 'n2',
                    title: 'Thirty Days',
                    category: 'milestone',
                    timestamp: DateTime(2026, 2, 1),
                    x: 0.6,
                    y: 0.5,
                    z: 0.2,
                  ),
                ],
                skyName: 'Morning Sky',
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      final anchor = tester.binding.clock.now();
      await pumpFrames(tester);
      await pumpToElapsed(
        tester,
        anchor,
        const Duration(milliseconds: 500),
      );
      await expectLater(
        find.byType(SkyCrown),
        matchesGoldenFile('goldens/sky_crown.png'),
      );
    });
  });

  group('ConstellationScreen', () {
    testWidgets('renders', (tester) async {
      // No ThemedBackground here, so no background image can load or
      // fail to load; the capture only needs the exact fake-time pin.
      final anchor = await pumpScreen(
        tester,
        ConstellationScreen(database: db),
        scale: 1.0,
      );
      try {
        await pumpToElapsed(
          tester,
          anchor,
          const Duration(milliseconds: 800),
        );
        await expectLater(
          find.byType(ConstellationScreen),
          matchesGoldenFile('goldens/constellation.png'),
        );
      } finally {
        await unmount(tester);
      }
    });
  });

  group('SplashScreen', () {
    testWidgets('renders mid-fade', (tester) async {
      // A 60 s boot delay holds the splash on screen. The 900 ms fade is
      // captured part-way through: at the pinned 800 ms the fade is at
      // easeOutCubic(800/900) — the "mid-fade" the test name means.
      //
      // The baseline has the night background decoded but the app-icon
      // emblem core NOT decoded (see the file doc comment), so warm only
      // the background, before pumping: warming after the pump would
      // also warm the icon and break the baseline by 2.39%.
      final anchor = await pumpScreen(
        tester,
        SplashScreen(
          database: db,
          bootDelay: const Duration(seconds: 60),
        ),
        scale: 1.0,
        precacheAssets: const ['assets/images/bg_celestial_night.jpg'],
      );
      try {
        await pumpToElapsed(
          tester,
          anchor,
          const Duration(milliseconds: 800),
        );
        await expectLater(
          find.byType(SplashScreen),
          matchesGoldenFile('goldens/splash.png'),
        );
      } finally {
        await unmount(tester);
      }
    });
  });
}
