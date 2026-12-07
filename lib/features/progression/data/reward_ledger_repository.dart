// lib/features/progression/data/reward_ledger_repository.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../database/recovery_database.dart';
import '../../../services/pet_cosmetic_catalog.dart';
import '../../../services/recovery_pet_service.dart';
import '../domain/recovery_action.dart';
import '../domain/reward_policy.dart';

/// Idempotent Drift-backed repository for RecoveryActions and RewardReceipts.
class RewardLedgerRepository {
  final RecoveryDatabase database;

  RewardLedgerRepository(this.database);

  /// Commits a RecoveryAction and its calculated RewardAllocation in a single
  /// atomic Drift transaction.
  ///
  /// Guarantees CP-03 and CP-04:
  /// - If [action.eventId] already has a receipt, returns [RewardOutcome.alreadyApplied]
  ///   without mutating pet balances or writing duplicate audit events.
  /// - Otherwise, inserts RecoveryAction, inserts RewardReceipt, updates pet XP/Sparks,
  ///   and writes one PetEventRow for backwards-compatible audit logs.
  Future<RewardResult> recordAndAllocate({
    required RecoveryAction action,
    required RewardAllocation allocation,
  }) async {
    // M4 residual: the cap read inside the transaction sums Drift
    // directly, so a same-day balance left in the retired prefs ledger
    // by a pre-M4 build would not count toward the cap if this is the
    // session's first grant — the coordinator path never calls the
    // pet-service cap read that runs the migration. Carry any legacy
    // balance over FIRST, before the transaction opens: the migration
    // does SharedPreferences I/O plus its own Drift write, so it cannot
    // run inside the transaction (this method keeps the transaction
    // 100% pure Drift). Best-effort and idempotent — a no-op once the
    // legacy key is gone — and it leaves the key in place on failure,
    // so the next cap read retries.
    await RecoveryPetService.migrateLegacyEarnDayLedger();
    return await database.transaction(() async {
      // 1. Check if receipt already exists for this stable event ID
      final existingReceipt = await (database.select(database.rewardReceipts)
            ..where((t) => t.eventId.equals(action.eventId)))
          .getSingleOrNull();

      if (existingReceipt != null) {
        return const RewardResult(
          outcome: RewardOutcome.alreadyApplied,
          message: 'Reward already applied for this event.',
        );
      }

      // 2. Insert RecoveryAction
      await database.into(database.recoveryActions).insert(
            RecoveryActionsCompanion(
              eventId: Value(action.eventId),
              actionType: Value(action.actionType.wireName),
              createdAtUtcMs: Value(action.createdAtUtcMs),
              origin: Value(action.origin.wireName),
              proofTier: Value(action.proofTier.wireName),
              synthetic: Value(action.synthetic),
              redactedMetaJson: Value(jsonEncode(action.redactedMeta.toJson())),
              schemaVersion: Value(action.schemaVersion),
            ),
          );

      // 3. Atomically allocate XP, Sparks (respecting daily soft-cap on non-exempt
      // streams), Energy, Bond, and lastFedAt to the companion.
      // Keep the transaction 100% pure Drift (never await SharedPreferences inside
      // a SQLite transaction lock).
      var petRow = await database.getPet(RecoveryPetService.defaultPetId);
      if (petRow == null) {
        final nowMs = action.createdAtUtcMs;
        final hatched = RecoveryPet(
          id: RecoveryPetService.defaultPetId,
          name: RecoveryPetService.defaultName,
          energy: 100,
          bond: 0,
          mood: PetMoodX.neutral,
          sparks: 0,
          unlockedItems: PetCosmeticCatalog.freeIds,
          equippedOutfit: 'default',
          equippedSlots: PetCosmeticCatalog.defaultEquippedSlots
              .map((category, itemId) => MapEntry(category.name, itemId)),
          lastFedAt: nowMs,
          createdAt: nowMs,
        );
        petRow = RecoveryPetService.rowFromPet(hatched);
        await database.upsertPet(petRow);
      }
      final pet = RecoveryPetService.petFromRow(petRow);
      final localDay = DateTime.fromMillisecondsSinceEpoch(
        action.createdAtUtcMs,
      );
      final midnightMs = DateTime(
        localDay.year,
        localDay.month,
        localDay.day,
      ).millisecondsSinceEpoch;
      final earnedToday = await database.getPetEventsSparksSince(
        RecoveryPetService.defaultPetId,
        midnightMs,
      );
      final grantedSparks = RewardPolicy.clampDailySparks(
        requestedSparks: allocation.sparks,
        earnedToday: earnedToday,
        capExempt: allocation.capExempt,
      );
      final nextEnergy =
          (pet.energy + allocation.energyDelta).clamp(0, 100);
      final nextBond = (pet.bond + allocation.bondDelta).clamp(0, 100);
      final nextMood = (nextEnergy >= 55 && nextBond >= 45) ||
              (pet.mood == PetMoodX.happy && nextEnergy >= 25)
          ? PetMoodX.happy
          : (nextEnergy >= 25 ? PetMoodX.neutral : PetMoodX.sad);

      final withRewards = pet.copyWith(
        pathXp: pet.pathXp + allocation.xp,
        sparks: pet.sparks + grantedSparks,
        energy: nextEnergy,
        bond: nextBond,
        mood: nextMood,
        lastFedAt: action.createdAtUtcMs,
      );
      final nextPet = RecoveryPetService.evaluateLevel(withRewards);
      final newLevel = nextPet.pathLevel;
      final leveledUp = nextPet.pathLevel > pet.pathLevel;
      await database.upsertPet(RecoveryPetService.rowFromPet(nextPet));

      // Historical audit event row for legacy screens
      await database.addPetEvent(PetEventRow(
        id: 'pet_event_${action.eventId}',
        petId: RecoveryPetService.defaultPetId,
        eventType: 'action_${action.actionType.wireName}',
        sparksDelta: grantedSparks,
        timestamp: action.createdAtUtcMs,
        metaJson: jsonEncode({
          'eventId': action.eventId,
          'xp': allocation.xp,
          'sparks': grantedSparks,
          'intentId': action.redactedMeta.intentId,
        }),
      ));

      // 4. Insert canonical RewardReceipt
      await database.into(database.rewardReceipts).insert(
            RewardReceiptsCompanion(
              eventId: Value(action.eventId),
              xp: Value(allocation.xp),
              sparks: Value(grantedSparks),
              status: const Value('granted'),
              policyVersion: Value(allocation.policyVersion),
              awardedAt: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );

      return RewardResult(
        outcome: RewardOutcome.granted,
        xpAwarded: allocation.xp,
        sparksAwarded: grantedSparks,
        newPathLevel: newLevel,
        leveledUp: leveledUp,
      );
    });
  }

  /// Check whether an action has already been rewarded.
  Future<bool> hasReceipt(String eventId) async {
    final receipt = await (database.select(database.rewardReceipts)
          ..where((t) => t.eventId.equals(eventId)))
        .getSingleOrNull();
    return receipt != null;
  }
}
