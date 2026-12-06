// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/accessibility_contracts_test.dart
//
// Phase 12. The a11y audit fixed a large set of real defects, but almost none
// of it was protected by a test, and a Semantics wrapper is exactly the kind
// of change a later refactor deletes as "redundant" without anyone noticing
// the screen-reader regression.
//
// These tests assert CONTRACTS, not styling: that a control announces as a
// button, that a disabled control announces disabled AND does not fire, that
// state otherwise visible only as colour or a painted shape is exposed as a
// value, and that the accessible name is announced ONCE.
//
// Why a hand-rolled tree walk instead of `find.bySemanticsLabel`:
// that finder tests `element.renderObject.debugSemantics`, which is NOT the
// node the platform sees. A dump of the real tree showed a Semantics wrapper
// whose label was "Call 988. Sub Line" still reported zero matches, because
// the annotation had been merged into a child node. Walking
// `renderView.owner!.semanticsOwner!.rootSemanticsNode!` looks at exactly what
// an accessibility service would, and it is what caught the double-announcement
// defect below. See `_allNodes` for which owner to read and why.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'package:recovery_for_all/core/motion/app_motion.dart';
import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/core/providers.dart' show databaseProvider;
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/avatar_dresser_screen.dart';
import 'package:recovery_for_all/screens/chatbot_screen.dart';
import 'package:recovery_for_all/screens/community_feed_screen.dart';
import 'package:recovery_for_all/screens/constellation_screen.dart';
import 'package:recovery_for_all/screens/coping_tool_screen.dart';
import 'package:recovery_for_all/screens/daily_reflection_screen.dart';
import 'package:recovery_for_all/screens/dashboard_screen.dart';
import 'package:recovery_for_all/screens/fellowship_sync_screen.dart';
import 'package:recovery_for_all/screens/literature_library_screen.dart';
import 'package:recovery_for_all/screens/pet_trials_screen.dart';
import 'package:recovery_for_all/screens/settings_screen.dart';
import 'package:recovery_for_all/screens/sobriety_counter_screen.dart';
import 'package:recovery_for_all/services/community_feed_service.dart';
import 'package:recovery_for_all/services/companion_guide_service.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/avatar_visual_layer.dart';
import 'package:recovery_for_all/widgets/companion_guide_overlay.dart';
import 'package:recovery_for_all/widgets/dashboard_cards.dart';
import 'package:recovery_for_all/widgets/dashboard_sections.dart';
import 'package:recovery_for_all/widgets/skill_tree_modal.dart';
import 'package:recovery_for_all/widgets/wellness_wheel_widget.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: AppColors.themeDataFor(const ThemePreference(), Brightness.dark),
    home: Scaffold(body: child),
  );
}

List<SemanticsNode> _allNodes(WidgetTester tester) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode node) {
    out.add(node);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  // The root is the per-VIEW pipeline owner's, not the binding root's. Two
  // traps, and both look completely reasonable in source:
  //
  //  1. `binding.rootPipelineOwner.semanticsOwner` is NULL in a widget test.
  //     Modern Flutter gives each `View` its own `PipelineOwner` hung off the
  //     root, and THAT one carries the SemanticsOwner. Reading the root owner
  //     throws "Null check operator used on a null value".
  //  2. `binding.pipelineOwner` is a *different*, legacy PipelineOwner
  //     instance (see RendererBinding), not an alias for the root. It works,
  //     and it is what the framework's docs told us to do for years, which is
  //     exactly why it is a trap.
  //
  // This is the same expression flutter_test uses internally, in
  // `finders.dart`: `renderView.owner!.semanticsOwner!.rootSemanticsNode!`.
  for (final renderView in tester.binding.renderViews) {
    walk(renderView.owner!.semanticsOwner!.rootSemanticsNode!);
  }
  return out;
}

/// The single node whose label CONTAINS [phrase].
///
/// Containment rather than equality on purpose: a Semantics label that does
/// not exclude its children is concatenated with them, so the tree legitimately
/// holds "Open Skill Tree. Kin, level 3, 45 of 100 XP." as a prefix of a
/// longer string on some widgets.
SemanticsNode _nodeContaining(WidgetTester tester, String phrase) {
  final hits = _allNodes(tester).where((n) => n.label.contains(phrase)).toList();
  expect(hits, hasLength(1),
      reason: 'expected exactly one node whose label contains "$phrase"; '
          'labels were: ${_allNodes(tester).map((n) => n.label).toList()}');
  return hits.single;
}

/// The single node whose label is exactly [label].
SemanticsNode _nodeWithLabel(WidgetTester tester, String label) {
  final hits = _allNodes(tester).where((n) => n.label == label).toList();
  expect(hits, hasLength(1),
      reason: 'expected exactly one node labelled "$label"; labels were: '
          '${_allNodes(tester).map((n) => n.label).toList()}');
  return hits.single;
}

/// The single node whose [SemanticsData.tooltip] is exactly [tooltip].
///
/// IconButtons carry an EMPTY label — their tooltip does not surface as a
/// label (see the library-links group) — so the accessible name lives in
/// the tooltip property, where the Tooltip widget puts it
/// (`SemanticsData.tooltip`, not `label`). A tooltip of '' is the default,
/// so an exact match against a non-empty message is unambiguous.
SemanticsNode _nodeWithTooltip(WidgetTester tester, String tooltip) {
  final hits = _allNodes(tester)
      .where((n) => n.getSemanticsData().tooltip == tooltip)
      .toList();
  expect(hits, hasLength(1),
      reason: 'expected exactly one node with tooltip "$tooltip"; '
          'tooltips were: ${_allNodes(tester).map((n) => n.getSemanticsData().tooltip).where((t) => t.isNotEmpty).toList()}');
  return hits.single;
}

/// Whether any node in the tree carries [tooltip] as its semantics tooltip.
bool _hasTooltip(WidgetTester tester, String tooltip) =>
    _allNodes(tester).any((n) => n.getSemanticsData().tooltip == tooltip);

/// Runs [body] with semantics enabled, disposing the handle deterministically.
///
/// The handle must be disposed BEFORE the test ends: `flutter_test` verifies
/// that in `_endOfTestVerifications`, which runs before tearDown callbacks, so
/// an `addTearDown(handle.dispose)` is too late and fails every test.
Future<void> _withSemantics(
    WidgetTester tester, Future<void> Function() body) async {
  final handle = tester.ensureSemantics();
  try {
    await body();
  } finally {
    handle.dispose();
  }
}

/// Nodes whose label fully matches [pattern] (callers anchor with ^...$).
List<SemanticsNode> _nodesMatching(WidgetTester tester, RegExp pattern) {
  return _allNodes(tester).where((n) => pattern.hasMatch(n.label)).toList();
}

/// Bounded pump loop: pumps until [condition] holds, never `pumpAndSettle`
/// (several of these screens run repeating animations or a 1 Hz ticker).
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxPumps = 60,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (condition()) return;
  }
}

/// A level-1 pet row, the way the service writes one.
Future<void> _seedPet(RecoveryDatabase db) async {
  final now = DateTime.now().millisecondsSinceEpoch;
  await db.upsertPet(RecoveryPetRow(
    id: RecoveryPetService.defaultPetId,
    name: 'Ash',
    speciesOrStyle: 'wolf',
    energy: 80,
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
  ));
}

void main() {
  group('SosTile', () {
    testWidgets('announces one combined name, as a button', (tester) async {
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(
          SosTile(
            icon: Icons.phone_in_talk,
            color: Colors.red,
            title: 'Call 988',
            subtitle: 'Suicide & Crisis Lifeline · 24/7',
            onTap: () {},
          ),
        ));
        await tester.pump();

        // SAFETY: every SOS destination must be operable by a screen reader.
        final node = _nodeWithLabel(
            tester, 'Call 988. Suicide & Crisis Lifeline · 24/7');
        expect(node.flagsCollection.isButton, isTrue,
            reason: 'SOS tiles must announce as buttons, not static text');
      });
    });

    testWidgets('announces the name exactly once', (tester) async {
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(
          SosTile(
            icon: Icons.phone_in_talk,
            color: Colors.red,
            title: 'Call 988',
            subtitle: 'Suicide & Crisis Lifeline · 24/7',
            onTap: () {},
          ),
        ));
        await tester.pump();

        // Phase 12 defect, found by dumping the real semantics tree: without
        // `excludeSemantics` the curated label was concatenated with the
        // ListTile's own title and subtitle, so the line was read twice.
        final spoken = _allNodes(tester)
            .where((n) => n.label.contains('Call 988'))
            .map((n) => n.label)
            .toList();
        expect(spoken, ['Call 988. Suicide & Crisis Lifeline · 24/7'],
            reason: 'a screen reader must not hear this destination twice');
      });
    });

    testWidgets('disabled tile announces disabled and does not fire',
        (tester) async {
      await _withSemantics(tester, () async {
        var pressed = 0;
        await tester.pumpWidget(_host(
          SosTile(
            icon: Icons.person_pin_circle,
            color: Colors.blue,
            title: 'Call Sponsor',
            subtitle: 'Add in Settings',
            enabled: false,
            onTap: () => pressed++,
          ),
        ));
        await tester.pump();

        final node = _nodeWithLabel(tester, 'Call Sponsor. Add in Settings');
        expect(node.flagsCollection.isButton, isTrue);
        // isEnabled is a Tristate, not a bool, so "not enabled" is anything
        // other than an explicit true.
        expect(node.flagsCollection.isEnabled, isNot(Tristate.isTrue),
            reason: '"Call Sponsor" with no sponsor linked must announce as '
                'unavailable, otherwise a screen-reader user taps a dead end');

        await tester.tap(find.byType(SosTile));
        await tester.pump();
        expect(pressed, 0, reason: 'a disabled SOS tile must not be tappable');
      });
    });

    testWidgets('excluding children must not cost the tile its tap action',
        (tester) async {
      // A button with a role but no action is worse than no button at all, and
      // this is exactly what excludeSemantics would have caused.
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(
          SosTile(
            icon: Icons.phone_in_talk,
            color: Colors.red,
            title: 'Call 988',
            subtitle: 'Suicide & Crisis Lifeline · 24/7',
            onTap: () {},
          ),
        ));
        await tester.pump();

        final node = _nodeWithLabel(
            tester, 'Call 988. Suicide & Crisis Lifeline · 24/7');
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue,
            reason: 'the SOS destination must be actionable by a screen reader');
      });
    });
  });

  group('dashboard cards carry one combined accessible name', () {
    testWidgets('ToolCard', (tester) async {
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(
          ToolCard(
            label: 'Meeting Finder',
            subtitle: 'Live and upcoming',
            icon: Icons.groups_outlined,
            onTap: () {},
          ),
        ));
        await tester.pump();

        final node = _nodeWithLabel(tester, 'Meeting Finder. Live and upcoming');
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      });
    });

    testWidgets('SupportLinkRow', (tester) async {
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(
          SupportLinkRow(
            icon: Icons.qr_code_scanner,
            title: 'Fellowship Handshake',
            subtitle: 'QR connect, offline, private',
            onTap: () {},
          ),
        ));
        await tester.pump();

        final node = _nodeWithLabel(
            tester, 'Fellowship Handshake. QR connect, offline, private');
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      });
    });

    testWidgets('PledgeCard names its unpledged action', (tester) async {
      await _withSemantics(tester, () async {
        await tester.pumpWidget(
            _host(PledgeCard(pledged: false, onPledge: () {})));
        await tester.pump();

        // Exact match matters here: the adjacent sentence "Today I pledge to
        // stay the course." also contains the words "I pledge", and matching
        // on a substring would find both nodes.
        final node = _nodeWithLabel(tester, 'I pledge');
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      });
    });
  });

  group('state conveyed only as colour or a painted shape is spoken', () {
    testWidgets('SkyCrown announces the empty star count and is operable',
        (tester) async {
      await _withSemantics(tester, () async {
        var taps = 0;
        await tester.pumpWidget(_host(
          SkyCrown(
            nodes: const [],
            skyName: 'Recovery for All',
            onTap: () => taps++,
          ),
        ));
        await tester.pump();

        final node = _nodeContaining(tester, 'Open your constellation');
        expect(node.flagsCollection.isButton, isTrue,
            reason: 'the constellation is the top dashboard surface; it must '
                'be operable without sight');
        expect(node.label, contains('no stars yet'),
            reason: '"0 stars" and "no stars yet" are different states');
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

        await tester.tap(find.byType(SkyCrown));
        expect(taps, 1);
      });
    });

    testWidgets('CompanionSection announces level and XP', (tester) async {
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(
          CompanionSection(
            pet: _pet(),
            onTap: () {},
            onCheckIn: () {},
            onWalk: () {},
            onOpen: () {},
          ),
        ));
        await tester.pump();

        // 145 XP => level 3 with 45 into the current level. The XP used to be
        // visible only as a LinearProgressIndicator, which announces nothing.
        final node = _nodeContaining(tester, 'Open Skill Tree');
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.label, contains('45 of 100 XP'));
      });
    });

    testWidgets('CompanionSection keeps its nested care actions reachable',
        (tester) async {
      // CompanionSection cannot use excludeSemantics: doing so would drop the
      // check-in and walk buttons from the tree entirely. This pins that.
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(
          CompanionSection(
            pet: _pet(),
            onTap: () {},
            onCheckIn: () {},
            onWalk: () {},
            onOpen: () {},
          ),
        ));
        await tester.pump();

        final actionable = _allNodes(tester)
            .where((n) => n.getSemanticsData().hasAction(SemanticsAction.tap))
            .length;
        expect(
            actionable,
            greaterThanOrEqualTo(3),
            reason: 'skill tree, check in, walk and open must all stay operable');
      });
    });
  });

  group('WellnessWheel is adjustable without sight', () {
    // The six spokes are painted into a CustomPainter, which emits no
    // semantics nodes at all. Before the fix the entire six-dimension
    // check-in was invisible to a screen reader; it is the highest-value
    // a11y contract in the app, so it is pinned here.
    testWidgets('exposes one slider node speaking all six dimensions',
        (tester) async {
      await _withSemantics(tester, () async {
        await tester.pumpWidget(
            _host(WellnessWheelWidget(initialScores: const {})));
        await tester.pump();

        // The child subtree is ExcludeSemantics, so this is unambiguous.
        final node = _nodeContaining(tester, 'Wellness check-in wheel');
        expect(node.flagsCollection.isSlider, isTrue);
        for (final dim in const [
          'Spiritual',
          'Intellectual',
          'Emotional',
          'Physical',
          'Social',
          'Occupational',
        ]) {
          expect(node.label, contains(dim),
              reason: '$dim must be spoken, not just the focused spoke');
        }
        expect(node.label, contains('(adjusting)'),
            reason:
                'the user must know which spoke increase/decrease will move');
      });
    });

    testWidgets('announces its value and what increase/decrease will do',
        (tester) async {
      await _withSemantics(tester, () async {
        await tester.pumpWidget(
            _host(WellnessWheelWidget(initialScores: const {})));
        await tester.pump();

        final node = _nodeContaining(tester, 'Wellness check-in wheel');

        // Unscored dimensions start at 0.5 => "5 out of 10".
        expect(node.value, '5 out of 10');
        // Flutter's own debug assert requires these whenever the increase and
        // decrease actions are present, so asserting the strings is a faithful
        // proxy for "the actions are wired and announced".
        expect(node.increasedValue, '6 out of 10');
        expect(node.decreasedValue, '4 out of 10');
      });
    });

    testWidgets('adjusting the wheel reports new scores', (tester) async {
      Map<String, double>? captured;
      await tester.pumpWidget(_host(
        WellnessWheelWidget(
          initialScores: const {},
          onScoresChanged: (s) => captured = s,
        ),
      ));

      await tester.tap(find.byType(WellnessWheelWidget));
      await tester.pump();

      expect(captured, isNotNull,
          reason: 'changing the wheel must report the new scores upward');
      expect(captured!.length, 6,
          reason: 'all six dimensions are always reported together');
    });
  });

  // UI/UX 6 — semantics doubling sweep. One real-semantics-tree test per
  // LIVE widget touched by the sweep. The two dead-widget sites
  // (QuestProgressCard, CooperativeQuestCard) are intentionally NOT covered:
  // no production code renders them, and the parallel dead-code-sweep PR
  // deletes them — a contract test on a widget nothing mounts would pin a
  // corpse, not a behaviour.
  group('semantics doubling sweep (UI/UX 6)', () {
    testWidgets('trials battle announces Resolve, Focus and abilities once',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      SharedPreferences.setMockInitialValues({'seen_trials_tutorial': true});
      // The battle view is tall: at the default 800x600 test surface its
      // Column overflows by 153px (first CI run), which is a surface
      // problem, not a semantics problem. Pin the tall surface the
      // daily-reflection tests use.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final db = RecoveryDatabase.forTesting(
          NativeDatabase.memory() as QueryExecutor);
      final previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      try {
        await _seedPet(db);
        await _withSemantics(tester, () async {
          await tester.pumpWidget(ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppColors.themeDataFor(
                  const ThemePreference(), Brightness.dark),
              home: const PetTrialsScreen(),
            ),
          ));
          await _pumpUntil(
              tester, () => find.text('Begin Trial').evaluate().isNotEmpty);
          await tester.ensureVisible(find.text('Begin Trial'));
          await tester.tap(find.text('Begin Trial'));
          await _pumpUntil(
              tester, () => find.text('Resolve').evaluate().isNotEmpty);

          // Before the fix each of these labels was concatenated with its
          // own children ("Resolve 20 of 20. Resolve. 20 / 20"), so the
          // exact-match assertions below matched nothing.
          expect(_nodesMatching(tester, RegExp(r'^Resolve \d+ of \d+$')),
              hasLength(1),
              reason:
                  'the Resolve row must announce once, not label + text');
          expect(_nodesMatching(tester, RegExp(r'^Focus \d+ of 5$')),
              hasLength(1),
              reason: 'the Focus row must announce once, not label + text');
          final abilities =
              _nodesMatching(tester, RegExp(r'^.+, \d+ Focus$'));
          expect(abilities, isNotEmpty,
              reason: 'at least one ability button must render');
          for (final node in abilities) {
            expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
                isTrue,
                reason: 'excluding an ability button must not cost it its '
                    'tap action');
          }
        });
      } finally {
        RecoveryPetService.bindDatabase(previousDb);
        try {
          await db.close();
        } catch (_) {}
      }
    });

    testWidgets('skill tree perk announces its curated name once',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final db = RecoveryDatabase.forTesting(
          NativeDatabase.memory() as QueryExecutor);
      final previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      try {
        await _seedPet(db);
        await _withSemantics(tester, () async {
          await tester.pumpWidget(ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppColors.themeDataFor(
                  const ThemePreference(), Brightness.dark),
              home: Scaffold(body: SkillTreeModal(database: db)),
            ),
          ));
          await _pumpUntil(tester,
              () => find.textContaining('First Light').evaluate().isNotEmpty);

          // Level-1 pet, so the level-1 perk is earned. Before the fix the
          // node read "First Light, level 1, earned. Lv 1 • First Light.
          // Ember Seeker • Path begins (4 Trial slots)".
          _nodeWithLabel(tester, 'First Light, level 1, earned');
        });
      } finally {
        RecoveryPetService.bindDatabase(previousDb);
        try {
          await db.close();
        } catch (_) {}
      }
    });

    testWidgets('feed reaction buttons announce name and count once',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      PrivacyCapabilityService.resetForTesting();
      CommunityFeedService.resetTestingOverrides();
      final db = RecoveryDatabase.forTesting(
          NativeDatabase.memory() as QueryExecutor);
      final feed = CommunityFeedService(db);
      try {
        await db.addFeedPost(FeedPost(
          id: 'p1',
          authorAlias: 'Anon',
          kind: 'story',
          body: 'hello',
          needsSupport: false,
          status: 'visible',
          flagCount: 0,
          strengthCount: 0,
          proudCount: 0,
          respectCount: 0,
          createdAt: 1,
          isMine: true,
        ));
        await _withSemantics(tester, () async {
          await tester.pumpWidget(ProviderScope(
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: CommunityFeedScreen(database: db, feedService: feed),
            ),
          ));
          await _pumpUntil(
              tester, () => find.text('hello').evaluate().isNotEmpty);

          // Remote writes are fail-closed in tests, so reactions are paused
          // and the label carries that state. In the paused state the three
          // reaction nodes have no action or flag to keep them apart, so
          // they merge into the post-card node — an exact-label assertion
          // cannot hold. Count occurrences instead: before the fix each
          // reaction name appeared twice (once in its own Semantics label,
          // once in the child Text); after it, once.
          _nodeContaining(tester, 'strength, 0 (reactions paused)');
          final labels = _allNodes(tester).map((n) => n.label).toList();
          int occurrences(String word) => labels
              .map((label) => RegExp('\\b$word\\b').allMatches(label).length)
              .fold(0, (a, b) => a + b);
          for (final reaction in ['strength', 'proud', 'respect']) {
            expect(occurrences(reaction), 1,
                reason: 'the $reaction reaction must announce once, not '
                    'label + text');
          }
        });
      } finally {
        feed.dispose();
        try {
          await db.close();
        } catch (_) {}
        CommunityFeedService.resetTestingOverrides();
        PrivacyCapabilityService.resetForTesting();
      }
    });

    testWidgets('dresser cells announce label and cost once, still tappable',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final db = RecoveryDatabase.forTesting(
          NativeDatabase.memory() as QueryExecutor);
      final previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.dark),
            home: AvatarDresserScreen(initialPet: _pet()),
          ));
          await _pumpUntil(tester,
              () => find.text('Soft Glow').evaluate().isNotEmpty);

          // First body-category cell. Before the fix the node read
          // "Soft Glow, 0 Sparks\nSoft Glow\nFree".
          final node = _nodeWithLabel(tester, 'Soft Glow, 0 Sparks');
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
              isTrue,
              reason: 'excluding a dresser cell must not cost it its tap '
                  'action');
        });
      } finally {
        RecoveryPetService.bindDatabase(previousDb);
        try {
          await db.close();
        } catch (_) {}
      }
    });

    testWidgets('sobriety milestone announces state once', (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      // The details sheet is tall (8 milestone rows + lapses + button);
      // pin the tall surface the daily-reflection tests use so it fits
      // without scrolling.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final db = RecoveryDatabase.forTesting(
          NativeDatabase.memory() as QueryExecutor);
      final previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      try {
        await db.addCounter(Counter(
          id: 'c1',
          label: 'Alcohol',
          startDateTime: DateTime.now()
              .subtract(const Duration(days: 40))
              .millisecondsSinceEpoch,
          isActive: true,
          dailyCost: 0,
        ));
        await _withSemantics(tester, () async {
          await tester.pumpWidget(MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.dark),
            home: SobrietyCounterScreen(database: db),
          ));
          await _pumpUntil(
              tester, () => find.text('Alcohol').evaluate().isNotEmpty);
          await tester.tap(find.text('Alcohol'));
          await _pumpUntil(
              tester,
              () => find.text('Your Body & Brain Are Healing')
                  .evaluate()
                  .isNotEmpty);
          // The sheet is a new modal route: its semantics attach a frame or
          // two after its widgets do — the first CI run saw only the
          // route's barrier ("Scrim") and shell ("Dialog") when asserted
          // immediately, and 30 plain pumps did not attach the content
          // either (fourth CI run). The sheet's entrance animation is
          // driven by fake time, so advance it in the same 100ms increments
          // `_pumpUntil` uses — those never hung — waiting for the milestone
          // node itself, bounded. (Advancing the clock with 300ms pumps
          // hung this test for the full 10-minute timeout in the second CI
          // run, so never use large increments here.)
          const milestoneLabel =
              '30 day milestone, Liver fat drops measurably; clearer mood regulation, reached';
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
            if (_allNodes(tester).any((n) => n.label == milestoneLabel)) {
              break;
            }
          }

          // 40 days in, the 30-day alcohol milestone is reached. Before the
          // fix the node read "30 day milestone, Liver fat drops measurably;
          // clearer mood regulation, reached. 30d • Liver fat drops
          // measurably; clearer mood regulation".
          _nodeWithLabel(tester, milestoneLabel);
        });
      } finally {
        RecoveryPetService.bindDatabase(previousDb);
        try {
          await db.close();
        } catch (_) {}
      }
    });

    testWidgets('reflection mood buttons announce each mood once',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      JournalCryptoService.lockSession();
      final masterKey =
          Uint8List.fromList(List<int>.generate(32, (i) => i + 10));
      const storage = FlutterSecureStorage();
      await storage.write(
          key: 'journal_master_key_v1', value: base64Encode(masterKey));
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.dark),
            home: DailyReflectionScreen(database: db),
          ));
          await _pumpUntil(
              tester, () => find.text('Okay').evaluate().isNotEmpty);

          // Before the fix the node read "Okay\nOkay".
          final node = _nodeWithLabel(tester, 'Okay');
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
              isTrue,
              reason: 'excluding a mood button must not cost it its tap '
                  'action');
        });
      } finally {
        JournalCryptoService.lockSession();
        await db.close();
      }
    });

    testWidgets('library links announce title and subtitle once',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await _withSemantics(tester, () async {
        await tester.pumpWidget(MaterialApp(
          theme:
              AppColors.themeDataFor(const ThemePreference(), Brightness.dark),
          home: const LiteratureLibraryScreen(),
        ));
        await _pumpUntil(tester,
            () => find.text('MN Resource Directory').evaluate().isNotEmpty);

        // Healthy link: no curated label, so the ListTile announces its own
        // title + subtitle — once. The merged label joins them with a
        // newline, the same shape the ToolCard tree dump showed.
        final node = _nodeWithLabel(
            tester, 'MN Resource Directory\nState-wide recovery resources');
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

        // The adapted fix matters here: the 988 row carries a nested call
        // button, and excluding the whole link subtree would have dropped it
        // from the tree. It must stay reachable. A Tooltip's message is not
        // itself a semantics label — the first CI run showed no "Call 988"
        // node in the tree at all — so pin reachability structurally: the
        // button renders, and every nested IconButton keeps a tap action in
        // the tree. IconButtons carry an empty label (their tooltip does not
        // surface), so they are exactly the empty-label button nodes: 5
        // quick actions (988 call, Crisis Text sms, two SAMHSA calls,
        // Veterans sms) + 2 app-bar buttons. Excluding a link subtree
        // would drop that count to 2.
        expect(find.byTooltip('Call 988'), findsOneWidget);
        final nestedButtons = _allNodes(tester)
            .where((n) =>
                n.label.isEmpty &&
                n.flagsCollection.isButton &&
                n.getSemanticsData().hasAction(SemanticsAction.tap))
            .length;
        expect(nestedButtons, 7,
            reason: 'every nested quick-action and app-bar button must '
                'survive the doubling fix');
      });
    });
  });

  // RT-B1 + RT-D1 widget half: the 9 icon-only controls that shipped with
  // neither a tooltip nor a semantic label. Each test pumps the real screen
  // and asserts the tooltip lands in SemanticsData.tooltip — the property
  // the Tooltip widget writes — not in the (empty) label. Removing any one
  // tooltip turns its test red: the control would be an unnamed "button"
  // to TalkBack again.
  group('icon-only controls carry an accessible tooltip (RT-B1/RT-D1)', () {
    testWidgets('coping tool AppBar back announces Back', (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(
              MaterialApp(home: CopingToolScreen(database: db)));
          await tester.pump(const Duration(milliseconds: 100));

          final node = _nodeWithTooltip(tester, 'Back');
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
              isTrue);
        });
      } finally {
        await db.close();
      }
    });

    testWidgets('daily reflection AppBar back announces Back', (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      JournalCryptoService.lockSession();
      final masterKey =
          Uint8List.fromList(List<int>.generate(32, (i) => i + 10));
      const storage = FlutterSecureStorage();
      await storage.write(
          key: 'journal_master_key_v1', value: base64Encode(masterKey));
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.dark),
            home: DailyReflectionScreen(database: db),
          ));
          await _pumpUntil(
              tester, () => find.text('Okay').evaluate().isNotEmpty);

          final node = _nodeWithTooltip(tester, 'Back');
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
              isTrue);
        });
      } finally {
        JournalCryptoService.lockSession();
        await db.close();
      }
    });

    testWidgets('chatbot send FAB announces Send message', (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      // The offline-AI prompt replaces the input row (and its FAB) once
      // the tier check lands; dismissing it in prefs keeps the FAB in
      // the tree so this test asserts the tooltip, not the prompt.
      SharedPreferences.setMockInitialValues({
        'gguf_download_dismissed_v1': true,
      });
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      JournalCryptoService.lockSession();
      JournalCryptoService.initLifecycleObserver();
      final masterKey =
          Uint8List.fromList(List<int>.generate(32, (i) => i * 2 + 1));
      const storage = FlutterSecureStorage();
      await storage.write(
          key: 'journal_master_key_v1', value: base64Encode(masterKey));
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      final previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(
              MaterialApp(home: ChatbotScreen(database: db)));
          await tester.pump(const Duration(milliseconds: 100));

          // The name is announced: the tooltip lives on the Tooltip
          // wrapper node. It is NOT the button node — a FAB's tooltip
          // wrapper carries no button flag, so button-ness is proven
          // on the widget instead: the tooltip must belong to exactly
          // one enabled FloatingActionButton (the FAB wraps its
          // Tooltip, so the button is the tooltip's ANCESTOR).
          _nodeWithTooltip(tester, 'Send message');
          final fab = find.ancestor(
            of: find.byTooltip('Send message'),
            matching: find.byType(FloatingActionButton),
          );
          expect(fab, findsOneWidget);
          expect(tester.widget<FloatingActionButton>(fab).onPressed,
              isNotNull);
        });
      } finally {
        JournalCryptoService.lockSession();
        JournalCryptoService.disposeLifecycleObserver();
        RecoveryPetService.bindDatabase(previousDb);
        await db.close();
      }
    });

    testWidgets('settings model rows announce Download and Delete model',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        'gguf_enabled_v1': true,
        // GgufModelService._keyDownloadedModels ('gguf_downloaded_v1'):
        // registering Gemma as downloaded renders its Delete button while
        // the other catalog rows render Download.
        'gguf_downloaded_v1': '["gemma3_270m"]',
      });
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: SettingsScreen(database: db)),
          ));
          await _pumpUntil(tester,
              () => find.text('Gemma 3 270M').evaluate().isNotEmpty);

          // One row per catalog model, so neither message is unique: assert
          // presence in the tree, not a count.
          expect(_hasTooltip(tester, 'Delete model'), isTrue,
              reason: 'the downloaded Gemma row must name its delete action');
          expect(_hasTooltip(tester, 'Download model'), isTrue,
              reason: 'the not-downloaded rows must name their download action');
          expect(find.byTooltip('Delete model'), findsOneWidget);
          expect(find.byTooltip('Download model'), findsWidgets);
        });
      } finally {
        await db.close();
      }
    });

    testWidgets('moderation queue close announces Close', (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      PrivacyCapabilityService.resetForTesting();
      CommunityFeedService.resetTestingOverrides();
      CommunityFeedService.claimResolverForTesting =
          () async => {'moderator': true};
      final db = RecoveryDatabase.forTesting(
          NativeDatabase.memory() as QueryExecutor);
      final feed = CommunityFeedService(db);
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(ProviderScope(
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: CommunityFeedScreen(database: db, feedService: feed),
            ),
          ));
          await _pumpUntil(tester,
              () => find.byTooltip('Moderation queue').evaluate().isNotEmpty);

          await tester.tap(find.byTooltip('Moderation queue'));
          await _pumpUntil(tester,
              () => find.text('Moderation queue').evaluate().isNotEmpty);
          // The dialog's semantics assemble one frame after its widgets
          // first appear; without this the tree still holds no tooltips.
          await tester.pump(const Duration(milliseconds: 100));

          final node = _nodeWithTooltip(tester, 'Close');
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
              isTrue);
        });
      } finally {
        CommunityFeedService.claimResolverForTesting = null;
        feed.dispose();
        try {
          await db.close();
        } catch (_) {}
        CommunityFeedService.resetTestingOverrides();
        PrivacyCapabilityService.resetForTesting();
      }
    });

    testWidgets('dashboard mood sheet announces each mood', (tester) async {
      final shell = await _pumpDashboardShell(tester);
      try {
        await _withSemantics(tester, () async {
          // Open the pet check-in sheet from the pet card.
          final checkIn = find.descendant(
            of: find.byType(CompanionSection),
            matching: find.widgetWithText(OutlinedButton, 'Check in'),
          );
          await tester.ensureVisible(checkIn);
          await tester.tap(checkIn);
          await _pumpUntil(tester,
              () => find.text('How are you feeling?').evaluate().isNotEmpty);
          // The sheet is a new route: its semantics assemble one frame
          // after its widgets first appear.
          await tester.pump(const Duration(milliseconds: 100));

          for (final mood in const ['Great', 'Okay', 'Struggling']) {
            final node = _nodeWithTooltip(tester, mood);
            expect(node.flagsCollection.isButton, isTrue,
                reason: 'the $mood mood button must announce as a button');
            expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
                isTrue);
          }
        });
        // Close the sheet route before unmounting the shell: leaving a
        // modal route open when the next test starts has hung the run
        // (the test after the mood test stalls with both processes idle).
        Navigator.of(tester.element(find.text('How are you feeling?')))
            .pop();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
      } finally {
        await _disposeDashboardShell(tester, shell.db, shell.previousDb);
      }
    });

    testWidgets('guide overlay close announces Close', (tester) async {
      // The overlay is pumped standalone, not inside the dashboard shell:
      // the shell's second pump in this file stalls the run (the dashboard
      // holds live streams the shell dispose cannot always release), and
      // this test only needs the overlay's own Close control. The overlay
      // loads its pet through RecoveryPetService, so the database is still
      // bound, but no dashboard provider or section is built.
      //
      // The expanded panel is 1px taller than the 800x600 default
      // viewport allows, which fails the test on a RenderFlex overflow
      // that has nothing to do with the tooltip. Give it a phone-tall
      // viewport for this test only.
      tester.view.physicalSize = const Size(800, 650);
      tester.view.devicePixelRatio = 1.0;
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      AppMotion.debugReset();
      CompanionGuideService.instance.debugReset();
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      final previousDb = RecoveryPetService.database;
      RecoveryPetService.bindDatabase(db);
      try {
        await tester.pumpWidget(MaterialApp(
          theme:
              AppColors.themeDataFor(const ThemePreference(), Brightness.light),
          home: Scaffold(
            body: CompanionGuideOverlay(
              guideService: CompanionGuideService.instance,
            ),
          ),
        ));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await _withSemantics(tester, () async {
          final bubble = find.descendant(
            of: find.byType(CompanionGuideOverlay),
            matching: find.byType(AvatarVisualLayer),
          );
          expect(bubble, findsOneWidget,
              reason: 'the welcome tutorial must be eligible, so the bubble '
                  'paints');
          expect(_hasTooltip(tester, 'Close'), isFalse,
              reason: 'collapsed, the overlay has no Close control yet');

          await tester.tap(bubble);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }

          final node = _nodeWithTooltip(tester, 'Close');
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
              isTrue);
        });
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        AppMotion.debugReset();
        CompanionGuideService.instance.debugReset();
        RecoveryPetService.bindDatabase(previousDb);
        // Do not await db.close(): the close can wait forever when a live
        // stream still holds the database (seen in this file's full runs,
        // where the test stalls with both processes idle), and this is an
        // in-memory test database the process discards anyway. Fire it
        // and swallow errors so teardown can never hang the run.
        unawaited(db.close().catchError((_) {}));
        tester.view.reset();
      }
    });

    testWidgets('constellation focused-star panel close announces Close',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      try {
        await db.addConstellationPoint(ConstellationPoint(
          id: 'p1',
          title: 'First step',
          category: 'milestone',
          timestamp: 1,
          positionX: 0,
          positionY: 0,
        ));
        await _withSemantics(tester, () async {
          await tester.pumpWidget(MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.dark),
            home: ConstellationScreen(database: db),
          ));
          await _pumpUntil(
              tester, () => find.text('Add Star').evaluate().isNotEmpty);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }

          // The stars are painted, not widgets, so there is no finder for
          // one: sweep the canvas until a tap lands on a star and the focus
          // panel opens. The slider, the 3D toggle and the FAB are skipped
          // by rect so a sweep tap cannot retune the zoom or leave 2D.
          final noTap = <Rect>[
            if (find.byType(Slider).evaluate().isNotEmpty)
              tester.getRect(find.byType(Slider)),
            if (find.byType(FloatingActionButton).evaluate().isNotEmpty)
              tester.getRect(find.byType(FloatingActionButton)),
          ];
          var focused = false;
          for (var y = 160; y <= 560 && !focused; y += 40) {
            for (var x = 40; x <= 760 && !focused; x += 40) {
              final point = Offset(x.toDouble(), y.toDouble());
              if (noTap.any((r) => r.inflate(8).contains(point))) continue;
              await tester.tapAt(point);
              await tester.pump(const Duration(milliseconds: 50));
              if (find.text('Details').evaluate().isNotEmpty) {
                focused = true;
              }
            }
          }
          expect(focused, isTrue,
              reason: 'the tap sweep must land on a star and open the '
                  'focus panel');
          // A star tap ALSO fires onStarTap -> showModalBottomSheet, so the
          // panel opens underneath a modal sheet whose semantics hide the
          // screen below it. Dismiss the sheet first (the sheet's text is
          // the proof it opened), then let the panel's 500ms focus
          // animation finish and its semantics assemble before asserting.
          expect(find.textContaining('This star is part of'), findsOneWidget,
              reason: 'tapping a star opens the star-details sheet');
          Navigator.of(tester.element(find.byType(ConstellationScreen)))
              .pop();
          await tester.pump(const Duration(milliseconds: 100));
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          final node = _nodeWithTooltip(tester, 'Close');
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.getSemanticsData().hasAction(SemanticsAction.tap),
              isTrue);
        });
      } finally {
        await db.close();
      }
    });

    testWidgets('fellowship handshake stage is announced live (RT-B3)',
        (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      SharedPreferences.setMockInitialValues({});
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.dark),
            home: FellowshipSyncScreen(database: db),
          ));
          // initState starts the exchange: idle -> offering. The
          // instruction text changes with the stage, and the live region
          // must carry the NEW text — that is the announcement.
          await _pumpUntil(tester,
              () => find.textContaining('Step 1 of 3').evaluate().isNotEmpty);
          // Let the new instruction text reach the semantics tree.
          await tester.pump(const Duration(milliseconds: 100));

          final live = _allNodes(tester).where((n) =>
              n.flagsCollection.isLiveRegion &&
              n.label.contains('Step 1 of 3')).toList();
          expect(live, hasLength(1),
              reason: 'exactly one live-region node must carry the '
                  'offering instruction; live-region labels were: '
                  '${_allNodes(tester).where((n) => n.flagsCollection.isLiveRegion).map((n) => n.label).toList()}');
        });
      } finally {
        await db.close();
      }
    });
  });
}

/// Mirrors test/companion_guide_overlay_test.dart exactly: the real
/// DashboardScreen's data provider pinned to a canned ready state, so the
/// shell renders without a live Drift watch stream (which wedged CI
/// teardown twice). Returns the database plus the previously bound one so
/// the caller can restore it in [_disposeDashboardShell].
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

Future<({RecoveryDatabase db, RecoveryDatabase? previousDb})>
    _pumpDashboardShell(WidgetTester tester) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  final previousDb = RecoveryPetService.database;
  RecoveryPetService.bindDatabase(db);
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStoragePlatform.instance =
      TestFlutterSecureStoragePlatform({});
  AppMotion.debugReset();
  CompanionGuideService.instance.debugReset();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        dashboardDataProvider
            .overrideWith(() => _StaticDashboardDataNotifier(_pet())),
      ],
      child: MaterialApp(
        theme:
            AppColors.themeDataFor(const ThemePreference(), Brightness.light),
        home: DashboardScreen(database: db),
      ),
    ),
  );
  // Bounded pumps, NOT pumpAndSettle: the overlay's aura/bob tickers (and
  // the Companion tab's Lottie loop) never settle.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return (db: db, previousDb: previousDb);
}

/// Unmounts the shell and only then closes the database, at the end of
/// each test body. Same order as dashboard_navigation_test.dart:
/// unmounting first cancels every provider subscription the shell held.
Future<void> _disposeDashboardShell(WidgetTester tester,
    RecoveryDatabase db, RecoveryDatabase? previousDb) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  // Let any route disposal the unmount triggered (the mood sheet, the
  // guide overlay's tickers) finish before the database is closed.
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  AppMotion.debugReset();
  CompanionGuideService.instance.debugReset();
  RecoveryPetService.bindDatabase(previousDb);
  try {
    await db.close();
  } catch (_) {}
}

/// Mirrors test/dashboard_sections_test.dart exactly, which is already proven
/// to render CompanionSection (and therefore RecoveryPetCard and the avatar
/// layer) inside a host widget test.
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
