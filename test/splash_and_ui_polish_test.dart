// test/splash_and_ui_polish_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/motion/app_motion.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/daily_motivation_screen.dart';
import 'package:recovery_for_all/screens/onboarding_screen.dart';
import 'package:recovery_for_all/screens/settings_screen.dart';
import 'package:recovery_for_all/screens/splash_screen.dart';
import 'package:recovery_for_all/widgets/app_primitives.dart';
import 'package:recovery_for_all/widgets/celestial_artwork.dart';

import 'bounded_pump.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform({});
    AppMotion.debugReset();
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    AppMotion.debugReset();
    await db.close();
  });

  group('SplashScreen visual & lifecycle polish', () {
    testWidgets('renders compass crest, slogan and loading status cleanly',
        (tester) async {
      for (final b in Brightness.values) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppColors.themeDataFor(const ThemePreference(), b),
              home: SplashScreen(
                database: db,
                bootDelay: const Duration(seconds: 30),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(CelestialCompassEmblem), findsOneWidget);
        expect(find.text('Recovery for All'), findsOneWidget);
        expect(find.text('The path you build.'), findsOneWidget);
        expect(find.textContaining('Opening your local sanctuary'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Dispose cleanly before timer finishes to verify no pending Timer leak.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });

  group('OnboardingScreen welcome & multi-scale safety', () {
    testWidgets('renders compass emblem and step bar at 320x568 with 2.0x text',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568) * 3.0;
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppColors.themeDataFor(
            const ThemePreference(),
            Brightness.dark,
          ),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
            child: OnboardingScreen(
              database: db,
              onOnboardingComplete: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(CelestialCompassEmblem), findsOneWidget);
      expect(find.text('The Path You Build.'), findsOneWidget);
      expect(find.text('Step 1 of 7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('DailyMotivationScreen atmosphere & card framing', () {
    testWidgets('renders quote sanctuary card cleanly in light and dark',
        (tester) async {
      for (final b in Brightness.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppColors.themeDataFor(const ThemePreference(), b),
            home: const DailyMotivationScreen(),
          ),
        );
        await tester.pump();

        expect(find.byType(CelestialCompassEmblem), findsOneWidget);
        expect(find.textContaining('Prev'), findsOneWidget);
        expect(find.textContaining('Next'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('SettingsScreen appearance studio & reduce motion toggle', () {
    testWidgets('renders 3 palette cards and toggles reduce motion',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppColors.themeDataFor(
              const ThemePreference(),
              Brightness.dark,
            ),
            home: SettingsScreen(database: db),
          ),
        ),
      );

      // Initial frame shows branded loader before profile read finishes.
      expect(find.byType(AppScreenLoader), findsOneWidget);

      // Bounded pump, NOT pumpAndSettle (P16): SettingsScreen mounts
      // AppScreenLoader (branded loader, asserted above) while the profile
      // read finishes, and its pulse/shimmer repeat forever.
      await pumpUntil(
        tester,
        () => find.text('Midnight Slate').evaluate().isNotEmpty,
      );

      expect(find.text('Midnight Slate'), findsOneWidget);
      expect(find.text('Deep Forest'), findsOneWidget);
      expect(find.text('OLED Pitch'), findsOneWidget);
      expect(find.text('Reduce motion'), findsOneWidget);
      expect(AppMotion.userReduceMotion.value, isFalse);

      // Scroll to and toggle Reduce motion switch.
      final reduceSwitch = find.text('Reduce motion');
      await tester.ensureVisible(reduceSwitch);
      await tester.tap(reduceSwitch);
      // Loader is gone by now; only the switch animation needs frames.
      await pumpFrames(tester);
      expect(AppMotion.userReduceMotion.value, isTrue);

      // Switch palette to Deep Forest via palette card.
      await tester.ensureVisible(find.text('Deep Forest'));
      await tester.tap(find.text('Deep Forest'));
      await pumpFrames(tester);

      expect(tester.takeException(), isNull);
    });
  });
}
