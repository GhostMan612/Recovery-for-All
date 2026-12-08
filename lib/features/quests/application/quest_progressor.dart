// lib/features/quests/application/quest_progressor.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/clock.dart';
import '../../../database/recovery_database.dart';
import '../../progression/application/recovery_action_coordinator.dart';
import '../../progression/domain/recovery_action.dart';
import '../../progression/domain/reward_policy.dart';
import '../../sync/application/outbox_producer.dart';
import '../data/quest_catalog.dart';
import '../domain/quest_instance.dart';
import '../domain/quest_streak.dart';

/// Result summary of processing quest progression.
class QuestProgressResult {
  final List<QuestInstance> updatedQuests;
  final List<QuestInstance> newlyCompletedQuests;
  final RewardResult? rewardResult;

  const QuestProgressResult({
    required this.updatedQuests,
    this.newlyCompletedQuests = const [],
    this.rewardResult,
  });
}

/// Orchestrator for voluntary quest progression, safe accommodations, and opt-outs.
class QuestProgressor {
  final RecoveryDatabase database;
  final RecoveryActionCoordinator coordinator;

  /// Q14 clock seam: every `dateKey` bucket, completion timestamp, and
  /// `updatedAtMs` in this class reads this clock. Defaults to the wall
  /// clock; tests inject a fixed time so day boundaries are deterministic.
  /// The static [dateKey] keeps its explicit-date API — callers that pass
  /// a date never touch the clock — and defaults to wall-clock time only
  /// when called with no date at all.
  final Clock clock;

  static const String _keyQuestInstances = 'recovery_quest_instances_v1';
  static const String _keyLegacyQuest = 'pet_quest_v1';

  /// SharedPreferences fallback for the quest streak (Drift is the source
  /// of truth; see [_saveStreak]). Pinned by invariant 3.
  static const String _keyQuestStreak = 'recovery_quest_streak_v1';

  /// Reserved key inside the Drift `questStatesJson` map holding the
  /// serialized [QuestStreak]. It is not a date key, so the 14-day prune in
  /// [_saveInstances] excludes it; it sorts after every `yyyy-MM-dd` key.
  static const String _streakMapKey = '__questStreak__';

  QuestProgressor({
    required this.database,
    RecoveryActionCoordinator? coordinator,
    this.clock = systemClock,
  }) : coordinator = coordinator ?? RecoveryActionCoordinator(database: database);

  static String dateKey([DateTime? date]) {
    final d = date ?? DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  /// Retrieves active quest instances for today.
  Future<List<QuestInstance>> getActiveQuests({DateTime? date}) async {
    final today = dateKey(date ?? clock());

    // 1. Try SQLCipher Drift MetaprogressionStates first (headless + encrypted source of truth)
    try {
      final metaRow = await database.getMetaprogressionState('active_meta');
      if (metaRow != null && metaRow.questStatesJson.isNotEmpty) {
        final map = jsonDecode(metaRow.questStatesJson);
        if (map is Map<String, dynamic> && map[today] is List) {
          final list = (map[today] as List<dynamic>)
              .map((e) => QuestInstance.fromJson(e as Map<String, dynamic>))
              .toList();
          if (list.isNotEmpty) return list;
        }
      }
    } catch (_) {}

    // 2. Fallback to SharedPreferences for legacy state hydration
    try {
      final prefs = await _safePrefs();
      final raw = await prefs?.getString('${_keyQuestInstances}_$today');

      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map((e) => QuestInstance.fromJson(e as Map<String, dynamic>))
            .toList();
        await _saveInstances(today, list);
        return list;
      }
    } catch (_) {}

    // Initialize daily rotation deterministically
    final now = date ?? clock();
    final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;
    final dailyPool = [
      QuestCatalog.dailyGrounding,
      QuestCatalog.dailyGratitude,
      QuestCatalog.dailyReflection,
      QuestCatalog.dailyCheckIn,
    ];
    final def = dailyPool[dayOfYear % dailyPool.length];

    final initialInstance = QuestInstance(
      instanceId: 'quest_${today}_${def.id}',
      definitionId: def.id,
      definitionVersion: def.version,
      dateBucket: today,
      status: QuestStatus.active,
      currentProgress: 0,
      targetCount: def.targetCount,
    );

    final instances = [initialInstance];
    await _saveInstances(today, instances);

    // Best-effort sync to legacy SharedPreferences representation
    await _syncLegacyQuestFlag(today, _legacyIdFor(def.id), false);

    return instances;
  }

  /// Processes a committed RecoveryAction and advances matching active quests.
  Future<QuestProgressResult> onActionCommitted(RecoveryAction action) async {
    final today = dateKey(clock());
    final instances = await getActiveQuests();
    final updated = <QuestInstance>[];
    final completed = <QuestInstance>[];
    RewardResult? rewardResult;

    for (final instance in instances) {
      if (instance.status != QuestStatus.active) {
        updated.add(instance);
        continue;
      }

      final def = QuestCatalog.getDefinition(instance.definitionId);
      if (def == null) {
        updated.add(instance);
        continue;
      }

      final matchesType = def.allowedActionTypes.contains(action.actionType);
      if (!matchesType) {
        updated.add(instance);
        continue;
      }

      final newProg = instance.currentProgress + 1;
      if (newProg >= instance.targetCount) {
        final eventId = 'quest_complete_${instance.instanceId}';
        final completedInstance = instance.copyWith(
          currentProgress: instance.targetCount,
          status: QuestStatus.completed,
          completedAt: clock().toUtc(),
          completionEventId: eventId,
        );
        updated.add(completedInstance);
        completed.add(completedInstance);

        // Award completion reward via coordinator
        final questRewardAction = RecoveryAction(
          eventId: eventId,
          actionType: RecoveryActionType.questCompleted,
          createdAtUtcMs: clock().toUtc().millisecondsSinceEpoch,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.locallyObserved,
          synthetic: false,
          redactedMeta: RedactedActionMeta(
            intentId: instance.definitionId,
          ),
        );

        rewardResult = await coordinator.processAction(questRewardAction);

        // Update legacy quest sync
        await _syncLegacyQuestFlag(today, _legacyIdFor(def.id), true);
      } else {
        updated.add(instance.copyWith(currentProgress: newProg));
      }
    }

    // A completed quest advances the streak day (at most once per day).
    if (completed.isNotEmpty) {
      await recordQuestStreakDay();
    }

    await _saveInstances(today, updated);

    // M6: enqueue each completed quest in the encrypted outbox (best
    // effort — the completion is already durable locally). Progress
    // increments are not deltas; only the completed state syncs.
    for (final completedQuest in completed) {
      await OutboxProducer.enqueueQuestCompleted(
        db: database,
        instance: completedQuest,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
    }

    return QuestProgressResult(
      updatedQuests: updated,
      newlyCompletedQuests: completed,
      rewardResult: rewardResult,
    );
  }

  /// Loads the quest streak, evaluating it fresh from the stored active /
  /// excused day sets (the streak is derived on read, never a cached
  /// counter). Drift first; a SharedPreferences-only streak is promoted
  /// into Drift on read. Returns an empty streak when nothing is stored.
  ///
  /// The stored habit-strength score ([QuestStreak.strengthScore]) moves
  /// only on events; for the decayed view on a day with no event yet, read
  /// `streak.strengthAsOf(clock())` on the returned streak.
  Future<QuestStreak> getQuestStreak() => _loadStreak();

  /// Advances the streak day for a completed quest. In check-in mode the
  /// completion is also recorded as a check-in (timestamp, no note). One
  /// advance per day at most: recording the same day twice is a no-op.
  Future<QuestStreak> recordQuestStreakDay({DateTime? date}) async {
    final streak = await _loadStreak();
    final day = date ?? clock();
    final next = streak.mode == QuestStreakMode.checkIn
        ? streak.recordCheckIn(day)
        : streak.recordActiveDay(day);
    await _saveStreak(next);
    return next;
  }

  /// Records a check-in day (check-in mode) with an optional note.
  /// [value] is the check-in's habit-strength value (1 for a completed
  /// check-in, partial in (0, 1) for a partial completion).
  Future<QuestStreak> recordQuestCheckIn({
    DateTime? date,
    DateTime? checkedInAt,
    String? note,
    double value = 1.0,
  }) async {
    final streak = await _loadStreak();
    final next = streak.recordCheckIn(
      date ?? clock(),
      at: checkedInAt ?? clock().toUtc(),
      note: note,
      value: value,
    );
    await _saveStreak(next);
    return next;
  }

  /// Explicit user action: marks one day as excused (freeze). Never
  /// automatic.
  Future<QuestStreak> excuseQuestDay(DateTime day) async {
    final streak = await _loadStreak();
    final next = streak.markExcused(day);
    await _saveStreak(next);
    return next;
  }

  /// Explicit user action: excuses every missed day up to [through],
  /// folding them into the excused set. Never automatic.
  Future<QuestStreak> excuseQuestDaysUpTo(DateTime through) async {
    final streak = await _loadStreak();
    final next = streak.excuseDaysUpTo(through);
    await _saveStreak(next);
    return next;
  }

  /// Logs a relapse (timestamp may be backdated). The event is kept, its
  /// peak preserved, and the streak restarts from 0.
  Future<QuestStreak> logQuestRelapse({
    DateTime? at,
    required String reason,
  }) async {
    final streak = await _loadStreak();
    final next = streak.logRelapse(at: at ?? clock(), reason: reason);
    await _saveStreak(next);
    return next;
  }

  /// Switches the streak mode (`abstain` / `checkIn`). Day history is kept.
  Future<QuestStreak> setQuestStreakMode(QuestStreakMode mode) async {
    final streak = await _loadStreak();
    final next = streak.copyWith(mode: mode);
    await _saveStreak(next);
    return next;
  }

  /// Voluntary skip / opt-out with ZERO negative consequences.
  Future<void> skipQuest(String instanceId) async {
    final today = dateKey(clock());
    final instances = await getActiveQuests();
    final updated = instances.map((q) {
      if (q.instanceId == instanceId) {
        return q.copyWith(status: QuestStatus.skipped);
      }
      return q;
    }).toList();

    await _saveInstances(today, updated);
    debugPrint('[quests] Quest $instanceId voluntarily skipped. No penalties applied.');
  }

  /// Selects an accessible alternative for the quest.
  Future<void> selectAlternative(String instanceId, String alternative) async {
    final today = dateKey(clock());
    final instances = await getActiveQuests();
    final updated = instances.map((q) {
      if (q.instanceId == instanceId) {
        return q.copyWith(selectedAlternative: alternative);
      }
      return q;
    }).toList();

    await _saveInstances(today, updated);
  }

  /// Completes a quest via selected accommodation.
  Future<RewardResult?> completeViaAlternative(String instanceId) async {
    final today = dateKey(clock());
    final instances = await getActiveQuests();
    final matchIndex = instances.indexWhere((q) => q.instanceId == instanceId);
    if (matchIndex == -1) return null;

    final instance = instances[matchIndex];
    if (instance.status != QuestStatus.active) return null;

    final eventId = 'quest_complete_${instance.instanceId}';
    final completed = instance.copyWith(
      status: QuestStatus.completed,
      currentProgress: instance.targetCount,
      completedAt: clock().toUtc(),
      completionEventId: eventId,
    );
    instances[matchIndex] = completed;

    // A completed quest advances the streak day (at most once per day).
    await recordQuestStreakDay();

    await _saveInstances(today, instances);

    // M6: enqueue the completed quest in the encrypted outbox (best
    // effort — the completion is already durable locally).
    await OutboxProducer.enqueueQuestCompleted(
      db: database,
      instance: completed,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );

    final questRewardAction = RecoveryAction(
      eventId: eventId,
      actionType: RecoveryActionType.questCompleted,
      createdAtUtcMs: clock().toUtc().millisecondsSinceEpoch,
      origin: ActionOrigin.localUi,
      proofTier: ProofTier.selfReported,
      synthetic: false,
      redactedMeta: RedactedActionMeta(
        intentId: instance.definitionId,
      ),
    );

    final result = await coordinator.processAction(questRewardAction);

    // Sync legacy representation
    await _syncLegacyQuestFlag(
      today,
      _legacyIdFor(instance.definitionId),
      true,
    );

    return result;
  }

  /// The Async constructor does no I/O (it only grabs the platform
  /// instance), so the old 250 ms guard on getInstance() has nothing to
  /// guard any more; a missing platform still surfaces as a throw here and
  /// is swallowed by the callers, exactly as before.
  Future<SharedPreferencesAsync?> _safePrefs() async {
    try {
      return SharedPreferencesAsync();
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveInstances(String today, List<QuestInstance> instances) async {
    final jsonList = instances.map((q) => q.toJson()).toList();
    final raw = jsonEncode(jsonList);

    try {
      final existing = await database.getMetaprogressionState('active_meta');
      Map<String, dynamic> questMap = {};
      if (existing != null && existing.questStatesJson.isNotEmpty) {
        try {
          final decoded = jsonDecode(existing.questStatesJson);
          if (decoded is Map<String, dynamic>) {
            questMap = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }
      questMap[today] = jsonList;
      // Keep only the most recent 14 days in questStatesJson. The reserved
      // streak key is not a day and never counts toward the window.
      final keys = questMap.keys.where((k) => k != _streakMapKey).toList()
        ..sort();
      while (keys.length > 14) {
        questMap.remove(keys.removeAt(0));
      }
      await database.upsertMetaprogressionState(MetaprogressionStateRow(
        id: 'active_meta',
        unlockedRelicsJson: existing?.unlockedRelicsJson ?? '[]',
        activeLoadoutJson: existing?.activeLoadoutJson ?? '[]',
        questStatesJson: jsonEncode(questMap),
        weeklyArcJson: existing?.weeklyArcJson ?? '{}',
        statsJson: existing?.statsJson ?? '{}',
        updatedAtMs: clock().millisecondsSinceEpoch,
      ));
    } catch (_) {}

    try {
      final prefs = await _safePrefs();
      if (prefs != null) {
        await prefs.setString('${_keyQuestInstances}_$today', raw);
      }
    } catch (_) {}
  }

  /// Loads the quest streak: Drift `questStatesJson[_streakMapKey]` first,
  /// then the SharedPreferences fallback (promoted into Drift on read).
  /// No schema change: the streak rides inside the existing
  /// `questStatesJson` map under a reserved non-date key, plus the prefs
  /// fallback following the [_saveInstances] pattern.
  Future<QuestStreak> _loadStreak() async {
    try {
      final metaRow = await database.getMetaprogressionState('active_meta');
      if (metaRow != null && metaRow.questStatesJson.isNotEmpty) {
        final map = jsonDecode(metaRow.questStatesJson);
        if (map is Map<String, dynamic> &&
            map[_streakMapKey] is Map<String, dynamic>) {
          return QuestStreak.fromJson(
            Map<String, dynamic>.from(map[_streakMapKey] as Map),
          );
        }
      }
    } catch (_) {}

    try {
      final prefs = await _safePrefs();
      final raw = await prefs?.getString(_keyQuestStreak);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final streak = QuestStreak.fromJson(decoded);
          await _saveStreak(streak);
          return streak;
        }
      }
    } catch (_) {}

    return const QuestStreak();
  }

  Future<void> _saveStreak(QuestStreak streak) async {
    final raw = jsonEncode(streak.toJson());

    try {
      final existing = await database.getMetaprogressionState('active_meta');
      Map<String, dynamic> questMap = {};
      if (existing != null && existing.questStatesJson.isNotEmpty) {
        try {
          final decoded = jsonDecode(existing.questStatesJson);
          if (decoded is Map<String, dynamic>) {
            questMap = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }
      questMap[_streakMapKey] = streak.toJson();
      await database.upsertMetaprogressionState(MetaprogressionStateRow(
        id: 'active_meta',
        unlockedRelicsJson: existing?.unlockedRelicsJson ?? '[]',
        activeLoadoutJson: existing?.activeLoadoutJson ?? '[]',
        questStatesJson: jsonEncode(questMap),
        weeklyArcJson: existing?.weeklyArcJson ?? '{}',
        statsJson: existing?.statsJson ?? '{}',
        updatedAtMs: clock().millisecondsSinceEpoch,
      ));
    } catch (_) {}

    try {
      final prefs = await _safePrefs();
      if (prefs != null) {
        await prefs.setString(_keyQuestStreak, raw);
      }
    } catch (_) {}
  }

  /// Writes the legacy `pet_quest_v1` record that
  /// `RecoveryPetService.todayQuest()` reads.
  ///
  /// The date MUST be written in the legacy ledger's own day-key format —
  /// unpadded `y-m-d` (`RecoveryPetService._todayKey`, e.g. `2026-12-4`) —
  /// not this class's zero-padded ISO `dateKey()` (`2026-12-04`).
  /// `todayQuest()` compares the stored date to `_todayKey()` with plain
  /// string equality, so a padded date never matches on a single-digit
  /// day/month: the record is treated as stale, regenerated with
  /// `done: false`, and the sync silently never lands — which is exactly
  /// how `quest_progressor_test.dart` ("Completing quest synchronizes
  /// with legacy RecoveryPetService.todayQuest") failed on main.
  /// Minimal seam fix only: the broader unification of the two ledgers
  /// (audit M4 spark cap / M5 quest wiring) is owned by the in-flight
  /// PRs for those items; this keeps the legacy representation intact
  /// so they can rebase onto it.
  Future<void> _syncLegacyQuestFlag(
    String today,
    String legacyId,
    bool done,
  ) async {
    try {
      // `today` is a zero-padded ISO dateKey; re-emit it unpadded, the way
      // the legacy ledger keys days. Inside the try so a malformed date
      // degrades to "legacy sync skipped", never to a failed completion.
      final day = DateTime.parse(today);
      final legacyToday = '${day.year}-${day.month}-${day.day}';
      final prefs = await _safePrefs();
      if (prefs != null) {
        await prefs.setString(
          _keyLegacyQuest,
          jsonEncode({
            'date': legacyToday,
            'id': legacyId,
            'done': done,
          }),
        );
      }
    } catch (_) {}
  }

  static String _legacyIdFor(String defId) {
    if (defId.contains('grounding')) return 'grounding';
    if (defId.contains('gratitude')) return 'gratitude';
    if (defId.contains('reflection')) return 'journal';
    if (defId.contains('check_in')) return 'wellness';
    if (defId.contains('meeting')) return 'meeting';
    return 'grounding';
  }
}
