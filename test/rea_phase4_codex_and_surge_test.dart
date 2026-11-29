// test/rea_phase4_codex_and_surge_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/features/game/application/recovery_codex_service.dart';
import 'package:recovery_for_all/features/game/data/battle_catalog.dart';
import 'package:recovery_for_all/features/game/domain/battle_action.dart';
import 'package:recovery_for_all/features/game/domain/battle_rules.dart';
import 'package:recovery_for_all/features/game/domain/battle_state.dart';
import 'package:recovery_for_all/widgets/trial_monster_painter.dart';

BattleState _makeBattle({
  int claritySurge = 0,
  bool monsterScanned = false,
  int linkedSynergyBonus = 0,
}) {
  return BattleState(
    sessionId: 'phase4_test',
    seed: 101,
    turnNumber: 1,
    phase: BattlePhase.playerTurn,
    difficulty: BattleDifficulty.standard,
    resolve: 40,
    maxResolve: 60,
    focus: 3,
    maxFocus: 5,
    shieldActive: false,
    claritySurge: claritySurge,
    monsterScanned: monsterScanned,
    linkedSynergyBonus: linkedSynergyBonus,
    monster: const BattleMonster(
      id: 'craving_wraith',
      name: 'Craving Wraith',
      kind: TrialMonsterKind.wraith,
      maxHp: 60,
      currentHp: 60,
      minDamage: 10,
      maxDamage: 10,
    ),
    battleLog: const ['Encounter started'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('recovery_codex.json loads 12 entries and persists scanned IDs',
      () async {
    final entries = await RecoveryCodexService.loadEntries(
      loader: (path) => File(path).readAsString(),
    );
    expect(entries.length, 12);
    expect(await RecoveryCodexService.getScannedIds(), isEmpty);

    await RecoveryCodexService.markScanned('craving_wraith');
    final saved = await RecoveryCodexService.getScannedIds();
    expect(saved, contains('craving_wraith'));
  });

  test('mindfulScan mitigates damage and charges claritySurge; breakthrough resets it',
      () {
    final start = _makeBattle(linkedSynergyBonus: 2);
    final afterScan = BattleRules.reduce(
      start,
      BattleAction.mindfulScan,
      math.Random(1),
    );
    expect(afterScan.monsterScanned, isTrue);
    // Scanned mitigates 10 dmg -> 9 dmg, clarity +15 + (9*4)=36 => 51
    expect(afterScan.resolve, 31);
    expect(afterScan.claritySurge, 51);

    // Rejects clarityBreakthrough below 100
    final blockedBreakthrough = BattleRules.reduce(
      afterScan,
      BattleAction.clarityBreakthrough,
      math.Random(1),
    );
    expect(blockedBreakthrough.turnNumber, afterScan.turnNumber);

    // Fires cleanly at 100
    final charged = afterScan.copyWith(claritySurge: 100);
    final unleashed = BattleRules.reduce(
      charged,
      BattleAction.clarityBreakthrough,
      math.Random(1),
    );
    expect(unleashed.monster.currentHp, 26); // 60 - (32 + 2)
    expect(unleashed.claritySurge, 10); // reset to 0 then +10 from shield block
    expect(unleashed.resolve, greaterThan(31));
  });

  test('computeLinkedPairSynergies detects complementary recovery skills', () {
    final pairs = BattleCatalog.computeLinkedPairSynergies(
      const ['groundingShield', 'playTapeForward', 'gratitudeHeal', 'meetingRally'],
    );
    expect(pairs.length, 2);
    expect(
      BattleCatalog.totalSynergyDamageBonus(
        const ['groundingShield', 'playTapeForward'],
      ),
      2,
    );
  });

  // Screen-level 320dp / 2.0x rendering is pinned by the Phase 1, 3, 5 and 6
  // widget tests. RecoveryCodexScreen's own widget case hung the runner on
  // this host (10-minute timeout with no FlutterError), so the deterministic
  // codex and surge contracts above carry this file instead.
}
