// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/ui_polish_reduce_motion_test.dart
//
// U14: the two remaining unguarded animations honour reduce-motion — the
// constellation star-focus zoom and the pet-trial lunge. Both tests pin the
// OBSERVABLE difference, not the guard itself: under reduce-motion the end
// state lands immediately (focus badge at full opacity / no lunge offset),
// without it the animation is mid-flight on the same frame.

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/core/constellation_geometry.dart';
import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/constellation_screen.dart';
import 'package:recovery_for_all/screens/pet_trials_screen.dart';
import 'package:recovery_for_all/services/feedback_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';

import 'prefs_test_helper.dart';

/// The shell's data provider, pinned to a canned ready state — copied from
/// `test/dashboard_navigation_test.dart`, which documents why the real
/// notifier's live Drift subscription must never be pumped: it wedged whole
/// CI runs on teardown stalls.
class _StaticDashboardDataNotifier extends DashboardDataNotifier {
  final RecoveryPet _pet;

  _StaticDashboardDataNotifier(this._pet);

  @override
  DashboardDataState build() =>
      DashboardDataState(pet: _pet, loading: false, profile: null);

  @override
  Future<void> refreshPet() async {}

  @override
  Future<void> refreshProfile() async {}

  @override
  Future<void> setPet(RecoveryPet pet) async {}

  @override
  Future<void> setRaid(ActiveRaid raid) async {}
}

RecoveryPet _testPet() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return RecoveryPetService.petFromRow(
    RecoveryPetRow(
      id: 'active_pet',
      name: 'Ash',
      speciesOrStyle: 'wolf',
      energy: 100,
      bond: 40,
      mood: 'content',
      sparks: 120,
      unlockedItems: '[]',
      equippedOutfit: '[]',
      lastFedAt: now,
      createdAt: now,
      equippedSlotsJson: '[]',
      pathLevel: 1,
      pathXp: 0,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('constellation focus respects reduce-motion (U14)', () {
    late RecoveryDatabase db;

    setUp(() async {
      db = RecoveryDatabase.forTesting(
        NativeDatabase.memory() as QueryExecutor,
      );
      setMockPrefsValues({});
      await db.addConstellationPoint(
        ConstellationPoint(
          id: 'test_star_1',
          title: 'Test Star',
          category: 'milestone',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          positionX: 0.5,
          positionY: 0.5,
        ),
      );
    });

    tearDown(() async {
      try {
        await db.close();
      } on Object {
        // Already closed by a test body.
      }
    });

    /// The canvas root: the only [GestureDetector] in the tree with an
    /// [onTapUp] over a [Stack]. (The AppBar title is a GestureDetector
    /// too, but it has `onTap` over a Row, and the 3D toggle is an InkWell.)
    Finder canvasGesture() => find.byWidgetPredicate(
      (w) => w is GestureDetector && w.onTapUp != null && w.child is Stack,
    );

    Future<void> pumpSky(
      WidgetTester tester, {
      required bool reduceMotion,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduceMotion),
            child: ConstellationScreen(database: db),
          ),
        ),
      );
      // The points arrive on a Drift watch stream; wait for the canvas.
      for (var i = 0; i < 10 && canvasGesture().evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(canvasGesture(), findsOneWidget);
    }

    /// Screen point of the single star. One milestone point lands at
    /// radius 0.42/sqrt(2) on angle 0 (see `_phyllotaxisNodes`):
    /// normalised (0.297, 0) — but the point the hit-test sees is NOT
    /// that offset from the centre: `clampSkyPan` re-centres a sky
    /// that fits the canvas, so a one-star sky sits dead centre and
    /// the tap must use the same clamped pan the `onTapUp` handler
    /// uses, or it lands ~107dp off the star and focuses nothing.
    Offset starPoint(WidgetTester tester) {
      final size = tester.getSize(canvasGesture());
      final origin = tester.getTopLeft(canvasGesture());
      final pan = clampSkyPan(
        normalised: const [Offset(0.29698, 0)],
        size: size,
        zoom: 1.0,
        desired: Offset.zero,
      );
      return origin + skyPositionOf(const Offset(0.29698, 0), size, 1.0, pan);
    }

    /// Opacity of the focus badge. Scoped to the canvas subtree: tapping a
    /// star also opens the details bottom sheet, which shows the same title
    /// in the overlay.
    double badgeOpacity(WidgetTester tester) {
      final opacity = tester.widget<Opacity>(
        find.descendant(of: canvasGesture(), matching: find.byType(Opacity)),
      );
      return opacity.opacity;
    }

    /// Unmounts the sky inside the body: cancelling the points watch
    /// stream schedules Drift's zero-duration `markAsClosed` timer,
    /// which the framework fails the test for if it is still pending
    /// when the tree is disposed — and closing the database while the
    /// stream is still subscribed hangs the close. Same shape as
    /// `unmountTree` in `journal_decrypt_cache_test.dart`. The
    /// trailing pump MUST carry a duration: a bare `pump()` never
    /// advances the fake clock, so a zero-duration timer created
    /// during the unmount frame would never fire.
    Future<void> unmountSky(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    Finder badgeTitle(WidgetTester tester) =>
        find.descendant(of: canvasGesture(), matching: find.text('Test Star'));

    testWidgets('focus lands instantly under reduce-motion', (tester) async {
      try {
        await pumpSky(tester, reduceMotion: true);
        await tester.tapAt(starPoint(tester));
        await tester.pump();
        expect(
          badgeTitle(tester),
          findsOneWidget,
          reason: 'the tap must focus the star',
        );
        expect(
          badgeOpacity(tester),
          1.0,
          reason:
              'under reduce-motion the 500 ms focus zoom collapses to '
              'zero, so the badge is fully visible on the first frame',
        );
        expect(tester.takeException(), isNull);
      } finally {
        await unmountSky(tester);
      }
    });

    testWidgets('focus animates in without reduce-motion', (tester) async {
      try {
        await pumpSky(tester, reduceMotion: false);
        await tester.tapAt(starPoint(tester));
        await tester.pump();
        expect(
          badgeTitle(tester),
          findsOneWidget,
          reason: 'the tap must focus the star',
        );
        expect(
          badgeOpacity(tester),
          0.0,
          reason:
              'without reduce-motion the badge starts transparent and '
              'fades in over 500 ms — no time has advanced yet',
        );
        expect(tester.takeException(), isNull);
      } finally {
        await unmountSky(tester);
      }
    });
  });

  group('pet trial lunge respects reduce-motion (U14)', () {
    late RecoveryDatabase db;
    RecoveryDatabase? previousDb;

    setUp(() async {
      db = RecoveryDatabase.forTesting(
        NativeDatabase.memory() as QueryExecutor,
      );
      previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      // Skip the first-run tutorial sheet — it would cover the lobby.
      setMockPrefsValues({'seen_trials_tutorial': true});
      // `_startBattle` reads the install salt from secure storage; without
      // a platform mock the read never resolves and the battle never
      // starts (same setup as `accessibility_contracts_test.dart`).
      FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
        {},
      );
      // Capture SFX instead of opening audio plugin channels.
      FeedbackService.debugPlayHook = (_, _) async {};
    });

    tearDown(() async {
      FeedbackService.debugResetPool();
      RecoveryPetService.bindDatabase(previousDb);
      try {
        await db.close();
      } on Object {
        // Already closed by a test body.
      }
    });

    Future<void> pumpTrials(
      WidgetTester tester, {
      required bool reduceMotion,
    }) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            dashboardDataProvider.overrideWith(
              () => _StaticDashboardDataNotifier(_testPet()),
            ),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduceMotion),
              child: const PetTrialsScreen(),
            ),
          ),
        ),
      );
      // Bounded pumps, NOT pumpAndSettle: the trial ambience runs a
      // continuous animation, so there is no settled frame.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    /// Starts a battle and waits for the combat deck. The lobby ALSO shows
    /// ability names (loadout chips), so readiness is the lobby leaving —
    /// `Begin Trial` gone — not the ability name appearing.
    Future<void> beginTrial(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Begin Trial'));
      await tester.pump();
      await tester.tap(find.text('Begin Trial'));
      for (
        var i = 0;
        i < 10 && find.text('Begin Trial').evaluate().isNotEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.text('Begin Trial'),
        findsNothing,
        reason: 'the battle must have started',
      );
      expect(
        find.text('Meeting Rally'),
        findsOneWidget,
        reason: 'the combat deck must be showing',
      );
    }

    /// The lunge: the monster stage translated 14dp right.
    Finder lungedMonster() => find.byWidgetPredicate(
      (w) => w is Transform && w.transform.getTranslation().x == 14.0,
    );

    testWidgets('a strike lunges the monster without reduce-motion', (
      tester,
    ) async {
      await pumpTrials(tester, reduceMotion: false);
      await beginTrial(tester);
      await tester.ensureVisible(find.text('Meeting Rally'));
      await tester.pump();
      await tester.tap(find.text('Meeting Rally'));
      await tester.pump();
      // 'Hit!' proves the ability ran; the lunge is its motion.
      expect(find.text('Hit!'), findsOneWidget);
      expect(
        lungedMonster(),
        findsOneWidget,
        reason: 'the strike must lunge the monster 14dp',
      );
      // Let the strike's aftermath run out before the body returns:
      // the 'Hit!' pop fades on a 900 ms timer and the enemy reply
      // spawns its own pop after 500 ms, so the fake clock must pass
      // ~1.5 s or the framework fails the test for timers still
      // pending at disposal.
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('no lunge under reduce-motion; the strike still lands', (
      tester,
    ) async {
      await pumpTrials(tester, reduceMotion: true);
      await beginTrial(tester);
      await tester.ensureVisible(find.text('Meeting Rally'));
      await tester.pump();
      await tester.tap(find.text('Meeting Rally'));
      await tester.pump();
      expect(
        find.text('Hit!'),
        findsOneWidget,
        reason: 'reduce-motion suppresses the motion, not the strike',
      );
      expect(
        lungedMonster(),
        findsNothing,
        reason: 'under reduce-motion the monster must not move',
      );
      // Same aftermath timers as the motion case (the 'Hit!' pop and
      // the enemy reply); the clock must run past them before the body
      // returns or the framework fails the test for pending timers.
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  });
}
