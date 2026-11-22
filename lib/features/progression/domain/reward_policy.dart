// lib/features/progression/domain/reward_policy.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'recovery_action.dart';

/// Reward amounts associated with an action.
class RewardAllocation {
  final int xp;
  final int sparks;
  final int energyDelta;
  final int bondDelta;
  final bool capExempt;
  final int policyVersion;

  const RewardAllocation({
    required this.xp,
    required this.sparks,
    this.energyDelta = 0,
    this.bondDelta = 0,
    this.capExempt = false,
    this.policyVersion = 1,
  });
}

/// The result status of an attempted reward grant.
enum RewardOutcome {
  /// The reward was newly evaluated and transactionally committed.
  granted,

  /// The event was already recorded; no additional balance mutation occurred.
  alreadyApplied,

  /// The action is recognized but currently ineligible (e.g. daily quota reached).
  notEligible,

  /// The action was rejected (unrecognized type, malformed payload, or invalid proof).
  rejected,
}

/// Comprehensive outcome of a coordinated recovery action and reward.
class RewardResult {
  final RewardOutcome outcome;
  final int xpAwarded;
  final int sparksAwarded;
  final int? newPathLevel;
  final bool leveledUp;
  final String raidSuffix;
  final String? message;

  const RewardResult({
    required this.outcome,
    this.xpAwarded = 0,
    this.sparksAwarded = 0,
    this.newPathLevel,
    this.leveledUp = false,
    this.raidSuffix = '',
    this.message,
  });

  bool get isSuccess => outcome == RewardOutcome.granted;
}

/// Canonical deterministic reward policy for Category Platform Phase 1.
class RewardPolicy {
  static const int currentPolicyVersion = 1;
  static const int dailySparkCap = 60;

  static const Map<RecoveryActionType, RewardAllocation> _schedule = {
    RecoveryActionType.checkIn: RewardAllocation(
      xp: 15,
      sparks: 5,
      energyDelta: 15,
      bondDelta: 5,
    ),
    RecoveryActionType.journal: RewardAllocation(
      xp: 25,
      sparks: 10,
      energyDelta: 10,
      bondDelta: 8,
    ),
    RecoveryActionType.gratitude: RewardAllocation(
      xp: 10,
      sparks: 5,
      energyDelta: 12,
      bondDelta: 6,
    ),
    RecoveryActionType.grounding: RewardAllocation(
      xp: 15,
      sparks: 8,
      energyDelta: 14,
      bondDelta: 6,
    ),
    RecoveryActionType.meetingSelfReport: RewardAllocation(
      xp: 20,
      sparks: 8,
      energyDelta: 10,
      bondDelta: 10,
    ),
    RecoveryActionType.meetingPeerAttestation: RewardAllocation(
      xp: 50,
      sparks: 15,
      energyDelta: 15,
      bondDelta: 15,
      capExempt: true,
    ),
    RecoveryActionType.walkVerified: RewardAllocation(
      xp: 25,
      sparks: 15,
      energyDelta: 18,
      bondDelta: 10,
      capExempt: true,
    ),
    RecoveryActionType.questCompleted: RewardAllocation(
      xp: 30,
      sparks: 10,
      energyDelta: 10,
      bondDelta: 10,
      capExempt: true,
    ),
    RecoveryActionType.battleCompleted: RewardAllocation(
      xp: 30,
      sparks: 10,
      energyDelta: 5,
      bondDelta: 8,
      capExempt: true,
    ),
    RecoveryActionType.supportIntention: RewardAllocation(
      xp: 15,
      sparks: 5,
      energyDelta: 8,
      bondDelta: 5,
    ),
  };

  /// Soft-caps farmable daily Sparks while leaving XP, bond, energy, quests,
  /// and verified/milestone recovery streams unrestricted.
  static int clampDailySparks({
    required int requestedSparks,
    required int earnedToday,
    required bool capExempt,
  }) {
    if (requestedSparks <= 0) return 0;
    if (capExempt) return requestedSparks;
    final remaining = (dailySparkCap - earnedToday).clamp(0, dailySparkCap);
    return requestedSparks > remaining ? remaining : requestedSparks;
  }

  /// Returns the deterministic allocation for a recognized action type,
  /// or `null` if the action type is unknown or unregistered.
  /// Fails closed: no silent fallback to arbitrary XP amounts.
  static RewardAllocation? evaluate(RecoveryActionType type) {
    return _schedule[type];
  }
}
