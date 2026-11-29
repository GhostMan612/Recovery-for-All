// lib/screens/lantern_walk_screen.dart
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
import '../features/game/domain/fx_pool.dart';
import '../features/game/domain/hitstop_controller.dart';
import '../features/game/domain/lantern_grid_rules.dart';
import '../features/game/domain/lantern_grid_state.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../features/progression/domain/reward_policy.dart';
import '../services/feedback_service.dart';
import '../services/hardware_tier_service.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/app_primitives.dart';

class _GridPop {
  String text = '';
  void reset() => text = '';
}

/// Pure vector board painter using M3 [ColorScheme] roles only (zero hardcoded hex).
class LanternGridPainter extends CustomPainter {
  final LanternGridState state;
  final ColorScheme scheme;

  const LanternGridPainter({
    required this.state,
    required this.scheme,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cell = math.min(size.width, size.height) / LanternGridState.gridWidth;
    final offsetX = (size.width - cell * LanternGridState.gridWidth) / 2;
    final offsetY = (size.height - cell * LanternGridState.gridHeight) / 2;

    final borderPaint = Paint()
      ..color = scheme.outlineVariant.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (var y = 0; y < LanternGridState.gridHeight; y++) {
      for (var x = 0; x < LanternGridState.gridWidth; x++) {
        final coord = GridCoord(x, y);
        final idx = state.indexOf(coord);
        final visible = state.visibleIndices.contains(idx);
        final visited = state.visitedIndices.contains(idx);

        final rect = Rect.fromLTWH(
          offsetX + x * cell + 1.5,
          offsetY + y * cell + 1.5,
          cell - 3.0,
          cell - 3.0,
        );
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));

        if (!visited) {
          canvas.drawRRect(
            rrect,
            Paint()..color = scheme.surfaceContainerHigh.withValues(alpha: 0.35),
          );
          continue;
        }

        final kind = state.tileAt(coord);
        final alpha = visible ? 1.0 : 0.45;
        Color fill;
        if (kind == LanternTileKind.stoneWall) {
          fill = scheme.outlineVariant.withValues(alpha: 0.75 * alpha);
        } else {
          fill = scheme.surfaceContainer.withValues(alpha: alpha);
        }
        canvas.drawRRect(rrect, Paint()..color = fill);
        canvas.drawRRect(rrect, borderPaint);

        if (kind == LanternTileKind.groundingAnchor) {
          canvas.drawCircle(
            rect.center,
            cell * 0.18,
            Paint()..color = scheme.tertiary.withValues(alpha: alpha),
          );
        } else if (kind == LanternTileKind.breathWell) {
          canvas.drawCircle(
            rect.center,
            cell * 0.22,
            Paint()
              ..color = scheme.primary.withValues(alpha: 0.55 * alpha)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4,
          );
        } else if (kind == LanternTileKind.lanternSpark) {
          canvas.drawRect(
            Rect.fromCenter(
              center: rect.center,
              width: cell * 0.3,
              height: cell * 0.3,
            ),
            Paint()..color = scheme.secondary.withValues(alpha: alpha),
          );
        } else if (kind == LanternTileKind.sanctuaryBeacon) {
          canvas.drawCircle(
            rect.center,
            cell * 0.28,
            Paint()..color = scheme.tertiary.withValues(alpha: 0.28 * alpha),
          );
          canvas.drawCircle(
            rect.center,
            cell * 0.16,
            Paint()..color = scheme.tertiary.withValues(alpha: alpha),
          );
        }
      }
    }

    for (final h in state.hazards) {
      if (!state.visibleIndices.contains(state.indexOf(h.pos))) continue;
      final center = Offset(
        offsetX + (h.pos.x + 0.5) * cell,
        offsetY + (h.pos.y + 0.5) * cell,
      );
      canvas.drawCircle(
        center,
        cell * 0.26,
        Paint()..color = scheme.error.withValues(alpha: 0.72),
      );
    }

    final playerCenter = Offset(
      offsetX + (state.playerPos.x + 0.5) * cell,
      offsetY + (state.playerPos.y + 0.5) * cell,
    );
    canvas.drawCircle(
      playerCenter,
      cell * 0.32,
      Paint()..color = scheme.primary.withValues(alpha: 0.22),
    );
    canvas.drawCircle(
      playerCenter,
      cell * 0.2,
      Paint()..color = scheme.primary,
    );
  }

  @override
  bool shouldRepaint(covariant LanternGridPainter oldDelegate) =>
      oldDelegate.state != state || oldDelegate.scheme != scheme;
}

class LanternWalkScreen extends ConsumerStatefulWidget {
  final int? overrideSeed;

  const LanternWalkScreen({
    super.key,
    this.overrideSeed,
  });

  @override
  ConsumerState<LanternWalkScreen> createState() => _LanternWalkScreenState();
}

class _LanternWalkScreenState extends ConsumerState<LanternWalkScreen> {
  RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;

  LanternGridState? _grid;
  bool _loading = true;
  bool _busy = false;
  String? _activePopup;
  final HitstopController _hitstop = HitstopController();
  late final FxPool<_GridPop> _popPool = FxPool<_GridPop>(
    16,
    () => _GridPop(),
    (item) => item.reset(),
  );

  @override
  void initState() {
    super.initState();
    _initBoard();
  }

  Future<void> _initBoard() async {
    int seed;
    if (widget.overrideSeed != null) {
      seed = widget.overrideSeed!;
    } else {
      final salt = await loadOrCreateDailyTrialSalt();
      seed = dailyTrialSeed(date: DateTime.now(), installSalt: salt);
    }
    final bonus = ((_pet?.bond ?? 0) ~/ 25).clamp(0, 4);
    final board = LanternGridRules.generate(seed, bonusSteadiness: bonus);
    if (!mounted) return;
    setState(() {
      _grid = board;
      _loading = false;
    });
  }

  Future<void> _step(GridDirection dir) async {
    final current = _grid;
    if (current == null || current.isTerminal || _busy) return;
    _busy = true;

    final next = LanternGridRules.step(current, dir);
    final pop = _popPool.acquire();
    if (pop != null) {
      pop.text = next.lastMessage;
    }

    if (dir == GridDirection.breatheInPlace) {
      await FeedbackService.battleHeal();
    } else if (next.status == LanternWalkStatus.sanctuaryReached) {
      await FeedbackService.milestone();
    } else {
      await FeedbackService.selection();
    }

    if (!mounted) return;
    if (!AppMotion.reduceMotionOf(context) &&
        !HardwareTierService.isLowEnd &&
        next.steadiness < current.steadiness) {
      _hitstop.trigger(3);
      while (_hitstop.pending && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        _hitstop.tick();
      }
      _hitstop.reset();
    }

    setState(() {
      _grid = next;
      _activePopup = pop?.text;
    });
    if (pop != null) _popPool.release(pop);

    if (next.isTerminal) {
      final db = ref.read(databaseProvider);
      final day = DateTime.now().toIso8601String().substring(0, 10);
      final reward = await RecoveryActionCoordinator(
        database: db,
        enableQuests: true,
      ).processAction(
        RecoveryAction(
          eventId: 'lantern_walk_${next.seed}_$day',
          actionType: RecoveryActionType.battleCompleted,
          createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.selfReported,
          redactedMeta: const RedactedActionMeta(intentId: 'lantern_walk'),
        ),
      );
      if (mounted &&
          reward.outcome == RewardOutcome.granted &&
          reward.xpAwarded > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            content: Text(
              'Expedition complete · +${reward.sparksAwarded} Sparks · +${reward.xpAwarded} XP',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
          ),
        );
      }
    }
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  void _resetWithNewSeed() {
    final cur = _grid;
    if (cur == null) return;
    final bonus = ((_pet?.bond ?? 0) ~/ 25).clamp(0, 4);
    setState(() {
      _grid = LanternGridRules.generate(
        cur.seed + 1,
        bonusSteadiness: bonus,
      );
      _activePopup = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final grid = _grid;
    final petName = _pet?.name ?? 'Companion';

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        iconTheme: IconThemeData(color: scheme.onSurface),
        title: Text(
          'Lantern Walk',
          style: TextStyle(color: scheme.onSurface),
        ),
      ),
      body: _loading || grid == null
          ? const AppScreenLoader(
              message: 'Lighting the 7x7 lantern path…',
              skeletonCount: 2,
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: FittedBox(
                                alignment: Alignment.centerLeft,
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Steadiness ${grid.steadiness}/${grid.maxSteadiness}',
                                  style: TextStyle(
                                    color: scheme.tertiary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FittedBox(
                                alignment: Alignment.centerRight,
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Anchors ${grid.anchorsCollected} · Turn ${grid.turnCount}',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: grid.maxSteadiness > 0
                              ? grid.steadiness / grid.maxSteadiness
                              : 0.0,
                          minHeight: 6,
                          backgroundColor: scheme.outlineVariant,
                          color: scheme.tertiary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _activePopup ?? '$petName: ${grid.lastMessage}',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AspectRatio(
                    aspectRatio: 1,
                    child: CustomPaint(
                      painter: LanternGridPainter(state: grid, scheme: scheme),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (grid.isTerminal)
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _resetWithNewSeed,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Walk a New Path'),
                      ),
                    )
                  else
                    Column(
                      children: [
                        Semantics(
                          button: true,
                          label: 'Move North',
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(92, 48),
                            ),
                            onPressed: () => _step(GridDirection.north),
                            child: const Icon(Icons.arrow_upward),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                button: true,
                                label: 'Move West',
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 48),
                                    padding: EdgeInsets.zero,
                                  ),
                                  onPressed: () => _step(GridDirection.west),
                                  child: const FittedBox(
                                      child: Icon(Icons.arrow_back)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Semantics(
                                button: true,
                                label: 'Breathe in place',
                                child: FilledButton.tonal(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 48),
                                    padding: EdgeInsets.zero,
                                  ),
                                  onPressed: () =>
                                      _step(GridDirection.breatheInPlace),
                                  child: const FittedBox(
                                      child: Text('Breathe')),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Semantics(
                                button: true,
                                label: 'Move East',
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 48),
                                    padding: EdgeInsets.zero,
                                  ),
                                  onPressed: () => _step(GridDirection.east),
                                  child: const FittedBox(
                                      child: Icon(Icons.arrow_forward)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Semantics(
                          button: true,
                          label: 'Move South',
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(92, 48),
                            ),
                            onPressed: () => _step(GridDirection.south),
                            child: const Icon(Icons.arrow_downward),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}
