// test/rotation_coverage_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q20 (QA-M14, D-F4): rotation / config-change coverage.
//
// No rotation test pattern exists in any of the 10 QA packs (Pack 3 §3.1:
// "Rotation itself has NO test shape anywhere in this book"), so the shape
// below is designed in-PR: change the view size/orientation with
// `tester.view.physicalSize` (devicePixelRatio 1.0, so physical == logical
// dp — the test engine's default DPR is 3.0 and a bare physicalSize would
// be a third of the intended dp), re-pump with bounded pumps, and assert
// no text loss and no overflow (`tester.takeException()`).
//
// Covers the reconciliation spec §3 rotation legs at host level:
//   * worksheet editor re-pumped under a new orientation/size — the M15
//     fix's unproven half (#46 proved the controllers survive a re-pump
//     of the same tree; this proves they survive a real metrics-driven
//     rebuild, which is what rotation actually does).
//   * dashboard + Pet Home + Meeting Map sheet at landscape widths.
//   * SOS FAB clearance + fixed 150dp `SkyCrown` at wide sizes.
//
// Bounded pumps only — never `pumpAndSettle` on a repeating animation
// (Companion tab sprite/Lottie loop, map tile loads, blinking TextField
// cursor). The device rotation leg stays Glenn-side.
//
// Harnesses are copied from test/adaptive_navigation_test.dart (P10/P11:
// same `_StaticDashboardDataNotifier` seam, same `pumpShell`/`pumpMap`
// shapes) and test/worksheets_screen_test.dart (M15 editor fixture).

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'package:recovery_for_all/core/motion/app_motion.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/dashboard_screen.dart';
import 'package:recovery_for_all/screens/meeting_map_screen.dart';
import 'package:recovery_for_all/screens/worksheets_screen.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/meeting_finder_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/dashboard_sections.dart';

import 'bounded_pump.dart';

/// Sets the view to [size] at DPR 1.0 (physical == logical dp) and
/// registers the reset. The next bounded pump rebuilds the tree with the
/// new MediaQuery — that rebuild is the rotation under test.
void _setViewSize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('Q20: worksheet editor rotation (M15)', () {
    late RecoveryDatabase db;
    late Uint8List masterKey;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      JournalCryptoService.lockSession();
      masterKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 10));
      const storage = FlutterSecureStorage();
      await storage.write(
        key: 'journal_master_key_v1',
        value: base64Encode(masterKey),
      );

      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      JournalCryptoService.lockSession();
      await db.close();
    });

    Widget buildEditor() {
      return MaterialApp(home: WorksheetsScreen(id: 'cba', database: db));
    }

    /// Types [texts] into the editor's fields, in order. Call only when
    /// all four fields are built — at 400x800 portrait they are; at
    /// 800x400 landscape the ListView builds only the on-screen ones
    /// (lazy SliverChildListDelegate), so a count assertion there is
    /// wrong, not a rotation bug (see the fix note on the first test).
    Future<void> typeIntoAll(WidgetTester tester, List<String> texts) async {
      expect(find.byType(TextField), findsNWidgets(texts.length));
      for (var i = 0; i < texts.length; i++) {
        await tester.enterText(find.byType(TextField).at(i), texts[i]);
        await tester.pump();
      }
    }

    /// After a rotation, proves every typed answer survived by scrolling
    /// each one into view (the ListView only builds on-screen fields, so
    /// a below-fold answer must be scrolled to before it can be found).
    /// The finder matches the `EditableText` by controller text, so it
    /// identifies exactly one field even when several fields are built.
    Finder fieldWithText(String text) => find.byWidgetPredicate(
      (widget) =>
          widget is EditableText && widget.controller.text == text,
    );

    Future<void> expectAllSurvive(
      WidgetTester tester,
      List<String> texts,
    ) async {
      // `scrollUntilVisible` cannot be used here: its default scrollable
      // finder matches every TextField's internal Scrollable too, and
      // naming the ListView fails (a ListView is not itself a
      // Scrollable). So scroll by dragging the ListView in bounded steps
      // until each answer's field is built, then assert it.
      for (final text in texts) {
        var found = false;
        for (var i = 0; i < 12; i++) {
          if (fieldWithText(text).evaluate().isNotEmpty) {
            found = true;
            break;
          }
          await tester.drag(find.byType(ListView), const Offset(0, -200));
          await tester.pump();
        }
        expect(found, isTrue, reason: 'answer not reachable: $text');
        expect(fieldWithText(text), findsOneWidget);
      }
    }

    const answers = <String>[
      'A quiet evening with no cravings',
      'Money spent, morning regret',
      'Mornings I actually remember',
      'Losing the people who stayed',
    ];

    testWidgets('typed answers survive portrait -> landscape rotation', (
      tester,
    ) async {
      _setViewSize(tester, const Size(400, 800));
      await tester.pumpWidget(buildEditor());
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );

      // 'cba' (Cost-Benefit Analysis) has 4 prompts; all four fields are
      // built at portrait height, so all four can be typed into.
      await typeIntoAll(tester, answers);

      // Rotation: new orientation + size on the SAME State. The M15
      // controllers must survive a metrics-driven rebuild, not just a
      // re-pump of an identical tree. At 800x400 the ListView builds only
      // the on-screen fields, so the count is NOT asserted here — each
      // answer is scrolled into view and asserted instead.
      _setViewSize(tester, const Size(800, 400));
      await pumpFrames(tester, frames: 6);

      await expectAllSurvive(tester, answers);
      expect(tester.takeException(), isNull);
    });

    testWidgets('typed answers survive landscape -> portrait rotation', (
      tester,
    ) async {
      _setViewSize(tester, const Size(800, 400));
      await tester.pumpWidget(buildEditor());
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );

      const typed = 'Walked past the bar, kept walking';
      await tester.enterText(find.byType(TextField).first, typed);
      await tester.pump();

      _setViewSize(tester, const Size(400, 800));
      await pumpFrames(tester, frames: 6);

      expect(find.text(typed), findsOneWidget);
      // Portrait height builds all four fields again.
      expect(find.byType(TextField), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });
  });

  group('Q20: dashboard + Pet Home at landscape widths', () {
    late RecoveryDatabase db;
    RecoveryDatabase? previousDb;

    setUp(() async {
      db = RecoveryDatabase.forTesting(
        NativeDatabase.memory() as QueryExecutor,
      );
      previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      AppMotion.debugReset();
    });

    tearDown(() async {
      AppMotion.debugReset();
      RecoveryPetService.bindDatabase(previousDb);
      try {
        await db.close();
      } on Object {
        // Already closed by the test body.
      }
    });

    /// Pumps the real shell at [size] with bounded pumps — same seam as
    /// test/adaptive_navigation_test.dart (static notifier: the real
    /// DashboardDataNotifier subscribes to a live Drift watch stream,
    /// which wedged CI teardown twice).
    Future<void> pumpShell(WidgetTester tester, Size size) async {
      _setViewSize(tester, size);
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
              () => _StaticDashboardDataNotifier(pet),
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
      await pumpFrames(tester, frames: 6);
      // Unmount first, then close: the close must not race a live
      // subscription (same order as dashboard_navigation_test.dart).
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    }

    /// Unmounts the shell inside the test body and flushes Drift's
    /// zero-duration stream-cleanup timer (same note as
    /// adaptive_navigation_test.dart: the off-screen Companion tab's
    /// PetHomeScreen StreamBuilders schedule it, and the framework's
    /// post-body unmount does a single pump — not enough).
    Future<void> disposeShell(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('portrait -> short landscape: SkyCrown 150dp, SOS FAB clear',
        (tester) async {
      await pumpShell(tester, const Size(400, 800));

      expect(find.byType(SkyCrown), findsOneWidget);
      expect(tester.getSize(find.byType(SkyCrown)).height, 150);
      expect(
        find.byTooltip('SOS Help — call 988 or your support circle'),
        findsOneWidget,
      );

      // Rotate to short landscape: the tight case for FAB clearance
      // (400dp tall) and for the fixed-height crown.
      _setViewSize(tester, const Size(800, 400));
      await pumpFrames(tester, frames: 6);

      expect(find.byType(SkyCrown), findsOneWidget);
      expect(tester.getSize(find.byType(SkyCrown)).height, 150);
      final fab = find.byTooltip(
        'SOS Help — call 988 or your support circle',
      );
      expect(fab, findsOneWidget);
      final fabRect = tester.getRect(fab);
      final viewport = Offset.zero & const Size(800, 400);
      expect(
        viewport.contains(fabRect.topLeft) &&
            viewport.contains(fabRect.bottomRight),
        isTrue,
        reason: 'SOS FAB $fabRect must sit fully inside the 800x400 viewport',
      );
      expect(tester.takeException(), isNull);
      await disposeShell(tester);
    });

    testWidgets('wide landscape: SkyCrown stays fixed 150dp, no overflow',
        (tester) async {
      await pumpShell(tester, const Size(1024, 768));

      expect(find.byType(SkyCrown), findsOneWidget);
      expect(tester.getSize(find.byType(SkyCrown)).height, 150);
      // The Path tab body is capped at 720dp wide; the crown is 150dp
      // tall at every width — the fixed height is the rotation risk, and
      // it does not stretch with the viewport.
      expect(tester.getSize(find.byType(SkyCrown)).width, 720);
      expect(tester.takeException(), isNull);
      await disposeShell(tester);
    });

    testWidgets('Pet Home survives portrait -> landscape rotation', (
      tester,
    ) async {
      await pumpShell(tester, const Size(400, 800));

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Companion'),
        ),
      );
      await pumpFrames(tester, frames: 6);
      expect(find.text('Ash'), findsWidgets);

      _setViewSize(tester, const Size(800, 400));
      await pumpFrames(tester, frames: 6);

      // Companion tab stays selected across the rotation (IndexedStack);
      // the pet name and bond state are still rendered, nothing lost.
      expect(find.text('Ash'), findsWidgets);
      expect(tester.takeException(), isNull);
      await disposeShell(tester);
    });
  });

  group('Q20: Meeting Map sheet at landscape widths', () {
    final sampleMeeting = RecoveryMeeting(
      id: 'tsml_aa_minnesota:mtg-f2-corr',
      name: 'Summit Hill Step Group',
      fellowship: 'AA',
      address: '1000 Summit Ave, Saint Paul, MN',
      type: 'Step Study',
      time: '7:30 PM',
      day: 2, // Tuesday
      minutes: 19 * 60 + 30,
      latitude: 44.9400,
      longitude: -93.1400,
    );

    Future<void> pumpMap(WidgetTester tester, Size size) async {
      _setViewSize(tester, size);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: MeetingMapScreen(
              initialMeetings: [sampleMeeting],
              initialUserPosition: const (44.9450, -93.1500),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('sheet opened in portrait survives rotation to landscape',
        (tester) async {
      await pumpMap(tester, const Size(400, 800));

      await tester.tap(find.text('Summit Hill Step Group'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Get Directions'), findsOneWidget);

      // Rotate with the sheet open: the sheet is the landscape risk
      // (tall content, short viewport) — it must keep its content and
      // not overflow.
      _setViewSize(tester, const Size(800, 400));
      await pumpFrames(tester, frames: 6);

      expect(find.text('Get Directions'), findsOneWidget);
      expect(find.text('Summit Hill Step Group'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sheet opens cleanly in cold short landscape', (
      tester,
    ) async {
      await pumpMap(tester, const Size(800, 400));

      await tester.tap(find.text('Summit Hill Step Group'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Get Directions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

/// The shell's data provider, pinned to a canned ready state — the same
/// seam as test/dashboard_navigation_test.dart and
/// test/adaptive_navigation_test.dart.
class _StaticDashboardDataNotifier extends DashboardDataNotifier {
  final RecoveryPet _pet;

  _StaticDashboardDataNotifier(this._pet);

  @override
  DashboardDataState build() => DashboardDataState(pet: _pet, loading: false);

  @override
  Future<void> refreshPet() async {}

  @override
  Future<void> refreshProfile() async {}

  @override
  Future<void> setPet(RecoveryPet pet) async {}

  @override
  Future<void> setRaid(ActiveRaid raid) async {}
}
