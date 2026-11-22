// test/progression_and_clinical_features_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/game/application/battle_session_service.dart';
import 'package:recovery_for_all/features/game/data/battle_catalog.dart';
import 'package:recovery_for_all/features/game/domain/battle_action.dart';
import 'package:recovery_for_all/features/game/domain/battle_rules.dart';
import 'package:recovery_for_all/features/game/domain/battle_state.dart';
import 'package:recovery_for_all/features/progression/application/metaprogression_service.dart';
import 'package:recovery_for_all/features/progression/application/recovery_action_coordinator.dart';
import 'package:recovery_for_all/features/progression/domain/recovery_action.dart';
import 'package:recovery_for_all/features/progression/domain/reward_policy.dart';
import 'package:recovery_for_all/services/encrypted_worksheet_service.dart';
import 'package:recovery_for_all/services/recovery_coach_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/services/safety_guardrail_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Unified progression, soft Spark cap & Metaprogression', () {
    test('updates lastFedAt, energy, bond, weekly arc, and relics on commit',
        () async {
      final beforeMs = DateTime.now().millisecondsSinceEpoch - 60000;
      await db.upsertPet(RecoveryPetService.rowFromPet(RecoveryPet(
        id: RecoveryPetService.defaultPetId,
        name: 'Kin',
        energy: 40,
        bond: 10,
        mood: PetMoodX.neutral,
        sparks: 0,
        unlockedItems: const ['starter_glow'],
        equippedOutfit: 'default',
        equippedSlots: const {},
        lastFedAt: beforeMs,
        createdAt: beforeMs,
      )));

      final coordinator = RecoveryActionCoordinator(database: db);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final res = await coordinator.processAction(RecoveryAction(
        eventId: 'check_in_test_1',
        actionType: RecoveryActionType.checkIn,
        createdAtUtcMs: nowMs,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.selfReported,
        redactedMeta: const RedactedActionMeta(intentId: 'daily_pledge'),
      ));

      expect(res.isSuccess, isTrue);
      expect(res.xpAwarded, 15);
      expect(res.sparksAwarded, 5);

      final updatedRow = await db.getPet(RecoveryPetService.defaultPetId);
      expect(updatedRow, isNotNull);
      final updated = RecoveryPetService.petFromRow(updatedRow!);
      expect(updated.lastFedAt, nowMs);
      expect(updated.energy, greaterThan(40));
      expect(updated.bond, greaterThan(10));

      final meta = await MetaprogressionService.loadSnapshot(db);
      expect(meta.weeklyArc.actionCount, 1);
      expect(meta.unlockedRelicIds, contains('relic_first_anchor'));
    });

    test('soft-caps farmable daily Sparks at 60 while keeping XP & Relics flowing',
        () async {
      final coordinator = RecoveryActionCoordinator(database: db);
      final baseMs = DateTime.now().millisecondsSinceEpoch;

      var totalSparks = 0;
      var totalXp = 0;
      for (var i = 0; i < 8; i++) {
        final r = await coordinator.processAction(RecoveryAction(
          eventId: 'journal_cap_$i',
          actionType: RecoveryActionType.journal,
          createdAtUtcMs: baseMs + i,
          origin: ActionOrigin.localUi,
        ));
        totalSparks += r.sparksAwarded;
        totalXp += r.xpAwarded;
      }

      expect(totalSparks, RewardPolicy.dailySparkCap);
      expect(totalXp, 200); // 8 * 25 full XP regardless of Spark cap

      final meta = await MetaprogressionService.loadSnapshot(db);
      expect(meta.unlockedRelicIds, contains('relic_honest_mirror'));
    });

    test('renamePet persists in Drift', () async {
      await RecoveryPetService.ensureHatched(name: 'Kin');
      final renamed = await RecoveryPetService.renamePet('Solstice');
      expect(renamed?.name, 'Solstice');
      final row = await db.getPet(RecoveryPetService.defaultPetId);
      expect(row?.name, 'Solstice');
    });
  });

  group('Trials combat hardening & ability loadout', () {
    test('peaceful retreat grants no completion reward', () async {
      final state = BattleState(
        sessionId: 'escape_session_1',
        seed: 42,
        turnNumber: 1,
        phase: BattlePhase.playerTurn,
        difficulty: BattleDifficulty.standard,
        isQuietMode: false,
        resolve: 50,
        maxResolve: 50,
        focus: 3,
        maxFocus: 5,
        shieldActive: false,
        monster: BattleCatalog.configureMonster(
          BattleCatalog.cravingWraith,
          BattleDifficulty.standard,
        ),
        battleLog: const ['Started'],
      );
      final escaped = BattleRules.reduce(
        state,
        BattleAction.peacefulRetreat,
        math.Random(1),
      );
      expect(escaped.phase, BattlePhase.escaped);

      final reward = await BattleSessionService.completeSession(db, escaped);
      expect(reward?.outcome, RewardOutcome.notEligible);
      expect(reward?.sparksAwarded ?? 0, 0);
    });

    test('build modifiers boost heal and attack damage cleanly', () {
      final baseState = BattleState(
        sessionId: 'mod_session_1',
        seed: 7,
        turnNumber: 1,
        phase: BattlePhase.playerTurn,
        difficulty: BattleDifficulty.standard,
        isQuietMode: false,
        resolve: 30,
        maxResolve: 60,
        bonusAttackDamage: 5,
        bonusHealAmount: 4,
        focus: 5,
        maxFocus: 5,
        shieldActive: true,
        monster: BattleCatalog.configureMonster(
          BattleCatalog.cravingWraith,
          BattleDifficulty.standard,
        ),
        battleLog: const ['Start'],
      );
      final afterHeal = BattleRules.reduce(
        baseState,
        BattleAction.gratitudeHeal,
        math.Random(1),
      );
      expect(afterHeal.battleLog.any((l) => l.contains('19 Resolve')), isTrue);
    });
  });

  group('Encrypted Worksheets migration & SUD safety guardrails', () {
    test('migrates plaintext tool & step prefs to SQLCipher EncryptedWorksheets',
        () async {
      SharedPreferences.setMockInitialValues({
        'tool_worksheets_v1': jsonEncode({
          'cba': {'0': 'Short-term calm', '1': 'Long-term clarity'},
        }),
        'steps_completed_v1': jsonEncode([1, 2]),
      });

      final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
      final tools = await EncryptedWorksheetService.loadToolWorksheets(
        db,
        overrideKey: key,
      );
      expect(tools['cba']?['0'], 'Short-term calm');

      final steps = await EncryptedWorksheetService.loadStepsData(
        db,
        overrideKey: key,
      );
      expect(steps.completedSteps, containsAll([1, 2]));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('tool_worksheets_v1'), isNull);
      expect(prefs.getString('steps_completed_v1'), isNull);

      final dbRow = await db.getEncryptedWorksheet(
        EncryptedWorksheetService.toolsRecordId,
      );
      expect(dbRow, isNotNull);
      expect(dbRow!.payloadEncrypted.startsWith('ENC2_'), isTrue);
    });

    test('safety guardrail & coach recognize overdose and acute withdrawal risks',
        () async {
      final od = SafetyGuardrailService.assessInput(
        'My friend is unresponsive and not breathing need narcan',
      );
      expect(od.isCrisisTriggered, isTrue);
      expect(od.isMedicalEmergency, isTrue);

      final wd = SafetyGuardrailService.assessInput(
        'having alcohol withdrawal hallucinations and shaking uncontrollably',
      );
      expect(wd.isCrisisTriggered, isTrue);
      expect(wd.isMedicalEmergency, isTrue);

      final pawsReply = await RecoveryCoachService.reply(
        'I have PAWS brain fog after 30 days',
      );
      expect(pawsReply.action, CoachActionType.openHarmReduction);
    });
  });
}
