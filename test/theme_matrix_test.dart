// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/theme_matrix_test.dart
//
// Phase 15. The existing dashboard tests loop `Brightness.values`, but always
// with the DEFAULT palette and always at the default 800x600 test surface.
// That leaves the two axes Phase 15 actually cares about unverified: the
// 3 palettes x 2 brightness matrix, and whether the cards survive the form
// factors and text scales a real phone actually produces.
//
// No goldens. These surfaces are animated, Lottie-backed and device-dependent,
// so a pixel baseline would be brittle and would fail for reasons that have
// nothing to do with the design system. Instead this asserts the two things
// that are objectively checkable: the schemes really are distinct where the
// engine promises they are, and nothing overflows at any supported size.
//
// Overflow is not asserted by inspecting a flag. A RenderFlex overflow is
// reported as a FlutterError, which the test binding records and rethrows, so
// `tester.takeException()` being null IS the overflow assertion.

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/constellation_canvas_3d.dart';
import 'package:recovery_for_all/screens/daily_reflection_screen.dart';
import 'package:recovery_for_all/screens/gratitude_entry_screen.dart';
import 'package:recovery_for_all/screens/sobriety_counter_screen.dart';
import 'package:recovery_for_all/screens/wellness_check_in_screen.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/dashboard_cards.dart';
import 'package:recovery_for_all/widgets/dashboard_sections.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The overflow-prone half of the dashboard: the fixed-aspect grid, the pinned
/// SOS rows, and the two full-width link rows.
Widget _surfaceUnderTest() {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const PledgeCard(pledged: false, onPledge: _noop),
      const SizedBox(height: 12),
      ToolGrid(
        title: 'Your Toolbox',
        editing: false,
        hidden: const {},
        onRestore: (_) {},
        onToggleEditing: () {},
        children: const [
          ToolCard(
            label: 'Meeting Finder',
            subtitle: 'Live and upcoming near you',
            icon: Icons.groups_outlined,
            onTap: _noop,
          ),
          ToolCard(
            label: 'Daily Reflection',
            subtitle: 'A few honest lines',
            icon: Icons.edit_note_outlined,
            onTap: _noop,
          ),
          ToolCard(
            label: '7th Tradition',
            subtitle: 'Contribute to the pot',
            icon: Icons.savings_outlined,
            onTap: _noop,
          ),
          ToolCard(
            label: 'Wellness Check-In',
            subtitle: 'Six dimensions',
            icon: Icons.favorite_outline,
            onTap: _noop,
          ),
        ],
      ),
      const SizedBox(height: 12),
      const SosTile(
        icon: Icons.phone_in_talk,
        color: Color(0xFFDC2626),
        title: 'Call 988',
        subtitle: 'Suicide & Crisis Lifeline · 24/7',
        onTap: _noop,
      ),
      const SosTile(
        icon: Icons.person_pin_circle,
        color: Color(0xFF2563EB),
        title: 'Call Sponsor',
        subtitle: 'Add in Settings',
        enabled: false,
        onTap: _noop,
      ),
      const SizedBox(height: 12),
      const SupportLinkRow(
        icon: Icons.qr_code_scanner,
        title: 'Fellowship Handshake',
        subtitle: 'QR connect, offline, private',
        onTap: _noop,
      ),
      const SizedBox(height: 12),
      CompanionSection(
        pet: _pet(),
        onTap: _noop,
        onCheckIn: _noop,
        onWalk: _noop,
        onOpen: _noop,
      ),
      const SizedBox(height: 12),
      SkyCrown(nodes: const [], skyName: 'Recovery for All', onTap: _noop),
    ],
  );
}

Future<void> _pumpAt(
  WidgetTester tester, {
  required AppTheme palette,
  required Brightness brightness,
  Size size = const Size(411, 731),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final theme =
      AppColors.themeDataFor(ThemePreference(palette: palette), brightness);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: SingleChildScrollView(child: _surfaceUnderTest()),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('Phase 15 theme matrix: 3 palettes x 2 brightness', () {
    testWidgets('every combination renders the dashboard surface cleanly',
        (tester) async {
      for (final palette in AppTheme.values) {
        for (final brightness in Brightness.values) {
          await _pumpAt(tester, palette: palette, brightness: brightness);
          expect(tester.takeException(), isNull,
              reason: '$palette / $brightness must render without overflow');
          expect(find.byType(ToolCard), findsNWidgets(4));
        }
      }
    });

    test('the three palettes are genuinely distinct in dark mode', () {
      // Guards `paletteFor` against silently ignoring its argument, which is
      // the failure this whole matrix exists to catch. Only asserted for dark,
      // where the engine copies each palette's own bgDeep into `surface`.
      final surfaces = AppTheme.values
          .map((p) => AppColors.schemeFor(
              AppColors.paletteFor(p), Brightness.dark).surface)
          .toList();
      expect(surfaces.toSet().length, AppTheme.values.length,
          reason: 'dark surfaces: $surfaces');
    });

    test('light and dark are different schemes for every palette', () {
      for (final p in AppTheme.values) {
        final light = AppColors.schemeFor(AppColors.paletteFor(p), Brightness.light);
        final dark = AppColors.schemeFor(AppColors.paletteFor(p), Brightness.dark);
        expect(light.surface, isNot(dark.surface),
            reason: '${p.name} must not render identically in both brightnesses');
      }
    });

    test('deepForest is distinguishable from the other two palettes', () {
      // Accent is the one token that survives into BOTH brightnesses.
      final accents = {
        for (final p in AppTheme.values)
          p: AppColors.paletteFor(p).accent,
      };
      expect(accents[AppTheme.deepForest],
          isNot(accents[AppTheme.midnightSlate]));
      expect(accents[AppTheme.deepForest], isNot(accents[AppTheme.oledPitch]));
    });

    // Light mode used to be generated from the seed accent alone, and
    // midnightSlate and oledPitch share one, so those two were
    // indistinguishable while light. `schemeFor` now derives the light
    // surface family from each palette, so all three differ in light too.
    test('all three palettes are genuinely distinct in light mode', () {
      final surfaces = AppTheme.values
          .map((p) => AppColors.schemeFor(
              AppColors.paletteFor(p), Brightness.light).surface)
          .toList();
      expect(surfaces.toSet().length, AppTheme.values.length,
          reason: 'light surfaces: $surfaces');
    });

    test('system mode follows the platform brightness in both directions', () {
      const system = ThemePreference(mode: AppThemeMode.system);
      expect(system.resolve(Brightness.light), Brightness.light);
      expect(system.resolve(Brightness.dark), Brightness.dark);

      // An explicit mode must ignore the platform entirely.
      expect(const ThemePreference(mode: AppThemeMode.dark).resolve(Brightness.light),
          Brightness.dark);
      expect(const ThemePreference(mode: AppThemeMode.light).resolve(Brightness.dark),
          Brightness.light);
    });
  });

  group('Phase 13 form factors and text scales', () {
    const sizes = <String, Size>{
      'small 320x568': Size(320, 568),
      'normal 411x731': Size(411, 731),
      'large 480x1000': Size(480, 1000),
      'landscape 731x411': Size(731, 411),
    };

    for (final entry in sizes.entries) {
      for (final scale in const [1.0, 1.5, 2.0]) {
        testWidgets('${entry.key} at ${scale}x text', (tester) async {
          await _pumpAt(
            tester,
            palette: AppTheme.midnightSlate,
            brightness: Brightness.dark,
            size: entry.value,
            textScale: scale,
          );
          expect(tester.takeException(), isNull,
              reason: 'overflow at ${entry.key} / ${scale}x');
          // The grid must still be laid out, not silently dropped.
          expect(find.byType(ToolCard), findsNWidgets(4));
        });
      }
    }
  });

  // The matrix above only ever pumps the dashboard subset (PledgeCard,
  // ToolGrid, SosTile, SupportLinkRow, CompanionSection, SkyCrown). The
  // audit's UI/UX item 13 names the gap: dashboard/meeting-map/journal/
  // settings/onboarding at 1.5x/2.0x had no matrix coverage. These four are
  // the next real screens — journal, gratitude, wellness, and a populated
  // sobriety counter — pumped at the narrowest phone width and the largest
  // text scale, where a fixed-size layout breaks first.
  group('real screens beyond the dashboard subset', () {
    late RecoveryDatabase db;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      // DailyReflectionScreen loads journal entries through the crypto
      // service; mirror its own test's secure-storage setup.
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      JournalCryptoService.lockSession();
      const storage = FlutterSecureStorage();
      await storage.write(
        key: 'journal_master_key_v1',
        value: base64Encode(
            Uint8List.fromList(List<int>.generate(32, (i) => i + 10))),
      );
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      // Seed one active counter so the populated card (elapsed time,
      // milestone chips) is exercised, not just the empty state.
      await db.addCounter(Counter(
        id: 'c1',
        label: 'Alcohol',
        startDateTime: DateTime.now()
            .subtract(const Duration(days: 40))
            .millisecondsSinceEpoch,
        isActive: true,
        dailyCost: 0,
      ));
    });

    tearDown(() async {
      JournalCryptoService.lockSession();
      await db.close();
    });

    /// Pumps a real screen at [scale] on a phone-sized surface. Bounded
    /// pumps only: SobrietyCounterScreen ticks every second and
    /// DailyReflectionScreen loads async, so `pumpAndSettle` never settles.
    Future<void> pumpScreen(
      WidgetTester tester,
      Widget screen, {
      required Size size,
      required double scale,
    }) async {
      tester.view.physicalSize = size * 3.0;
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppColors.themeDataFor(
              const ThemePreference(), Brightness.dark),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: screen,
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    /// Unmount the pumped screen before the test ends. SobrietyCounter
    /// holds a Drift stream subscription (watchAllCounters) whose disposal
    /// schedules a zero-duration timer, and tearDown's db.close() can only
    /// complete once that timer has fired. Ending the test with the tree
    /// still mounted leaves the stream open, so db.close() deadlocks until
    /// the 10-minute test timeout. Unmounting is harmless for the other
    /// screens, so every case does it.
    ///
    /// The follow-up pump MUST advance fake time (a zero-duration pump does
    /// not fire a timer created during the unmount frame — the timer is due
    /// exactly at the current fake time, and only a forward step fires it).
    Future<void> unmountScreen(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    }

    /// Like `expect(tester.takeException(), isNull)`, but when an overflow
    /// IS reported it dumps the render tree first. The one-line expect
    /// summary never names the overflowing widget, and the framework prints
    /// no rendering-library dump for it in this suite — the tree dump is
    /// the only way to see which RenderFlex overflowed.
    void expectNoOverflow(WidgetTester tester, String reason) {
      final Object? error = tester.takeException();
      if (error != null) {
        debugPrint('OVERFLOW_DIAGNOSTIC ($reason): $error');
        debugDumpRenderTree();
      }
      expect(error, isNull, reason: reason);
    }

    final cases = <(Widget Function(RecoveryDatabase), String, String)>[
      ((db) => DailyReflectionScreen(database: db), 'DailyReflection',
          'Daily Reflections'),
      ((db) => GratitudeEntryScreen(database: db), 'GratitudeEntry',
          'Daily Gratitude'),
      ((db) => WellnessCheckInScreen(database: db), 'WellnessCheckIn',
          'Wellness Check-In'),
      ((db) => SobrietyCounterScreen(database: db), 'SobrietyCounter',
          'Counters'),
    ];

    for (final entry in cases) {
      final (build, name, title) = entry;
      for (final scale in const [1.5, 2.0]) {
        testWidgets('$name at 320x568 / ${scale}x text', (tester) async {
          await pumpScreen(tester, build(db),
              size: const Size(320, 568), scale: scale);
          expect(find.text(title), findsOneWidget,
              reason: '$name must render, not silently drop, at ${scale}x');
          expectNoOverflow(
              tester, 'overflow in $name at 320dp / ${scale}x');
          await unmountScreen(tester);
        });
      }
      testWidgets('$name at 411x731 / 2.0x text', (tester) async {
        await pumpScreen(tester, build(db),
            size: const Size(411, 731), scale: 2.0);
        expect(find.text(title), findsOneWidget);
        expectNoOverflow(tester, 'overflow in $name at 411dp / 2.0x');
        await unmountScreen(tester);
      });
    }

    testWidgets('SobrietyCounter renders the seeded counter card at 2.0x',
        (tester) async {
      await pumpScreen(tester, SobrietyCounterScreen(database: db),
          size: const Size(320, 568), scale: 2.0);
      expect(find.text('Alcohol'), findsOneWidget,
          reason: 'the populated card, not the empty state, is under test');
      expectNoOverflow(tester, 'overflow in seeded SobrietyCounter card');
      await unmountScreen(tester);
    });
  });

  // Found on a real B160V (2.75 GB, 411dp) at 2.0x system text scale, after
  // the matrix above had already gone green. Worth reading twice, because it
  // is a hole in the matrix itself rather than a gap in its coverage.
  group('fixed-size boxes must not let siblings collide', () {
    testWidgets('empty SkyCrown does not render the fallback sky name',
        (tester) async {
      // The regression: with no stars, `skyName` is only ever the caller's
      // fallback ('Your Constellation'). It rendered bottom-left inside the
      // fixed 150px box while the centred prompt ALSO rendered, and at 2.0x
      // the prompt wrapped to two lines and grew straight into it.
      //
      // Note what the matrix could not do: nothing overflowed, so there was no
      // error to assert on. A `takeException()` check is blind to two Stack
      // children colliding inside a pinned box. The assertion has to be about
      // the rendered result, not the absence of a crash.
      for (final scale in const [1.0, 1.5, 2.0]) {
        await _pumpSkyCrown(
          tester,
          textScale: scale,
          nodes: const [],
          skyName: 'Your Constellation',
        );
        expect(
          find.text('Your Constellation'),
          findsNothing,
          reason: 'the fallback sky name must not be shown before a sky is '
              'named, or it collides with the centred prompt at ${scale}x',
        );
        expect(tester.takeException(), isNull,
            reason: 'no overflow at ${scale}x');
      }
    });

    testWidgets('empty SkyCrown keeps its prompt inside the 150px box',
        (tester) async {
      for (final scale in const [1.0, 1.5, 2.0]) {
        await _pumpSkyCrown(
          tester,
          textScale: scale,
          nodes: const [],
          skyName: 'Your Constellation',
        );

        final prompt = find.text('Plant your first star — name your sky');
        expect(prompt, findsOneWidget, reason: 'the empty-state prompt is the '
            'only thing the crown should be saying at ${scale}x');

        // The prompt must fit the pinned box, because the box does NOT grow.
        final box = tester.getRect(find.byType(SkyCrown));
        final text = tester.getRect(prompt);
        expect(text.top, greaterThanOrEqualTo(box.top),
            reason: 'prompt escapes the top of the box at ${scale}x');
        expect(text.bottom, lessThanOrEqualTo(box.bottom),
            reason: 'prompt escapes the bottom of the fixed 150px box at '
                '${scale}x — it will be clipped or collide with whatever sits '
                'below');
      }
    });

    testWidgets('a named sky still shows its name and star count',
        (tester) async {
      // Guard against "fix" the other way: suppressing the label must not
      // delete it once there IS a sky.
      await _pumpSkyCrown(
        tester,
        textScale: 1.0,
        nodes: [_constellationNode],
        skyName: 'Recovery for All',
      );
      expect(find.text('Recovery for All'), findsOneWidget);
      expect(find.text('1 stars'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Pumps [SkyCrown] alone, so the assertion is about this widget and not about
/// whatever happens to sit next to it in the dashboard column.
Future<void> _pumpSkyCrown(
  WidgetTester tester, {
  required double textScale,
  required List<ConstellationNode3D> nodes,
  required String skyName,
}) async {
  tester.view.physicalSize = const Size(411, 731) * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppColors.themeDataFor(
          const ThemePreference(), Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Center(
            child: SkyCrown(nodes: nodes, skyName: skyName, onTap: _noop),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

// Not `const`: `ConstellationNode3D.timestamp` is a DateTime, and DateTime has
// no const constructor, so neither this nor a list holding it can be const.
final ConstellationNode3D _constellationNode = ConstellationNode3D(
  id: 'n1',
  title: 'First Star',
  category: 'star',
  timestamp: DateTime(2026, 1, 1),
  x: 0.5,
  y: 0.5,
  z: 0.0,
);

RecoveryPet _pet() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return RecoveryPet(
    id: 'p1',
    name: 'Kin',
    energy: 80,
    bond: 20,
    mood: PetMoodX.happy,
    sparks: 10,
    unlockedItems: const ['starter_glow'],
    equippedOutfit: 'starter_glow',
    equippedSlots: const {},
    lastFedAt: now,
    createdAt: now,
    pathLevel: 3,
    pathXp: 145,
  );
}

void _noop() {}
