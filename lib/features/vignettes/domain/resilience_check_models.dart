// lib/features/vignettes/domain/resilience_check_models.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

@immutable
class ResilienceModifierItem {
  final String label;
  final int bonus;

  const ResilienceModifierItem({
    required this.label,
    required this.bonus,
  });
}

@immutable
class ResilienceCheckResult {
  final int diePrimary;
  final int? dieAdvantage;
  final int chosenDie;
  final int modifierTotal;
  final int total;
  final int targetDc;
  final bool succeeded;

  const ResilienceCheckResult({
    required this.diePrimary,
    this.dieAdvantage,
    required this.chosenDie,
    required this.modifierTotal,
    required this.total,
    required this.targetDc,
    required this.succeeded,
  });
}

@immutable
class RecoveryVignette {
  final String id;
  final String title;
  final String sceneSetting;
  final String situationText;
  final String actionLabel;
  final int targetDc;
  final String steadyOutcome;
  final String compassionatePivotOutcome;
  final Map<String, String> pathwayOverlays;

  const RecoveryVignette({
    required this.id,
    required this.title,
    required this.sceneSetting,
    required this.situationText,
    required this.actionLabel,
    required this.targetDc,
    required this.steadyOutcome,
    required this.compassionatePivotOutcome,
    this.pathwayOverlays = const {},
  });

  String overlayForPathway(String pathwayKey) {
    return pathwayOverlays[pathwayKey] ??
        pathwayOverlays['general'] ??
        '';
  }
}

/// Pure deterministic skill-check evaluator inspired by Everweave's modifier
/// breakdown and Advantage flow. Uses an explicit seed so rolls are reproducible
/// in tests and contain zero gambling mechanics.
ResilienceCheckResult evaluateResilienceCheck({
  required int seed,
  required int targetDc,
  required List<ResilienceModifierItem> modifiers,
  required bool hasAdvantage,
}) {
  final rng = math.Random(seed);
  final primary = rng.nextInt(20) + 1;
  final secondary = hasAdvantage ? rng.nextInt(20) + 1 : null;
  final chosen = secondary != null ? math.max(primary, secondary) : primary;

  var modTotal = 0;
  for (final m in modifiers) {
    modTotal += m.bonus;
  }
  final total = chosen + modTotal;
  return ResilienceCheckResult(
    diePrimary: primary,
    dieAdvantage: secondary,
    chosenDie: chosen,
    modifierTotal: modTotal,
    total: total,
    targetDc: targetDc,
    succeeded: total >= targetDc,
  );
}
