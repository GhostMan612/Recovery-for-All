// lib/features/game/data/battle_catalog.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import '../../../../widgets/trial_monster_painter.dart';
import '../domain/battle_action.dart';
import '../domain/battle_state.dart';

class LinkedSkillSynergy {
  final String label;
  final int bonusDamage;

  const LinkedSkillSynergy({
    required this.label,
    required this.bonusDamage,
  });
}

/// Catalog of monsters, coping hurdles, linked skill pairs, and balancing params.
class BattleCatalog {
  static const BattleMonster cravingWraith = BattleMonster(
    id: 'craving_wraith',
    name: 'Craving Wraith',
    kind: TrialMonsterKind.wraith,
    maxHp: 40,
    currentHp: 40,
    minDamage: 4,
    maxDamage: 9,
  );

  static const BattleMonster triggerHound = BattleMonster(
    id: 'trigger_hound',
    name: 'Trigger Hound',
    kind: TrialMonsterKind.hound,
    maxHp: 30,
    currentHp: 30,
    minDamage: 6,
    maxDamage: 11,
  );

  static const BattleMonster isolationFog = BattleMonster(
    id: 'isolation_fog',
    name: 'Isolation Fog',
    kind: TrialMonsterKind.fog,
    maxHp: 55,
    currentHp: 55,
    minDamage: 3,
    maxDamage: 8,
    heals: true,
  );

  static const BattleMonster doubtMirage = BattleMonster(
    id: 'doubt_mirage',
    name: 'Doubt Mirage',
    kind: TrialMonsterKind.reaper,
    maxHp: 80,
    currentHp: 80,
    minDamage: 7,
    maxDamage: 13,
  );

  static const List<BattleMonster> standardPool = [
    cravingWraith,
    triggerHound,
    isolationFog,
  ];

  /// FF7 Materia-inspired linked skill pair synergies from active loadout IDs.
  static List<LinkedSkillSynergy> computeLinkedPairSynergies(
    List<String> loadoutIds,
  ) {
    final equipped = loadoutIds.toSet();
    final pairs = <LinkedSkillSynergy>[];
    if (equipped.contains('groundingShield') &&
        (equipped.contains('playTapeForward') ||
            equipped.contains('stepStrike'))) {
      pairs.add(const LinkedSkillSynergy(
        label: 'Anchored Foresight (+2 DMG)',
        bonusDamage: 2,
      ));
    }
    if (equipped.contains('gratitudeHeal') &&
        equipped.contains('meetingRally')) {
      pairs.add(const LinkedSkillSynergy(
        label: 'Fellowship Warmth (+2 DMG)',
        bonusDamage: 2,
      ));
    }
    if (equipped.contains('haltReset') && equipped.contains('sponsorShield')) {
      pairs.add(const LinkedSkillSynergy(
        label: 'Supported Reset (+3 DMG)',
        bonusDamage: 3,
      ));
    }
    return pairs;
  }

  static int totalSynergyDamageBonus(List<String> loadoutIds) {
    var total = 0;
    for (final s in computeLinkedPairSynergies(loadoutIds)) {
      total += s.bonusDamage;
    }
    return total;
  }

  static BattleMonster configureMonster(
    BattleMonster base,
    BattleDifficulty difficulty,
  ) {
    switch (difficulty) {
      case BattleDifficulty.guided:
        final maxHp = (base.maxHp * 0.8).round();
        final minDmg = (base.minDamage * 0.75).round().clamp(1, 99);
        final maxDmg = (base.maxDamage * 0.75).round().clamp(minDmg, 99);
        return base.copyWith(
          maxHp: maxHp,
          currentHp: maxHp,
          minDamage: minDmg,
          maxDamage: maxDmg,
        );
      case BattleDifficulty.standard:
        return base.copyWith(currentHp: base.maxHp);
      case BattleDifficulty.challenge:
        final maxHp = (base.maxHp * 1.25).round();
        final minDmg = (base.minDamage * 1.15).round();
        final maxDmg = (base.maxDamage * 1.15).round();
        return base.copyWith(
          maxHp: maxHp,
          currentHp: maxHp,
          minDamage: minDmg,
          maxDamage: maxDmg,
        );
    }
  }

  static int initialFocus(BattleDifficulty difficulty) {
    switch (difficulty) {
      case BattleDifficulty.guided:
        return 3;
      case BattleDifficulty.standard:
      case BattleDifficulty.challenge:
        return 2;
    }
  }

  static List<BattleAction> actionsForSession({required bool isQuietMode}) {
    if (isQuietMode) {
      return const [
        BattleAction.quietReflect,
        BattleAction.takeBreath,
        BattleAction.peacefulRetreat,
      ];
    }
    return BattleAction.standardDeck;
  }

  static List<BattleAction> resolveCombatDeck({
    required bool isQuietMode,
    required int petLevel,
    required int abilitySlots,
    List<String> preferredIds = const [],
    bool includeScan = false,
    bool clarityReady = false,
  }) {
    if (isQuietMode) {
      return actionsForSession(isQuietMode: true);
    }
    final unlocked = BattleAction.customizablePool
        .where((a) => petLevel >= a.unlockLevel)
        .toList();
    final byName = {for (final a in unlocked) a.type.name: a};
    final chosen = <BattleAction>[];
    for (final id in preferredIds) {
      final act = byName[id];
      if (act != null && !chosen.any((c) => c.type == act.type)) {
        chosen.add(act);
      }
      if (chosen.length >= abilitySlots) break;
    }
    for (final fallbackId in BattleAction.defaultLoadoutIds) {
      if (chosen.length >= abilitySlots) break;
      final act = byName[fallbackId];
      if (act != null && !chosen.any((c) => c.type == act.type)) {
        chosen.add(act);
      }
    }
    for (final act in unlocked) {
      if (chosen.length >= abilitySlots) break;
      if (!chosen.any((c) => c.type == act.type)) {
        chosen.add(act);
      }
    }
    return [
      if (clarityReady) BattleAction.clarityBreakthrough,
      BattleAction.takeBreath,
      if (includeScan) BattleAction.mindfulScan,
      ...chosen,
      BattleAction.peacefulRetreat,
    ];
  }
}
