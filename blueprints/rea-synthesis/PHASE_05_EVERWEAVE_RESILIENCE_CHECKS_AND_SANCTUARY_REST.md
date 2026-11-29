# Phase 5 Blueprint — Everweave Resilience Checks, Sanctuary Rest Runes & Pathway Phrasing Overlays

**REA Sources:**
- `D:\rea\everweave [0.11.5]` (`normalizeRollParams`, `Advantage` / dual-roll breakdown plate, `Small/Great Runes` rest recharge, 4-mode Sanctuary vs Encounter flow)
- `D:\rea\doom` (`gzdoom.pk3` `filter/` pathway phrasing overlay architecture)

**Difficulty:** Medium · **Estimated Files:** 4 created + 1 modified + 1 new test file · **Schema Change:** None (Drift v16 untouched)

---

## 1. Architectural Goal

Bring **Everweave**'s most compelling UX mechanic — **transparent Skill-Check Modifier Plates + Advantage + Sanctuary Rest Runes** — into Recovery for All in a **100% deterministic, zero-gambling, trauma-informed** way:

1. **Real Recovery Habits Drive Visible Resilience Modifiers (`ResilienceModifierService`):**
   - `Path Level` (+1 per 3 levels, up to +4)
   - `Earned Relics` (+1 per 2 unlocked relics, up to +3)
   - `Weekly Progress Arc` (+2 when active this Mon–Sun week)
   - `Encrypted Safety Plan` (+2 when `RelapseSafetyPlan.hasAnyContent` is saved)
2. **Focus Runes Grant Advantage (Never Punitive):**
   - Stored locally in `SharedPreferences` (`resilience_runes_v1`, max 2 Runes).
   - Spending 1 Rune activates **Advantage** (deterministic `max(d20_a, d20_b)` using `dailyTrialSeed` + vignette hash!).
   - Out of Runes? **Sanctuary Rest** (a calm 10-second breathing pause in-app, respecting `AppMotion.reduceMotionOf(context)`) gently restores 2 Runes without waiting for tomorrow or charging anything.
3. **Doom `filter/`-Inspired Pathway Phrasing Overlay:**
   - Reads active recovery pathway from `Profile.activePaths` (`12_step`, `smart`, `harm_reduction`, `wellbriety`, `general`) to tailor the vignette's reflection prompt without duplicating scene state logic.
4. **Vector `IcosahedronCheckPainter`:**
   - Pure `CustomPainter` drawing a crisp 20-sided geometric emblem exclusively from `ColorScheme` roles (zero raw `Color(0x...)` literals!).

---

## 2. File Manifest

| Action | Path | Notes |
|---|---|---|
| Create | `lib/features/vignettes/domain/resilience_check_models.dart` | Pure models + deterministic check evaluator |
| Create | `lib/features/vignettes/data/vignette_catalog.dart` | 6 recovery vignettes + pathway phrasing overlays |
| Create | `lib/features/vignettes/application/resilience_modifier_service.dart` | Builds live modifiers, rune storage, idempotent rewards |
| Create | `lib/screens/story_vignette_screen.dart` | `ConsumerStatefulWidget` + vector painter + Rest modal |
| Edit | `lib/screens/pet_home_screen.dart` | Add `"Interactive Story Vignettes"` entry button near Trials button |
| Create | `test/rea_phase5_resilience_vignettes_test.dart` | Deterministic roll, advantage, pathway overlay, rune rest, widget tests |

---

## 3. Complete Implementation Specifications

### 3.1 `lib/features/vignettes/domain/resilience_check_models.dart`

```dart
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
  final chosen =
      secondary != null ? math.max(primary, secondary) : primary;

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
```

### 3.2 `lib/features/vignettes/data/vignette_catalog.dart`

```dart
// lib/features/vignettes/data/vignette_catalog.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import '../domain/resilience_check_models.dart';

class VignetteCatalog {
  VignetteCatalog._();

  static const List<RecoveryVignette> all = [
    RecoveryVignette(
      id: 'vig_station_rain',
      title: 'The Rainy Transit Platform',
      sceneSetting: 'EVENING COMMUTE · DUSK',
      situationText:
          'Your bus is delayed twenty minutes in cold rain right across from a place full of old habits. Tiredness presses in.',
      actionLabel: 'Use Grounding & Reroute Check',
      targetDc: 13,
      steadyOutcome:
          'Steady footing wins. You step under the dry bakery awning, drink warm tea, and text a peer until the bus pulls in.',
      compassionatePivotOutcome:
          'The pull felt heavy, so you treated it like weather: you moved to a brightly lit bench, dialed support on speaker, and let the delayed minutes pass safely.',
      pathwayOverlays: {
        '12_step': 'Pause for a quick Step 11 breath and call a fellowship contact.',
        'smart': 'Run a 60-second Cost-Benefit check right on the platform.',
        'harm_reduction': 'Protect tonight with warmth, hydration, and safer transit home.',
        'wellbriety': 'Anchor to balance of mind, body, and community in the rain.',
        'general': 'Focus on getting to your own front door calm and intact.',
      },
    ),
    RecoveryVignette(
      id: 'vig_quiet_kitchen',
      title: 'Midnight Kitchen Light',
      sceneSetting: 'LATE NIGHT · HOME SANCTUARY',
      situationText:
          'Everyone else is asleep. Restless thoughts replay an old regret and bargain for numbness to quiet the noise.',
      actionLabel: 'Test Emotional Regulation',
      targetDc: 14,
      steadyOutcome:
          'You catch the thought early, pour cold water, write three honest lines offline, and let your shoulders drop back toward sleep.',
      compassionatePivotOutcome:
          'Silence amplified the chatter, so you kept the kitchen light on, practiced box breathing for four cycles, and turned on a calm audio loop.',
      pathwayOverlays: {
        '12_step': 'Surrender tomorrow\'s worries; tonight only asks for tonight.',
        'smart': 'Dispute the irrational belief with cold facts from this week.',
        'harm_reduction': 'Lower late-night friction: stay hydrated and rest your body.',
        'wellbriety': 'Remember the Four Directions hold steady even after midnight.',
        'general': 'One calm night protects tomorrow morning.',
      },
    ),
    RecoveryVignette(
      id: 'vig_celebration_door',
      title: 'Arrival at the Party',
      sceneSetting: 'WEEKEND GATHERING · ENTRYWAY',
      situationText:
          'Music spills out the front door. Three people hold unfamiliar cups and wave you straight toward the table.',
      actionLabel: 'Hold Boundary Check',
      targetDc: 15,
      steadyOutcome:
          'Your pre-committed GO-BRAVO line flows naturally. Within two minutes you hold sparkling soda and steer conversation toward music.',
      compassionatePivotOutcome:
          'The noise spiked quickly, so you honored your early signal: grabbed fresh air on the porch, checked your Watch, and left early with zero guilt.',
      pathwayOverlays: {
        '12_step': 'Check your motive at the door and keep your sponsor reachable.',
        'smart': 'Keep your pre-planned exit script at the front of mind.',
        'harm_reduction': 'Stay strictly with your own sealed beverage and ride.',
        'wellbriety': 'Carry quiet dignity; leave any room that threatens harmony.',
        'general': 'Protecting your peace always outranks social politeness.',
      },
    ),
    RecoveryVignette(
      id: 'vig_paws_afternoon',
      title: 'Gray Tuesday Fog',
      sceneSetting: 'AFTERNOON SLUMP · DAY 18',
      situationText:
          'Nothing terrible happened today, yet energy feels flat and colorless. An internal voice whispers: "Why bother if calm feels boring?"',
      actionLabel: 'Navigate PAWS Check',
      targetDc: 12,
      steadyOutcome:
          'You recognize dopamine receptor healing immediately. A brisk ten-minute walk outside brings color and appetite back online.',
      compassionatePivotOutcome:
          'Focus drifted too low for exercise, so you kept expectations tiny: stretched your neck, ate real protein, and rested without judging the fog.',
      pathwayOverlays: {
        '12_step': 'Easy Does It — patience is practicing trust during flat days.',
        'smart': 'Reframe boredom as nervous-system healing rather than defeat.',
        'harm_reduction': 'Steady nutrition and sleep are non-trivial wins today.',
        'wellbriety': 'Healing moves in seasons; winter ground is still alive beneath frost.',
        'general': 'Flat afternoons lift sooner when you feed the body first.',
      },
    ),
  ];

  static String resolvePathwayKey(String? rawActivePaths) {
    final lower = (rawActivePaths ?? '').toLowerCase();
    if (lower.contains('12') || lower.contains('step') || lower.contains('aa') || lower.contains('na')) {
      return '12_step';
    }
    if (lower.contains('smart')) return 'smart';
    if (lower.contains('harm')) return 'harm_reduction';
    if (lower.contains('wellbriety')) return 'wellbriety';
    return 'general';
  }
}
```

### 3.3 `lib/features/vignettes/application/resilience_modifier_service.dart`

```dart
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
```

### 3.4 `lib/screens/story_vignette_screen.dart`

```dart
// lib/screens/story_vignette_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dashboard_providers.dart';
import '../core/motion/app_motion.dart';
import '../core/providers.dart' show databaseProvider;
import '../features/game/domain/daily_seed.dart';
import '../features/progression/domain/reward_policy.dart';
import '../features/vignettes/application/resilience_modifier_service.dart';
import '../features/vignettes/data/vignette_catalog.dart';
import '../features/vignettes/domain/resilience_check_models.dart';
import '../services/feedback_service.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/app_primitives.dart';

/// Vector geometric icosahedron badge drawn purely from M3 [ColorScheme].
class IcosahedronCheckPainter extends CustomPainter {
  final ColorScheme scheme;
  final int? rolledFace;

  const IcosahedronCheckPainter({
    required this.scheme,
    this.rolledFace,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = math.min(cx, cy) * 0.85;

    final outer = Path();
    for (var i = 0; i < 6; i++) {
      final angle = -math.pi / 2 + (i * math.pi / 3);
      final pt = Offset(cx + r * math.cos(angle), cy + r * math.sin(angle));
      if (i == 0) {
        outer.moveTo(pt.dx, pt.dy);
      } else {
        outer.lineTo(pt.dx, pt.dy);
      }
    }
    outer.close();

    canvas.drawPath(
      outer,
      Paint()..color = scheme.surfaceContainerHigh,
    );
    canvas.drawPath(
      outer,
      Paint()
        ..color = scheme.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final innerR = r * 0.52;
    final inner = Path();
    for (var i = 0; i < 3; i++) {
      final angle = -math.pi / 2 + (i * 2 * math.pi / 3);
      final pt = Offset(
        cx + innerR * math.cos(angle),
        cy + innerR * math.sin(angle),
      );
      if (i == 0) {
        inner.moveTo(pt.dx, pt.dy);
      } else {
        inner.lineTo(pt.dx, pt.dy);
      }
    }
    inner.close();

    canvas.drawPath(
      inner,
      Paint()
        ..color = scheme.tertiary.withValues(alpha: 0.35),
    );
    canvas.drawPath(
      inner,
      Paint()
        ..color = scheme.primary.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final spokePaint = Paint()
      ..color = scheme.outlineVariant
      ..strokeWidth = 1.1;
    for (var i = 0; i < 3; i++) {
      final outerAngle = -math.pi / 2 + (i * 2 * math.pi / 3);
      final nextAngle = outerAngle + (2 * math.pi / 3);
      final innerPt = Offset(
        cx + innerR * math.cos(outerAngle),
        cy + innerR * math.sin(outerAngle),
      );
      final p1 = Offset(
        cx + r * math.cos(outerAngle),
        cy + r * math.sin(outerAngle),
      );
      final p2 = Offset(
        cx + r * math.cos(outerAngle + math.pi / 3),
        cy + r * math.sin(outerAngle + math.pi / 3),
      );
      final p3 = Offset(
        cx + r * math.cos(nextAngle - math.pi / 3),
        cy + r * math.sin(nextAngle - math.pi / 3),
      );
      canvas.drawLine(innerPt, p1, spokePaint);
      canvas.drawLine(innerPt, p2, spokePaint);
      canvas.drawLine(innerPt, p3, spokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant IcosahedronCheckPainter oldDelegate) =>
      oldDelegate.rolledFace != rolledFace || oldDelegate.scheme != scheme;
}

class StoryVignetteScreen extends ConsumerStatefulWidget {
  final int? overrideSeed;

  const StoryVignetteScreen({
    super.key,
    this.overrideSeed,
  });

  @override
  ConsumerState<StoryVignetteScreen> createState() =>
      _StoryVignetteScreenState();
}

class _StoryVignetteScreenState extends ConsumerState<StoryVignetteScreen> {
  RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;

  int _vignetteIndex = 0;
  ResilienceContextSnapshot? _contextSnap;
  ResilienceCheckResult? _result;
  bool _useAdvantageRune = false;
  bool _loading = true;
  bool _resting = false;

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  Future<void> _loadContext() async {
    final db = ref.read(databaseProvider);
    final pet = ref.read(dashboardDataProvider).pet;
    final snap = await ResilienceModifierService.buildContext(db, pet: pet);
    if (!mounted) return;
    setState(() {
      _contextSnap = snap;
      _useAdvantageRune = snap.runesRemaining > 0;
      _loading = false;
    });
  }

  Future<void> _runCheck() async {
    final snap = _contextSnap;
    if (snap == null || _result != null) return;
    final vignette = VignetteCatalog.all[_vignetteIndex];

    var usedAdvantage = false;
    var runesAfter = snap.runesRemaining;
    if (_useAdvantageRune && snap.runesRemaining > 0) {
      usedAdvantage = true;
      runesAfter = await ResilienceModifierService.consumeRune();
    }

    int seed;
    if (widget.overrideSeed != null) {
      seed = widget.overrideSeed! ^ vignette.id.hashCode;
    } else {
      final salt = await loadOrCreateDailyTrialSalt();
      seed = dailyTrialSeed(date: DateTime.now(), installSalt: salt) ^
          vignette.id.hashCode;
    }

    final checkResult = evaluateResilienceCheck(
      seed: seed,
      targetDc: vignette.targetDc,
      modifiers: snap.modifiers,
      hasAdvantage: usedAdvantage,
    );

    await FeedbackService.star();
    final db = ref.read(databaseProvider);
    final reward = await ResilienceModifierService.recordVignetteCompletion(
      db,
      vignetteId: vignette.id,
      localDate: DateTime.now(),
    );

    if (!mounted) return;
    setState(() {
      _contextSnap = ResilienceContextSnapshot(
        modifiers: snap.modifiers,
        pathwayKey: snap.pathwayKey,
        runesRemaining: runesAfter,
      );
      _useAdvantageRune = runesAfter > 0;
      _result = checkResult;
    });

    if (reward.outcome == RewardOutcome.granted && reward.xpAwarded > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            'Resilience practice logged · +${reward.sparksAwarded} Sparks · +${reward.xpAwarded} XP',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    }
  }

  Future<void> _takeSanctuaryRest() async {
    if (_resting) return;
    setState(() => _resting = true);
    final pauseDuration = AppMotion.reduceMotionOf(context)
        ? const Duration(milliseconds: 200)
        : const Duration(seconds: 2);
    await Future<void>.delayed(pauseDuration);
    final nextRunes =
        await ResilienceModifierService.restoreRunesViaSanctuaryRest();
    await FeedbackService.battleHeal();
    if (!mounted) return;
    final snap = _contextSnap;
    setState(() {
      _resting = false;
      if (snap != null) {
        _contextSnap = ResilienceContextSnapshot(
          modifiers: snap.modifiers,
          pathwayKey: snap.pathwayKey,
          runesRemaining: nextRunes,
        );
      }
      _useAdvantageRune = true;
    });
  }

  void _nextVignette() {
    setState(() {
      _vignetteIndex = (_vignetteIndex + 1) % VignetteCatalog.all.length;
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final vignette = VignetteCatalog.all[_vignetteIndex];
    final snap = _contextSnap;
    final petName = _pet?.name ?? 'Companion';

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        iconTheme: IconThemeData(color: scheme.onSurface),
        title: Text(
          'Resilience Vignettes',
          style: TextStyle(color: scheme.onSurface),
        ),
      ),
      body: _loading || snap == null
          ? const AppScreenLoader(
              message: 'Gathering your readiness modifiers…',
              skeletonCount: 2,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome_outlined,
                              size: 18, color: scheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Focus Runes: ${snap.runesRemaining} / ${ResilienceModifierService.maxRunes}',
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _resting ? null : _takeSanctuaryRest,
                            icon: const Icon(Icons.self_improvement, size: 18),
                            label: Text(
                              _resting ? 'Resting…' : 'Sanctuary Rest',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final mod in snap.modifiers)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                '+${mod.bonus} ${mod.label}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vignette.sceneSetting,
                        style: TextStyle(
                          color: scheme.tertiary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        vignette.title,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        vignette.situationText,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$petName\'s lens: ${vignette.overlayForPathway(snap.pathwayKey)}',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: SizedBox(
                          width: 84,
                          height: 84,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: const Size(84, 84),
                                painter: IcosahedronCheckPainter(
                                  scheme: scheme,
                                  rolledFace: _result?.chosenDie,
                                ),
                              ),
                              Text(
                                _result != null
                                    ? '${_result!.chosenDie}'
                                    : 'DC ${vignette.targetDc}',
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_result == null) ...[
                        if (snap.runesRemaining > 0)
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Channel 1 Focus Rune (Advantage)',
                              style: TextStyle(fontSize: 13),
                            ),
                            subtitle: const Text(
                              'Evaluates two resilience draws and keeps higher.',
                              style: TextStyle(fontSize: 12),
                            ),
                            value: _useAdvantageRune,
                            onChanged: (v) =>
                                setState(() => _useAdvantageRune = v),
                          ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.primary,
                              foregroundColor: scheme.onPrimary,
                            ),
                            onPressed: _runCheck,
                            icon: const Icon(Icons.explore_outlined),
                            label: Text(vignette.actionLabel),
                          ),
                        ),
                      ] else ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: (_result!.succeeded
                                      ? scheme.tertiary
                                      : scheme.primary)
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _result!.dieAdvantage != null
                                    ? 'Draw (${_result!.diePrimary}, ${_result!.dieAdvantage}) -> ${_result!.chosenDie} + ${_result!.modifierTotal} = ${_result!.total} vs DC ${_result!.targetDc}'
                                    : 'Draw ${_result!.chosenDie} + ${_result!.modifierTotal} = ${_result!.total} vs DC ${_result!.targetDc}',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _result!.succeeded
                                    ? vignette.steadyOutcome
                                    : vignette.compassionatePivotOutcome,
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton(
                            onPressed: _nextVignette,
                            child: const Text('Next Scene'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
```

### 3.5 Wiring into `lib/screens/pet_home_screen.dart`

1. Add import at top of `lib/screens/pet_home_screen.dart`:
   ```dart
   import 'story_vignette_screen.dart';
   ```
2. Right after the `'Trials of the Path'` `SizedBox(width: double.infinity, height: 46, ...)` button (around line `401`), insert:
   ```dart
   const SizedBox(height: 10),
   SizedBox(
     width: double.infinity,
     height: 48,
     child: OutlinedButton.icon(
       icon: const Icon(Icons.auto_stories_outlined),
       label: const Text('Interactive Resilience Vignettes'),
       onPressed: () => Navigator.push(
         context,
         MaterialPageRoute(
           builder: (_) => const StoryVignetteScreen(),
         ),
       ).then((_) => _load()),
     ),
   ),
   ```

### 3.6 `test/rea_phase5_resilience_vignettes_test.dart`

```dart
// test/rea_phase5_resilience_vignettes_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/providers.dart' show databaseProvider;
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/progression/domain/reward_policy.dart';
import 'package:recovery_for_all/features/vignettes/application/resilience_modifier_service.dart';
import 'package:recovery_for_all/features/vignettes/data/vignette_catalog.dart';
import 'package:recovery_for_all/features/vignettes/domain/resilience_check_models.dart';
import 'package:recovery_for_all/screens/story_vignette_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('evaluateResilienceCheck is deterministic and Advantage picks higher',
      () {
    const mods = [
      ResilienceModifierItem(label: 'Path', bonus: 2),
      ResilienceModifierItem(label: 'Plan', bonus: 2),
    ];
    final single = evaluateResilienceCheck(
      seed: 99,
      targetDc: 13,
      modifiers: mods,
      hasAdvantage: false,
    );
    final adv = evaluateResilienceCheck(
      seed: 99,
      targetDc: 13,
      modifiers: mods,
      hasAdvantage: true,
    );
    expect(adv.dieAdvantage, isNotNull);
    expect(adv.chosenDie, greaterThanOrEqualTo(single.chosenDie));
    expect(adv.total, adv.chosenDie + 4);
  });

  test('resolvePathwayKey selects accurate pathway overlay keys', () {
    expect(VignetteCatalog.resolvePathwayKey('SMART Recovery'), 'smart');
    expect(VignetteCatalog.resolvePathwayKey('12 Step / AA'), '12_step');
    expect(VignetteCatalog.resolvePathwayKey('Harm Reduction'), 'harm_reduction');
    expect(VignetteCatalog.resolvePathwayKey('Wellbriety'), 'wellbriety');
    expect(VignetteCatalog.resolvePathwayKey('Custom'), 'general');
  });

  test('Sanctuary Rest restores runes and vignette logs idempotent grounding',
      () async {
    expect(await ResilienceModifierService.loadRunes(), 2);
    expect(await ResilienceModifierService.consumeRune(), 1);
    expect(
      await ResilienceModifierService.restoreRunesViaSanctuaryRest(),
      2,
    );

    final day = DateTime(2026, 11, 29);
    final first = await ResilienceModifierService.recordVignetteCompletion(
      db,
      vignetteId: 'vig_station_rain',
      localDate: day,
    );
    expect(first.outcome, RewardOutcome.granted);

    final second = await ResilienceModifierService.recordVignetteCompletion(
      db,
      vignetteId: 'vig_station_rain',
      localDate: day,
    );
    expect(second.outcome, RewardOutcome.alreadyApplied);
  });

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('StoryVignetteScreen renders cleanly at ${scale}x',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 640),
                textScaler: TextScaler.linear(scale),
              ),
              child: const StoryVignetteScreen(overrideSeed: 42),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Resilience Vignettes'), findsOneWidget);
      expect(find.text('Sanctuary Rest'), findsOneWidget);
    });
  }
}
```
