// test/circle/cooperative_quest_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:recovery_for_all/features/circle/application/cooperative_quest_coordinator.dart';
import 'package:recovery_for_all/features/circle/domain/cooperative_quest.dart';
import 'package:recovery_for_all/features/circle/domain/quest_contribution.dart';
import '../prefs_test_helper.dart';

/// P-RT-5: a prefs store whose writes always fail, standing in for a
/// dead platform store. Reads still work, so restore behaves normally
/// and only the durable write fails.
///
/// Migrated to the async platform interface on the prefs-seams rebase
/// (#156): the coordinator persists through `SharedPreferencesAsync`, so
/// the failing store subclasses [InMemorySharedPreferencesAsync] and
/// throws from `setString` — the legacy `setValue` store no longer
/// intercepts anything the coordinator writes. The rollback behaviour
/// it proves is unchanged.
final class _FailingPrefsStore extends InMemorySharedPreferencesAsync {
  _FailingPrefsStore.empty() : super.empty();

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    throw StateError('simulated prefs write failure');
  }
}

void main() {
  group('CooperativeQuestCoordinator Tests', () {
    late CooperativeQuestCoordinator coordinator;

    setUp(() {
      coordinator = CooperativeQuestCoordinator(
        initialQuests: [
          const CooperativeQuest(
            questId: 'quest_calm',
            title: 'Ground Together',
            intentId: 'ground_together',
            description: 'Calming collective intention',
            targetContributions: 3,
          ),
        ],
      );
    });

    test('non-members cannot submit contributions', () {
      const contribution = CircleQuestContribution(
        contributionId: 'c-01',
        questInstanceId: 'quest_calm',
        actorRef: 'user_stranger',
        intentId: 'ground_together',
        createdAtUtcMs: 1791750000000,
      );

      final success = coordinator.submitContribution(contribution);
      expect(success, isFalse);

      final quest = coordinator.activeQuests.first;
      expect(quest.currentContributions, 0);
    });

    test('joining allows contribution and updates collective progress', () {
      const actor = 'user_ally';
      coordinator.joinQuest('quest_calm', actor);
      expect(coordinator.isMember('quest_calm', actor), isTrue);

      const contribution = CircleQuestContribution(
        contributionId: 'c-02',
        questInstanceId: 'quest_calm',
        actorRef: actor,
        intentId: 'ground_together',
        createdAtUtcMs: 1791750000000,
      );

      final success = coordinator.submitContribution(contribution);
      expect(success, isTrue);

      final quest = coordinator.activeQuests.first;
      expect(quest.currentContributions, 1);
      expect(quest.progressRatio, closeTo(1 / 3, 0.01));
    });

    test('100 repeated submissions of same contributionId count exactly once', () {
      const actor = 'user_persistent';
      coordinator.joinQuest('quest_calm', actor);

      const contribution = CircleQuestContribution(
        contributionId: 'c-replay-999',
        questInstanceId: 'quest_calm',
        actorRef: actor,
        intentId: 'ground_together',
        createdAtUtcMs: 1791750000000,
      );

      for (int i = 0; i < 100; i++) {
        coordinator.submitContribution(contribution);
      }

      final quest = coordinator.activeQuests.first;
      expect(quest.currentContributions, 1);
    });

    test('reaches completion milestone when target contributions met', () {
      for (int i = 1; i <= 3; i++) {
        final actor = 'user_$i';
        coordinator.joinQuest('quest_calm', actor);
        coordinator.submitContribution(
          CircleQuestContribution(
            contributionId: 'contrib-$i',
            questInstanceId: 'quest_calm',
            actorRef: actor,
            intentId: 'ground_together',
            createdAtUtcMs: 1791750000000,
          ),
        );
      }

      final quest = coordinator.activeQuests.first;
      expect(quest.currentContributions, 3);
      expect(quest.isCompleted, isTrue);
      expect(quest.progressRatio, 1.0);
    });

    test('processed ids are capped: oldest evict, recent still dedupe', () {
      const actor = 'user_capped';
      coordinator.joinQuest('quest_calm', actor);
      CircleQuestContribution contrib(String id) =>
          CircleQuestContribution(
            contributionId: id,
            questInstanceId: 'quest_calm',
            actorRef: actor,
            intentId: 'ground_together',
            createdAtUtcMs: 1791750000000,
          );

      const cap = CooperativeQuestCoordinator.maxProcessedContributionIds;
      for (var i = 0; i <= cap; i++) {
        expect(coordinator.submitContribution(contrib('cap-$i')), isTrue);
      }
      expect(coordinator.activeQuests.first.currentContributions, cap + 1);

      // The oldest id evicted past the cap: re-submitting it counts again.
      expect(coordinator.submitContribution(contrib('cap-0')), isTrue);
      expect(coordinator.activeQuests.first.currentContributions, cap + 2);

      // The newest id is still in the set: re-submitting it dedupes.
      expect(coordinator.submitContribution(contrib('cap-$cap')), isTrue);
      expect(coordinator.activeQuests.first.currentContributions, cap + 2);
    });

    test('restore trims a pre-cap blob to the newest ids', () async {
      // Seeded through BOTH stores: restore() reads via
      // SharedPreferencesAsync (P26), and the two APIs do NOT share an
      // in-memory store in tests — seeding the legacy mock only leaves
      // restore() reading whatever an earlier file in the same test
      // process persisted into the async store instead of this blob.
      setMockPrefsValues({
        CooperativeQuestCoordinator.prefsKey: jsonEncode({
          'version': 1,
          'memberships': {},
          'contributions': {'quest_calm': 0},
          'processedContributionIds': [
            for (var i = 0; i < 600; i++) 'old-$i',
          ],
        }),
      });
      await coordinator.restore();

      const actor = 'user_restored';
      coordinator.joinQuest('quest_calm', actor);
      CircleQuestContribution contrib(String id) =>
          CircleQuestContribution(
            contributionId: id,
            questInstanceId: 'quest_calm',
            actorRef: actor,
            intentId: 'ground_together',
            createdAtUtcMs: 1791750000000,
          );

      // Oldest id in the blob was trimmed on restore: counts again.
      expect(coordinator.submitContribution(contrib('old-0')), isTrue);
      expect(coordinator.activeQuests.first.currentContributions, 1);

      // Newest id in the blob survived the trim: still deduped.
      expect(coordinator.submitContribution(contrib('old-599')), isTrue);
      expect(coordinator.activeQuests.first.currentContributions, 1);
    });

    test('leaving quest revokes membership without penalty or lost milestones', () {
      const actor = 'user_leaving';
      coordinator.joinQuest('quest_calm', actor);
      coordinator.leaveQuest('quest_calm', actor);

      expect(coordinator.isMember('quest_calm', actor), isFalse);

      final rejected = coordinator.submitContribution(
        const CircleQuestContribution(
          contributionId: 'c-post-leave',
          questInstanceId: 'quest_calm',
          actorRef: actor,
          intentId: 'ground_together',
          createdAtUtcMs: 1791750000000,
        ),
      );
      expect(rejected, isFalse);
    });
  });

  group('CooperativeQuestCoordinator persist failure (P-RT-5)', () {
    late CooperativeQuestCoordinator coordinator;

    setUp(() {
      coordinator = CooperativeQuestCoordinator(
        initialQuests: [
          const CooperativeQuest(
            questId: 'quest_calm',
            title: 'Ground Together',
            intentId: 'ground_together',
            description: 'Calming collective intention',
            targetContributions: 3,
          ),
        ],
      );
    });

    // The auto-persist is fire-and-forget, so the rollback lands on a
    // later microtask/frame turn: give it a real-time beat to settle.
    Future<void> settlePersist() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    Future<void> useFailingPrefs() async {
      SharedPreferencesAsyncPlatform.instance =
          _FailingPrefsStore.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty());
    }

    test('failed join persist reverts membership and records the failure',
        () async {
      await useFailingPrefs();
      const actor = 'user_rollback';
      coordinator.joinQuest('quest_calm', actor);
      expect(coordinator.isMember('quest_calm', actor), isTrue);

      await settlePersist();

      expect(coordinator.isMember('quest_calm', actor), isFalse);
      expect(coordinator.persistFailures.value, 1);
    });

    test('failed contribute persist reverts the count and the processed id',
        () async {
      await useFailingPrefs();
      const actor = 'user_rollback_contrib';
      coordinator.joinQuest('quest_calm', actor);
      await settlePersist();
      // The join's persist already failed and rolled back, so re-join
      // against a working store first, then fail only the contribute.
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      coordinator.joinQuest('quest_calm', actor);
      await coordinator.persist();
      expect(coordinator.isMember('quest_calm', actor), isTrue);

      SharedPreferencesAsyncPlatform.instance =
          _FailingPrefsStore.empty();
      final contributed = coordinator.submitContribution(
        const CircleQuestContribution(
          contributionId: 'c-rollback-1',
          questInstanceId: 'quest_calm',
          actorRef: actor,
          intentId: 'ground_together',
          createdAtUtcMs: 1791750000000,
        ),
      );
      expect(contributed, isTrue);
      expect(coordinator.activeQuests.first.currentContributions, 1);

      await settlePersist();

      expect(coordinator.activeQuests.first.currentContributions, 0);
      // The processed id was rolled back too: the same contribution
      // counts again once the store works.
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final retried = coordinator.submitContribution(
        const CircleQuestContribution(
          contributionId: 'c-rollback-1',
          questInstanceId: 'quest_calm',
          actorRef: actor,
          intentId: 'ground_together',
          createdAtUtcMs: 1791750000000,
        ),
      );
      expect(retried, isTrue);
      expect(coordinator.activeQuests.first.currentContributions, 1);
    });
  });
}
