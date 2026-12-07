// test/rea_phase2_daily_scenarios_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/providers.dart' show databaseProvider;
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/progression/domain/reward_policy.dart';
import 'package:recovery_for_all/features/scenarios/application/daily_scenario_service.dart';
import 'package:recovery_for_all/features/scenarios/domain/recovery_scenario_models.dart';
import 'package:recovery_for_all/screens/daily_scenario_screen.dart';
import 'package:recovery_for_all/services/feedback_service.dart';
import 'prefs_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() {
    // Haptics off: the tap paths call HapticFeedback through a platform
    // channel, which is garnish here, not behaviour under test.
    setMockPrefsValues({'feedback_haptics_v1': false});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    // Swallow the SFX cue path: the trap-round reward and the dilemma tap
    // both play through FeedbackService, and opening a real audioplayers
    // channel under test is not what these tests are pinning. Haptics are
    // off via the mock prefs above, for the same reason.
    FeedbackService.debugPlayHook = (_, _) async {};
    // Deliberately NO RecoveryPetService.bindDatabase(db) here. Binding it
    // makes DashboardDataNotifier's watchPetStream a live Drift QueryStream;
    // on ProviderScope disposal its cancel schedules Drift's zero-duration
    // stream-close timer, which the fake async clock never fires outside a
    // pump — so `await db.close()` in tearDown deadlocks until the 10-minute
    // test timeout (proven by CI run 47453033566: every test in this file
    // burned exactly 10:00.000 in tearDown). Leaving the service unbound
    // keeps watchPetStream on Stream.value(null), the documented under-test
    // fallback (dashboard_providers.dart:391-394) — the lantern test's shape.
  });

  tearDown(() async {
    FeedbackService.debugPlayHook = null;
    FeedbackService.debugResetPool();
    await db.close();
  });

  DailyBriefingSelection testSelection() {
    return const DailyBriefingSelection(
      modifier: DailyRecoveryModifier(
        id: 'calm_morning',
        name: 'Calm Morning',
        headline: 'A steady morning with low cravings expected.',
        focusTip: 'Start with a slow breath before checking your phone.',
      ),
      dilemma: RecoveryDilemma(
        id: 'old_contact_text',
        format: 'Daily Dilemma',
        title: 'An old contact texts out of the blue',
        prompt:
            'Your phone lights up with a message from someone you used to use with. They want to meet up tonight, just to catch up.',
        choiceA: DilemmaChoice(
          label: 'Reply that you are busy tonight',
          outcome: 'You keep the evening free and the urge passes.',
          followUp: 'Text a sober friend instead.',
        ),
        choiceB: DilemmaChoice(
          label: 'Agree to meet for coffee',
          outcome: 'Coffee turns into old stories and a craving.',
          followUp: 'Leave early and call your sponsor.',
        ),
      ),
      trapRound: [
        CognitiveTrapCard(
          id: 't1',
          statement: 'Just one drink will not hurt.',
          isTrap: true,
          category: 'Bargaining',
          reframe: 'One drink restarts the cycle; play the tape forward.',
        ),
        CognitiveTrapCard(
          id: 't2',
          statement: 'Cravings pass if I wait them out.',
          isTrap: false,
          category: 'Grounded Truth',
          reframe: 'Urges peak and fade; waiting is a skill.',
        ),
      ],
    );
  }

  /// Pumps [DailyScenarioScreen] at [scale] on a 320dp surface and returns
  /// every framework error raised, or an empty list. Errors are collected
  /// through `FlutterError.onError` rather than `tester.takeException()` on
  /// purpose: `takeException()` collapses a layout failure to a single
  /// summary line and discards the part that says WHICH RenderFlex broke
  /// (the avatar dresser test's reasoning, reused here).
  ///
  /// Bounded pumps only — never `pumpAndSettle` (see the M22 note at the
  /// bottom of this file). Layout happens on the first frame; the 250 ms
  /// `AnimatedSwitcher` transition is finished by the second pump. [interact]
  /// runs while the error collector is still installed, so taps are covered
  /// by the same overflow check.
  Future<List<String>> pumpScenario(
    WidgetTester tester,
    double scale, {
    DailyBriefingSelection? selection,
    Future<void> Function(WidgetTester tester)? interact,
  }) async {
    final errors = <FlutterErrorDetails>[];
    final priorOnError = FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 640),
                textScaler: TextScaler.linear(scale),
              ),
              child: DailyScenarioScreen(
                initialSelection: selection ?? testSelection(),
              ),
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
  /// node label (e.g. 'Daily Dilemma\nAn old contact texts out of the
  /// blue\nYour phone lights up…', proven by the CI log on run 47453033566),
  /// so match by substring, never by exact label.
  bool hasLabel(List<String> labels, String text) =>
      labels.any((l) => l.contains(text));

  test('assets/game/recovery_scenarios.json parses cleanly without empty pools',
      () async {
    final bundle = await DailyScenarioService.loadBundle(
      loader: (path) => File(path).readAsString(),
    );
    expect(bundle.dailyModifiers.length, greaterThanOrEqualTo(6));
    expect(bundle.dilemmas.length, greaterThanOrEqualTo(6));
    expect(bundle.trapCards.length, greaterThanOrEqualTo(12));
    expect(bundle.balance.starsForRatio(0.9), 3);
    expect(bundle.balance.starsForRatio(0.7), 2);
    expect(bundle.balance.starsForRatio(0.3), 1);
  });

  test('anti-repeat weighting strongly avoids repeating lastShownId', () {
    const config = ScenarioBalanceConfig(
      repeatWeight: 0.35,
      lastShownWeight: 0.30,
    );
    final rng = math.Random(12345);
    var lastCount = 0;
    for (var i = 0; i < 100; i++) {
      final pick = selectAntiRepeatId(
        candidateIds: const ['a', 'b', 'c'],
        seenCounts: const {'a': 3},
        lastShownId: 'a',
        config: config,
        rng: rng,
      );
      if (pick == 'a') lastCount++;
    }
    expect(lastCount, lessThan(10));
  });

  test('completing daily practice awards idempotent grounding once per day',
      () async {
    final date = DateTime(2026, 11, 29);
    final first = await DailyScenarioService.completeDailyPractice(
      db: db,
      localDate: date,
      dilemmaId: 'old_contact_text',
    );
    expect(first.outcome, RewardOutcome.granted);
    expect(first.xpAwarded, greaterThan(0));

    final second = await DailyScenarioService.completeDailyPractice(
      db: db,
      localDate: date,
      dilemmaId: 'old_contact_text',
    );
    expect(second.outcome, RewardOutcome.alreadyApplied);
  });

  group('DailyScenarioScreen renders at 320dp (M22)', () {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('dilemma tab renders without overflow at ${scale}x',
          (tester) async {
        final errors = await pumpScenario(tester, scale,
            interact: (tester) async {
          // The dilemma card sits below the weather card; ListView builds
          // lazily, so scroll it into view before asserting on its contents
          // — otherwise a below-fold card is invisible to find.text.
          await tester.scrollUntilVisible(
            find.text('An old contact texts out of the blue'),
            200,
          );
          await tester.pump();
        });
        expect(errors, isEmpty,
            reason: 'DailyScenarioScreen clipped at ${scale}x on 320dp.\n'
                '${errors.join('\n---\n')}');
        expect(find.text('Daily Scenarios & CBT'), findsOneWidget);
        expect(find.text('An old contact texts out of the blue'),
            findsOneWidget);
        // Twice on purpose: the SegmentedButton segment and the dilemma
        // card's format header render the same string.
        expect(find.text('Daily Dilemma'), findsNWidgets(2));
        expect(find.text('Urge Traps'), findsOneWidget);
      });

      testWidgets('trap tab renders without overflow at ${scale}x',
          (tester) async {
        final errors = await pumpScenario(tester, scale,
            interact: (tester) async {
          await tester.tap(find.text('Urge Traps'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        });
        expect(errors, isEmpty,
            reason: 'the trap tab clipped at ${scale}x on 320dp.\n'
                '${errors.join('\n---\n')}');
        expect(find.text('Urge Trap'), findsOneWidget);
        expect(find.text('Grounded Truth'), findsOneWidget);
        expect(find.text('Card 1 of 2'), findsOneWidget);
      });
    }

    testWidgets('TalkBack labels cover both tabs at 2.0x', (tester) async {
      final errors = await pumpScenario(tester, 2.0,
          interact: (tester) async {
        // Scroll the dilemma card into view first so its labels exist.
        await tester.scrollUntilVisible(
          find.text('An old contact texts out of the blue'),
          200,
        );
        await tester.pump();

        final handle = tester.ensureSemantics();
        try {
          final dilemmaLabels = collectLabels(tester);
          expect(hasLabel(dilemmaLabels, 'Daily Dilemma'), isTrue);
          expect(hasLabel(dilemmaLabels, 'Urge Traps'), isTrue);
          expect(
            hasLabel(dilemmaLabels, 'An old contact texts out of the blue'),
            isTrue,
          );
          expect(
            hasLabel(dilemmaLabels, 'A · Reply that you are busy tonight'),
            isTrue,
          );

          await tester.tap(find.text('Urge Traps'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          final trapLabels = collectLabels(tester);
          expect(hasLabel(trapLabels, 'Urge Trap'), isTrue);
          expect(hasLabel(trapLabels, 'Grounded Truth'), isTrue);
          expect(hasLabel(trapLabels, 'Card 1 of 2'), isTrue);
        } finally {
          handle.dispose();
        }
      });
      expect(errors, isEmpty,
          reason: 'the semantics walk itself raised a layout error.\n'
              '${errors.join('\n---\n')}');
    });

    testWidgets('choosing a dilemma option reveals its outcome and records it',
        (tester) async {
      final errors = await pumpScenario(tester, 1.0,
          interact: (tester) async {
        await tester.scrollUntilVisible(
          find.text('A · Reply that you are busy tonight'),
          200,
        );
        await tester.pump();
        await tester.tap(find.text('A · Reply that you are busy tonight'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.text('You keep the evening free and the urge passes.'),
          findsOneWidget,
        );
        final prefs = SharedPreferencesAsync();
        expect(
          await prefs.getString('scenario_history_v1'),
          contains('old_contact_text'),
        );
      });
      expect(errors, isEmpty,
          reason: 'choosing a dilemma option raised a layout error.\n'
              '${errors.join('\n---\n')}');
    });

    testWidgets(
        'answering the trap round scores, finishes, and claims the reward',
        (tester) async {
      final errors = await pumpScenario(tester, 1.0,
          interact: (tester) async {
        await tester.tap(find.text('Urge Traps'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Card 1 is a trap; answering correctly scores.
        await tester.scrollUntilVisible(find.text('Urge Trap'), 200);
        await tester.pump();
        await tester.tap(find.text('Urge Trap'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Score: 1'), findsOneWidget);
        expect(find.text('Card 2 of 2'), findsOneWidget);

        // Card 2 is a grounded truth; answering it finishes the round and
        // claims the daily-practice reward through DailyScenarioService.
        await tester.scrollUntilVisible(find.text('Grounded Truth'), 200);
        await tester.pump();
        await tester.tap(find.text('Grounded Truth'));
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('Practice Again'), findsOneWidget);
        expect(find.textContaining('Daily training complete'), findsOneWidget);
      });
      expect(errors, isEmpty,
          reason: 'playing the trap round raised a layout error.\n'
              '${errors.join('\n---\n')}');
    });
  });

  // M22 — screen-level 320dp / 2.0x coverage for DailyScenarioScreen now
  // lives in the widget group above. Two hang/failure mechanisms were
  // PROVEN by CI run 47453033566 (head bd11c29), correcting the first
  // version of this note, which blamed AppScreenLoader's repeating
  // animations — that theory was wrong for these tests, and the bounded
  // pumps reproduced the same 10-minute timeout:
  //
  // 1. THE HANG: binding RecoveryPetService to the in-memory database makes
  // DashboardDataNotifier's watchPetStream a live Drift QueryStream. On
  // ProviderScope disposal its cancel schedules Drift's zero-duration
  // stream-close timer (StreamQueryStore.markAsClosed), which the fake
  // async clock never fires outside a pump — so `await db.close()` in
  // tearDown deadlocks until the 10-minute test timeout. Every test in
  // this file burned exactly 10:00.000 in tearDown, and teardown then also
  // tripped flutter_test's "A Timer is still pending even after the widget
  // tree was disposed" assertion. The fix is to leave the service unbound
  // (watchPetStream falls back to Stream.value(null), the documented
  // under-test path) — the lantern test's shape. The loader's repeating
  // pulse/shimmer (app_primitives.dart:304,426) remain a genuine
  // pumpAndSettle hazard in principle, which is why these tests still use
  // bounded pumps only — but they were NOT the hang here.
  //
  // 2. THE FOLD: ListView builds lazily, so a card below the 640dp fold
  // does not exist for find.text until scrolled into view, and a card's
  // Texts collapse into ONE multi-line semantics node label, so TalkBack
  // assertions must match by substring (see hasLabel). Both are handled
  // in the widget group above with scrollUntilVisible + hasLabel.
  //
  // These tests drive the screen through the `initialSelection` seam (no
  // async load runs, the loader never mounts) and wrap `databaseProvider`
  // in a `ProviderScope` override backed by an in-memory database (the
  // un-overridden default opens the real SQLCipher file). No Flutter SDK
  // exists on this VM; all of the above was established from CI logs.
}
