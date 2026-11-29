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
