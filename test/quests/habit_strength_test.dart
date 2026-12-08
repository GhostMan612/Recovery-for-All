// test/quests/habit_strength_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/quests/application/quest_progressor.dart';
import 'package:recovery_for_all/features/quests/domain/habit_strength.dart';
import 'package:recovery_for_all/features/quests/domain/quest_streak.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import '../prefs_test_helper.dart';

void main() {
  // Mon 2026-12-07, fixed so the tests are date-stable.
  final mon = DateTime(2026, 12, 7);
  final multiplier = habitStrengthMultiplier(1.0);

  double dailyRun(int days, {double from = 0.0}) {
    var score = from;
    for (var i = 0; i < days; i++) {
      score = updateHabitStrength(previousScore: score, checkmarkValue: 1);
    }
    return score;
  }

  double decayRun(int days, {double from = 1.0}) {
    var score = from;
    for (var i = 0; i < days; i++) {
      score = updateHabitStrength(previousScore: score, checkmarkValue: 0);
    }
    return score;
  }

  group('habit strength — pure function (loop-score-spec)', () {
    test('daily habit checked every day for 30 days', () {
      // NOTE — spec-property discrepancy, flagged for a decision, NOT
      // papered over: the spec states "> 0.9", but that does not follow
      // from its own formula. The 13-day half-life pins the per-day
      // multiplier at m = 0.5^(1/13), so 30 daily check-ins from 0 give
      // exactly 1 - m^30 = 1 - 0.5^(30/13) ≈ 0.798. No single fixed
      // multiplier satisfies both "> 0.9 after 30 days" and "0.5 after 13
      // missed days" (the latter forces m^30 = 0.202, the former needs
      // m^30 < 0.1). The formula is implemented as specified — the
      // Loop-faithful behaviour — and this test asserts its true value.
      // Either the "> 0.9" figure or the model needs amending.
      expect(dailyRun(30),
          closeTo(1 - math.pow(0.5, 30 / 13).toDouble(), 1e-9));
      expect(dailyRun(30), greaterThan(0.79));
    });

    test('30-day daily sequence rises monotonically toward 1', () {
      var score = 0.0;
      var previous = score;
      for (var i = 0; i < 30; i++) {
        score = updateHabitStrength(previousScore: score, checkmarkValue: 1);
        expect(score, greaterThan(previous),
            reason: 'each completed day must raise the score');
        expect(score, lessThan(1.0));
        previous = score;
      }
      expect(score, closeTo(0.798016731996357, 1e-9));
    });

    test('13 days unchecked from ~1 falls to ≈ 0.5', () {
      expect(decayRun(13), closeTo(0.5, 1e-9));
    });

    test('26 days unchecked from ~1 falls to ≈ 0.25', () {
      expect(decayRun(26), closeTo(0.25, 1e-9));
    });

    test('decay sequence halves every 13 days and falls monotonically', () {
      var score = 1.0;
      var previous = score;
      for (var i = 1; i <= 26; i++) {
        score = updateHabitStrength(previousScore: score, checkmarkValue: 0);
        expect(score, lessThan(previous),
            reason: 'each missed day must lower the score');
        if (i == 13) expect(score, closeTo(0.5, 1e-9));
        if (i == 26) expect(score, closeTo(0.25, 1e-9));
        previous = score;
      }
    });

    test('score stays in [0, 1] for checkmark values in [0, 1]', () {
      for (final previous in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        for (final value in [0.0, 0.25, 0.5, 0.75, 1.0]) {
          for (final frequency in [0.25, 0.5, 1.0, 2.0, 7.0]) {
            final next = updateHabitStrength(
              previousScore: previous,
              checkmarkValue: value,
              frequency: frequency,
            );
            expect(next, greaterThanOrEqualTo(0.0));
            expect(next, lessThanOrEqualTo(1.0));
          }
        }
      }
    });

    test('out-of-range inputs are clamped, never escape [0, 1]', () {
      expect(
        updateHabitStrength(previousScore: -1.0, checkmarkValue: 1.0),
        updateHabitStrength(previousScore: 0.0, checkmarkValue: 1.0),
      );
      expect(
        updateHabitStrength(previousScore: 1.0, checkmarkValue: 2.0),
        updateHabitStrength(previousScore: 1.0, checkmarkValue: 1.0),
      );
    });

    test('partial 0.5 moves the score halfway toward 1, scaled by (1 - m)',
        () {
      // From 0: the full gap to 1 is 1, half of it scaled by (1 - m).
      expect(
        updateHabitStrength(previousScore: 0.0, checkmarkValue: 0.5),
        closeTo(0.5 * (1 - multiplier), 1e-12),
      );
      // General identity: the move is (value - previous) * (1 - m).
      for (final previous in [0.0, 0.3, 0.8]) {
        expect(
          updateHabitStrength(previousScore: previous, checkmarkValue: 0.5),
          closeTo(previous + (0.5 - previous) * (1 - multiplier), 1e-12),
        );
      }
    });

    test('multiplier: frequency 1 is the 13th root of 0.5', () {
      expect(multiplier, closeTo(math.pow(0.5, 1 / 13).toDouble(), 1e-12));
      expect(habitStrengthMultiplier(0), 1.0,
          reason: 'a habit that never repeats never moves the score');
      expect(habitStrengthMultiplier(7.0), lessThan(multiplier),
          reason: 'a more frequent habit learns (and decays) faster');
      expect(
        updateHabitStrength(
            previousScore: 0.4, checkmarkValue: 1, frequency: 0),
        0.4,
        reason: 'frequency 0 freezes the score',
      );
    });
  });

  group('QuestStreak — habit-strength wiring', () {
    QuestStreak thirtyDayRun() {
      var streak = const QuestStreak();
      for (var i = 0; i < 30; i++) {
        streak = streak.recordActiveDay(mon.add(Duration(days: i)));
      }
      return streak;
    }

    test('30 consecutive active days build strength to ≈ 0.798', () {
      final streak = thirtyDayRun();
      expect(streak.strengthScore, closeTo(dailyRun(30), 1e-9));
      expect(streak.strengthUpdatedOn,
          QuestStreak.dateKey(mon.add(const Duration(days: 29))));
    });

    test('stored score decays through a gap on the next event (sweep)', () {
      final run = thirtyDayRun();
      final lastDay = mon.add(const Duration(days: 29));
      final next = run.recordActiveDay(lastDay.add(const Duration(days: 14)));

      // Oracle: 13 missed days swept as 0, then the new day as 1.
      var expected = run.strengthScore;
      for (var i = 0; i < 13; i++) {
        expected =
            updateHabitStrength(previousScore: expected, checkmarkValue: 0);
      }
      expected =
          updateHabitStrength(previousScore: expected, checkmarkValue: 1);
      expect(next.strengthScore, closeTo(expected, 1e-12));
      expect(next.strengthUpdatedOn,
          QuestStreak.dateKey(lastDay.add(const Duration(days: 14))));
    });

    test('strengthAsOf decays the view without mutating the stored score',
        () {
      final run = thirtyDayRun();
      final lastDay = mon.add(const Duration(days: 29));
      expect(run.strengthAsOf(lastDay.add(const Duration(days: 13))),
          closeTo(run.strengthScore * 0.5, 1e-9));
      expect(run.strengthScore, closeTo(dailyRun(30), 1e-9),
          reason: 'the stored score is untouched by a read');
      expect(run.strengthUpdatedOn, QuestStreak.dateKey(lastDay));
    });

    test('excused days do not decay the score', () {
      var streak = thirtyDayRun();
      final lastDay = mon.add(const Duration(days: 29));
      for (var i = 1; i <= 13; i++) {
        streak = streak.markExcused(lastDay.add(Duration(days: i)));
      }
      expect(streak.strengthAsOf(lastDay.add(const Duration(days: 13))),
          closeTo(streak.strengthScore, 1e-12));
    });

    test('re-recording the same day does not double-apply the score', () {
      final once = const QuestStreak().recordActiveDay(mon);
      final twice = once.recordActiveDay(mon);
      expect(twice.strengthScore, once.strengthScore);
      expect(twice.strengthScore, closeTo(1 - multiplier, 1e-12));
    });

    test('a partial check-in applies its value', () {
      final streak =
          const QuestStreak().recordCheckIn(mon, value: 0.5);
      expect(streak.strengthScore, closeTo(0.5 * (1 - multiplier), 1e-12));
      expect(streak.isActiveOn(mon), isTrue);
    });

    test('a backdated active day leaves the stored score alone', () {
      // Gapped run: Mon active, then the following Thu. Days Tue/Wed were
      // already swept as missed when Thu was recorded.
      final run = const QuestStreak()
          .recordActiveDay(mon)
          .recordActiveDay(mon.add(const Duration(days: 3)));
      // Backfilling Tue (not active, before the last update) must not move
      // the stored score: the stored value cannot rewind history.
      final backdated = run.recordActiveDay(mon.add(const Duration(days: 1)));
      expect(backdated.isActiveOn(mon.add(const Duration(days: 1))), isTrue);
      expect(backdated.strengthScore, run.strengthScore);
      expect(backdated.strengthUpdatedOn, run.strengthUpdatedOn);
    });

    test('relapse leaves the strength score alone', () {
      final run = thirtyDayRun();
      final after = run.logRelapse(
        at: mon.add(const Duration(days: 30)),
        reason: 'test relapse',
      );
      expect(after.strengthScore, run.strengthScore);
      expect(after.currentStreak(asOf: mon.add(const Duration(days: 31))), 0,
          reason: 'the run restarts from the day after the relapse');
    });

    test('JSON round-trip preserves the score; old blobs default to 0', () {
      final run = thirtyDayRun();
      final restored = QuestStreak.fromJson(run.toJson());
      expect(restored.strengthScore, run.strengthScore);
      expect(restored.strengthUpdatedOn, run.strengthUpdatedOn);

      final legacy = QuestStreak.fromJson(const <String, dynamic>{});
      expect(legacy.strengthScore, 0.0);
      expect(legacy.strengthUpdatedOn, isNull);

      final corrupt = QuestStreak.fromJson(const <String, dynamic>{
        'strengthScore': 1.5,
        'strengthUpdatedOn': 'not-a-date',
      });
      expect(corrupt.strengthScore, 1.0);
      expect(corrupt.strengthUpdatedOn, isNull);
    });
  });

  group('QuestProgressor — habit-strength wiring', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    late RecoveryDatabase db;
    late QuestProgressor progressor;

    setUp(() async {
      // Q14: seed BOTH prefs stores. The progressor reads/writes the
      // streak through SharedPreferencesAsync, which
      // `SharedPreferences.setMockInitialValues` never touches — with
      // the legacy-only seed the streak leaked between tests in this
      // file (a streak day recorded by one test was re-read by the
      // next), so the partial-check-in and gap-decay tests saw a
      // stale already-active day instead of a fresh streak.
      setMockPrefsValues({});
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
      await RecoveryPetService.ensureHatched();
      progressor = QuestProgressor(database: db);
    });

    tearDown(() async {
      await db.close();
    });

    test('recording a streak day stores one strength observation', () async {
      final streak = await progressor.recordQuestStreakDay();
      expect(streak.strengthScore, closeTo(1 - multiplier, 1e-12));
      expect(streak.strengthUpdatedOn,
          QuestStreak.dateKey(DateTime.now()));
    });

    test('a second recording the same day does not double-apply', () async {
      await progressor.recordQuestStreakDay();
      final streak = await progressor.recordQuestStreakDay();
      expect(streak.strengthScore, closeTo(1 - multiplier, 1e-12));
    });

    test('strength persists across a fresh progressor on the same database',
        () async {
      final recorded = await progressor.recordQuestStreakDay();
      final reloaded = await QuestProgressor(database: db).getQuestStreak();
      expect(reloaded.strengthScore, recorded.strengthScore);
      expect(reloaded.strengthUpdatedOn, recorded.strengthUpdatedOn);
    });

    test('a partial check-in through the progressor applies its value',
        () async {
      final streak = await progressor.recordQuestCheckIn(value: 0.5);
      expect(streak.strengthScore, closeTo(0.5 * (1 - multiplier), 1e-12));
    });

    test('gap days decay the stored score on the next recorded day',
        () async {
      final start = DateTime.now().subtract(const Duration(days: 44));
      for (var i = 0; i < 30; i++) {
        await progressor.recordQuestStreakDay(
          date: start.add(Duration(days: i)),
        );
      }
      final afterGap = await progressor.recordQuestStreakDay(
        date: start.add(const Duration(days: 43)),
      );

      // Oracle: 30 daily check-ins, 13 missed days, one more check-in.
      var expected = dailyRun(30);
      for (var i = 0; i < 13; i++) {
        expected =
            updateHabitStrength(previousScore: expected, checkmarkValue: 0);
      }
      expected =
          updateHabitStrength(previousScore: expected, checkmarkValue: 1);
      expect(afterGap.strengthScore, closeTo(expected, 1e-9));

      // And the decayed view, read without a new event, halves per 13 days.
      final reloaded = await progressor.getQuestStreak();
      expect(
        reloaded.strengthAsOf(start.add(const Duration(days: 43 + 13))),
        closeTo(afterGap.strengthScore * 0.5, 1e-9),
      );
    });
  });
}
