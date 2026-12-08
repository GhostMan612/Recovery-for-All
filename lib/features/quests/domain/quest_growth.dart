// lib/features/quests/domain/quest_growth.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'quest_streak.dart';

// Growth stages + deterministic tree per Grove's growth design (GPL,
// ideas-only, clean-room reimplementation — no Grove code). Behaviour
// source is the clean-room spec (specs/grove-growth-spec.md): five stages
// by streak length in days, in-stage progress 0..1, and one integer seed
// per user that deterministically derives the tree's visual parameters.
// All copy below is fresh Recovery-voiced, 12-step-neutral wording; no
// Grove tagline was translated or reused.
//
// Pure Dart: no UI in this file. The widget in
// `lib/features/quests/ui/quest_tree.dart` consumes it.

/// The five growth stages, by streak length in days.
enum QuestGrowthStage {
  /// 0–1 days.
  seed,

  /// 2–7 days.
  sprout,

  /// 8–30 days.
  sapling,

  /// 31–90 days.
  youngTree,

  /// More than 90 days.
  groveTree,
}

/// Display copy for a [QuestGrowthStage]. Taglines are fresh copy written
/// for Recovery-for-All; they are not translations of any other app's text.
extension QuestGrowthStageCopy on QuestGrowthStage {
  String get label {
    switch (this) {
      case QuestGrowthStage.seed:
        return 'Seed';
      case QuestGrowthStage.sprout:
        return 'Sprout';
      case QuestGrowthStage.sapling:
        return 'Sapling';
      case QuestGrowthStage.youngTree:
        return 'Young Tree';
      case QuestGrowthStage.groveTree:
        return 'Grove Tree';
    }
  }

  String get tagline {
    switch (this) {
      case QuestGrowthStage.seed:
        return 'Planted today. One day is enough to begin.';
      case QuestGrowthStage.sprout:
        return 'First green shoots. Keep showing up.';
      case QuestGrowthStage.sapling:
        return 'Roots are holding. Water it one day at a time.';
      case QuestGrowthStage.youngTree:
        return 'Standing taller every day you return.';
      case QuestGrowthStage.groveTree:
        return 'One day became many. This grove is yours.';
    }
  }

  /// First streak day of this stage's band (inclusive).
  int get bandStart {
    switch (this) {
      case QuestGrowthStage.seed:
        return 0;
      case QuestGrowthStage.sprout:
        return 2;
      case QuestGrowthStage.sapling:
        return 8;
      case QuestGrowthStage.youngTree:
        return 31;
      case QuestGrowthStage.groveTree:
        return 91;
    }
  }

  /// Last streak day of this stage's band (inclusive). The grove band is
  /// open-ended, so it carries a soft cap: progress reaches 1.0 at one
  /// year and stays there.
  int get bandEnd {
    switch (this) {
      case QuestGrowthStage.seed:
        return 1;
      case QuestGrowthStage.sprout:
        return 7;
      case QuestGrowthStage.sapling:
        return 30;
      case QuestGrowthStage.youngTree:
        return 90;
      case QuestGrowthStage.groveTree:
        return 365;
    }
  }
}

/// A streak's growth state: which stage it is in, how far through that
/// stage's band it is (0..1), and the stage's display copy.
class QuestGrowth {
  /// The stage for this streak length.
  final QuestGrowthStage stage;

  /// Streak length in days (clamped to >= 0).
  final int days;

  /// Progress within the current stage's band, 0..1. Day 15 of the
  /// sapling band 8–30 is (15 - 8) / (30 - 8).
  final double progress;

  const QuestGrowth({
    required this.stage,
    required this.days,
    required this.progress,
  });

  String get stageLabel => stage.label;

  String get tagline => stage.tagline;

  /// Growth state for a streak length in days. Negative lengths are
  /// treated as 0 (a fresh seed).
  factory QuestGrowth.forStreakDays(int days) {
    final d = days < 0 ? 0 : days;
    final QuestGrowthStage stage;
    if (d <= 1) {
      stage = QuestGrowthStage.seed;
    } else if (d <= 7) {
      stage = QuestGrowthStage.sprout;
    } else if (d <= 30) {
      stage = QuestGrowthStage.sapling;
    } else if (d <= 90) {
      stage = QuestGrowthStage.youngTree;
    } else {
      stage = QuestGrowthStage.groveTree;
    }
    final span = stage.bandEnd - stage.bandStart;
    final raw = span <= 0 ? 1.0 : (d - stage.bandStart) / span;
    return QuestGrowth(
      stage: stage,
      days: d,
      progress: raw.clamp(0.0, 1.0),
    );
  }

  /// Growth state for a [QuestStreak]'s current run.
  factory QuestGrowth.forStreak(QuestStreak streak, {DateTime? asOf}) {
    return QuestGrowth.forStreakDays(streak.currentStreak(asOf: asOf));
  }

  /// Per-user tree seed, derived from the companion pet's identity: the
  /// pet id plus the pet's hatch timestamp (`createdAt`, milliseconds
  /// since epoch). Both are stable per install and already loaded wherever
  /// the tree renders, so no new storage, preference key, or schema
  /// change is needed to keep the seed. Same pet always yields the same
  /// seed; different installs hatch at different times, so their trees
  /// differ.
  ///
  /// FNV-1a 32-bit hash, folded to a positive 31-bit int.
  static int seedForPet({required String petId, required int createdAtMs}) {
    return seedForIdentity('$petId|$createdAtMs');
  }

  /// Deterministic seed for an arbitrary stable identity string.
  static int seedForIdentity(String identity) {
    var hash = 0x811c9dc5;
    for (var i = 0; i < identity.length; i++) {
      hash ^= identity.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }
}

/// One of four tree archetypes. Each bends the base spread / length
/// biases a different way, so trees from different seeds read as
/// different trees at a glance.
enum QuestTreeArchetype {
  /// Narrow spread, long limbs.
  columnar,

  /// Wide spread, shorter limbs.
  spreading,

  /// Even spread, extra-bushy crown.
  rounded,

  /// Noticeable lean, wide-ish spread.
  windswept,
}

/// Visual parameters of one deterministic tree. Derived purely from a
/// seed by [QuestTreeParams.forSeed]: the same seed always yields the
/// same parameters across sessions and restarts, and no randomness is
/// consulted at paint time.
class QuestTreeParams {
  /// Overall lean of the trunk, in radians. Negative leans left.
  final double lean;

  /// Half-angle between sibling branches, in radians.
  final double spread;

  /// Multiplier on child-branch length (base child factor ~0.72).
  final double lengthBias;

  /// 0..1: higher means a fuller crown (a third branch at deeper forks).
  final double bushiness;

  /// Fraction of trunk height where the first fork happens, 0..1.
  final double forkHeight;

  /// Multiplier on leaf size.
  final double leafScale;

  /// Width / height of a leaf ellipse.
  final double leafAspect;

  /// 0..1: fraction of terminal branch tips that carry a leaf.
  final double leafDensity;

  /// The tree's archetype, which biases spread / length / lean.
  final QuestTreeArchetype archetype;

  const QuestTreeParams({
    required this.lean,
    required this.spread,
    required this.lengthBias,
    required this.bushiness,
    required this.forkHeight,
    required this.leafScale,
    required this.leafAspect,
    required this.leafDensity,
    required this.archetype,
  });

  /// Deterministically derives the parameters from [seed]. Implemented
  /// on a small xorshift32 mixer (shifts/xors only, no randomness, no
  /// platform-dependent `Random`).
  factory QuestTreeParams.forSeed(int seed) {
    final mixer = _SeedMixer(seed);
    final archetype =
        QuestTreeArchetype.values[mixer.nextInt(QuestTreeArchetype.values.length)];
    var lean = mixer.nextRange(-0.35, 0.35);
    var spread = mixer.nextRange(0.35, 0.75);
    var lengthBias = mixer.nextRange(0.85, 1.15);
    var bushiness = mixer.nextDouble();
    final forkHeight = mixer.nextRange(0.35, 0.65);
    final leafScale = mixer.nextRange(0.8, 1.3);
    final leafAspect = mixer.nextRange(1.4, 2.4);
    final leafDensity = mixer.nextRange(0.4, 1.0);

    // Archetype biases: each shape bends spread / length / lean its own way.
    switch (archetype) {
      case QuestTreeArchetype.columnar:
        spread *= 0.7;
        lengthBias *= 1.15;
        bushiness *= 0.85;
      case QuestTreeArchetype.spreading:
        spread *= 1.35;
        lengthBias *= 0.9;
        bushiness *= 1.1;
      case QuestTreeArchetype.rounded:
        bushiness *= 1.25;
      case QuestTreeArchetype.windswept:
        lean = lean.sign * (lean.abs() + 0.2).clamp(0.0, 0.55);
        spread *= 1.1;
        lengthBias *= 0.95;
    }
    return QuestTreeParams(
      lean: lean.clamp(-0.55, 0.55),
      spread: spread.clamp(0.2, 1.05),
      lengthBias: lengthBias.clamp(0.7, 1.35),
      bushiness: bushiness.clamp(0.0, 1.0),
      forkHeight: forkHeight,
      leafScale: leafScale,
      leafAspect: leafAspect,
      leafDensity: leafDensity,
      archetype: archetype,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is QuestTreeParams &&
        other.lean == lean &&
        other.spread == spread &&
        other.lengthBias == lengthBias &&
        other.bushiness == bushiness &&
        other.forkHeight == forkHeight &&
        other.leafScale == leafScale &&
        other.leafAspect == leafAspect &&
        other.leafDensity == leafDensity &&
        other.archetype == archetype;
  }

  @override
  int get hashCode => Object.hash(
        lean,
        spread,
        lengthBias,
        bushiness,
        forkHeight,
        leafScale,
        leafAspect,
        leafDensity,
        archetype,
      );
}

/// Minimal deterministic mixer (xorshift32). Only shifts and xors, so it
/// cannot overflow and behaves identically on every platform. A zero seed
/// is degenerate for xorshift (it would stay zero), so it is replaced
/// with a fixed non-zero fallback.
class _SeedMixer {
  int _state;

  _SeedMixer(int seed)
      : _state = (seed & 0xFFFFFFFF) == 0
            ? 0x9E3779B9
            : seed & 0xFFFFFFFF;

  int nextUint32() {
    var x = _state;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _state = x & 0xFFFFFFFF;
    return _state;
  }

  int nextInt(int bound) => nextUint32() % bound;

  double nextDouble() => nextUint32() / 4294967296.0;

  double nextRange(double min, double max) =>
      min + nextDouble() * (max - min);
}

/// Deterministic 0..1 jitter for one branch tip, from (seed, depth,
/// branch index, salt). Used by the painter so a branch's wobble depends
/// only on where it sits in the tree, never on paint order or time.
double questTreeJitter(int seed, int depth, int index, int salt) {
  var h = (seed & 0xFFFFFFFF) ^
      ((depth * 0x9E3779B9) & 0xFFFFFFFF) ^
      ((index * 0x85EBCA6B) & 0xFFFFFFFF) ^
      ((salt * 0xC2B2AE35) & 0xFFFFFFFF);
  if (h == 0) h = 0x9E3779B9;
  var x = h & 0xFFFFFFFF;
  x ^= (x << 13) & 0xFFFFFFFF;
  x ^= x >> 17;
  x ^= (x << 5) & 0xFFFFFFFF;
  return (x & 0xFFFFFFFF) / 4294967296.0;
}
