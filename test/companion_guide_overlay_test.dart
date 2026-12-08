// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/companion_guide_overlay_test.dart
//
// D4 wiring — the companion-guide overlay mounted in the dashboard shell.
// Pumps the real DashboardScreen (same seams as
// dashboard_navigation_test.dart: in-memory database, mocked prefs +
// secure storage, databaseProvider overridden, dashboardDataProvider
// overridden with the static notifier) and proves the three behaviours
// the wiring exists for:
//
//   * the bubble is visible when a tutorial is eligible;
//   * nothing renders when no tutorial is eligible;
//   * the Settings toggle hides and shows the bubble live;
//   * on a first launch the overlay waits for the chatbot dialog to be
//     dismissed instead of prompting alongside it.

import 'dart:convert';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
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
import 'package:recovery_for_all/services/companion_guide_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/avatar_visual_layer.dart';
import 'package:recovery_for_all/widgets/companion_guide_overlay.dart';
import 'package:recovery_for_all/widgets/tutorial_chatbot_dialog.dart';

/// The shell's data provider, pinned to a canned ready state. Same seam as
/// dashboard_navigation_test.dart: the real notifier's `build()` subscribes
/// to a live Drift watch stream, which wedged CI teardown twice. Nothing
/// under test here depends on how the pet snapshot arrives, only on what
/// it contains.
class _StaticDashboardDataNotifier extends DashboardDataNotifier {
  final RecoveryPet _pet;

  _StaticDashboardDataNotifier(this._pet);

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
  group('companion guide overlay wiring (D4)', () {
    late RecoveryDatabase db;
    RecoveryDatabase? previousDb;

    setUp(() async {
      db = RecoveryDatabase.forTesting(NativeDatabase.memory() as QueryExecutor);
      previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      AppMotion.debugReset();
      CompanionGuideService.instance.debugReset();
    });

    tearDown(() async {
      AppMotion.debugReset();
      CompanionGuideService.instance.debugReset();
      RecoveryPetService.bindDatabase(previousDb);
      try {
        await db.close();
      } on Object {
        // Already closed by the test body.
      }
    });

    /// Pumps the REAL shell with the overlay mounted at shell level.
    /// Bounded pumps, NOT pumpAndSettle: the overlay's aura/bob tickers
    /// (and the Companion tab's Lottie loop) never settle.
    Future<void> pumpShell(WidgetTester tester,
        {bool isFirstLaunch = false}) async {
      // A real pet row mapped through the real service mapper, so the
      // shell renders against an actual pet rather than a null placeholder
      // (same construction as dashboard_navigation_test.dart).
      final pet = RecoveryPetService.petFromRow(RecoveryPetRow(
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
      ));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            dashboardDataProvider
                .overrideWith(() => _StaticDashboardDataNotifier(pet)),
          ],
          child: MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.light),
            home: DashboardScreen(database: db, isFirstLaunch: isFirstLaunch),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    /// Unmounts the shell and only then closes the database, at the end of
    /// each test body. Same order as dashboard_navigation_test.dart:
    /// unmounting first cancels every provider subscription the shell held.
    Future<void> disposeShell(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      try {
        await db.close();
      } on Object catch (e) {
        debugPrint('[companion-guide-overlay-test] db.close() failed: $e');
      }
    }

    /// The overlay's avatar bubble, scoped to the overlay subtree: the
    /// Path tab's pet card also paints an AvatarVisualLayer, so an
    /// unscoped finder would prove nothing about the overlay.
    Finder overlayBubble(WidgetTester tester) => find.descendant(
          of: find.byType(CompanionGuideOverlay),
          matching: find.byType(AvatarVisualLayer),
        );

    testWidgets('bubble is visible when a tutorial is eligible',
        (tester) async {
      await pumpShell(tester);

      // The overlay itself is mounted at shell level…
      expect(find.byType(CompanionGuideOverlay), findsOneWidget,
          reason: 'the shell must mount the overlay above the IndexedStack');
      // …and with no completed/dismissed tutorials the welcome tutorial
      // (priority 100, pinned first) is eligible, so the bubble paints.
      expect(overlayBubble(tester), findsOneWidget,
          reason: 'an eligible tutorial must show the pet-avatar bubble');
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('nothing renders when no tutorial is eligible',
        (tester) async {
      // Every tutorial completed before the shell mounts, so the overlay
      // has nothing to offer. Set before pumping: the overlay loads its
      // tutorial once in initState.
      final allIds = CompanionTutorialRegistry.allTutorials
          .map((t) => t.id)
          .toList();
      SharedPreferences.setMockInitialValues({
        'companion_guide_completed_v1': jsonEncode(allIds),
      });

      await pumpShell(tester);

      // Mounted (the shell always mounts it for a returning user) but
      // rendering SizedBox.shrink: no bubble, no panel, no stray pixels.
      expect(find.byType(CompanionGuideOverlay), findsOneWidget);
      expect(overlayBubble(tester), findsNothing,
          reason: 'with no eligible tutorial the overlay must render nothing');
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Settings toggle hides and shows the bubble live',
        (tester) async {
      await pumpShell(tester);
      expect(overlayBubble(tester), findsOneWidget);

      // The toggle is CompanionGuideService.setEnabled, driven by the
      // Settings switch; the overlay listens to the notifier, so no
      // restart or remount is needed for the change to land.
      await CompanionGuideService.instance.setEnabled(false);
      await tester.pump();
      expect(overlayBubble(tester), findsNothing,
          reason: 'turning the guide off must hide the bubble immediately');

      await CompanionGuideService.instance.setEnabled(true);
      await tester.pump();
      expect(overlayBubble(tester), findsOneWidget,
          reason: 'turning the guide back on must restore the bubble — the '
              'tutorial was already loaded, so no re-read is needed');
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Android back collapses the expanded panel instead of leaving the tab',
        (tester) async {
      await pumpShell(tester);
      expect(overlayBubble(tester), findsOneWidget);

      // The shell renders a NavigationBar below the 600dp breakpoint and
      // a NavigationRail at/above it; the test must drive whichever is
      // mounted, not assume one. Pinning a phone surface is NOT the fix:
      // at 411dp the Path tab's PledgeCard / pet card overflow (see the
      // lane report), while the default 800x600 surface renders clean.
      // The back behaviour under test is layout-independent — the same
      // collapsePanel() + PopScope path either way.
      Finder libraryTab() {
        final bar = find.byType(NavigationBar);
        if (bar.evaluate().isNotEmpty) {
          return find.descendant(
            of: bar,
            matching: find.byIcon(Icons.menu_book_outlined),
          );
        }
        return find.descendant(
          of: find.byType(NavigationRail),
          matching: find.byIcon(Icons.menu_book_outlined),
        );
      }

      int selectedTab() {
        final bar = find.byType(NavigationBar);
        if (bar.evaluate().isNotEmpty) {
          return tester.widget<NavigationBar>(bar).selectedIndex;
        }
        // NavigationRail.selectedIndex is nullable (a rail may have no
        // selection); -1 is the honest sentinel — it fails the expect
        // below instead of masking a missing selection.
        return tester
                .widget<NavigationRail>(find.byType(NavigationRail))
                .selectedIndex ??
            -1;
      }

      // Leave the back target first, so a back gesture has somewhere to
      // go if the panel does NOT consume it.
      await tester.tap(libraryTab());
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(selectedTab(), DashboardDestination.library.index);

      // Expand the tutorial panel from the bubble; the panel's Close
      // button is the only `Close` tooltip in the shell.
      await tester.tap(overlayBubble(tester));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byTooltip('Close'), findsOneWidget,
          reason: 'tapping the bubble must expand the tutorial panel');

      // First back: the panel collapses and the tab stays put.
      await tester.binding.handlePopRoute();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byTooltip('Close'), findsNothing,
          reason: 'back while the panel is expanded must collapse it');
      expect(selectedTab(), DashboardDestination.library.index,
          reason: 'the collapsing back must not also navigate away');

      // Second back, panel already collapsed: the shell's normal back
      // handling resumes and returns to the back target.
      await tester.binding.handlePopRoute();
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(selectedTab(), DashboardDestination.backTarget.index);
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'first launch holds the overlay until the chatbot dialog is dismissed',
        (tester) async {
      await pumpShell(tester, isFirstLaunch: true);

      // The first-run chatbot dialog owns the user's attention…
      expect(find.byType(TutorialChatbotDialog), findsOneWidget,
          reason: 'first launch must still open the chatbot dialog');
      // …so the overlay stays unmounted while it is up.
      expect(find.byType(CompanionGuideOverlay), findsNothing,
          reason: 'the overlay must not prompt alongside the first-run dialog');

      // Dismiss the dialog with its own Close button — a real user path.
      // System back (tester.binding.handlePopRoute) does NOT dismiss the
      // dialog in this harness, and the shell's PopScope is not the cause:
      // verified against the Flutter 3.47.7 framework source, maybePop
      // consults only the topmost route, and the dialog route's
      // popDisposition is `pop` (it is not the first route and carries no
      // PopScope entries of its own), so on a real device system back pops
      // the dialog before the shell's PopScope is ever consulted.
      // Production behavior is correct; the harness pop dispatch is the
      // artifact, so the test uses the dialog's own close control instead
      // of reshaping production code to satisfy the test. The dialog
      // future completes on every dismissal path, which is what mounts
      // the overlay.
      await tester.tap(find.byTooltip('Close tutorial'));
      // The dialog route plays its exit transition before leaving the
      // tree; bounded pumps flush the tap, the transition, the route
      // finalization, and the rebuild that hands over to the overlay.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(TutorialChatbotDialog), findsNothing);

      // The overlay's pet + tutorial load is async; give it the same
      // bounded pumps as the shell.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CompanionGuideOverlay), findsOneWidget,
          reason: 'dismissing the first-run dialog hands over to the '
              'persistent guide');
      expect(overlayBubble(tester), findsOneWidget,
          reason: 'the welcome tutorial is still eligible, so the bubble '
              'appears after the handover');
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
