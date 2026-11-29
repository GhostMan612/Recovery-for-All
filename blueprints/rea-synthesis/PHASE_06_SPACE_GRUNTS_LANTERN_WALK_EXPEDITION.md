# Phase 6 Blueprint — Space Grunts 7x7 Lantern Walk Mindful Grid Expedition

**REA Sources:** `D:\rea\space-grunts` (`TileMap` discrete `1->3->4->5->1` turn-step loop, radial lantern FOV, deterministic seeded room layout, tactical pickups, `HitstopController` + `FxPool` zero-allocation popups)
**Difficulty:** Medium-High · **Estimated Files:** 3 created + 1 modified + 1 new test file · **Schema Change:** None (Drift v16 untouched)

---

## 1. Architectural Goal

Adapt **Space Grunts**'s crisp discrete turn-based roguelike state machine into a calm, accessible, non-violent mini-expedition inside **Trials of the Path**:

1. **Deterministic `7x7` Mindful Grid (`LanternGridState`, `LanternGridRules`):**
   - Seeded by `dailyTrialSeed(...)` (`seed`), guaranteed 100% solvable via explicit BFS reachability verification (if random wall clusters isolate the Sanctuary Beacon, a guaranteed walkable path is carved cleanly!).
   - **Radial Lantern FOV:** Only tiles within `manhattanDistance <= effectiveRadius` (`2`, boosted to `3` via `Lantern Spark`, or `+1` on `Breathe in Place`) are lit live while explored tiles remain softly remembered.
   - **Exact Turn-Step Pipeline:**
     1. Validate move (`north`, `south`, `east`, `west`, or `breatheInPlace`)
     2. Collect tile pickups (`groundingAnchor` -> +score & +2 Steadiness, `breathWell` -> +5 Steadiness, `lanternSpark` -> +1 permanent lantern radius)
     3. Check Sanctuary Beacon arrival -> `LanternWalkStatus.sanctuaryReached`
     4. Advance gentle patrol `MistHazard` nodes deterministically
     5. Non-punitive check: if `steadiness <= 0`, gently conclude as `LanternWalkStatus.restedComplete` (*"You paused by a warm lantern to rest"* — never "Game Over"!)
     6. Recompute visible FOV radius.
2. **Low-End & TalkBack First (`LanternWalkScreen`):**
   - Pure vector `LanternGridPainter(state: _grid, scheme: Theme.of(context).colorScheme)` (zero raw `Color(0x...)` literals!).
   - Reuses RP-03 `FxPool<_GridPop>` + `HitstopController` (explicitly skipped when `AppMotion.reduceMotionOf(context)` or `HardwareTierService.isLowEnd` is true).
   - Full accessible D-pad + central **Breathe** button with explicit TalkBack `Semantics` labels alongside direct adjacent-tile tap!
   - Routes completion through `RecoveryActionCoordinator` (`RecoveryActionType.battleCompleted`, `intentId: 'lantern_walk'`).

---

## 2. File Manifest

| Action | Path | Notes |
|---|---|---|
| Create | `lib/features/game/domain/lantern_grid_state.dart` | Pure immutable grid entities & state |
| Create | `lib/features/game/domain/lantern_grid_rules.dart` | Procedural BFS-verified generator + discrete turn reducer |
| Create | `lib/screens/lantern_walk_screen.dart` | `ConsumerStatefulWidget`, vector grid, D-pad Semantics, FX pool |
| Edit | `lib/screens/pet_trials_screen.dart` | Add `"Lantern Walk (7x7 Mindful Grid)"` lobby button |
| Create | `test/rea_phase6_lantern_walk_test.dart` | 100-seed BFS solvability, step determinism, TalkBack & 320dp @ 2.0x |

---

## 3. Complete Implementation Specifications

### 3.1 `lib/features/game/domain/lantern_grid_state.dart`

```dart
// lib/features/game/domain/lantern_grid_state.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

enum LanternTileKind {
  floor,
  stoneWall,
  groundingAnchor,
  breathWell,
  lanternSpark,
  sanctuaryBeacon,
}

enum GridDirection { north, south, east, west, breatheInPlace }

enum LanternWalkStatus {
  exploring,
  sanctuaryReached,
  restedComplete,
}

@immutable
class GridCoord {
  final int x;
  final int y;

  const GridCoord(this.x, this.y);

  int manhattanTo(GridCoord other) => (x - other.x).abs() + (y - other.y).abs();

  GridCoord moved(GridDirection dir) => switch (dir) {
        GridDirection.north => GridCoord(x, y - 1),
        GridDirection.south => GridCoord(x, y + 1),
        GridDirection.west => GridCoord(x - 1, y),
        GridDirection.east => GridCoord(x + 1, y),
        GridDirection.breatheInPlace => this,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridCoord && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

@immutable
class MistPatrol {
  final String id;
  final GridCoord pos;
  final int dx;
  final int dy;

  const MistPatrol({
    required this.id,
    required this.pos,
    required this.dx,
    required this.dy,
  });

  MistPatrol copyWith({
    GridCoord? pos,
    int? dx,
    int? dy,
  }) {
    return MistPatrol(
      id: id,
      pos: pos ?? this.pos,
      dx: dx ?? this.dx,
      dy: dy ?? this.dy,
    );
  }
}

@immutable
class LanternGridState {
  static const int gridWidth = 7;
  static const int gridHeight = 7;

  final int seed;
  final List<LanternTileKind> tiles;
  final GridCoord playerPos;
  final GridCoord exitPos;
  final int lanternRadius;
  final bool breathFlareActive;
  final int steadiness;
  final int maxSteadiness;
  final int turnCount;
  final int anchorsCollected;
  final Set<int> visitedIndices;
  final Set<int> visibleIndices;
  final List<MistPatrol> hazards;
  final LanternWalkStatus status;
  final String lastMessage;

  const LanternGridState({
    required this.seed,
    required this.tiles,
    required this.playerPos,
    required this.exitPos,
    this.lanternRadius = 2,
    this.breathFlareActive = false,
    required this.steadiness,
    required this.maxSteadiness,
    this.turnCount = 0,
    this.anchorsCollected = 0,
    required this.visitedIndices,
    required this.visibleIndices,
    required this.hazards,
    this.status = LanternWalkStatus.exploring,
    required this.lastMessage,
  });

  bool get isTerminal => status != LanternWalkStatus.exploring;

  int indexOf(GridCoord c) => c.y * gridWidth + c.x;

  LanternTileKind tileAt(GridCoord c) => tiles[indexOf(c)];

  bool inBounds(GridCoord c) =>
      c.x >= 0 && c.x < gridWidth && c.y >= 0 && c.y < gridHeight;

  LanternGridState copyWith({
    List<LanternTileKind>? tiles,
    GridCoord? playerPos,
    int? lanternRadius,
    bool? breathFlareActive,
    int? steadiness,
    int? turnCount,
    int? anchorsCollected,
    Set<int>? visitedIndices,
    Set<int>? visibleIndices,
    List<MistPatrol>? hazards,
    LanternWalkStatus? status,
    String? lastMessage,
  }) {
    return LanternGridState(
      seed: seed,
      tiles: tiles ?? this.tiles,
      playerPos: playerPos ?? this.playerPos,
      exitPos: exitPos,
      lanternRadius: lanternRadius ?? this.lanternRadius,
      breathFlareActive: breathFlareActive ?? this.breathFlareActive,
      steadiness: steadiness ?? this.steadiness,
      maxSteadiness: maxSteadiness,
      turnCount: turnCount ?? this.turnCount,
      anchorsCollected: anchorsCollected ?? this.anchorsCollected,
      visitedIndices: visitedIndices ?? this.visitedIndices,
      visibleIndices: visibleIndices ?? this.visibleIndices,
      hazards: hazards ?? this.hazards,
      status: status ?? this.status,
      lastMessage: lastMessage ?? this.lastMessage,
    );
  }
}
```

### 3.2 `lib/features/game/domain/lantern_grid_rules.dart`

```dart
// lib/features/game/domain/lantern_grid_rules.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:collection';
import 'dart:math' as math;

import 'lantern_grid_state.dart';

/// Pure deterministic turn-step rules for the 7x7 Lantern Walk expedition.
class LanternGridRules {
  LanternGridRules._();

  static const GridCoord _start = GridCoord(0, 6);
  static const GridCoord _goal = GridCoord(6, 0);

  static int _idx(GridCoord c) => c.y * LanternGridState.gridWidth + c.x;

  /// Generates a deterministic 7x7 mindful labyrinth and guarantees via BFS
  /// that [_goal] is always reachable from [_start].
  static LanternGridState generate(
    int seed, {
    int bonusSteadiness = 0,
  }) {
    final rng = math.Random(seed);
    final tiles = List<LanternTileKind>.filled(
      LanternGridState.gridWidth * LanternGridState.gridHeight,
      LanternTileKind.floor,
    );

    // Deterministic interior obstacles (~22% density), leaving start & goal open.
    for (var y = 0; y < LanternGridState.gridHeight; y++) {
      for (var x = 0; x < LanternGridState.gridWidth; x++) {
        final c = GridCoord(x, y);
        if (c == _start || c == _goal) continue;
        if (c.manhattanTo(_start) <= 1 || c.manhattanTo(_goal) <= 1) continue;
        if (rng.nextDouble() < 0.22) {
          tiles[_idx(c)] = LanternTileKind.stoneWall;
        }
      }
    }

    // Ensure at least one guaranteed open path via BFS; carve corridor if blocked.
    if (!_isReachable(tiles, _start, _goal)) {
      _carveCorridor(tiles, _start, _goal, rng);
    }

    // Collect open floor tiles not equal to start/goal for items & mist patrols.
    final openFloors = <GridCoord>[];
    for (var y = 0; y < LanternGridState.gridHeight; y++) {
      for (var x = 0; x < LanternGridState.gridWidth; x++) {
        final c = GridCoord(x, y);
        if (c != _start &&
            c != _goal &&
            tiles[_idx(c)] == LanternTileKind.floor) {
          openFloors.add(c);
        }
      }
    }
    openFloors.shuffle(rng);

    tiles[_idx(_goal)] = LanternTileKind.sanctuaryBeacon;

    if (openFloors.length >= 4) {
      tiles[_idx(openFloors[0])] = LanternTileKind.groundingAnchor;
      tiles[_idx(openFloors[1])] = LanternTileKind.groundingAnchor;
      tiles[_idx(openFloors[2])] = LanternTileKind.breathWell;
      tiles[_idx(openFloors[3])] = LanternTileKind.lanternSpark;
    }

    final hazards = <MistPatrol>[];
    for (final c in openFloors.skip(4)) {
      if (c.manhattanTo(_start) >= 3 && hazards.length < 2) {
        hazards.add(MistPatrol(
          id: 'mist_${hazards.length}',
          pos: c,
          dx: hazards.isEmpty ? 1 : 0,
          dy: hazards.isEmpty ? 0 : 1,
        ));
      }
    }

    final visible = _computeVisible(_start, 2);
    final maxSteady = (18 + bonusSteadiness).clamp(15, 35);

    return LanternGridState(
      seed: seed,
      tiles: tiles,
      playerPos: _start,
      exitPos: _goal,
      lanternRadius: 2,
      steadiness: maxSteady,
      maxSteadiness: maxSteady,
      visitedIndices: Set<int>.from(visible),
      visibleIndices: visible,
      hazards: hazards,
      lastMessage: 'Step steadily toward the Sanctuary Beacon.',
    );
  }

  static bool isReachable(LanternGridState state) =>
      _isReachable(state.tiles, state.playerPos, state.exitPos);

  static bool _isReachable(
    List<LanternTileKind> tiles,
    GridCoord from,
    GridCoord to,
  ) {
    final visited = <int>{_idx(from)};
    final queue = Queue<GridCoord>()..add(from);
    while (queue.isNotEmpty) {
      final cur = queue.removeFirst();
      if (cur == to) return true;
      for (final d in const [
        GridDirection.north,
        GridDirection.south,
        GridDirection.east,
        GridDirection.west,
      ]) {
        final next = cur.moved(d);
        if (next.x < 0 ||
            next.x >= LanternGridState.gridWidth ||
            next.y < 0 ||
            next.y >= LanternGridState.gridHeight) {
          continue;
        }
        final i = _idx(next);
        if (visited.contains(i)) continue;
        if (tiles[i] == LanternTileKind.stoneWall) continue;
        visited.add(i);
        queue.add(next);
      }
    }
    return false;
  }

  static void _carveCorridor(
    List<LanternTileKind> tiles,
    GridCoord from,
    GridCoord to,
    math.Random rng,
  ) {
    var x = from.x;
    var y = from.y;
    while (x != to.x || y != to.y) {
      tiles[_idx(GridCoord(x, y))] = LanternTileKind.floor;
      final moveHoriz = x != to.x && (y == to.y || rng.nextBool());
      if (moveHoriz) {
        x += to.x > x ? 1 : -1;
      } else {
        y += to.y > y ? 1 : -1;
      }
    }
    tiles[_idx(to)] = LanternTileKind.sanctuaryBeacon;
  }

  static Set<int> _computeVisible(GridCoord origin, int radius) {
    final out = <int>{};
    for (var y = 0; y < LanternGridState.gridHeight; y++) {
      for (var x = 0; x < LanternGridState.gridWidth; x++) {
        final c = GridCoord(x, y);
        if (c.manhattanTo(origin) <= radius) {
          out.add(_idx(c));
        }
      }
    }
    return out;
  }

  /// Evaluates one Space Grunts discrete turn cycle:
  /// 1. Player step or breathe -> 2. Item pickup -> 3. Exit check ->
  /// 4. Mist patrol -> 5. Non-punitive Steadiness check -> 6. Radial FOV update.
  static LanternGridState step(LanternGridState state, GridDirection dir) {
    if (state.isTerminal) return state;

    final tiles = List<LanternTileKind>.from(state.tiles);
    var playerPos = state.playerPos;
    var lanternRadius = state.lanternRadius;
    var flare = false;
    var steadiness = state.steadiness;
    var anchors = state.anchorsCollected;
    var msg = '';

    if (dir == GridDirection.breatheInPlace) {
      flare = true;
      steadiness = math.min(state.maxSteadiness, steadiness + 3);
      msg = 'Focused breath: +3 Steadiness and wider lantern reach.';
    } else {
      final candidate = playerPos.moved(dir);
      if (!state.inBounds(candidate) ||
          tiles[_idx(candidate)] == LanternTileKind.stoneWall) {
        return state.copyWith(
          lastMessage: 'Stone edge ahead — choose an open path.',
        );
      }
      playerPos = candidate;
      final tileIndex = _idx(playerPos);
      final landed = tiles[tileIndex];
      if (landed == LanternTileKind.groundingAnchor) {
        tiles[tileIndex] = LanternTileKind.floor;
        anchors++;
        steadiness = math.min(state.maxSteadiness, steadiness + 2);
        msg = 'Grounding Anchor collected (+2 Steadiness).';
      } else if (landed == LanternTileKind.breathWell) {
        tiles[tileIndex] = LanternTileKind.floor;
        steadiness = math.min(state.maxSteadiness, steadiness + 5);
        msg = 'Breath Well restored +5 Steadiness.';
      } else if (landed == LanternTileKind.lanternSpark) {
        tiles[tileIndex] = LanternTileKind.floor;
        lanternRadius = math.min(4, lanternRadius + 1);
        msg = 'Lantern Spark widened your permanent light.';
      } else if (landed == LanternTileKind.sanctuaryBeacon) {
        final reachedVisible = _computeVisible(playerPos, lanternRadius);
        return state.copyWith(
          tiles: tiles,
          playerPos: playerPos,
          turnCount: state.turnCount + 1,
          anchorsCollected: anchors,
          lanternRadius: lanternRadius,
          visitedIndices: {...state.visitedIndices, ...reachedVisible},
          visibleIndices: reachedVisible,
          status: LanternWalkStatus.sanctuaryReached,
          lastMessage: 'Sanctuary Beacon reached with quiet clarity.',
        );
      } else {
        msg = 'Turn ${state.turnCount + 1}: stepped carefully.';
      }
    }

    // 4. Advance Mist Patrols deterministically
    final nextHazards = <MistPatrol>[];
    for (final h in state.hazards) {
      var nx = h.pos.x + h.dx;
      var ny = h.pos.y + h.dy;
      var ndx = h.dx;
      var ndy = h.dy;
      final nextCoord = GridCoord(nx, ny);
      if (!state.inBounds(nextCoord) ||
          tiles[_idx(nextCoord)] == LanternTileKind.stoneWall ||
          nextCoord == state.exitPos) {
        ndx = -ndx;
        ndy = -ndy;
        nx = h.pos.x;
        ny = h.pos.y;
      }
      final movedHazard = h.copyWith(
        pos: GridCoord(nx, ny),
        dx: ndx,
        dy: ndy,
      );
      nextHazards.add(movedHazard);

      if (movedHazard.pos == playerPos) {
        steadiness = math.max(0, steadiness - 4);
        msg = 'Urge mist brushed past (-4 Steadiness).';
      }
    }

    // 5. Non-punitive check
    final effectiveRadius = flare ? lanternRadius + 1 : lanternRadius;
    final visible = _computeVisible(playerPos, effectiveRadius);
    final visited = {...state.visitedIndices, ...visible};

    if (steadiness <= 0) {
      return state.copyWith(
        tiles: tiles,
        playerPos: playerPos,
        lanternRadius: lanternRadius,
        breathFlareActive: flare,
        steadiness: 0,
        turnCount: state.turnCount + 1,
        anchorsCollected: anchors,
        visitedIndices: visited,
        visibleIndices: visible,
        hazards: nextHazards,
        status: LanternWalkStatus.restedComplete,
        lastMessage: 'You paused beside a warm lantern to rest.',
      );
    }

    return state.copyWith(
      tiles: tiles,
      playerPos: playerPos,
      lanternRadius: lanternRadius,
      breathFlareActive: flare,
      steadiness: steadiness,
      turnCount: state.turnCount + 1,
      anchorsCollected: anchors,
      visitedIndices: visited,
      visibleIndices: visible,
      hazards: nextHazards,
      lastMessage: msg,
    );
  }
}
```

### 3.3 `lib/screens/lantern_walk_screen.dart`

```dart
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
                            Text(
                              'Steadiness ${grid.steadiness}/${grid.maxSteadiness}',
                              style: TextStyle(
                                color: scheme.tertiary,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Anchors ${grid.anchorsCollected} · Turn ${grid.turnCount}',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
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
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Semantics(
                              button: true,
                              label: 'Move West',
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(64, 48),
                                ),
                                onPressed: () => _step(GridDirection.west),
                                child: const Icon(Icons.arrow_back),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              button: true,
                              label: 'Breathe in place',
                              child: FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(84, 48),
                                ),
                                onPressed: () =>
                                    _step(GridDirection.breatheInPlace),
                                child: const Text('Breathe'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              button: true,
                              label: 'Move East',
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(64, 48),
                                ),
                                onPressed: () => _step(GridDirection.east),
                                child: const Icon(Icons.arrow_forward),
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
```

### 3.4 Wiring into `lib/screens/pet_trials_screen.dart`

1. Add import at top of `lib/screens/pet_trials_screen.dart`:
   ```dart
   import 'lantern_walk_screen.dart';
   ```
2. Inside `_buildLobby(RecoveryPet pet)`, right below `'Daily Scenario & Urge Trap Training'`:
   ```dart
   const SizedBox(height: 10),
   SizedBox(
     width: double.infinity,
     height: 48,
     child: OutlinedButton.icon(
       icon: const Icon(Icons.grid_on_outlined),
       label: const Text('Lantern Walk (7x7 Mindful Grid)'),
       onPressed: () => Navigator.push(
         context,
         AppMotion.pageRoute(
           context,
           builder: (_) => const LanternWalkScreen(),
         ),
       ),
     ),
   ),
   ```

### 3.5 `test/rea_phase6_lantern_walk_test.dart`

```dart
// test/rea_phase6_lantern_walk_test.dart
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
import 'package:recovery_for_all/features/game/domain/lantern_grid_rules.dart';
import 'package:recovery_for_all/features/game/domain/lantern_grid_state.dart';
import 'package:recovery_for_all/screens/lantern_walk_screen.dart';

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

  test('100 consecutive seeds always produce BFS-solvable 7x7 boards', () {
    for (var s = 1; s <= 100; s++) {
      final board = LanternGridRules.generate(s);
      expect(
        LanternGridRules.isReachable(board),
        isTrue,
        reason: 'Seed $s failed BFS reachability check',
      );
      expect(board.tiles[board.indexOf(board.exitPos)],
          LanternTileKind.sanctuaryBeacon);
    }
  });

  test('breatheInPlace restores steadiness and expands FOV cleanly', () {
    final initial = LanternGridRules.generate(42);
    final lowered = initial.copyWith(steadiness: 10);
    final next = LanternGridRules.step(lowered, GridDirection.breatheInPlace);

    expect(next.turnCount, 1);
    expect(next.steadiness, 13);
    expect(next.breathFlareActive, isTrue);
    expect(next.visibleIndices.length, greaterThan(initial.visibleIndices.length));
  });

  test('reaching zero steadiness ends gently as restedComplete', () {
    final board = LanternGridRules.generate(12).copyWith(
      playerPos: const GridCoord(0, 6),
      steadiness: 1,
      hazards: const [
        MistPatrol(id: 'm0', pos: GridCoord(0, 5), dx: 0, dy: 1),
      ],
    );
    final next = LanternGridRules.step(board, GridDirection.breatheInPlace);
    expect(next.steadiness, 0);
    expect(next.status, LanternWalkStatus.restedComplete);
    expect(next.isTerminal, isTrue);
  });

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('LanternWalkScreen renders & TalkBack controls exist at ${scale}x',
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
              child: const LanternWalkScreen(overrideSeed: 42),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('Move North'), findsOneWidget);
      expect(find.bySemanticsLabel('Breathe in place'), findsOneWidget);
      expect(find.bySemanticsLabel('Move South'), findsOneWidget);
    });
  }
}
```
