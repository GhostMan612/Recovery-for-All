// test/quests/quest_streak_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/quests/domain/quest_streak.dart';

void main() {
  // Mon 2026-12-07 .. Fri 2026-12-11, fixed so the tests are date-stable.
  final mon = DateTime(2026, 12, 7);
  final tue = DateTime(2026, 12, 8);
  final wed = DateTime(2026, 12, 9);
  final thu = DateTime(2026, 12, 10);
  final fri = DateTime(2026, 12, 11);
  final sat = DateTime(2026, 12, 12);

  QuestStreak threeDayRun() => const QuestStreak()
      .recordActiveDay(mon)
      .recordActiveDay(tue)
      .recordActiveDay(wed);

  group('QuestStreak — gap tolerance', () {
    test('consecutive days count toward the streak', () {
      final streak = threeDayRun();
      expect(streak.currentStreak(asOf: wed), 3);
      expect(streak.currentStreak(asOf: thu), 3,
          reason: 'today not yet done: run ending yesterday still counts');
    });

    test('1-day gap (one missed day) ends the previous run', () {
      final streak =
          const QuestStreak().recordActiveDay(mon).recordActiveDay(wed);
      expect(streak.currentStreak(asOf: wed), 1,
          reason: 'the Mon run no longer counts once Wed starts a new run');
      expect(streak.currentStreak(asOf: tue), 1,
          reason: 'as of the missed day itself, the run ending yesterday '
              '(Mon alone) still shows');
    });

    test('2-day gap resets the streak to 0 on the second missed day', () {
      final streak =
          const QuestStreak().recordActiveDay(mon).recordActiveDay(thu);
      expect(streak.currentStreak(asOf: thu), 1);
      expect(streak.currentStreak(asOf: wed), 0,
          reason: 'neither Wed nor Tue is active, so there is no run '
              'ending today or yesterday');
      expect(streak.currentStreak(asOf: tue), 1,
          reason: 'the run ending yesterday (Mon alone) still shows');
    });

    test('recording the same day twice advances the streak only once', () {
      final streak = const QuestStreak()
          .recordActiveDay(mon)
          .recordActiveDay(mon)
          .recordActiveDay(tue);
      expect(streak.currentStreak(asOf: tue), 2);
      expect(streak.activeDays, hasLength(2));
    });
  });

  group('QuestStreak — freeze / excused days', () {
    test('a freeze excuses a missed day and it counts toward the streak', () {
      final streak = const QuestStreak()
          .recordActiveDay(mon)
          .recordActiveDay(wed)
          .markExcused(tue);
      expect(streak.isFrozen, isTrue);
      expect(streak.isExcusedOn(tue), isTrue);
      expect(streak.currentStreak(asOf: wed), 3,
          reason: 'the excused Tue bridges Mon and Wed and counts');
    });

    test('excuseDaysUpTo folds missed days up to that date', () {
      final streak = const QuestStreak()
          .recordActiveDay(mon)
          .recordActiveDay(wed)
          .excuseDaysUpTo(wed);
      expect(streak.excusedDays, contains(QuestStreak.dateKey(tue)));
      expect(streak.freezeSyncedThrough, QuestStreak.dateKey(wed));
      expect(streak.isFrozen, isTrue);
      expect(streak.currentStreak(asOf: wed), 3);
    });

    test('the freeze clears once the user is active again after it', () {
      final streak = const QuestStreak()
          .recordActiveDay(mon)
          .markExcused(tue)
          .recordActiveDay(wed);
      expect(streak.isFrozen, isFalse);
      expect(streak.currentStreak(asOf: wed), 3);
    });

    test('a freeze does not bridge a 2-day gap unless both days are excused',
        () {
      final partial = const QuestStreak()
          .recordActiveDay(mon)
          .recordActiveDay(thu)
          .markExcused(tue);
      expect(partial.currentStreak(asOf: thu), 1,
          reason: 'Wed is still unexcused, so the run breaks there');
      final full = partial.markExcused(wed);
      expect(full.currentStreak(asOf: thu), 4);
    });
  });

  group('QuestStreak — relapse preserves peak', () {
    test('a relapse logs the event, keeps the peak, restarts from 0', () {
      final streak = threeDayRun().logRelapse(
        at: DateTime.utc(2026, 12, 9, 18),
        reason: 'slip at a gathering',
      );
      expect(streak.currentStreak(asOf: wed), 0);
      expect(streak.relapses, hasLength(1));
      expect(streak.relapses.first.peakDays, 3);
      expect(streak.relapses.first.reason, 'slip at a gathering');
      expect(streak.peakDays, 3);
    });

    test('the streak rebuilds after a relapse and the peak survives', () {
      final streak = threeDayRun()
          .logRelapse(at: DateTime.utc(2026, 12, 9, 18), reason: 'slip')
          .recordActiveDay(thu)
          .recordActiveDay(fri);
      expect(streak.currentStreak(asOf: fri), 2);
      expect(streak.peakDays, 3);
    });

    test('a relapse logged late still captures the run reached before it',
        () {
      final streak = threeDayRun().logRelapse(
        at: DateTime.utc(2026, 12, 12, 9),
        reason: 'logged days later',
      );
      expect(streak.relapses.first.peakDays, 3);
    });

    test('a second relapse keeps the larger peak', () {
      final streak = threeDayRun()
          .logRelapse(at: DateTime.utc(2026, 12, 9, 18), reason: 'first')
          .recordActiveDay(thu)
          .recordActiveDay(fri)
          .recordActiveDay(sat)
          .recordActiveDay(DateTime(2026, 12, 13))
          .recordActiveDay(DateTime(2026, 12, 14))
          .logRelapse(at: DateTime.utc(2026, 12, 14, 20), reason: 'second');
      expect(streak.relapses, hasLength(2));
      expect(streak.relapses.last.peakDays, 5);
      expect(streak.peakDays, 5);
    });
  });

  group('QuestStreak — modes + check-in notes', () {
    test('check-in mode records days, timestamps and notes', () {
      final at = DateTime.utc(2026, 12, 7, 8, 30);
      final streak = const QuestStreak(mode: QuestStreakMode.checkIn)
          .recordCheckIn(mon, at: at, note: 'rough morning, stayed steady');
      expect(streak.currentStreak(asOf: mon), 1);
      final checkIn = streak.checkIns[QuestStreak.dateKey(mon)];
      expect(checkIn, isNotNull);
      expect(checkIn!.timestamp, at);
      expect(checkIn.note, 'rough morning, stayed steady');
    });

    test('a later check-in without a note keeps the earlier note', () {
      final streak = const QuestStreak(mode: QuestStreakMode.checkIn)
          .recordCheckIn(mon, note: 'kept')
          .recordCheckIn(mon);
      expect(streak.checkIns[QuestStreak.dateKey(mon)]!.note, 'kept');
      expect(streak.activeDays, hasLength(1));
    });

    test('abstain is the default mode', () {
      expect(const QuestStreak().mode, QuestStreakMode.abstain);
    });
  });

  group('QuestStreak — JSON round-trip', () {
    test('a full streak survives serialization', () {
      final original = const QuestStreak(mode: QuestStreakMode.checkIn)
          .recordCheckIn(mon, at: DateTime.utc(2026, 12, 7, 8), note: 'day 1')
          .recordActiveDay(tue)
          .markExcused(wed)
          .recordActiveDay(thu)
          .logRelapse(at: DateTime.utc(2026, 12, 10, 19), reason: 'slip')
          .recordActiveDay(fri);
      final restored =
          QuestStreak.fromJson(jsonDecode(jsonEncode(original.toJson()))
              as Map<String, dynamic>);
      expect(restored.mode, original.mode);
      expect(restored.activeDays, original.activeDays);
      expect(restored.excusedDays, original.excusedDays);
      expect(restored.isFrozen, original.isFrozen);
      expect(restored.freezeSyncedThrough, original.freezeSyncedThrough);
      expect(restored.relapses, hasLength(1));
      expect(restored.relapses.first.reason, 'slip');
      expect(restored.relapses.first.peakDays, 4);
      expect(restored.checkIns[QuestStreak.dateKey(mon)]!.note, 'day 1');
      expect(restored.currentStreak(asOf: fri), 1);
      expect(restored.peakDays, 4);
    });

    test('missing or unknown fields degrade to defaults, not a throw', () {
      final empty = QuestStreak.fromJson({});
      expect(empty.mode, QuestStreakMode.abstain);
      expect(empty.currentStreak(asOf: wed), 0);
      final unknownMode =
          QuestStreak.fromJson({'mode': 'not_a_mode', 'activeDays': ['bad']});
      expect(unknownMode.mode, QuestStreakMode.abstain);
      expect(unknownMode.activeDays, isEmpty);
    });
  });
}
