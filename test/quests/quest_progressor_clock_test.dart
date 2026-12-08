// test/quests/quest_progressor_clock_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q14 (QA-A5): the quest progressor reads the injected clock, so
// `dateKey` buckets, completion timestamps, and streak days are
// deterministic at midnight instead of depending on when the suite runs.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/quests/application/quest_progressor.dart';
import 'package:recovery_for_all/features/quests/domain/quest_instance.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import '../prefs_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late QuestProgressor progressor;
  var now = DateTime.utc(2026, 12, 4, 23, 59, 30);

  setUp(() async {
    setMockPrefsValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
    await RecoveryPetService.ensureHatched();
    now = DateTime.utc(2026, 12, 4, 23, 59, 30);
    progressor = QuestProgressor(database: db, clock: () => now);
  });

  tearDown(() async {
    await db.close();
  });

  test('dateKey buckets freeze at the injected clock and roll over at midnight',
      () async {
    final quests = await progressor.getActiveQuests();
    expect(quests, isNotEmpty);
    expect(quests.first.dateBucket, '2026-12-04');

    now = DateTime.utc(2026, 12, 5, 0, 0, 30);
    final next = await progressor.getActiveQuests();
    expect(next.first.dateBucket, '2026-12-05');
    expect(next.first.instanceId, isNot(quests.first.instanceId));
  });

  test('completing via accommodation stamps completedAt from the injected clock',
      () async {
    final quests = await progressor.getActiveQuests();
    final instance = quests.first;
    expect(instance.targetCount, 1);

    final result = await progressor.completeViaAlternative(instance.instanceId);
    expect(result, isNotNull);

    final done = (await progressor.getActiveQuests())
        .firstWhere((q) => q.instanceId == instance.instanceId);
    expect(done.status, QuestStatus.completed);
    expect(done.completedAt, now.toUtc());

    // The completion also advanced the streak day for the frozen date.
    final streak = await progressor.getQuestStreak();
    expect(streak.isActiveOn(now), isTrue);
  });

  test('recordQuestStreakDay records the frozen day, once', () async {
    final first = await progressor.recordQuestStreakDay();
    expect(first.isActiveOn(now), isTrue);
    expect(first.activeDays, contains('2026-12-04'));

    final second = await progressor.recordQuestStreakDay();
    expect(second.activeDays, first.activeDays);
  });
}
