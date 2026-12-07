// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/adaptive_navigation_test.dart
//
// P5 + P10 + P11 (Dart/Flutter 10-pack audit, X-M5/X-M10/X-M11):
// adaptive dashboard navigation, off-screen ticker gating, and the
// Meeting Finder side-by-side layout.
//
//   * P10: below 600dp the shell keeps the phone NavigationBar; at or
//     above 600dp it shows a NavigationRail beside the shell, and the
//     Path / Library tab bodies are capped at 720dp.
//   * P5: each IndexedStack destination is wrapped in TickerMode, so only
//     the selected tab's animations tick.
//   * P11: below 600dp Meeting Finder toggles between list and map; at or
//     above 600dp the list rail and the map sit side-by-side, the toggle
//     is gone, and the live-count chip and the directions flow still work.
//
// Widths are set with tester.view.physicalSize plus an explicit
// devicePixelRatio of 1.0, so physical == logical dp. The ratio matters:
// the test engine's default display DPR is 3.0, so a bare
// `physicalSize = Size(400, 800)` is only 133dp wide and the 600dp
// breakpoint never fires (found the hard way: SkyCrown measured 101.33dp
// instead of 368dp). Bounded pumps, NOT pumpAndSettle:
// the Companion tab runs a continuous sprite/Lottie loop and the map
// loads tiles, so there is no settled frame to wait for.

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'package:recovery_for_all/services/meeting_finder_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/dashboard_sections.dart';

/// The shell's data provider, pinned to a canned ready state — the same
/// seam as test/dashboard_navigation_test.dart: the real
/// DashboardDataNotifier subscribes to a live Drift watch stream, which
/// wedged CI teardown twice, and nothing under test here depends on how
/// the pet snapshot arrives, only on what it contains.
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

void main() {
  group('P10 + P5: adaptive dashboard navigation and ticker gating', () {
    late RecoveryDatabase db;
    RecoveryDatabase? previousDb;

    setUp(() async {
      db = RecoveryDatabase.forTesting(
        NativeDatabase.memory() as QueryExecutor,
      );
      previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
        {},
      );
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

    /// Pumps the real shell at [size] with bounded pumps (see the file
    /// header: the Companion tab never settles).
    Future<void> pumpShell(WidgetTester tester, Size size) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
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
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Unmount first, then close: the close must not race a live
      // subscription (same order as dashboard_navigation_test.dart).
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    }

    /// Unmounts the shell inside the test body and flushes Drift's
    /// zero-duration stream-cleanup timer.
    ///
    /// Must run before the body returns: `_endOfTestVerifications` and
    /// `_verifyInvariants` run before tearDowns, and the framework's own
    /// post-body unmount does a single pump — not enough for the
    /// `Timer(Duration.zero, ...)` that Drift's `StreamQueryStore`
    /// schedules in `markAsClosed` when a query stream's last listener
    /// cancels. Here the listeners are the off-screen Companion tab's
    /// PetHomeScreen StreamBuilders (pet-events / metaprogression
    /// streams), which the taller/wider viewports build; without this
    /// the wide tests fail with "A Timer is still pending even after
    /// the widget tree was disposed".
    ///
    /// The trailing pump MUST carry a duration: a bare `pump()` never
    /// advances the fake clock (`pump` only elapses when a duration is
    /// passed), so a zero-duration timer created during the unmount
    /// frame would never fire.
    Future<void> disposeShell(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }

    /// The TickerMode `enabled` flags on the four IndexedStack children,
    /// in destination order.
    ///
    /// Finder-based approaches cannot see the off-screen wrappers:
    /// finders skip invisible widgets by default, and the IndexedStack
    /// reports non-selected children as hidden (via _VisibilityScope), so
    /// `find.byType(TickerMode)` returns only the selected tab's wrapper
    /// (`[true]`) — and `skipOffstage: false` does not help, because the
    /// descendant traversal itself skips invisible subtrees. Worse, the
    /// plain unscoped search finds EIGHT TickerModes: the shell's four
    /// plus Navigator routes and tab internals. So walk the element tree
    /// by hand from the IndexedStack and collect only the wrapper
    /// TickerModes, without descending into the tab bodies.
    List<bool> tickerEnabled(WidgetTester tester) {
      final modes = <bool>[];
      void visit(Element element) {
        final widget = element.widget;
        if (widget is TickerMode) {
          modes.add(widget.enabled);
          return;
        }
        element.visitChildren(visit);
      }

      tester.element(find.byType(IndexedStack)).visitChildren(visit);
      return modes;
    }

    testWidgets('400dp: phone NavigationBar, no rail, Path tab ticking', (
      tester,
    ) async {
      await pumpShell(tester, const Size(400, 800));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      // P5: exactly the four shell wrappers, only the selected tab enabled.
      expect(tickerEnabled(tester), [true, false, false, false]);
      await disposeShell(tester);
    });

    testWidgets('800dp: NavigationRail, no bar', (tester) async {
      await pumpShell(tester, const Size(800, 600));

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tickerEnabled(tester), [true, false, false, false]);
      await disposeShell(tester);
    });

    testWidgets('1024dp: Path tab body is capped at 720dp', (tester) async {
      await pumpShell(tester, const Size(1024, 768));

      expect(find.byType(NavigationRail), findsOneWidget);
      // P10: the Path tab content is capped, not stretched full-bleed.
      // Available width is 1024 minus the rail (~128dp) minus 2x16
      // scroll padding, ~863dp — above the cap, so the cap binds and the
      // column is exactly 720dp. (At 800dp the rail eats enough width
      // that the cap does not bind, so this needs the wider surface.)
      expect(tester.getSize(find.byType(SkyCrown)).width, 720);
      await disposeShell(tester);
    });

    testWidgets('400dp: Path tab body is not capped (screen < 720dp)', (
      tester,
    ) async {
      await pumpShell(tester, const Size(400, 800));

      // 400 - 2x16 scroll padding = 368; the cap is a no-op on phones.
      expect(tester.getSize(find.byType(SkyCrown)).width, 368);
      await disposeShell(tester);
    });

    testWidgets('rail tap switches tab and moves the enabled TickerMode', (
      tester,
    ) async {
      await pumpShell(tester, const Size(800, 600));

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('Library'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        DashboardDestination.library.index,
      );
      expect(tickerEnabled(tester), [false, false, true, false]);
      await disposeShell(tester);
    });

    testWidgets('bar tap switches tab and moves the enabled TickerMode', (
      tester,
    ) async {
      await pumpShell(tester, const Size(400, 800));

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Companion'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        DashboardDestination.companion.index,
      );
      expect(tickerEnabled(tester), [false, true, false, false]);
      await disposeShell(tester);
    });
  });

  group('P11: Meeting Finder side-by-side layout', () {
    // Same fixture as the walking-correction tests: the user position is
    // passed so _initialize takes the early return and _base is the
    // fixture list immediately — no location lookup, no network fetch.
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
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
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

    testWidgets('400dp: list shown, map hidden, toggle present', (
      tester,
    ) async {
      await pumpMap(tester, const Size(400, 800));

      expect(find.text('Summit Hill Step Group'), findsOneWidget);
      expect(find.byType(FlutterMap), findsNothing);
      expect(find.byTooltip('Show map'), findsOneWidget);
    });

    testWidgets('400dp: toggle switches to the map with the live-count chip', (
      tester,
    ) async {
      await pumpMap(tester, const Size(400, 800));

      await tester.tap(find.byTooltip('Show map'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('Summit Hill Step Group'), findsNothing);
      expect(find.textContaining('live · 1 shown'), findsOneWidget);
      expect(find.byTooltip('Show list'), findsOneWidget);
    });

    testWidgets('400dp: tapping a meeting still opens the directions entry', (
      tester,
    ) async {
      await pumpMap(tester, const Size(400, 800));

      await tester.tap(find.text('Summit Hill Step Group'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Get Directions'), findsOneWidget);
    });

    testWidgets(
      '800dp: list rail and map side-by-side, no toggle, live chip shown',
      (tester) async {
        await pumpMap(tester, const Size(800, 600));

        expect(find.text('Summit Hill Step Group'), findsOneWidget);
        expect(find.byType(FlutterMap), findsOneWidget);
        expect(find.byTooltip('Show map'), findsNothing);
        expect(find.byTooltip('Show list'), findsNothing);
        expect(find.textContaining('live · 1 shown'), findsOneWidget);
      },
    );

    testWidgets('800dp: tapping a list meeting opens directions in place', (
      tester,
    ) async {
      await pumpMap(tester, const Size(800, 600));

      await tester.tap(find.text('Summit Hill Step Group'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Get Directions'), findsOneWidget);
      // The list rail and the map stay visible behind the sheet.
      expect(find.byType(FlutterMap), findsOneWidget);

      // The details sheet is taller than a 600dp viewport, so the button
      // sits below the fold: bring it into view before tapping, or the
      // tap offset misses the button entirely.
      await tester.ensureVisible(find.text('Get Directions'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Get Directions'));
      await tester.pump(const Duration(milliseconds: 300));
      // The planning sheet opens: either still planning, or already
      // resolved to the mode buttons (offline provider is fast).
      final planning = find.text('Planning transit route…');
      final modes = find.text('Walking');
      expect(
        planning.evaluate().isNotEmpty || modes.evaluate().isNotEmpty,
        isTrue,
        reason:
            'tapping Get Directions must open the journey planning '
            'sheet in the wide layout too',
      );
    });
  });
}
