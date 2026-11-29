// lib/features/vignettes/application/resilience_modifier_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:shared_preferences/shared_preferences.dart';

import '../../../database/recovery_database.dart';
import '../../../services/encrypted_worksheet_service.dart';
import '../../../services/recovery_pet_service.dart';
import '../../progression/application/metaprogression_service.dart';
import '../../progression/application/recovery_action_coordinator.dart';
import '../../progression/domain/recovery_action.dart';
import '../../progression/domain/reward_policy.dart';
import '../data/vignette_catalog.dart';
import '../domain/resilience_check_models.dart';

class ResilienceContextSnapshot {
  final List<ResilienceModifierItem> modifiers;
  final String pathwayKey;
  final int runesRemaining;

  const ResilienceContextSnapshot({
    required this.modifiers,
    required this.pathwayKey,
    required this.runesRemaining,
  });
}

class ResilienceModifierService {
  ResilienceModifierService._();

  static const String _runesKey = 'resilience_runes_v1';
  static const int maxRunes = 2;

  static Future<int> loadRunes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getInt(_runesKey);
      if (val == null) return maxRunes;
      return val.clamp(0, maxRunes);
    } catch (_) {
      return maxRunes;
    }
  }

  static Future<int> consumeRune() async {
    final current = await loadRunes();
    final next = (current - 1).clamp(0, maxRunes);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_runesKey, next);
    } catch (_) {}
    return next;
  }

  static Future<int> restoreRunesViaSanctuaryRest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_runesKey, maxRunes);
    } catch (_) {}
    return maxRunes;
  }

  static Future<ResilienceContextSnapshot> buildContext(
    RecoveryDatabase db, {
    RecoveryPet? pet,
  }) async {
    final modifiers = <ResilienceModifierItem>[];
    final level = pet?.pathLevelComputed ?? 1;
    final levelBonus = (level ~/ 3).clamp(1, 4);
    modifiers.add(
      ResilienceModifierItem(
        label: 'Path Steadiness (Lv $level)',
        bonus: levelBonus,
      ),
    );

    try {
      final snap = await MetaprogressionService.loadSnapshot(db);
      final relicBonus = (snap.unlockedRelicIds.length ~/ 2).clamp(0, 3);
      if (relicBonus > 0) {
        modifiers.add(
          ResilienceModifierItem(
            label: 'Earned Relics (${snap.unlockedRelicIds.length})',
            bonus: relicBonus,
          ),
        );
      }
      if (snap.weeklyArc.actionCount > 0) {
        modifiers.add(
          const ResilienceModifierItem(
            label: 'Active Weekly Arc',
            bonus: 2,
          ),
        );
      }
    } catch (_) {}

    try {
      final plan = await EncryptedWorksheetService.loadRelapsePlan(db);
      if (plan.hasAnyContent) {
        modifiers.add(
          const ResilienceModifierItem(
            label: 'Safety Plan Saved',
            bonus: 2,
          ),
        );
      }
    } catch (_) {}

    var pathwayKey = 'general';
    try {
      final profile = await db.getProfile('active_user_profile');
      pathwayKey = VignetteCatalog.resolvePathwayKey(profile?.activePaths);
    } catch (_) {}

    final runes = await loadRunes();
    return ResilienceContextSnapshot(
      modifiers: modifiers,
      pathwayKey: pathwayKey,
      runesRemaining: runes,
    );
  }

  static Future<RewardResult> recordVignetteCompletion(
    RecoveryDatabase db, {
    required String vignetteId,
    required DateTime localDate,
  }) async {
    final dayKey = '${localDate.year.toString().padLeft(4, '0')}-'
        '${localDate.month.toString().padLeft(2, '0')}-'
        '${localDate.day.toString().padLeft(2, '0')}';
    return RecoveryActionCoordinator(
      database: db,
      enableQuests: true,
    ).processAction(
      RecoveryAction(
        eventId: 'vignette_${vignetteId}_$dayKey',
        actionType: RecoveryActionType.grounding,
        createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.selfReported,
        redactedMeta: const RedactedActionMeta(intentId: 'resilience_vignette'),
      ),
    );
  }
}
