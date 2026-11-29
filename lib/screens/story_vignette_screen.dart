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
                          Material(
                            color: scheme.surfaceContainer,
                            child: SwitchListTile(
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
