// lib/features/circle/application/cooperative_quest_coordinator.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/cooperative_quest.dart';
import '../domain/quest_contribution.dart';
import '../domain/quest_membership.dart';

class CooperativeQuestCoordinator {
  final Map<String, CooperativeQuest> _quests = {};
  final Map<String, QuestMembership> _memberships = {}; // Key: "$questId:$actorRef"
  final Set<String> _processedContributions = {};

  /// Single SharedPreferences key holding the whole durable slice:
  /// memberships + per-quest contribution counts + processed contribution
  /// ids, as one versioned JSON blob. Pinned by invariant 3
  /// (tools/verify_invariants.py REQUIRED_KEYS).
  static const String prefsKey = 'coop_quest_state_v1';

  /// Cap on the processed-contribution-id set (and on the persisted
  /// blob that carries it). The ids are unique per tap (quest id +
  /// actor + timestamp + per-screen sequence + `Random.secure()` salt),
  /// so the set only ever dedupes a re-submission of the *same*
  /// contribution object — a double-submit or a retry — and the dedupe
  /// window that matters is recent. Evicting the oldest ids past the
  /// cap can therefore only re-count an id replayed after 500 newer
  /// contributions, which is a replay, not a double-tap. At one tap a
  /// day the window is ~16 months and the blob stays ~30 KB.
  static const int maxProcessedContributionIds = 500;

  final ValueNotifier<List<CooperativeQuest>> questsNotifier =
      ValueNotifier<List<CooperativeQuest>>([]);

  /// Counts persist failures (P-RT-5 / RT-C1). Every increment means one
  /// mutation was rolled back because its durable write failed; the
  /// screen observes this and surfaces a SnackBar. Starts at 0; only
  /// ever incremented, never reset outside [resetForTesting].
  final ValueNotifier<int> persistFailures = ValueNotifier<int>(0);

  CooperativeQuestCoordinator({List<CooperativeQuest>? initialQuests}) {
    if (initialQuests != null) {
      for (final q in initialQuests) {
        _quests[q.questId] = q;
      }
    } else {
      // Default initial cooperative quests
      _quests['cq_ground_together'] = const CooperativeQuest(
        questId: 'cq_ground_together',
        title: 'Ground Together',
        intentId: 'ground_together',
        description: 'Choose a calming technique today. Share a gentle support signal.',
        targetContributions: 5,
      );
      _quests['cq_prepare_week'] = const CooperativeQuest(
        questId: 'cq_prepare_week',
        title: 'Prepare a Good Week',
        intentId: 'prepare_week',
        description: 'Members set one self-selected weekly intention.',
        targetContributions: 3,
      );
    }
    _notify();
  }

  List<CooperativeQuest> get activeQuests =>
      List.unmodifiable(_quests.values.toList());

  bool isMember(String questId, String actorRef) {
    final key = '$questId:$actorRef';
    return _memberships[key]?.isActive == true;
  }

  void joinQuest(String questId, String actorRef) {
    final key = '$questId:$actorRef';
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final snapshot = _snapshot();
    _memberships[key] = QuestMembership(
      actorRef: actorRef,
      questId: questId,
      isActive: true,
      joinedAtUtcMs: nowMs,
    );
    // Membership is observed state (the card swaps Join for Leave), so a
    // join/leave must notify just like a contribution does.
    _notify();
    _schedulePersist(snapshot);
  }

  void leaveQuest(String questId, String actorRef) {
    final key = '$questId:$actorRef';
    final existing = _memberships[key];
    if (existing != null) {
      final snapshot = _snapshot();
      _memberships[key] = existing.copyWith(isActive: false);
      _notify();
      _schedulePersist(snapshot);
    }
  }

  /// Submit a contribution idempotently.
  /// 100 repeated submissions produce exactly ONE counted contribution.
  bool submitContribution(CircleQuestContribution contribution) {
    final questId = contribution.questInstanceId;
    final quest = _quests[questId];
    if (quest == null) return false;

    // Membership check: must be active member
    if (!isMember(questId, contribution.actorRef)) {
      return false;
    }

    // Idempotency check: duplicate contributions never count twice
    if (_processedContributions.contains(contribution.contributionId)) {
      return true; // Already recorded
    }

    // Snapshot first, then mutate: a failed persist below must restore
    // the pre-tap state (Pack 4 rollback shape, P-RT-5).
    final snapshot = _snapshot();
    _processedContributions.add(contribution.contributionId);
    // Bounded by design (see [maxProcessedContributionIds]): the Set
    // is insertion-ordered, so the oldest id is the first element.
    while (_processedContributions.length > maxProcessedContributionIds) {
      _processedContributions.remove(_processedContributions.first);
    }
    _quests[questId] = quest.copyWith(
      currentContributions: quest.currentContributions + 1,
    );
    _notify();
    _schedulePersist(snapshot);
    return true;
  }

  void _notify() {
    questsNotifier.value = List.unmodifiable(_quests.values.toList());
  }

  /// In-memory snapshot for the Pack 4 rollback shape (P-RT-5): the
  /// pre-mutation memberships, quest counts, and processed ids, so a
  /// failed persist can restore exactly what the tap changed.
  ({Map<String, QuestMembership> memberships,
    Map<String, CooperativeQuest> quests,
    Set<String> processed}) _snapshot() => (
    memberships: Map<String, QuestMembership>.of(_memberships),
    quests: Map<String, CooperativeQuest>.of(_quests),
    processed: Set<String>.of(_processedContributions),
  );

  void _restoreSnapshot(
    ({Map<String, QuestMembership> memberships,
      Map<String, CooperativeQuest> quests,
      Set<String> processed}) snapshot,
  ) {
    _memberships
      ..clear()
      ..addAll(snapshot.memberships);
    _quests
      ..clear()
      ..addAll(snapshot.quests);
    _processedContributions
      ..clear()
      ..addAll(snapshot.processed);
  }

  /// Best-effort durable write after every mutation. The in-memory maps
  /// are the source of truth for this session; a failed write (no prefs
  /// in a unit test, a platform error) must never break join/contribute,
  /// so every failure is swallowed here. The screen awaits [persist]
  /// explicitly where it needs the write to have landed.
  ///
  /// P-RT-5: the write is still best-effort, but it is no longer silent.
  /// When it fails, the mutation that triggered it is rolled back to its
  /// pre-tap snapshot and [persistFailures] increments, so the screen can
  /// surface a SnackBar and the card reverts instead of showing joined
  /// state that will not survive a restart.
  void _schedulePersist(
    ({Map<String, QuestMembership> memberships,
      Map<String, CooperativeQuest> quests,
      Set<String> processed}) snapshot,
  ) {
    unawaited(_persistThenRollback(snapshot));
  }

  Future<void> _persistThenRollback(
    ({Map<String, QuestMembership> memberships,
      Map<String, CooperativeQuest> quests,
      Set<String> processed}) snapshot,
  ) async {
    if (await _tryPersist()) return;
    _restoreSnapshot(snapshot);
    _notify();
    persistFailures.value++;
  }

  /// The durable write, reporting success. [persist] keeps its exact
  /// signature (and never-throws contract) for the prefs-seams overlap;
  /// this is the same write with its outcome visible to the caller.
  Future<bool> _tryPersist({SharedPreferencesAsync? prefs}) async {
    try {
      final store = prefs ?? SharedPreferencesAsync();
      await store.setString(prefsKey, jsonEncode(toJson()));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Writes the durable slice (memberships, per-quest counts, processed
  /// contribution ids) to [prefsKey]. Never throws.
  Future<void> persist({SharedPreferencesAsync? prefs}) async {
    await _tryPersist(prefs: prefs);
  }

  /// Restores the durable slice written by [persist]. Missing, empty, or
  /// corrupt state keeps the fresh defaults; unknown quest ids are
  /// ignored, so a stored count can never resurrect a retired quest.
  /// Never throws.
  Future<void> restore({SharedPreferencesAsync? prefs}) async {
    try {
      final store = prefs ?? SharedPreferencesAsync();
      final raw = await store.getString(prefsKey);
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return;

      final memberships = data['memberships'];
      if (memberships is Map<String, dynamic>) {
        for (final entry in memberships.entries) {
          final parts = entry.key.split(':');
          final value = entry.value;
          if (parts.length != 2 || value is! Map<String, dynamic>) {
            continue;
          }
          _memberships[entry.key] = QuestMembership(
            actorRef: parts[1],
            questId: parts[0],
            isActive: value['isActive'] == true,
            joinedAtUtcMs: (value['joinedAtUtcMs'] as num?)?.toInt() ?? 0,
          );
        }
      }

      final contributions = data['contributions'];
      if (contributions is Map<String, dynamic>) {
        for (final entry in contributions.entries) {
          final quest = _quests[entry.key];
          final count = (entry.value as num?)?.toInt();
          if (quest != null && count != null && count > 0) {
            _quests[entry.key] =
                quest.copyWith(currentContributions: count);
          }
        }
      }

      final processed = data['processedContributionIds'];
      if (processed is List) {
        final ids = <String>[];
        for (final id in processed) {
          if (id is String && id.isNotEmpty) {
            ids.add(id);
          }
        }
        // A blob written before the cap (or by a future build with a
        // larger one) is trimmed to the newest ids on restore, so the
        // in-memory set can never exceed the cap via this path either.
        final trimmed = ids.length > maxProcessedContributionIds
            ? ids.sublist(ids.length - maxProcessedContributionIds)
            : ids;
        _processedContributions.addAll(trimmed);
      }
      _notify();
    } catch (_) {
      // Corrupt or unreadable state: keep the fresh defaults.
    }
  }

  /// Durable slice as a versioned JSON map.
  Map<String, dynamic> toJson() => {
        'version': 1,
        'memberships': {
          for (final entry in _memberships.entries)
            entry.key: {
              'isActive': entry.value.isActive,
              'joinedAtUtcMs': entry.value.joinedAtUtcMs,
            },
        },
        'contributions': {
          for (final quest in _quests.values)
            quest.questId: quest.currentContributions,
        },
        'processedContributionIds': _processedContributions.toList(),
      };

  /// Releases the notifier. Only the owner (the screen that created this
  /// coordinator) calls this; an injected coordinator stays its caller's.
  void dispose() {
    questsNotifier.dispose();
    persistFailures.dispose();
  }

  void resetForTesting() {
    _quests.clear();
    _memberships.clear();
    _processedContributions.clear();
    persistFailures.value = 0;
    _notify();
  }
}
