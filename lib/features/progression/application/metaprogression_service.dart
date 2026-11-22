// lib/features/progression/application/metaprogression_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../database/recovery_database.dart';
import '../../../services/recovery_pet_service.dart';
import '../domain/recovery_action.dart';

/// Named progression milestones beyond the raw numeric level.
class MasteryRank {
  final int tier;
  final String title;
  final String subtitle;
  final int minLevel;

  const MasteryRank({
    required this.tier,
    required this.title,
    required this.subtitle,
    required this.minLevel,
  });
}

/// Recovery Relic earned exclusively through real recovery practices (never
/// purchasable with Sparks).
class RecoveryRelic {
  final String id;
  final String title;
  final String criteria;
  final String bonusSummary;
  final IconData icon;

  const RecoveryRelic({
    required this.id,
    required this.title,
    required this.criteria,
    required this.bonusSummary,
    required this.icon,
  });
}

/// Companion species passive bonus in Trials & daily practice.
class SpeciesAffinity {
  final String speciesId;
  final String title;
  final String bonusText;
  final int bonusMaxResolve;
  final int bonusStartingFocus;
  final int bonusAttackDamage;
  final int bonusHealAmount;

  const SpeciesAffinity({
    required this.speciesId,
    required this.title,
    required this.bonusText,
    this.bonusMaxResolve = 0,
    this.bonusStartingFocus = 0,
    this.bonusAttackDamage = 0,
    this.bonusHealAmount = 0,
  });
}

/// Non-punitive Mon-Sun Weekly Progress Arc ("Progress, Not Perfection").
class WeeklyArcProgress {
  final String weekKey;
  final int actionCount;
  final List<String> activeDays;
  final bool claimedBronze;
  final bool claimedSilver;
  final bool claimedGold;

  const WeeklyArcProgress({
    required this.weekKey,
    this.actionCount = 0,
    this.activeDays = const [],
    this.claimedBronze = false,
    this.claimedSilver = false,
    this.claimedGold = false,
  });

  static const int bronzeTarget = 3;
  static const int silverTarget = 5;
  static const int goldTarget = 7;

  Map<String, dynamic> toJson() => {
        'weekKey': weekKey,
        'actionCount': actionCount,
        'activeDays': activeDays,
        'claimedBronze': claimedBronze,
        'claimedSilver': claimedSilver,
        'claimedGold': claimedGold,
      };

  factory WeeklyArcProgress.fromJson(
    Map<String, dynamic>? json,
    String currentWeekKey,
  ) {
    if (json == null || json['weekKey'] != currentWeekKey) {
      return WeeklyArcProgress(weekKey: currentWeekKey);
    }
    return WeeklyArcProgress(
      weekKey: currentWeekKey,
      actionCount: (json['actionCount'] as num?)?.toInt() ?? 0,
      activeDays: (json['activeDays'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      claimedBronze: json['claimedBronze'] as bool? ?? false,
      claimedSilver: json['claimedSilver'] as bool? ?? false,
      claimedGold: json['claimedGold'] as bool? ?? false,
    );
  }
}

/// Aggregate build modifiers applied in Trials and shown on Companion surfaces.
class TrialBuildModifiers {
  final int bonusMaxResolve;
  final int bonusStartingFocus;
  final int bonusAttackDamage;
  final int bonusHealAmount;
  final int bonusRaidStrikeXp;
  final List<String> activeSynergies;

  const TrialBuildModifiers({
    this.bonusMaxResolve = 0,
    this.bonusStartingFocus = 0,
    this.bonusAttackDamage = 0,
    this.bonusHealAmount = 0,
    this.bonusRaidStrikeXp = 0,
    this.activeSynergies = const [],
  });
}

/// Snapshot of user metaprogression stored in SQLCipher Drift (`MetaprogressionStates`).
class MetaprogressionSnapshot {
  final List<String> unlockedRelicIds;
  final List<String> activeLoadoutIds;
  final WeeklyArcProgress weeklyArc;
  final Map<String, int> actionCounters;

  const MetaprogressionSnapshot({
    this.unlockedRelicIds = const [],
    this.activeLoadoutIds = const [],
    required this.weeklyArc,
    this.actionCounters = const {},
  });
}

/// Coordinates Mastery Ranks, Relics, Weekly Progress Arcs, Species/Pathway
/// Trial synergies, and custom ability loadouts backed by Drift v16.
class MetaprogressionService {
  MetaprogressionService._();

  static const String defaultMetaId = 'active_meta';

  static const List<MasteryRank> ranks = [
    MasteryRank(
      tier: 1,
      title: 'Ember Seeker',
      subtitle: 'First sparks of steady care',
      minLevel: 1,
    ),
    MasteryRank(
      tier: 2,
      title: 'Lantern Bearer',
      subtitle: 'Carrying light into hard hours',
      minLevel: 5,
    ),
    MasteryRank(
      tier: 3,
      title: 'Horizon Keeper',
      subtitle: 'Grounded across pathways and circles',
      minLevel: 10,
    ),
    MasteryRank(
      tier: 4,
      title: 'North Star Steward',
      subtitle: 'Steady compass for yourself and peers',
      minLevel: 15,
    ),
    MasteryRank(
      tier: 5,
      title: 'Constellation Guide',
      subtitle: 'Living proof that small steps endure',
      minLevel: 20,
    ),
  ];

  static MasteryRank rankForLevel(int level) {
    var active = ranks.first;
    for (final rank in ranks) {
      if (level >= rank.minLevel) active = rank;
    }
    return active;
  }

  static const List<RecoveryRelic> allRelics = [
    RecoveryRelic(
      id: 'relic_first_anchor',
      title: 'First Anchor',
      criteria: 'Complete your first pledge, check-in, or grounding practice',
      bonusSummary: '+4 Max Resolve in Trials',
      icon: Icons.anchor,
    ),
    RecoveryRelic(
      id: 'relic_wave_rider',
      title: 'Wave Rider',
      criteria: 'Surf 3 urges or complete 3 coping sessions',
      bonusSummary: '+4 Resolve & +2 Attack DMG',
      icon: Icons.waves,
    ),
    RecoveryRelic(
      id: 'relic_safety_architect',
      title: 'Safety Architect',
      criteria: 'Save your Relapse Prevention & Safety Plan',
      bonusSummary: '+1 Starting Focus in Trials',
      icon: Icons.health_and_safety_outlined,
    ),
    RecoveryRelic(
      id: 'relic_honest_mirror',
      title: 'Honest Mirror',
      criteria: 'Log 5 honest journals, reflections, or CBT worksheets',
      bonusSummary: '+3 Attack DMG & +3 Heal in Trials',
      icon: Icons.menu_book_outlined,
    ),
    RecoveryRelic(
      id: 'relic_fellowship_bridge',
      title: 'Fellowship Bridge',
      criteria: 'Log 3 meetings or fellowship peer handshakes',
      bonusSummary: '+5 Max Resolve & +3 Attack DMG',
      icon: Icons.groups_outlined,
    ),
    RecoveryRelic(
      id: 'relic_steadfast_dawn',
      title: 'Progress Bearer',
      criteria: 'Reach a 5-action Weekly Progress Arc (any Mon-Sun)',
      bonusSummary: '+1 Starting Focus & +3 Heal',
      icon: Icons.wb_sunny_outlined,
    ),
    RecoveryRelic(
      id: 'relic_horizon_luminary',
      title: 'Horizon Luminary',
      criteria: 'Reach Path Level 10 (Horizon Keeper)',
      bonusSummary: '+6 Max Resolve & +3 Attack DMG',
      icon: Icons.auto_awesome,
    ),
  ];

  static const Map<String, SpeciesAffinity> speciesAffinities = {
    'ember_kit': SpeciesAffinity(
      speciesId: 'ember_kit',
      title: 'Warm Spark',
      bonusText: '+4 Max Resolve · +2 Attack DMG',
      bonusMaxResolve: 4,
      bonusAttackDamage: 2,
    ),
    'tide_kin': SpeciesAffinity(
      speciesId: 'tide_kin',
      title: 'Tidal Restoration',
      bonusText: '+5 Heal amount in Trials',
      bonusHealAmount: 5,
    ),
    'moss_sprite': SpeciesAffinity(
      speciesId: 'moss_sprite',
      title: 'Steady Root',
      bonusText: '+8 Max Resolve in Trials',
      bonusMaxResolve: 8,
    ),
    'star_whelp': SpeciesAffinity(
      speciesId: 'star_whelp',
      title: 'Sky Guide',
      bonusText: '+1 Starting Focus',
      bonusStartingFocus: 1,
    ),
    'sovereign_linx': SpeciesAffinity(
      speciesId: 'sovereign_linx',
      title: 'Quiet Dignity',
      bonusText: '+3 Attack DMG · +3 Heal',
      bonusAttackDamage: 3,
      bonusHealAmount: 3,
    ),
    'riverglass_otter': SpeciesAffinity(
      speciesId: 'riverglass_otter',
      title: 'Playful Current',
      bonusText: '+4 Max Resolve · +4 Heal',
      bonusMaxResolve: 4,
      bonusHealAmount: 4,
    ),
    'prairie_ember_hare': SpeciesAffinity(
      speciesId: 'prairie_ember_hare',
      title: 'Swift Burrow',
      bonusText: '+5 Max Resolve · +2 Attack DMG',
      bonusMaxResolve: 5,
      bonusAttackDamage: 2,
    ),
    'north_star_loon': SpeciesAffinity(
      speciesId: 'north_star_loon',
      title: 'True Compass',
      bonusText: '+1 Starting Focus · +6 Max Resolve',
      bonusStartingFocus: 1,
      bonusMaxResolve: 6,
    ),
  };

  static SpeciesAffinity affinityForSpecies(String speciesId) =>
      speciesAffinities[speciesId] ?? speciesAffinities.values.first;

  static String weekKeyFor([DateTime? when]) {
    final now = when ?? DateTime.now();
    // Normalize to Monday of current calendar week.
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - DateTime.monday));
    final m = monday.month.toString().padLeft(2, '0');
    final d = monday.day.toString().padLeft(2, '0');
    return '${monday.year}-$m-$d';
  }

  static Future<MetaprogressionSnapshot> loadSnapshot(
    RecoveryDatabase db, {
    DateTime? now,
  }) async {
    final row = await db.getMetaprogressionState(defaultMetaId);
    final currentWeek = weekKeyFor(now);
    if (row == null) {
      return MetaprogressionSnapshot(
        weeklyArc: WeeklyArcProgress(weekKey: currentWeek),
      );
    }
    List<String> decodeStringList(String raw) {
      try {
        return (jsonDecode(raw) as List).map((e) => e.toString()).toList();
      } catch (_) {
        return const [];
      }
    }

    Map<String, dynamic>? decodeMap(String raw) {
      try {
        final decoded = jsonDecode(raw);
        return decoded is Map<String, dynamic> ? decoded : null;
      } catch (_) {
        return null;
      }
    }

    final statsRaw = decodeMap(row.statsJson) ?? const {};
    final counters = <String, int>{
      for (final e in statsRaw.entries)
        if (e.value is num) e.key: (e.value as num).toInt(),
    };

    return MetaprogressionSnapshot(
      unlockedRelicIds: decodeStringList(row.unlockedRelicsJson),
      activeLoadoutIds: decodeStringList(row.activeLoadoutJson),
      weeklyArc: WeeklyArcProgress.fromJson(
        decodeMap(row.weeklyArcJson),
        currentWeek,
      ),
      actionCounters: counters,
    );
  }

  /// Updates action counters, Weekly Progress Arc, and evaluates Relic unlocks
  /// whenever a genuine recovery action is committed.
  static Future<List<RecoveryRelic>> recordCommittedAction(
    RecoveryDatabase db,
    RecoveryAction action, {
    RecoveryPet? pet,
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final snap = await loadSnapshot(db, now: current);
    final counters = Map<String, int>.from(snap.actionCounters);

    final typeKey = action.actionType.wireName;
    counters[typeKey] = (counters[typeKey] ?? 0) + 1;
    final intent = action.redactedMeta.intentId ?? '';
    if (intent.isNotEmpty) {
      counters['intent:$intent'] = (counters['intent:$intent'] ?? 0) + 1;
    }

    final dayKey =
        '${current.year}-${current.month.toString().padLeft(2, '0')}-${current.day.toString().padLeft(2, '0')}';
    final activeDays = Set<String>.from(snap.weeklyArc.activeDays)..add(dayKey);
    final newCount = snap.weeklyArc.actionCount + 1;
    var nextArc = WeeklyArcProgress(
      weekKey: snap.weeklyArc.weekKey,
      actionCount: newCount,
      activeDays: activeDays.toList()..sort(),
      claimedBronze: snap.weeklyArc.claimedBronze ||
          newCount >= WeeklyArcProgress.bronzeTarget,
      claimedSilver: snap.weeklyArc.claimedSilver ||
          newCount >= WeeklyArcProgress.silverTarget,
      claimedGold:
          snap.weeklyArc.claimedGold || newCount >= WeeklyArcProgress.goldTarget,
    );

    final unlocked = Set<String>.from(snap.unlockedRelicIds);
    final newlyUnlocked = <RecoveryRelic>[];

    void unlockIf(String relicId, bool condition) {
      if (!condition || unlocked.contains(relicId)) return;
      unlocked.add(relicId);
      final match = allRelics.where((r) => r.id == relicId).firstOrNull;
      if (match != null) newlyUnlocked.add(match);
    }

    final anchorActs = (counters['check_in'] ?? 0) +
        (counters['grounding'] ?? 0) +
        (counters['intent:daily_pledge'] ?? 0);
    final urgeActs = (counters['intent:urge_surf'] ?? 0) +
        (counters['intent:craving_log'] ?? 0) +
        (counters['grounding'] ?? 0) +
        (counters['battle_completed'] ?? 0);
    final safetyActs = (counters['intent:relapse_plan'] ?? 0) +
        (counters['intent:safety_plan'] ?? 0);
    final reflectionActs = (counters['journal'] ?? 0) +
        (counters['gratitude'] ?? 0) +
        (counters['intent:worksheet'] ?? 0) +
        (counters['intent:daily_reflection'] ?? 0);
    final fellowshipActs = (counters['meeting_self_report'] ?? 0) +
        (counters['meeting_peer_attestation'] ?? 0);

    unlockIf('relic_first_anchor', anchorActs >= 1);
    unlockIf('relic_wave_rider', urgeActs >= 3);
    unlockIf('relic_safety_architect', safetyActs >= 1);
    unlockIf('relic_honest_mirror', reflectionActs >= 5);
    unlockIf('relic_fellowship_bridge', fellowshipActs >= 3);
    unlockIf(
      'relic_steadfast_dawn',
      nextArc.actionCount >= WeeklyArcProgress.silverTarget,
    );
    unlockIf('relic_horizon_luminary', (pet?.pathLevel ?? 1) >= 10);

    final existing = await db.getMetaprogressionState(defaultMetaId);
    await db.upsertMetaprogressionState(MetaprogressionStateRow(
      id: defaultMetaId,
      unlockedRelicsJson: jsonEncode(unlocked.toList()),
      activeLoadoutJson: existing?.activeLoadoutJson ?? '[]',
      questStatesJson: existing?.questStatesJson ?? '{}',
      weeklyArcJson: jsonEncode(nextArc.toJson()),
      statsJson: jsonEncode(counters),
      updatedAtMs: current.millisecondsSinceEpoch,
    ));

    return newlyUnlocked;
  }

  /// Evaluates Relics explicitly when safety/relapse plans or counter chips exist.
  static Future<void> unlockRelicById(
    RecoveryDatabase db,
    String relicId,
  ) async {
    final existing = await db.getMetaprogressionState(defaultMetaId);
    final snap = await loadSnapshot(db);
    if (snap.unlockedRelicIds.contains(relicId)) return;
    final next = {...snap.unlockedRelicIds, relicId}.toList();
    await db.upsertMetaprogressionState(MetaprogressionStateRow(
      id: defaultMetaId,
      unlockedRelicsJson: jsonEncode(next),
      activeLoadoutJson: existing?.activeLoadoutJson ?? '[]',
      questStatesJson: existing?.questStatesJson ?? '{}',
      weeklyArcJson:
          existing?.weeklyArcJson ?? jsonEncode(snap.weeklyArc.toJson()),
      statsJson: existing?.statsJson ?? '{}',
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  static Future<void> saveActiveLoadout(
    RecoveryDatabase db,
    List<String> actionIds,
  ) async {
    final existing = await db.getMetaprogressionState(defaultMetaId);
    final snap = await loadSnapshot(db);
    await db.upsertMetaprogressionState(MetaprogressionStateRow(
      id: defaultMetaId,
      unlockedRelicsJson:
          existing?.unlockedRelicsJson ?? jsonEncode(snap.unlockedRelicIds),
      activeLoadoutJson: jsonEncode(actionIds),
      questStatesJson: existing?.questStatesJson ?? '{}',
      weeklyArcJson:
          existing?.weeklyArcJson ?? jsonEncode(snap.weeklyArc.toJson()),
      statsJson: existing?.statsJson ?? '{}',
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  /// Computes concrete Trial combat modifiers from species, relics, paths,
  /// and onboarding values — giving real build diversity without Spark paywalls.
  static Future<TrialBuildModifiers> computeBuildModifiers(
    RecoveryDatabase db, {
    required RecoveryPet pet,
  }) async {
    final snap = await loadSnapshot(db);
    final profile = await db.getProfile('active_user_profile');
    final affinity = affinityForSpecies(pet.speciesId);

    var maxResolve = affinity.bonusMaxResolve;
    var startFocus = affinity.bonusStartingFocus;
    var atkDmg = affinity.bonusAttackDamage;
    var healAmt = affinity.bonusHealAmount;
    final synergies = <String>['${affinity.title}: ${affinity.bonusText}'];

    for (final id in snap.unlockedRelicIds) {
      switch (id) {
        case 'relic_first_anchor':
          maxResolve += 4;
        case 'relic_wave_rider':
          maxResolve += 4;
          atkDmg += 2;
        case 'relic_safety_architect':
          startFocus += 1;
        case 'relic_honest_mirror':
          atkDmg += 3;
          healAmt += 3;
        case 'relic_fellowship_bridge':
          maxResolve += 5;
          atkDmg += 3;
        case 'relic_steadfast_dawn':
          startFocus += 1;
          healAmt += 3;
        case 'relic_horizon_luminary':
          maxResolve += 6;
          atkDmg += 3;
      }
    }
    if (snap.unlockedRelicIds.isNotEmpty) {
      synergies.add(
        '${snap.unlockedRelicIds.length} Recovery Relic${snap.unlockedRelicIds.length == 1 ? '' : 's'} active',
      );
    }

    if (profile != null) {
      try {
        final paths = (jsonDecode(profile.activePaths) as List)
            .map((e) => e.toString())
            .toSet();
        if (paths.contains('12-Step (AA/NA)') ||
            paths.contains('Celebrate Recovery')) {
          healAmt += 2;
          synergies.add('Fellowship Path: +2 Resolve Heal');
        }
        if (paths.contains('SMART Recovery') ||
            paths.contains('Therapy & CBT') ||
            paths.contains('LifeRing (Secular)')) {
          atkDmg += 2;
          synergies.add('Cognitive Toolset: +2 Trial DMG');
        }
        if (paths.contains('Recovery Dharma') ||
            paths.contains('Wellbriety') ||
            paths.contains('Women for Sobriety')) {
          maxResolve += 4;
          synergies.add('Mindful Balance: +4 Max Resolve');
        }
      } catch (_) {}

      // Honor onboarding personality coreValues when present.
      try {
        if (profile.personalityJson != null &&
            profile.personalityJson!.isNotEmpty) {
          final pj =
              jsonDecode(profile.personalityJson!) as Map<String, dynamic>;
          final values = (pj['coreValues'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const [];
          if (values.isNotEmpty) {
            maxResolve += 2;
            synergies.add('Core Values (${values.take(2).join(', ')}): +2 Resolve');
          }
        }
      } catch (_) {}
    }

    return TrialBuildModifiers(
      bonusMaxResolve: maxResolve,
      bonusStartingFocus: startFocus,
      bonusAttackDamage: atkDmg,
      bonusHealAmount: healAmt,
      activeSynergies: synergies,
    );
  }
}
