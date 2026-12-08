// test/quests/quest_growth_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/quests/domain/quest_growth.dart';
import 'package:recovery_for_all/features/quests/domain/quest_streak.dart';
import 'package:recovery_for_all/features/quests/ui/quest_tree.dart';

void main() {
  group('QuestGrowth — stage boundaries', () {
    test('0–1 days is a seed', () {
      expect(QuestGrowth.forStreakDays(0).stage, QuestGrowthStage.seed);
      expect(QuestGrowth.forStreakDays(1).stage, QuestGrowthStage.seed);
    });

    test('2–7 days is a sprout', () {
      expect(QuestGrowth.forStreakDays(2).stage, QuestGrowthStage.sprout);
      expect(QuestGrowth.forStreakDays(7).stage, QuestGrowthStage.sprout);
    });

    test('8–30 days is a sapling', () {
      expect(QuestGrowth.forStreakDays(8).stage, QuestGrowthStage.sapling);
      expect(QuestGrowth.forStreakDays(30).stage, QuestGrowthStage.sapling);
    });

    test('31–90 days is a young tree', () {
      expect(
          QuestGrowth.forStreakDays(31).stage, QuestGrowthStage.youngTree);
      expect(
          QuestGrowth.forStreakDays(90).stage, QuestGrowthStage.youngTree);
    });

    test('91+ days is a grove tree', () {
      expect(
          QuestGrowth.forStreakDays(91).stage, QuestGrowthStage.groveTree);
      expect(
          QuestGrowth.forStreakDays(500).stage, QuestGrowthStage.groveTree);
    });

    test('negative days are treated as a fresh seed', () {
      final growth = QuestGrowth.forStreakDays(-5);
      expect(growth.stage, QuestGrowthStage.seed);
      expect(growth.days, 0);
      expect(growth.progress, 0.0);
    });

    test('every stage has a non-empty label and tagline', () {
      for (final stage in QuestGrowthStage.values) {
        expect(stage.label, isNotEmpty);
        expect(stage.tagline, isNotEmpty);
      }
    });
  });

  group('QuestGrowth — progress within the band', () {
    test('progress is 0 at a band start and 1 at a band end', () {
      expect(QuestGrowth.forStreakDays(0).progress, 0.0);
      expect(QuestGrowth.forStreakDays(1).progress, 1.0);
      expect(QuestGrowth.forStreakDays(2).progress, 0.0);
      expect(QuestGrowth.forStreakDays(7).progress, 1.0);
      expect(QuestGrowth.forStreakDays(8).progress, 0.0);
      expect(QuestGrowth.forStreakDays(30).progress, 1.0);
      expect(QuestGrowth.forStreakDays(31).progress, 0.0);
      expect(QuestGrowth.forStreakDays(90).progress, 1.0);
      expect(QuestGrowth.forStreakDays(91).progress, 0.0);
    });

    test('day 15 of the sapling band 8–30 is (15-8)/(30-8)', () {
      final growth = QuestGrowth.forStreakDays(15);
      expect(growth.stage, QuestGrowthStage.sapling);
      expect(growth.progress, closeTo(7 / 22, 1e-9));
    });

    test('grove progress reaches 1 at one year and stays there', () {
      expect(QuestGrowth.forStreakDays(365).progress, 1.0);
      expect(QuestGrowth.forStreakDays(500).progress, 1.0);
    });

    test('progress stays in 0..1 for every day count 0–400', () {
      for (var d = 0; d <= 400; d++) {
        final p = QuestGrowth.forStreakDays(d).progress;
        expect(p, inInclusiveRange(0.0, 1.0), reason: 'day $d');
      }
    });

    test('forStreak reads the streak current run', () {
      final mon = DateTime(2026, 12, 7);
      final streak = const QuestStreak()
          .recordActiveDay(mon)
          .recordActiveDay(mon.add(const Duration(days: 1)))
          .recordActiveDay(mon.add(const Duration(days: 2)));
      final growth = QuestGrowth.forStreak(
        streak,
        asOf: mon.add(const Duration(days: 2)),
      );
      expect(growth.days, 3);
      expect(growth.stage, QuestGrowthStage.sprout);
      expect(growth.progress, closeTo(1 / 5, 1e-9));
    });
  });

  group('QuestGrowth — per-user seed', () {
    test('same pet yields the same seed', () {
      expect(
        QuestGrowth.seedForPet(petId: 'active_pet', createdAtMs: 1700000000000),
        QuestGrowth.seedForPet(petId: 'active_pet', createdAtMs: 1700000000000),
      );
    });

    test('different hatch times yield different seeds', () {
      expect(
        QuestGrowth.seedForPet(petId: 'active_pet', createdAtMs: 1700000000000),
        isNot(QuestGrowth.seedForPet(
            petId: 'active_pet', createdAtMs: 1700000000001)),
      );
    });

    test('different pet ids yield different seeds', () {
      expect(
        QuestGrowth.seedForPet(petId: 'active_pet', createdAtMs: 1700000000000),
        isNot(QuestGrowth.seedForPet(
            petId: 'other_pet', createdAtMs: 1700000000000)),
      );
    });

    test('seed is a non-negative 31-bit int', () {
      for (final id in ['active_pet', 'a', '']) {
        final seed =
            QuestGrowth.seedForPet(petId: id, createdAtMs: 1700000000000);
        expect(seed, greaterThanOrEqualTo(0));
        expect(seed, lessThan(1 << 31));
      }
    });
  });

  group('QuestTreeParams — deterministic tree', () {
    test('same seed run twice yields the same parameters', () {
      final first = QuestTreeParams.forSeed(42);
      final second = QuestTreeParams.forSeed(42);
      expect(second, first);
      expect(second.hashCode, first.hashCode);
    });

    test('same seed yields the same parameters across archetypes', () {
      // Sweep seeds so the equality holds for every archetype, not just
      // whichever one seed 42 happens to pick.
      for (var seed = 0; seed < 40; seed++) {
        expect(QuestTreeParams.forSeed(seed), QuestTreeParams.forSeed(seed));
      }
    });

    test('different seeds yield different trees', () {
      final params = <QuestTreeParams>{
        for (var seed = 0; seed < 40; seed++) QuestTreeParams.forSeed(seed),
      };
      // All 40 seeds must differ in at least one parameter; a collision
      // here would mean two users share an identical tree.
      expect(params.length, 40);
    });

    test('all four archetypes appear across seeds', () {
      final seen = <QuestTreeArchetype>{
        for (var seed = 0; seed < 200; seed++)
          QuestTreeParams.forSeed(seed).archetype,
      };
      expect(seen, QuestTreeArchetype.values.toSet());
    });

    test('parameters stay inside their documented ranges', () {
      for (var seed = 0; seed < 200; seed++) {
        final p = QuestTreeParams.forSeed(seed);
        expect(p.lean, inInclusiveRange(-0.55, 0.55));
        expect(p.spread, inInclusiveRange(0.2, 1.05));
        expect(p.lengthBias, inInclusiveRange(0.7, 1.35));
        expect(p.bushiness, inInclusiveRange(0.0, 1.0));
        expect(p.forkHeight, inInclusiveRange(0.35, 0.65));
        expect(p.leafScale, inInclusiveRange(0.8, 1.3));
        expect(p.leafAspect, inInclusiveRange(1.4, 2.4));
        expect(p.leafDensity, inInclusiveRange(0.4, 1.0));
      }
    });

    test('branch jitter is deterministic and in 0..1', () {
      expect(questTreeJitter(7, 2, 3, 11),
          questTreeJitter(7, 2, 3, 11));
      for (var i = 0; i < 50; i++) {
        expect(questTreeJitter(7, 2, i, 11), inInclusiveRange(0.0, 1.0));
      }
    });
  });

  group('QuestGrowthCard — widget', () {
    Future<void> pumpCard(
      WidgetTester tester, {
      required int streakDays,
      required int seed,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuestGrowthCard(streakDays: streakDays, seed: seed),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('sapling stage renders stage, tagline, and progress',
        (tester) async {
      await pumpCard(tester, streakDays: 15, seed: 7);
      expect(find.text('Sapling · 15 days'), findsOneWidget);
      expect(find.text('Roots are holding. Water it one day at a time.'),
          findsOneWidget);
      expect(find.text('32% through this stage'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('seed stage renders for a fresh streak', (tester) async {
      await pumpCard(tester, streakDays: 0, seed: 7);
      expect(find.text('Seed · 0 days'), findsOneWidget);
      expect(find.text('0% through this stage'), findsOneWidget);
    });

    testWidgets('grove stage renders for a long streak', (tester) async {
      await pumpCard(tester, streakDays: 120, seed: 99);
      expect(find.textContaining('Grove Tree'), findsOneWidget);
      expect(find.text('120 days'), findsNothing);
      expect(find.text('Grove Tree · 120 days'), findsOneWidget);
    });

    testWidgets('different seeds paint without error', (tester) async {
      await pumpCard(tester, streakDays: 45, seed: 1);
      expect(find.text('Young Tree · 45 days'), findsOneWidget);
      await pumpCard(tester, streakDays: 45, seed: 2);
      expect(find.text('Young Tree · 45 days'), findsOneWidget);
    });
  });
}
