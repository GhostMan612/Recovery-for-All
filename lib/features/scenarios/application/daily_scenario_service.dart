// lib/features/scenarios/application/daily_scenario_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../database/recovery_database.dart';
import '../../game/domain/daily_seed.dart';
import '../../progression/application/recovery_action_coordinator.dart';
import '../../progression/domain/recovery_action.dart';
import '../../progression/domain/reward_policy.dart';
import '../domain/recovery_scenario_models.dart';

class DailyBriefingSelection {
  final DailyRecoveryModifier modifier;
  final RecoveryDilemma dilemma;
  final List<CognitiveTrapCard> trapRound;

  const DailyBriefingSelection({
    required this.modifier,
    required this.dilemma,
    required this.trapRound,
  });
}

class DailyScenarioService {
  DailyScenarioService._();

  static const String assetPath = 'assets/game/recovery_scenarios.json';
  static const String _historyKey = 'scenario_history_v1';

  static RecoveryScenarioBundle? _cachedBundle;

  static Future<RecoveryScenarioBundle> loadBundle({
    Future<String> Function(String path)? loader,
  }) async {
    if (loader == null && _cachedBundle != null) {
      return _cachedBundle!;
    }
    final raw = loader != null
        ? await loader(assetPath)
        : await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final bundle = RecoveryScenarioBundle.fromJson(decoded);
    if (loader == null) {
      _cachedBundle = bundle;
    }
    return bundle;
  }

  static Future<DailyBriefingSelection> pickDailyBriefing({
    required RecoveryScenarioBundle bundle,
    required int seed,
    int? trapCardOverrideCount,
  }) async {
    final rng = math.Random(seed);
    final modifier =
        bundle.dailyModifiers[rng.nextInt(bundle.dailyModifiers.length)];

    final prefs = await SharedPreferences.getInstance();
    final historyRaw = prefs.getString(_historyKey);
    var seenCounts = <String, int>{};
    String? lastDilemmaId;
    if (historyRaw != null) {
      try {
        final decoded = jsonDecode(historyRaw) as Map<String, dynamic>;
        lastDilemmaId = decoded['lastDilemmaId'] as String?;
        final rawCounts =
            decoded['seenCounts'] as Map<String, dynamic>? ?? const {};
        seenCounts = rawCounts.map(
          (k, v) => MapEntry(k, (v as num).toInt()),
        );
      } catch (_) {}
    }

    final dilemmaIds = bundle.dilemmas.map((d) => d.id).toList();
    final selectedDilemmaId = selectAntiRepeatId(
      candidateIds: dilemmaIds,
      seenCounts: seenCounts,
      lastShownId: lastDilemmaId,
      config: bundle.balance,
      rng: rng,
    );
    final dilemma =
        bundle.dilemmas.firstWhere((d) => d.id == selectedDilemmaId);

    // Deterministic balanced deck ordering for Trap Reframe mini-game.
    final trapPool = List<CognitiveTrapCard>.from(bundle.trapCards)
      ..shuffle(rng);
    final roundSize =
        (trapCardOverrideCount ?? bundle.balance.cardsPerRound)
            .clamp(1, trapPool.length);

    return DailyBriefingSelection(
      modifier: modifier,
      dilemma: dilemma,
      trapRound: trapPool.take(roundSize).toList(),
    );
  }

  static Future<void> recordDilemmaSeen(String dilemmaId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyRaw = prefs.getString(_historyKey);
      var seenCounts = <String, int>{};
      if (historyRaw != null) {
        try {
          final decoded = jsonDecode(historyRaw) as Map<String, dynamic>;
          final rawCounts =
              decoded['seenCounts'] as Map<String, dynamic>? ?? const {};
          seenCounts = rawCounts.map(
            (k, v) => MapEntry(k, (v as num).toInt()),
          );
        } catch (_) {}
      }
      seenCounts[dilemmaId] = (seenCounts[dilemmaId] ?? 0) + 1;
      await prefs.setString(
        _historyKey,
        jsonEncode({
          'lastDilemmaId': dilemmaId,
          'seenCounts': seenCounts,
        }),
      );
    } catch (_) {}
  }

  static Future<RewardResult> completeDailyPractice({
    required RecoveryDatabase db,
    required DateTime localDate,
    String? dilemmaId,
  }) async {
    if (dilemmaId != null) {
      await recordDilemmaSeen(dilemmaId);
    }
    final dateKey = '${localDate.year.toString().padLeft(4, '0')}-'
        '${localDate.month.toString().padLeft(2, '0')}-'
        '${localDate.day.toString().padLeft(2, '0')}';
    return RecoveryActionCoordinator(
      database: db,
      enableQuests: true,
    ).processAction(
      RecoveryAction(
        eventId: 'daily_scenario_$dateKey',
        actionType: RecoveryActionType.grounding,
        createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.selfReported,
        redactedMeta: const RedactedActionMeta(intentId: 'reframe_minigame'),
      ),
    );
  }

  /// Resolves today's daily seed via RP-02 secure keystore salt.
  static Future<int> resolveTodaySeed() async {
    final salt = await loadOrCreateDailyTrialSalt();
    return dailyTrialSeed(date: DateTime.now(), installSalt: salt);
  }
}
