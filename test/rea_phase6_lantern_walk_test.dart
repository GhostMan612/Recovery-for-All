// test/rea_phase6_lantern_walk_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/providers.dart' show databaseProvider;
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/game/domain/lantern_grid_rules.dart';
import 'package:recovery_for_all/features/game/domain/lantern_grid_state.dart';
import 'package:recovery_for_all/screens/lantern_walk_screen.dart';
import 'package:recovery_for_all/widgets/app_primitives.dart';

import 'bounded_pump.dart';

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
      // Bounded pump, NOT pumpAndSettle (P16): LanternWalkScreen mounts
      // AppScreenLoader while loading; its pulse/shimmer repeat forever.
      // Wait for the loader to unmount rather than for a title — this test
      // asserts on the semantics tree, not on visible text.
      await pumpUntil(
        tester,
        () => find.byType(AppScreenLoader).evaluate().isEmpty,
      );
      expect(tester.takeException(), isNull);
      // find.bySemanticsLabel reads renderObject.debugSemantics, not the real
      // semantics tree. Walk the same root flutter_test itself uses instead.
      final handle = tester.ensureSemantics();
      try {
        final labels = <String>[];
        bool walk(SemanticsNode node) {
          if (node.label.isNotEmpty) labels.add(node.label);
          node.visitChildren(walk);
          return true;
        }

        for (final renderView in tester.binding.renderViews) {
          walk(renderView.owner!.semanticsOwner!.rootSemanticsNode!);
        }
        expect(labels, contains('Move North'));
        expect(labels, contains('Breathe in place'));
        expect(labels, contains('Move South'));
      } finally {
        handle.dispose();
      }
    });
  }
}
