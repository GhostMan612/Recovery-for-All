// test/quests/quest_streak_progressor_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/progression/domain/recovery_action.dart';
import 'package:recovery_for_all/features/quests/application/quest_progressor.dart';
import 'package:recovery_for_all/features/quests/data/quest_catalog.dart';
import 'package:recovery_for_all/features/quests/domain/quest_streak.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../prefs_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late QuestProgressor progressor;

  setUp(() async {
    // Both stores: the progressor reads/writes via SharedPreferencesAsync
    // (P26) and the async platform instance is process-global, so a
    // legacy-only reset would let an earlier test's streak (e.g. the
    // relapse in the excuse/relapse test) leak into the next test's
    // `_loadStreak` prefs fallback and cap its run at 0.
    setMockPrefsValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
    await RecoveryPetService.ensureHatched();
    progressor = QuestProgressor(database: db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> completeTodaysQuest() async {
    final quests = await progressor.getActiveQuests();
    final def = QuestCatalog.getDefinition(quests.first.definitionId)!;
    await progressor.onActionCommitted(
      RecoveryAction(
        eventId: 'test_streak_complete_${DateTime.now().millisecondsSinceEpoch}',
        actionType: def.allowedActionTypes.first,
        createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.locallyObserved,
      ),
    );
  }

  group('QuestProgressor — quest streak wiring', () {
    test('completing a quest advances the streak day', () async {
      expect((await progressor.getQuestStreak()).currentStreak(), 0);

      await completeTodaysQuest();

      final streak = await progressor.getQuestStreak();
      expect(streak.currentStreak(), 1);
      expect(streak.isActiveOn(DateTime.now()), isTrue);
    });

    test('a second completion the same day does not double-count', () async {
      await completeTodaysQuest();
      await completeTodaysQuest();

      final streak = await progressor.getQuestStreak();
      expect(streak.currentStreak(), 1);
      expect(streak.activeDays, hasLength(1));
    });

    test('completing via an accommodation advances the streak too', () async {
      final quests = await progressor.getActiveQuests();
      final instanceId = quests.first.instanceId;
      await progressor.completeViaAlternative(instanceId);

      expect((await progressor.getQuestStreak()).currentStreak(), 1);
    });

    test('the streak survives a fresh progressor on the same database',
        () async {
      await progressor.recordQuestStreakDay(
        date: DateTime.now().subtract(const Duration(days: 1)),
      );
      await progressor.recordQuestStreakDay();

      final reloaded = await QuestProgressor(database: db).getQuestStreak();
      expect(reloaded.currentStreak(), 2);
    });

    test('excuse and relapse actions persist through the progressor',
        () async {
      final yesterday = DateTime.now().subtract(const Duration(days: 2));
      final today = DateTime.now();
      await progressor.recordQuestStreakDay(date: yesterday);
      await progressor.excuseQuestDay(
        yesterday.add(const Duration(days: 1)),
      );
      await progressor.recordQuestStreakDay(date: today);

      var streak = await progressor.getQuestStreak();
      expect(streak.currentStreak(), 3);
      expect(streak.isFrozen, isFalse);

      streak = await progressor.logQuestRelapse(reason: 'test relapse');
      expect(streak.currentStreak(), 0);
      expect(streak.peakDays, 3);
      expect(streak.relapses, hasLength(1));

      final reloaded = await progressor.getQuestStreak();
      expect(reloaded.peakDays, 3);
      expect(reloaded.relapses.first.reason, 'test relapse');
    });

    test('mode and check-in notes persist through the progressor', () async {
      await progressor.setQuestStreakMode(QuestStreakMode.checkIn);
      await progressor.recordQuestCheckIn(note: 'steady morning');

      final streak = await progressor.getQuestStreak();
      expect(streak.mode, QuestStreakMode.checkIn);
      expect(streak.currentStreak(), 1);
      expect(
        streak.checkIns[QuestStreak.dateKey(DateTime.now())]!.note,
        'steady morning',
      );
    });

    test('a prefs-only streak is promoted into Drift on read', () async {
      final seeded = const QuestStreak()
          .recordActiveDay(DateTime.now().subtract(const Duration(days: 1)))
          .recordActiveDay(DateTime.now());
      // Seeded through the async store: `_loadStreak` reads via
      // SharedPreferencesAsync (P26), and the two APIs do NOT share an
      // in-memory store in tests (see prefs_test_helper.dart). On device
      // they share platform storage, so a pre-existing legacy write is
      // still visible to the async read there.
      final prefs = SharedPreferencesAsync();
      await prefs.setString(
        'recovery_quest_streak_v1',
        jsonEncode(seeded.toJson()),
      );

      final streak = await progressor.getQuestStreak();
      expect(streak.currentStreak(), 2);

      final row = await db.getMetaprogressionState('active_meta');
      final map = jsonDecode(row!.questStatesJson) as Map<String, dynamic>;
      expect(map.containsKey('__questStreak__'), isTrue);
    });

    test('the streak key survives the 14-day quest prune', () async {
      await progressor.recordQuestStreakDay();
      final today = DateTime.now();
      for (var i = 1; i <= 15; i++) {
        await progressor.getActiveQuests(
          date: today.subtract(Duration(days: i)),
        );
      }
      final row = await db.getMetaprogressionState('active_meta');
      final map = jsonDecode(row!.questStatesJson) as Map<String, dynamic>;
      expect(map['__questStreak__'], isNotNull,
          reason: 'the reserved streak key must never be pruned as a day');
      final dayKeys =
          map.keys.where((k) => k != '__questStreak__').toList();
      expect(dayKeys.length, lessThanOrEqualTo(14));
    });
  });
}
