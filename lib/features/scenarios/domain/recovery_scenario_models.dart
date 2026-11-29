// lib/features/scenarios/domain/recovery_scenario_models.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

@immutable
class ScenarioBalanceConfig {
  final double repeatWeight;
  final double lastShownWeight;
  final int cardsPerRound;
  final double threeStarThreshold;
  final double twoStarThreshold;

  const ScenarioBalanceConfig({
    this.repeatWeight = 0.35,
    this.lastShownWeight = 0.30,
    this.cardsPerRound = 6,
    this.threeStarThreshold = 0.85,
    this.twoStarThreshold = 0.65,
  });

  factory ScenarioBalanceConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ScenarioBalanceConfig();
    return ScenarioBalanceConfig(
      repeatWeight: (json['repeatWeight'] as num?)?.toDouble() ?? 0.35,
      lastShownWeight: (json['lastShownWeight'] as num?)?.toDouble() ?? 0.30,
      cardsPerRound: (json['cardsPerRound'] as num?)?.toInt() ?? 6,
      threeStarThreshold:
          (json['threeStarThreshold'] as num?)?.toDouble() ?? 0.85,
      twoStarThreshold:
          (json['twoStarThreshold'] as num?)?.toDouble() ?? 0.65,
    );
  }

  int starsForRatio(double ratio) {
    if (ratio >= threeStarThreshold) return 3;
    if (ratio >= twoStarThreshold) return 2;
    return 1;
  }
}

@immutable
class DailyRecoveryModifier {
  final String id;
  final String name;
  final String headline;
  final String focusTip;

  const DailyRecoveryModifier({
    required this.id,
    required this.name,
    required this.headline,
    required this.focusTip,
  });

  factory DailyRecoveryModifier.fromJson(Map<String, dynamic> json) {
    return DailyRecoveryModifier(
      id: json['id'] as String,
      name: json['name'] as String,
      headline: json['headline'] as String,
      focusTip: json['focusTip'] as String,
    );
  }
}

@immutable
class DilemmaChoice {
  final String label;
  final String outcome;
  final String followUp;

  const DilemmaChoice({
    required this.label,
    required this.outcome,
    required this.followUp,
  });

  factory DilemmaChoice.fromJson(Map<String, dynamic> json) {
    return DilemmaChoice(
      label: json['label'] as String,
      outcome: json['outcome'] as String,
      followUp: json['followUp'] as String,
    );
  }
}

@immutable
class RecoveryDilemma {
  final String id;
  final String format;
  final String title;
  final String prompt;
  final DilemmaChoice choiceA;
  final DilemmaChoice choiceB;

  const RecoveryDilemma({
    required this.id,
    required this.format,
    required this.title,
    required this.prompt,
    required this.choiceA,
    required this.choiceB,
  });

  factory RecoveryDilemma.fromJson(Map<String, dynamic> json) {
    return RecoveryDilemma(
      id: json['id'] as String,
      format: json['format'] as String,
      title: json['title'] as String,
      prompt: json['prompt'] as String,
      choiceA: DilemmaChoice.fromJson(json['choiceA'] as Map<String, dynamic>),
      choiceB: DilemmaChoice.fromJson(json['choiceB'] as Map<String, dynamic>),
    );
  }
}

@immutable
class CognitiveTrapCard {
  final String id;
  final String statement;
  final bool isTrap;
  final String category;
  final String reframe;

  const CognitiveTrapCard({
    required this.id,
    required this.statement,
    required this.isTrap,
    required this.category,
    required this.reframe,
  });

  factory CognitiveTrapCard.fromJson(Map<String, dynamic> json) {
    return CognitiveTrapCard(
      id: json['id'] as String,
      statement: json['statement'] as String,
      isTrap: json['isTrap'] as bool,
      category: json['category'] as String,
      reframe: json['reframe'] as String,
    );
  }
}

@immutable
class RecoveryScenarioBundle {
  final ScenarioBalanceConfig balance;
  final List<DailyRecoveryModifier> dailyModifiers;
  final List<RecoveryDilemma> dilemmas;
  final List<CognitiveTrapCard> trapCards;

  const RecoveryScenarioBundle({
    required this.balance,
    required this.dailyModifiers,
    required this.dilemmas,
    required this.trapCards,
  });

  factory RecoveryScenarioBundle.fromJson(Map<String, dynamic> json) {
    return RecoveryScenarioBundle(
      balance: ScenarioBalanceConfig.fromJson(
        json['balance'] as Map<String, dynamic>?,
      ),
      dailyModifiers: (json['dailyModifiers'] as List<dynamic>)
          .map((e) => DailyRecoveryModifier.fromJson(e as Map<String, dynamic>))
          .toList(),
      dilemmas: (json['dilemmas'] as List<dynamic>)
          .map((e) => RecoveryDilemma.fromJson(e as Map<String, dynamic>))
          .toList(),
      trapCards: (json['trapCards'] as List<dynamic>)
          .map((e) => CognitiveTrapCard.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Pure anti-repeat selector adapted cleanly from AI Race `balance.json`.
///
/// Each item starts at weight 1.0, decays by `pow(repeatWeight, seenCount)`,
/// and if shown most recently receives an additional `lastShownWeight` factor.
String selectAntiRepeatId({
  required List<String> candidateIds,
  required Map<String, int> seenCounts,
  required String? lastShownId,
  required ScenarioBalanceConfig config,
  required math.Random rng,
}) {
  if (candidateIds.isEmpty) {
    throw ArgumentError('candidateIds must not be empty');
  }
  final weights = <double>[];
  var total = 0.0;
  for (final id in candidateIds) {
    final count = seenCounts[id] ?? 0;
    var w = math.pow(config.repeatWeight, count).toDouble();
    if (lastShownId != null && id == lastShownId) {
      w *= config.lastShownWeight;
    }
    w = math.max(0.0001, w);
    weights.add(w);
    total += w;
  }

  var pick = rng.nextDouble() * total;
  for (var i = 0; i < candidateIds.length; i++) {
    pick -= weights[i];
    if (pick <= 0) {
      return candidateIds[i];
    }
  }
  return candidateIds.last;
}
