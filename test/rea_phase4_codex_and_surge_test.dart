// test/rea_phase4_codex_and_surge_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/features/game/application/recovery_codex_service.dart';
import 'package:recovery_for_all/features/game/data/battle_catalog.dart';
import 'package:recovery_for_all/features/game/domain/battle_action.dart';
import 'package:recovery_for_all/features/game/domain/battle_rules.dart';
import 'package:recovery_for_all/features/game/domain/battle_state.dart';
import 'package:recovery_for_all/features/game/domain/codex_models.dart';
import 'package:recovery_for_all/screens/recovery_codex_screen.dart';
import 'package:recovery_for_all/services/feedback_service.dart';
import 'package:recovery_for_all/widgets/app_primitives.dart';
import 'package:recovery_for_all/widgets/trial_monster_painter.dart';

BattleState _makeBattle({
  int claritySurge = 0,
  bool monsterScanned = false,
  int linkedSynergyBonus = 0,
}) {
  return BattleState(
    sessionId: 'phase4_test',
    seed: 101,
    turnNumber: 1,
    phase: BattlePhase.playerTurn,
    difficulty: BattleDifficulty.standard,
    resolve: 40,
    maxResolve: 60,
    focus: 3,
    maxFocus: 5,
    shieldActive: false,
    claritySurge: claritySurge,
    monsterScanned: monsterScanned,
    linkedSynergyBonus: linkedSynergyBonus,
    monster: const BattleMonster(
      id: 'craving_wraith',
      name: 'Craving Wraith',
      kind: TrialMonsterKind.wraith,
      maxHp: 60,
      currentHp: 60,
      minDamage: 10,
      maxDamage: 10,
    ),
    battleLog: const ['Encounter started'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Haptics off: the tap paths call HapticFeedback through a platform
    // channel, which is garnish here, not behaviour under test.
    SharedPreferences.setMockInitialValues({'feedback_haptics_v1': false});
    // Swallow the SFX cue path: tapping "Log Study Scan" plays through
    // FeedbackService, and opening a real audioplayers channel under test
    // is not what these tests are pinning. Haptics are off via the mock
    // prefs above, for the same reason.
    FeedbackService.debugPlayHook = (_, _) async {};
  });

  tearDown(() {
    FeedbackService.debugPlayHook = null;
    FeedbackService.debugResetPool();
  });

  List<CodexEntry> testEntries() {
    return const [
      CodexEntry(
        id: 'craving_wraith',
        category: 'Craving',
        linkedMonsterId: 'craving_wraith',
        title: 'Craving Wraith',
        whatHappensInBrain:
            'A cue fires the old reward circuit and dopamine spikes before you have decided anything at all.',
        tacticalCounter: 'Name the cue out loud, then play the tape forward to tomorrow morning.',
        compassionateReminder: 'A craving is a weather pattern, not a verdict on who you are.',
      ),
      CodexEntry(
        id: 'dopamine_drop',
        category: 'Craving',
        linkedMonsterId: '',
        title: 'Dopamine Drop After the High',
        whatHappensInBrain:
            'After a spike the brain dips below baseline, which reads as flatness, irritability, and a loud case for more.',
        tacticalCounter: 'Expect the dip, move your body, and let baseline return on its own schedule.',
        compassionateReminder: 'The flat hours after are the brain healing, not failing.',
      ),
      CodexEntry(
        id: 'sleep_debt',
        category: 'Sleep',
        linkedMonsterId: '',
        title: 'Sleep Debt and the 3 a.m. Negotiation',
        whatHappensInBrain:
            'A tired prefrontal cortex loses its veto over impulses, so old bargains sound reasonable at 3 a.m.',
        tacticalCounter: 'Guard the wind-down hour; no negotiations with a sleep-deprived brain.',
        compassionateReminder: 'Rest is a recovery tool, not a reward you have to earn.',
      ),
    ];
  }

  /// Pumps [RecoveryCodexScreen] at [scale] on a 320dp surface and returns
  /// every framework error raised, or an empty list. Errors are collected
  /// through `FlutterError.onError` rather than `tester.takeException()` on
  /// purpose: `takeException()` collapses a layout failure to a single
  /// summary line and discards the part that says WHICH RenderFlex broke
  /// (the avatar dresser test's reasoning, reused here).
  ///
  /// Bounded pumps only — never `pumpAndSettle` (see the M22 note at the
  /// bottom of this file). Layout happens on the first frame. [interact]
  /// runs while the error collector is still installed, so taps are covered
  /// by the same overflow check.
  Future<List<String>> pumpCodex(
    WidgetTester tester,
    double scale, {
    List<CodexEntry>? entries,
    Set<String>? scannedIds,
    Future<void> Function(WidgetTester tester)? interact,
  }) async {
    final errors = <FlutterErrorDetails>[];
    final priorOnError = FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 640),
              textScaler: TextScaler.linear(scale),
            ),
            child: RecoveryCodexScreen(
              initialEntries: entries ?? testEntries(),
              initialScannedIds: scannedIds,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (interact != null) await interact(tester);
    } finally {
      FlutterError.onError = priorOnError;
    }
    return errors.map((e) {
      final full = e.toString();
      return full.length > 1200 ? '${full.substring(0, 1200)}\n…truncated' : full;
    }).toList();
  }

  /// Walks the real semantics tree (the same root `flutter_test` itself
  /// uses). `find.bySemanticsLabel` reads `renderObject.debugSemantics`,
  /// not the semantics tree, and reports zero matches for a label that
  /// genuinely exists — see AGENTS.md.
  List<String> collectLabels(WidgetTester tester) {
    final labels = <String>[];
    bool walk(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      node.visitChildren(walk);
      return true;
    }
    for (final renderView in tester.binding.renderViews) {
      walk(renderView.owner!.semanticsOwner!.rootSemanticsNode!);
    }
    return labels;
  }

  /// Semantics labels merge: a card's Texts collapse into one multi-line
  /// node label (e.g. 'Craving Wraith\nCraving\nA cue fires…', proven by
  /// the CI log on run 47453033566), so match by substring, never by exact
  /// label.
  bool hasLabel(List<String> labels, String text) =>
      labels.any((l) => l.contains(text));

  test('recovery_codex.json loads 12 entries and persists scanned IDs',
      () async {
    final entries = await RecoveryCodexService.loadEntries(
      loader: (path) => File(path).readAsString(),
    );
    expect(entries.length, 12);
    expect(await RecoveryCodexService.getScannedIds(), isEmpty);

    await RecoveryCodexService.markScanned('craving_wraith');
    final saved = await RecoveryCodexService.getScannedIds();
    expect(saved, contains('craving_wraith'));
  });

  test('mindfulScan mitigates damage and charges claritySurge; breakthrough resets it',
      () {
    final start = _makeBattle(linkedSynergyBonus: 2);
    final afterScan = BattleRules.reduce(
      start,
      BattleAction.mindfulScan,
      math.Random(1),
    );
    expect(afterScan.monsterScanned, isTrue);
    // Scanned mitigates 10 dmg -> 9 dmg, clarity +15 + (9*4)=36 => 51
    expect(afterScan.resolve, 31);
    expect(afterScan.claritySurge, 51);

    // Rejects clarityBreakthrough below 100
    final blockedBreakthrough = BattleRules.reduce(
      afterScan,
      BattleAction.clarityBreakthrough,
      math.Random(1),
    );
    expect(blockedBreakthrough.turnNumber, afterScan.turnNumber);

    // Fires cleanly at 100
    final charged = afterScan.copyWith(claritySurge: 100);
    final unleashed = BattleRules.reduce(
      charged,
      BattleAction.clarityBreakthrough,
      math.Random(1),
    );
    expect(unleashed.monster.currentHp, 26); // 60 - (32 + 2)
    expect(unleashed.claritySurge, 10); // reset to 0 then +10 from shield block
    expect(unleashed.resolve, greaterThan(31));
  });

  test('computeLinkedPairSynergies detects complementary recovery skills', () {
    final pairs = BattleCatalog.computeLinkedPairSynergies(
      const ['groundingShield', 'playTapeForward', 'gratitudeHeal', 'meetingRally'],
    );
    expect(pairs.length, 2);
    expect(
      BattleCatalog.totalSynergyDamageBonus(
        const ['groundingShield', 'playTapeForward'],
      ),
      2,
    );
  });

  group('RecoveryCodexScreen renders at 320dp (M22)', () {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('renders without overflow at ${scale}x', (tester) async {
        final errors = await pumpCodex(tester, scale,
            interact: (tester) async {
          // The list builds lazily: cards below the fold do not exist until
          // scrolled into view (proven by CI run 47453033566, where the
          // 2nd/3rd cards were simply absent). Scroll through the whole
          // list so every card is built — and any overflow in it caught.
          // Assert top-of-list items BEFORE scrolling: once scrolled down,
          // the chips un-build and find.text('All') would fail.
          expect(find.text('Recovery Codex (0/3)'), findsOneWidget);
          expect(find.text('All'), findsOneWidget);
          expect(find.text('Craving Wraith'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Dopamine Drop After the High'),
            200,
          );
          await tester.pump();
          expect(find.text('Dopamine Drop After the High'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Sleep Debt and the 3 a.m. Negotiation'),
            200,
          );
          await tester.pump();
          expect(find.text('Sleep Debt and the 3 a.m. Negotiation'),
              findsOneWidget);
        });
        expect(errors, isEmpty,
            reason: 'RecoveryCodexScreen clipped at ${scale}x on 320dp.\n'
                '${errors.join('\n---\n')}');
      });
    }

    testWidgets('category filter narrows the list and All restores it',
        (tester) async {
      final errors = await pumpCodex(tester, 2.0, interact: (tester) async {
        // widgetWithText, not find.text: 'Sleep' also appears as the
        // category line inside the Sleep Debt card.
        await tester.tap(find.widgetWithText(ChoiceChip, 'Sleep'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Sleep Debt and the 3 a.m. Negotiation'),
            findsOneWidget);
        expect(find.text('Craving Wraith'), findsNothing);
        expect(find.text('Dopamine Drop After the High'), findsNothing);

        await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Craving Wraith'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Dopamine Drop After the High'),
          200,
        );
        await tester.pump();
        expect(find.text('Dopamine Drop After the High'), findsOneWidget);
      });
      expect(errors, isEmpty,
          reason: 'filtering the codex raised a layout error.\n'
              '${errors.join('\n---\n')}');
    });

    testWidgets('TalkBack labels cover chips, entries, and study buttons',
        (tester) async {
      final errors = await pumpCodex(tester, 2.0, interact: (tester) async {
        final handle = tester.ensureSemantics();
        try {
          // Labels merge per card (see hasLabel), and below-fold cards are
          // not built until scrolled into view — so collect at the top,
          // then scroll to each entry and collect again.
          final topLabels = collectLabels(tester);
          expect(hasLabel(topLabels, 'All'), isTrue);
          expect(hasLabel(topLabels, 'Craving'), isTrue);
          expect(hasLabel(topLabels, 'Sleep'), isTrue);
          expect(hasLabel(topLabels, 'Craving Wraith'), isTrue);
          expect(hasLabel(topLabels, 'Log Study Scan'), isTrue);

          await tester.scrollUntilVisible(
            find.text('Dopamine Drop After the High'),
            200,
          );
          await tester.pump();
          expect(
            hasLabel(collectLabels(tester), 'Dopamine Drop After the High'),
            isTrue,
          );

          await tester.scrollUntilVisible(
            find.text('Sleep Debt and the 3 a.m. Negotiation'),
            200,
          );
          await tester.pump();
          expect(
            hasLabel(
              collectLabels(tester),
              'Sleep Debt and the 3 a.m. Negotiation',
            ),
            isTrue,
          );
        } finally {
          handle.dispose();
        }
      });
      expect(errors, isEmpty,
          reason: 'the semantics walk itself raised a layout error.\n'
              '${errors.join('\n---\n')}');
    });

    testWidgets('studying an entry unlocks it and persists the scan',
        (tester) async {
      final errors = await pumpCodex(tester, 1.0, interact: (tester) async {
        // The first entry's button is above the fold; tap it before
        // scrolling, or it stops being hittable.
        await tester.tap(find.text('Log Study Scan').first);
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('Recovery Codex (1/3)'), findsOneWidget);
        expect(
          await RecoveryCodexService.getScannedIds(),
          contains('craving_wraith'),
        );
        // The studied entry loses its button; the other two keep theirs.
        // Scroll to the bottom first: the 3rd card is not built until it
        // is scrolled into view.
        await tester.scrollUntilVisible(
          find.text('Sleep Debt and the 3 a.m. Negotiation'),
          200,
        );
        await tester.pump();
        expect(find.text('Log Study Scan'), findsNWidgets(2));
      });
      expect(errors, isEmpty,
          reason: 'studying a codex entry raised a layout error.\n'
              '${errors.join('\n---\n')}');
    });

    testWidgets('already-scanned entries render unlocked without a button',
        (tester) async {
      final errors = await pumpCodex(
        tester,
        2.0,
        scannedIds: const {'craving_wraith'},
        interact: (tester) async {
          // Per-card check, scoped to each card's own AppCard subtree.
          // Counting bare 'Log Study Scan' texts across the list is
          // viewport/cache-dependent: run 47459896908 found 2 after
          // scrolling to the last card, run 47465332592 found 0 at the
          // top — the count depends on which cards the ListView has
          // built, not on the code. Scoping to the card settles it.
          Future<void> expectStudyButton(String title, bool present) async {
            await tester.scrollUntilVisible(find.text(title), 200);
            await tester.pump();
            final card = find.ancestor(
              of: find.text(title),
              matching: find.byType(AppCard),
            );
            expect(
              find.descendant(
                of: card,
                matching: find.text('Log Study Scan'),
              ),
              present ? findsOneWidget : findsNothing,
            );
          }

          await expectStudyButton('Craving Wraith', false);
          await expectStudyButton('Dopamine Drop After the High', true);
          await expectStudyButton('Sleep Debt and the 3 a.m. Negotiation',
              true);
        },
      );
      expect(errors, isEmpty,
          reason: 'a scanned entry clipped at 2.0x on 320dp.\n'
              '${errors.join('\n---\n')}');
      expect(find.text('Recovery Codex (1/3)'), findsOneWidget);
    });
  });

  // M22 — screen-level 320dp / 2.0x coverage for RecoveryCodexScreen now
  // lives in the widget group above. What the first version of these tests
  // got wrong, proven by CI run 47453033566 (head bd11c29): this screen
  // never hung. All six widget tests failed FAST on two ordinary widget-test
  // facts — (1) ListView builds lazily, so a card below the 640dp fold
  // does not exist for find.text until scrolled into view (at 1.0x the 3rd
  // card was absent; at 2.0x the 2nd was), and (2) a card's Texts collapse
  // into ONE multi-line semantics node label, so TalkBack assertions must
  // match by substring (see hasLabel). Both are handled in the widget group
  // above with scrollUntilVisible + hasLabel. The loader's repeating
  // pulse/shimmer (app_primitives.dart:304,426) remain a genuine
  // pumpAndSettle hazard in principle, which is why these tests still use
  // bounded pumps only and drive the screen through the `initialEntries`
  // seam (no async load runs, the loader never mounts) — but they were NOT
  // the failure here. No Flutter SDK exists on this VM; all of the above
  // was established from CI logs.
}
