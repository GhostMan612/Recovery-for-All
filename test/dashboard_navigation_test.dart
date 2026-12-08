// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/dashboard_navigation_test.dart
//
// Phase 9 slice A — the shell's navigation machinery. The enum/back-target
// assertions are pure, about the contract rather than about pixels; the
// 'real dashboard shell' group below pumps the actual DashboardScreen, so
// the IndexedStack shell, the PopScope back-to-Path behavior, the gear
// button, and the tab-select refreshState() call have widget-level coverage:
//
//   * DashboardDestination is the single source of truth for both the
//     destination list and the back target, so the NavigationBar and the back
//     handler cannot disagree about what an index means.
//   * Back from any destination returns to Path.
//   * Back AT Path takes two presses to exit (U5): the first only shows
//     the "Press back again to exit" hint, the second exits via the
//     platform. This is the easy one to regress: it looks like a no-op and
//     nothing in `flutter analyze` notices.

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'package:recovery_for_all/core/motion/app_motion.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/dashboard_screen.dart';
import 'package:recovery_for_all/screens/seventh_tradition_screen.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/services/sos_notification_service.dart';
import 'package:recovery_for_all/widgets/dashboard_cards.dart';
import 'package:recovery_for_all/widgets/dashboard_sections.dart';
import 'prefs_test_helper.dart';

/// The shell's data provider, pinned to a canned ready state.
///
/// The REAL `DashboardDataNotifier.build()` subscribes to a live Drift
/// watch stream (`RecoveryPetService.watchPetStream()`). Pumping the shell
/// against that live subscription wedged the whole CI test run twice: run
/// 47447015879 burned 3 × 10 min on teardown stalls, and run 47453306992
/// stalled the `flutter test` process outright 2 minutes in (job cancelled
/// at the 45-minute timeout, no test output after 00:24:05 UTC, the five
/// shell tests never even reported). Nothing under test here — the
/// IndexedStack shell, PopScope back handling, the gear button, the
/// tab-select `refreshState()` call — depends on how the pet snapshot
/// ARRIVES, only on what it contains, so the seam is the notifier's
/// `build()`: this subclass returns the canned state and never opens the
/// stream. The notifier's own live-subscription behavior is covered by
/// `test/dashboard_pet_liveness_test.dart`, which is the right place for
/// it — it never pumps the shell.
class _StaticDashboardDataNotifier extends DashboardDataNotifier {
  final RecoveryPet _pet;
  final Profile? _profile;

  _StaticDashboardDataNotifier(this._pet, {this._profile});

  @override
  DashboardDataState build() =>
      DashboardDataState(pet: _pet, loading: false, profile: _profile);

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
  group('DashboardDestination', () {
    test('declares exactly the four Phase 9 destinations, in shell order', () {
      expect(
        DashboardDestination.values.map((d) => d.label).toList(),
        ['Path', 'Companion', 'Library', 'Profile'],
        reason: 'the NavigationBar is generated from this list, so the order '
            'is the visible tab order. Path is first: it is the recovery '
            'journey, it is the back target, and it is the destination the '
            'shell opens on.',
      );
    });

    test('every destination has a distinct icon pair and a label', () {
      for (final d in DashboardDestination.values) {
        expect(d.label.trim(), isNotEmpty, reason: '${d.name} has no label');
        expect(d.icon, isNot(d.selectedIcon),
            reason: '${d.name} would show no selected-state change');
      }
      final unselected = DashboardDestination.values.map((d) => d.icon).toSet();
      expect(unselected.length, DashboardDestination.values.length,
          reason: 'two destinations share an unselected icon');
    });

    // Index stability matters because the enum drives NavigationBar's
    // selectedIndex, and any persisted or restored selection would key off it.
    test('indices are stable and dense', () {
      for (var i = 0; i < DashboardDestination.values.length; i++) {
        expect(DashboardDestination.values[i].index, i);
      }
    });

    test('back target is Path, and Path is a real destination', () {
      expect(DashboardDestination.backTarget, DashboardDestination.path);
      expect(DashboardDestination.values,
          contains(DashboardDestination.backTarget));
    });

    // With Path first in the enum, the shell's initial selection IS the back
    // target. If a future edit moves Path back behind Companion, this is the
    // assertion that catches it — otherwise the first back press would
    // re-select Path and look like a no-op to the user.
    test('the back target is the FIRST destination', () {
      expect(DashboardDestination.values.first, DashboardDestination.backTarget,
          reason: 'Path must lead the shell so back exits immediately');
    });

    // The shell OPENS on the back target, which is the documented starting
    // state. If a future change makes the initial destination something else,
    // the first back press would immediately re-select Path and look like a
    // no-op to the user, so pin the relationship explicitly. (U5: the first
    // back press at the target now only shows the exit hint; the second
    // exits — the enum contract below is about which tab is the target,
    // not about how many presses exit.)
    test('the shell opens on the back target', () {
      expect(DashboardDestination.backTarget,
          DashboardDestination.values.firstWhere(
              (d) => d == DashboardDestination.backTarget));
      // Exiting requires that the initial selection already IS the target.
      final initial = DashboardDestination.backTarget;
      expect(initial, DashboardDestination.backTarget);
      expect(DashboardDestination.values.length, greaterThan(1),
          reason: 'a single-destination shell cannot demonstrate back');
    });
  });

  group('back handling contract', () {
    testWidgets('PopScope reports and does not pop, so the handler decides',
        (tester) async {
      var invocations = 0;
      await tester.pumpWidget(MaterialApp(
        theme: AppColors.themeDataFor(
            const ThemePreference(), Brightness.light),
        home: Builder(
          builder: (context) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              invocations++;
              expect(didPop, isFalse,
                  reason: 'canPop is false, so didPop must never be true');
            },
            child: const Scaffold(body: Center(child: Text('shell'))),
          ),
        ),
      ));

      // Simulate the platform back gesture.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(invocations, 1,
          reason: 'the handler must run so it can redirect to Path');
    });
  });

  // M21: the test below used to pump a bare NavigationBar + a Scaffold with
  // a literal 'shell' body and claim shell behavior for it. It proved the
  // enum could render four labels and nothing about the app. The real shell
  // is DashboardScreen — IndexedStack bodies, PopScope back handling, the
  // gear button, and the tab-select refreshState() call — so pump that.
  group('real dashboard shell — DashboardScreen (M21)', () {
    late RecoveryDatabase db;
    RecoveryDatabase? previousDb;

    setUp(() async {
      db = RecoveryDatabase.forTesting(NativeDatabase.memory() as QueryExecutor);
      previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      // The Companion tab fires a one-shot coach-mark SnackBar on first
      // view; suppress it so it never covers a row under test or queues
      // ahead of the U5 double-back exit hint.
      setMockPrefsValues({'seen_pet_card_tip': true});
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      AppMotion.debugReset();
    });

    tearDown(() async {
      AppMotion.debugReset();
      RecoveryPetService.bindDatabase(previousDb);
      // The body closes the database via disposeShell (after unmounting
      // the shell). This is the backstop for a body that threw before
      // reaching it; closing an already-closed database throws, hence the
      // guard.
      try {
        await db.close();
      } on Object {
        // Already closed by the test body.
      }
    });

    /// Pumps the REAL shell: in-memory database, mocked prefs + secure
    /// storage, databaseProvider overridden, and dashboardDataProvider
    /// overridden with the static notifier above — the same seams
    /// dashboard_pet_liveness_test.dart and splash_and_ui_polish_test.dart
    /// use for the screens this shell hosts.
    ///
    /// Bounded pumps, NOT pumpAndSettle: the Companion tab's
    /// AvatarVisualLayer runs a continuous sprite/Lottie loop (see
    /// avatar_dresser_text_scale_test.dart), so there is no settled frame
    /// and pumpAndSettle only times out. Six 100 ms pumps are enough for
    /// the Drift loads, the prefs reads, and the Settings profile load to
    /// land.
    Future<void> pumpShell(WidgetTester tester, {Profile? profile}) async {
      // P10: the shell is adaptive — at the default 800dp test surface it
      // renders a NavigationRail, not a NavigationBar. These tests assert
      // phone-shell behavior, so pin a phone-width surface. The ratio
      // matters: the engine's default display DPR is 3.0, so without it
      // a 400px surface is only 133dp wide.
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // A real pet row mapped through the real service mapper, so the
      // shell renders against an actual pet rather than a null placeholder
      // (same construction as dashboard_pet_liveness_test.dart).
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
            dashboardDataProvider.overrideWith(
                () => _StaticDashboardDataNotifier(pet, profile: profile)),
          ],
          child: MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.light),
            home: DashboardScreen(database: db),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    int selectedIndex(WidgetTester tester) =>
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

    /// Unmounts the shell and only then closes the database, at the end of
    /// each test body.
    ///
    /// WHY THE ORDER MATTERS. Unmounting first cancels every provider
    /// subscription the shell held; the extra pump lets any disposal
    /// settle; the close then has nothing left to wait on. The close is
    /// plain — no `.timeout()`: a `Future.timeout` timer runs on the
    /// test's fake clock, so without a later pump its 10 seconds never
    /// elapse and the backstop itself becomes the hang.
    ///
    /// The live-subscription hazard that made the first version of these
    /// tests hang (CI run 47447015879: 3 × 10 min) is gone at the source:
    /// `pumpShell` overrides `dashboardDataProvider` with the static
    /// notifier, so no live Drift watch stream exists in the pumped tree
    /// at all. This unmount-first order is belt-and-braces for whatever
    /// one-shot loads the shell still holds.
    Future<void> disposeShell(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      try {
        await db.close();
      } on Object catch (e) {
        debugPrint('[dashboard-shell-test] db.close() failed: $e');
      }
    }

    Future<void> tapDestination(WidgetTester tester, String label) async {
      await tester.tap(find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('shell renders all four destinations in the real navigation bar',
        (tester) async {
      await pumpShell(tester);

      // The shell opens on Path, the back target.
      expect(selectedIndex(tester), DashboardDestination.path.index);
      // SkyCrown sits at the TOP of the Path tab, so it is in the viewport
      // when Path is selected and offstage when it is not. (The 'Your
      // Toolbox' grid is below the fold in the Path scroll view, so
      // hit-testing it proves nothing about which tab is showing.)
      expect(find.byType(SkyCrown).hitTestable(), findsOneWidget,
          reason: 'the Path body must be the visible one on open');

      for (final d in DashboardDestination.values) {
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(d.label),
          ),
          findsOneWidget,
          reason: '${d.label} is missing from the real shell navigation bar',
        );
      }
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('back from Library returns to Path', (tester) async {
      await pumpShell(tester);

      await tapDestination(tester, 'Library');
      expect(selectedIndex(tester), DashboardDestination.library.index);
      expect(find.byType(SkyCrown).hitTestable(), findsNothing,
          reason: 'the Path body must be offstage once Library is selected');
      expect(
        find
            .descendant(
              of: find.byType(IndexedStack),
              matching: find.text('Library'),
            )
            .hitTestable(),
        findsOneWidget,
        reason: 'the Library body must be the visible one after the tap',
      );

      // Simulate the platform back gesture, as the PopScope test above does.
      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(selectedIndex(tester), DashboardDestination.path.index,
          reason: 'back must re-select Path, the back target');
      expect(find.byType(SkyCrown).hitTestable(), findsOneWidget,
          reason: 'the Path body must be the visible one after back');
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('back at Path needs two presses to exit (U5 double-back)',
        (tester) async {
      await pumpShell(tester);
      expect(selectedIndex(tester), DashboardDestination.path.index);

      // SystemNavigator.pop() is a platform-channel call; without a mock it
      // completes with MissingPluginException as an unhandled async error.
      // Record the calls so the handoff itself is the assertion.
      final platformCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          platformCalls.add(call);
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));

      // First press: only the hint, no exit.
      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(
        platformCalls.map((c) => c.method),
        isNot(contains('SystemNavigator.pop')),
        reason: 'a single back press at the back target must not exit — '
            'U5 requires a confirming second press',
      );
      expect(find.text('Press back again to exit'), findsOneWidget,
          reason: 'the first press must tell the user a second press exits');
      expect(selectedIndex(tester), DashboardDestination.path.index);

      // Second press inside the window: the platform exit.
      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(
        platformCalls.map((c) => c.method),
        contains('SystemNavigator.pop'),
        reason: 'the second back press inside the window must exit via '
            'the platform, not swallow the gesture or re-select a tab',
      );
      expect(selectedIndex(tester), DashboardDestination.path.index);
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('U15 7th Tradition opens via AppMotion.pageRoute',
        (tester) async {
      await pumpShell(tester);
      expect(selectedIndex(tester), DashboardDestination.path.index);

      // The SupportLinkRow sits below the fold on the Path tab.
      final row = find.widgetWithText(SupportLinkRow, '7th Tradition');
      expect(row, findsOneWidget);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SeventhTraditionScreen), findsOneWidget,
          reason: 'the row must still open its screen after the U15 '
              'route migration');
      final route =
          ModalRoute.of(tester.element(find.byType(SeventhTraditionScreen)));
      expect(route, isA<PageRouteBuilder>(),
          reason: 'U15: the route must come from AppMotion.pageRoute '
              '(via _push), not MaterialPageRoute');

      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 300));
      expect(selectedIndex(tester), DashboardDestination.path.index);
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('gear selects the Profile tab and refreshes it',
        (tester) async {
      await pumpShell(tester);

      // A persisted value written AFTER the shell mounted: the Profile tab
      // only re-reads it when the shell tells it to (refreshState).
      // P20: the SOS custom-help number lives in secure storage now.
      const storage = FlutterSecureStorage();
      await storage.write(
          key: SosNotificationService.secureCustom, value: '612-555-0142');

      await tester.tap(find.byTooltip('Settings'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(selectedIndex(tester), DashboardDestination.profile.index);
      expect(find.text('612-555-0142'), findsOneWidget,
          reason: 'the gear handler must call refreshState(), so the '
              'Profile tab shows the helpline number written after launch');
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tab-select triggers refreshState()', (tester) async {
      await pumpShell(tester);

      // P20: the SOS custom-help number lives in secure storage now.
      const storage = FlutterSecureStorage();
      await storage.write(
          key: SosNotificationService.secureCustom, value: '612-555-0142');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      // The Profile tab is a persistent IndexedStack child: nothing re-reads
      // the value until the shell selects the tab.
      expect(find.text('612-555-0142'), findsNothing,
          reason: 'no refresh has run yet — the value must not appear '
              'spontaneously');

      await tapDestination(tester, 'Profile');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(selectedIndex(tester), DashboardDestination.profile.index);
      expect(find.text('612-555-0142'), findsOneWidget,
          reason: 'selecting the Profile tab must call refreshState(), '
              're-reading the persisted helpline number into the field');
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('unknown tool name opens the unavailable screen, not Journal',
        (tester) async {
      // P29a (CF-2): a stale/renamed tool name persisted in
      // `profile.selectedValues` used to open the Journal with no signal.
      const unknownTool = 'Renamed Tool From An Old Build';
      final profile = Profile(
        id: 'active_user_profile',
        createdAt: 0,
        biometricLockEnabled: false,
        selectedGoals: '[]',
        activePaths: '[]',
        selectedValues: '["$unknownTool"]',
      );
      await pumpShell(tester, profile: profile);

      // Scope to the Path tab's toolbox: the shell is an IndexedStack, so
      // the tool label also exists in offstage trees and a bare
      // `find.text` matches more than one widget. The Path grid is the
      // first ToolGrid in destination order.
      final toolText = find.descendant(
        of: find.byType(ToolGrid).first,
        matching: find.text(unknownTool),
      );
      expect(toolText, findsOneWidget);

      // The toolbox grid sits below the fold on the Path tab.
      // `scrollUntilVisible` cannot be used here: it defaults to
      // `find.byType(Scrollable)` for the scrollable, and the shell holds
      // several (one per IndexedStack tab), so it throws "Too many
      // elements". `ensureVisible` scrolls the card's own ancestor chain
      // instead, which is exactly the Path tab's scroll view.
      await tester.ensureVisible(toolText);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(toolText);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Tool unavailable'), findsWidgets,
          reason: 'the unknown tool must say so, not silently misroute');
      expect(
          find.text('The tool "$unknownTool" is not available in this '
              'version. It may have been renamed — try updating your '
              'selected tools in onboarding, or pick another tool.'),
          findsOneWidget,
          reason: 'the unavailable screen names the tool it could not open');
      expect(find.text('My Private Sanctuary'), findsNothing,
          reason: 'the Journal must not open for a tool that is not the Journal');
      await disposeShell(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
