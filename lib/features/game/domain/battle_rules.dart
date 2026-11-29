// lib/features/game/domain/battle_rules.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'battle_action.dart';
import 'battle_state.dart';

/// Pure reducer and deterministic rules for trials and coping battles.
class BattleRules {
  /// Evaluates one player turn and subsequent enemy reaction deterministically.
  ///
  /// Zero BuildContext, storage, or wall-clock dependencies.
  static BattleState reduce(
    BattleState state,
    BattleAction action,
    math.Random rng,
  ) {
    if (state.isTerminal || state.phase != BattlePhase.playerTurn) {
      return state;
    }

    if (state.focus < action.focusCost) {
      return state;
    }

    if (action.type == BattleActionType.clarityBreakthrough &&
        state.claritySurge < 100) {
      return state;
    }

    final newLog = List<String>.from(state.battleLog);
    void log(String msg) {
      newLog.insert(0, msg);
      if (newLog.length > 25) newLog.removeLast();
    }

    var focus = math.max(0, state.focus - action.focusCost);
    var resolve = state.resolve;
    var shieldActive = state.shieldActive;
    var claritySurge = state.claritySurge;
    var monsterScanned = state.monsterScanned;
    var monster = state.monster;

    if (action.isEscape) {
      log('You mindfully step back from the encounter.');
      return state.copyWith(
        phase: BattlePhase.escaped,
        focus: focus,
        battleLog: newLog,
        lastOutcomeMessage: 'Stepped back safely to rest and regroup.',
      );
    }

    if (action.isReflection || state.isQuietMode) {
      const dmg = 25;
      final newHp = math.max(0, monster.currentHp - dmg);
      monster = monster.copyWith(currentHp: newHp);
      log('You reflect mindfully on the feeling without judgment.');
      if (newHp <= 0) {
        log('Inner peace restored through gentle reflection.');
        return state.copyWith(
          phase: BattlePhase.quietComplete,
          monster: monster,
          focus: focus,
          battleLog: newLog,
          lastOutcomeMessage: 'Completed mindful reflection with steady peace.',
        );
      }
      focus = math.min(state.maxFocus, focus + 1);
      return state.copyWith(
        turnNumber: state.turnNumber + 1,
        monster: monster,
        focus: focus,
        battleLog: newLog,
      );
    }

    final attackBonus = state.bonusAttackDamage + state.linkedSynergyBonus;
    final healAmount = 15 + state.bonusHealAmount;

    if (action.type == BattleActionType.takeBreath) {
      focus = math.min(state.maxFocus, focus + 2);
      log('You breathe and center — Focus restored (+2).');
    } else if (action.type == BattleActionType.mindfulScan) {
      monsterScanned = true;
      claritySurge = math.min(100, claritySurge + 15);
      log(
        'Visor Scan complete on ${monster.name}! Pressure softened by 15% '
        'and Codex entry unlocked (+15% Clarity).',
      );
    } else if (action.type == BattleActionType.clarityBreakthrough) {
      claritySurge = 0;
      shieldActive = true;
      final breakHeal = 18 + state.bonusHealAmount;
      resolve = math.min(state.maxResolve, resolve + breakHeal);
      final dmg = 32 + attackBonus;
      final newHp = math.max(0, monster.currentHp - dmg);
      monster = monster.copyWith(currentHp: newHp);
      log(
        'Clarity Breakthrough! Dealt $dmg DMG, restored +$breakHeal Resolve, '
        'and raised Grounding Shield!',
      );
      if (newHp <= 0) {
        log('The ${monster.name} fades. Clarity won the moment.');
        return state.copyWith(
          phase: BattlePhase.victory,
          monster: monster,
          focus: focus,
          shieldActive: shieldActive,
          resolve: resolve,
          claritySurge: claritySurge,
          monsterScanned: monsterScanned,
          battleLog: newLog,
          lastOutcomeMessage: 'Broke through the wave with full clarity.',
        );
      }
    } else if (action.type == BattleActionType.haltReset) {
      final haltHeal = 12 + state.bonusHealAmount;
      resolve = math.min(state.maxResolve, resolve + haltHeal);
      shieldActive = true;
      log('HALT Reset restored +$haltHeal Resolve and raised a Grounding Shield.');
    } else if (action.type == BattleActionType.sponsorShield) {
      final spread = action.maxDamage - action.minDamage;
      final base = spread > 0
          ? action.minDamage + rng.nextInt(spread + 1)
          : action.minDamage;
      final dmg = base + attackBonus;
      final newHp = math.max(0, monster.currentHp - dmg);
      monster = monster.copyWith(currentHp: newHp);
      shieldActive = true;
      log('${action.name} deals $dmg damage and raises a Grounding Shield!');
      if (newHp <= 0) {
        log('The ${monster.name} fades. You stood your ground.');
        return state.copyWith(
          phase: BattlePhase.victory,
          monster: monster,
          focus: focus,
          shieldActive: shieldActive,
          resolve: resolve,
          claritySurge: claritySurge,
          monsterScanned: monsterScanned,
          battleLog: newLog,
          lastOutcomeMessage: 'Stood your ground and cleared the hurdle.',
        );
      }
    } else if (action.heals) {
      resolve = math.min(state.maxResolve, resolve + healAmount);
      log('$healAmount Resolve restored by ${action.name}.');
    } else if (action.shields) {
      shieldActive = true;
      log('Grounding Shield raised.');
    } else {
      final spread = action.maxDamage - action.minDamage;
      final base = spread > 0
          ? action.minDamage + rng.nextInt(spread + 1)
          : action.minDamage;
      final dmg = base + attackBonus;
      final newHp = math.max(0, monster.currentHp - dmg);
      monster = monster.copyWith(currentHp: newHp);
      log('${action.name} deals $dmg damage!');

      if (newHp <= 0) {
        log('The ${monster.name} fades. You stood your ground.');
        return state.copyWith(
          phase: BattlePhase.victory,
          monster: monster,
          focus: focus,
          shieldActive: shieldActive,
          resolve: resolve,
          claritySurge: claritySurge,
          monsterScanned: monsterScanned,
          battleLog: newLog,
          lastOutcomeMessage: 'Stood your ground and cleared the hurdle.',
        );
      }
    }

    // 5. Enemy Turn (Deterministic via injected RNG + Scan Mitigation + Clarity Surge)
    if (monster.heals && rng.nextBool()) {
      final heal = 5 + rng.nextInt(4);
      final newHp = math.min(monster.maxHp, monster.currentHp + heal);
      monster = monster.copyWith(currentHp: newHp);
      log('${monster.name} absorbs $heal HP.');
    } else {
      final spread = monster.maxDamage - monster.minDamage;
      var dmg = spread > 0
          ? monster.minDamage + rng.nextInt(spread + 1)
          : monster.minDamage;

      if (monsterScanned) {
        dmg = (dmg * 0.85).round().clamp(1, 999);
      }

      if (shieldActive) {
        dmg = (dmg * 0.3).round();
        shieldActive = false;
        claritySurge = math.min(100, claritySurge + 10);
        log('Grounding Shield absorbed most of the hit! ($dmg taken)');
      } else {
        final gain = (dmg * 4).clamp(12, 45);
        claritySurge = math.min(100, claritySurge + gain);
        log('${monster.name} deals $dmg damage.');
      }
      resolve = math.max(0, resolve - dmg);
    }

    if (resolve <= 0) {
      log('The ${monster.name} retreats. Your companion learned something.');
      return state.copyWith(
        phase: BattlePhase.learnedDefeat,
        resolve: 0,
        monster: monster,
        focus: focus,
        shieldActive: shieldActive,
        claritySurge: claritySurge,
        monsterScanned: monsterScanned,
        battleLog: newLog,
        lastOutcomeMessage: 'Your companion learned something valuable.',
      );
    }

    focus = math.min(state.maxFocus, focus + 1);

    return state.copyWith(
      turnNumber: state.turnNumber + 1,
      phase: BattlePhase.playerTurn,
      resolve: resolve,
      focus: focus,
      shieldActive: shieldActive,
      claritySurge: claritySurge,
      monsterScanned: monsterScanned,
      monster: monster,
      battleLog: newLog,
    );
  }
}
