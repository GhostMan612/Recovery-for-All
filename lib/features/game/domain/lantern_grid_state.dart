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
