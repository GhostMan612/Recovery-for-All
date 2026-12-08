// lib/features/quests/ui/quest_tree.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/quest_growth.dart';

/// The quest growth card: a painted deterministic tree next to the
/// streak's stage, tagline, and in-stage progress. Painted vectors only —
/// no emoji anywhere (repo invariant 12).
///
/// The tree is driven by ([QuestGrowth], [QuestTreeParams]): a higher
/// stage / progress draws a larger, fuller tree. Colours come from the
/// ambient [ColorScheme] via the widget; the painter takes them as plain
/// constructor arguments and holds no colour literals of its own.
class QuestGrowthCard extends StatelessWidget {
  /// Current streak length in days.
  final int streakDays;

  /// Per-user seed (see [QuestGrowth.seedForPet]).
  final int seed;

  const QuestGrowthCard({
    super.key,
    required this.streakDays,
    required this.seed,
  });

  @override
  Widget build(BuildContext context) {
    final growth = QuestGrowth.forStreakDays(streakDays);
    final params = QuestTreeParams.forSeed(seed);
    final scheme = Theme.of(context).colorScheme;
    final dayLabel = streakDays == 1 ? '1 day' : '$streakDays days';
    return Semantics(
      label:
          '${growth.stageLabel}, $dayLabel streak. ${growth.tagline}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.primary.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 96,
              height: 110,
              child: CustomPaint(
                painter: QuestTreePainter(
                  params: params,
                  growth: growth,
                  seed: seed,
                  trunkColor: scheme.onSurfaceVariant,
                  leafColor: scheme.primary,
                  groundColor: scheme.outlineVariant,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${growth.stageLabel} · $dayLabel',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    growth.tagline,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: growth.progress.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: scheme.outlineVariant,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${(growth.progress * 100).round()}% through this stage',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints one deterministic tree from ([params], [growth], [seed]).
///
/// Growth is visible: the trunk grows taller, the branch depth deepens
/// (one extra level per stage), and leaves get larger and denser as the
/// stage / in-stage progress rises. Every wobble comes from
/// [questTreeJitter], so the same seed paints the same tree on every
/// frame, session, and restart — no randomness at paint time.
class QuestTreePainter extends CustomPainter {
  final QuestTreeParams params;
  final QuestGrowth growth;
  final int seed;
  final Color trunkColor;
  final Color leafColor;
  final Color groundColor;

  const QuestTreePainter({
    required this.params,
    required this.growth,
    required this.seed,
    required this.trunkColor,
    required this.leafColor,
    required this.groundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Overall growth 0..1: stage index plus in-stage progress, over the
    // five stages. Seed sits near 0, a full grove tree at 1.
    final overall = (growth.stage.index + growth.progress) /
        QuestGrowthStage.values.length;
    final base = Offset(size.width / 2, size.height - 6);
    final trunkHeight = size.height * (0.30 + 0.55 * overall);
    final trunkPaint = Paint()
      ..color = trunkColor
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    final leafPaint = Paint()
      ..color = leafColor
      ..style = PaintingStyle.fill;

    // Ground line under the tree.
    canvas.drawLine(
      Offset(base.dx - size.width * 0.28, base.dy),
      Offset(base.dx + size.width * 0.28, base.dy),
      Paint()
        ..color = groundColor
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );

    // Trunk: a single segment up to the first fork. Depth is one level
    // per stage (seed = 1, grove tree = 5), so the crown deepens as the
    // streak grows; in-stage progress stretches the limbs.
    final maxDepth = growth.stage.index + 1;
    final trunkTop = Offset(
      base.dx + params.lean * trunkHeight * params.forkHeight,
      base.dy - trunkHeight * params.forkHeight,
    );
    canvas.drawLine(base, trunkTop, trunkPaint);
    _branch(
      canvas,
      trunkTop,
      -math.pi / 2 + params.lean,
      trunkHeight * (1 - params.forkHeight),
      maxDepth,
      0,
      overall,
      trunkPaint,
      leafPaint,
    );
  }

  void _branch(
    Canvas canvas,
    Offset origin,
    double angle,
    double length,
    int depth,
    int index,
    double overall,
    Paint trunkPaint,
    Paint leafPaint,
  ) {
    // In-stage progress stretches limbs a little, so the tree visibly
    // fills out between stage jumps too.
    final stretched = length * (0.75 + 0.25 * growth.progress);
    final end = Offset(
      origin.dx + math.cos(angle) * stretched,
      origin.dy + math.sin(angle) * stretched,
    );
    canvas.drawLine(
      origin,
      end,
      trunkPaint
        ..strokeWidth = (1.0 + depth * 0.6).clamp(1.0, 3.0),
    );
    if (depth <= 0) {
      _leaf(canvas, end, angle, overall, index);
      return;
    }
    // Two children, plus a third middle shoot on bushy trees at deeper
    // forks. Child angles wobble deterministically by tree position.
    final children = params.bushiness > 0.7 && depth > 1 ? 3 : 2;
    for (var i = 0; i < children; i++) {
      final spreadSign = i == 0 ? -1.0 : (i == 1 ? 1.0 : 0.0);
      final wobble =
          (questTreeJitter(seed, depth, index * 3 + i, 11) - 0.5) * 0.3;
      final childAngle =
          angle + spreadSign * params.spread + wobble + params.lean * 0.15;
      final shrink = 0.72 *
          params.lengthBias *
          (0.9 + 0.2 * questTreeJitter(seed, depth, index * 3 + i, 23));
      _branch(
        canvas,
        end,
        childAngle,
        stretched * shrink,
        depth - 1,
        index * 3 + i + 1,
        overall,
        trunkPaint,
        leafPaint,
      );
    }
  }

  void _leaf(
    Canvas canvas,
    Offset tip,
    double angle,
    double overall,
    int index,
  ) {
    // Leaf density gates which terminal tips carry a leaf, so sparse
    // seeds read sparse and dense seeds read full — deterministically.
    if (questTreeJitter(seed, 0, index, 37) > params.leafDensity) return;
    final leafLength = 7.0 * params.leafScale * (0.7 + 0.6 * overall);
    final leafWidth = leafLength / params.leafAspect;
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(angle + math.pi / 2);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, -leafLength / 2),
        width: leafWidth,
        height: leafLength,
      ),
      Paint()
        ..color = leafColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant QuestTreePainter oldDelegate) {
    return oldDelegate.params != params ||
        oldDelegate.growth.stage != growth.stage ||
        oldDelegate.growth.progress != growth.progress ||
        oldDelegate.seed != seed ||
        oldDelegate.trunkColor != trunkColor ||
        oldDelegate.leafColor != leafColor ||
        oldDelegate.groundColor != groundColor;
  }
}
