// lib/features/quests/domain/habit_strength.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

/// Habit-strength score per Loop Habit Tracker's strength model (GPL,
/// ideas-only, clean-room reimplementation — no Loop code).
///
/// Behaviour source is the clean-room spec
/// (`specs/loop-score-spec.md`): the score is a number in [0, 1]
/// representing habit strength, updated on each new observation by
/// `score = previousScore * multiplier + checkmarkValue * (1 - multiplier)`
/// where `multiplier = 0.5 ^ (sqrt(frequency) / 13)` and `frequency` is
/// repetitions / interval length (a daily habit has frequency 1 per day).
/// The constant 13 is the half-life in days at frequency 1: a habit left
/// unchecked decays toward 0 with a 13-day half-life.
///
/// Pure functions: no UI, no storage, no clock. `checkmarkValue` is 1 for
/// a completed check-in, 0 for a missed day, or a partial value in (0, 1)
/// for a partial completion.
const double habitStrengthHalfLifeDays = 13.0;

/// The per-observation multiplier for a habit with the given [frequency]
/// (repetitions / interval length; 1.0 for a daily habit).
///
/// A frequency of 0 (or a non-finite / negative one) means the habit never
/// repeats, so the multiplier is 1 and the score never moves.
double habitStrengthMultiplier(double frequency) {
  if (!frequency.isFinite || frequency <= 0.0) return 1.0;
  return math.pow(0.5, math.sqrt(frequency) / habitStrengthHalfLifeDays)
      .toDouble();
}

/// Applies one observation to [previousScore] and returns the new score,
/// always in [0, 1].
///
/// Out-of-range inputs are clamped into [0, 1] before the update, so a
/// corrupt stored score or checkmark value cannot push the result out of
/// range; the recurrence itself preserves [0, 1] for inputs in [0, 1].
double updateHabitStrength({
  required double previousScore,
  required double checkmarkValue,
  double frequency = 1.0,
}) {
  final previous = previousScore.clamp(0.0, 1.0).toDouble();
  final value = checkmarkValue.clamp(0.0, 1.0).toDouble();
  final multiplier = habitStrengthMultiplier(frequency);
  final next = previous * multiplier + value * (1.0 - multiplier);
  return next.clamp(0.0, 1.0).toDouble();
}
