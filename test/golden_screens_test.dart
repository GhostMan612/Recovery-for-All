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

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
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
  /// bounded pumps only (see the file doc comment).
  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen, {
    required double scale,
    Brightness brightness = Brightness.dark,
  }) async {
    setSurface(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppColors.themeDataFor(
            const ThemePreference(),
            brightness,
          ),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: screen,
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 8);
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
        await pumpScreen(
          tester,
          SettingsScreen(database: db),
          scale: scale,
        );
        try {
          // Wait out the branded loader, then scroll the palette cards
          // into the captured viewport.
          await pumpUntil(
            tester,
            () => find.text('Midnight Slate').evaluate().isNotEmpty,
          );
          await tester.ensureVisible(find.text('Midnight Slate'));
          await pumpFrames(tester);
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
      await pumpScreen(
        tester,
        AvatarDresserScreen(initialPet: _testPet()),
        scale: 1.0,
      );
      try {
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
      await pumpFrames(tester, frames: 8);
      await expectLater(
        find.byType(AvatarVisualLayer),
        matchesGoldenFile('goldens/avatar_visual_layer.png'),
      );
    });
  });

  group('Dashboard + SkyCrown', () {
    testWidgets('DashboardScreen', (tester) async {
      RecoveryPetService.bindDatabase(db);
      await pumpScreen(
        tester,
        DashboardScreen(database: db),
        scale: 1.0,
        brightness: Brightness.light,
      );
      try {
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
      await pumpFrames(tester);
      await expectLater(
        find.byType(SkyCrown),
        matchesGoldenFile('goldens/sky_crown.png'),
      );
    });
  });

  group('ConstellationScreen', () {
    testWidgets('renders', (tester) async {
      await pumpScreen(
        tester,
        ConstellationScreen(database: db),
        scale: 1.0,
      );
      try {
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
      // A 60 s boot delay holds the splash on screen; the 900 ms fade is
      // captured part-way through by the bounded pumps in pumpScreen.
      await pumpScreen(
        tester,
        SplashScreen(
          database: db,
          bootDelay: const Duration(seconds: 60),
        ),
        scale: 1.0,
      );
      try {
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
