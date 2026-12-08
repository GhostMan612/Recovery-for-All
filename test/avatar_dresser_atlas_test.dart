// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/avatar_dresser_atlas_test.dart
//
// U10: the dresser grid renders the atlas cell where
// `DresserCosmeticAtlasConfig` covers the item, and keeps the vector
// `CosmeticIconPainter` everywhere else. The atlas holds 16 of the 102
// catalog items; the other 86 are not atlas cells, so the test pins the
// wiring on both sides of the boundary (one covered item, one uncovered
// item, plus a sweep over whatever the body grid has built).

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/avatar_dresser_screen.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/cosmetic_icon_painter.dart';
import 'package:recovery_for_all/widgets/game_sprite_stage.dart';

import 'prefs_test_helper.dart';

/// 360dp wide — the width the dresser text-scale tests assume, and narrow
/// enough that a clipping bug cannot hide. (See
/// `avatar_dresser_text_scale_test.dart`.)
const Size _phone = Size(360, 640);

RecoveryPet _testPet({int sparks = 120, String name = 'Ash'}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return RecoveryPetService.petFromRow(
    RecoveryPetRow(
      id: 'active_pet',
      name: name,
      speciesOrStyle: 'wolf',
      energy: 80,
      bond: 40,
      mood: 'content',
      sparks: sparks,
      unlockedItems: '[]',
      equippedOutfit: '[]',
      lastFedAt: now,
      createdAt: now,
      equippedSlotsJson: '[]',
      pathLevel: 1,
      pathXp: 0,
    ),
  );
}

Finder _atlasCellFor(String itemId) => find.byWidgetPredicate(
  (w) =>
      w is GameSpriteStage &&
      w.assetPath == DresserCosmeticAtlasConfig.asset &&
      w.startFrame == DresserCosmeticAtlasConfig.cosmeticIds.indexOf(itemId),
);

Finder _painterCellFor(String itemId) => find.byWidgetPredicate(
  (w) =>
      w is CustomPaint &&
      w.painter is CosmeticIconPainter &&
      (w.painter as CosmeticIconPainter).itemId == itemId,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  RecoveryDatabase? previousDb;

  setUp(() async {
    db = RecoveryDatabase.forTesting(NativeDatabase.memory() as QueryExecutor);
    previousDb = RecoveryPetService.database;
    RecoveryPetService.bindDatabase(db);
    setMockPrefsValues({});
  });

  tearDown(() async {
    RecoveryPetService.bindDatabase(previousDb);
    try {
      await db.close();
    } on Object {
      // Already closed by a test body.
    }
  });

  Future<void> pumpDresser(WidgetTester tester) async {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AvatarDresserScreen(initialPet: _testPet())),
    );
    // NOT pumpAndSettle: `AvatarVisualLayer` runs a continuous animation, so
    // there is no settled frame. Bounded pumps are enough — the grid builds
    // on the first frame.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  group('dresser atlas wiring (U10)', () {
    testWidgets(
      'an atlas-covered item renders the atlas cell, an uncovered item '
      'keeps the vector painter',
      (tester) async {
        await pumpDresser(tester);

        // Each assertion immediately after its own ensureVisible: the grid
        // builds cells lazily, and scrolling for one item can dispose the
        // other.
        await tester.ensureVisible(find.text('Soft Glow'));
        await tester.pump();
        expect(
          _atlasCellFor('body_soft_glow'),
          findsOneWidget,
          reason:
              'body_soft_glow is atlas cell 0 — the grid must render '
              'it from the atlas, not the painter',
        );

        await tester.ensureVisible(find.text('Moss Form'));
        await tester.pump();
        expect(
          _painterCellFor('body_moss'),
          findsOneWidget,
          reason:
              'body_moss is NOT in the atlas — the grid must keep its '
              'vector painter',
        );
        expect(_atlasCellFor('body_moss'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('every built body cell uses the art source its item belongs '
        'to', (tester) async {
      await pumpDresser(tester);
      // Both rows must be built at assertion time; the grid is lazy, so
      // bring each into view (row 1 and row 2 share the viewport).
      await tester.ensureVisible(find.text('Moss Form'));
      await tester.ensureVisible(find.text('Soft Glow'));
      await tester.pump();

      // The body tab's grid only: the header's AvatarVisualLayer also
      // hosts GameSpriteStage widgets, and the adjacent skin tab may be
      // built too.
      final grid = find.ancestor(
        of: find.text('Soft Glow'),
        matching: find.byType(GridView),
      );
      expect(grid, findsOneWidget);

      // The atlas loads asynchronously (bundle read + image decode) and
      // until it lands each atlas cell shows its vector-painter fallback
      // — so a sweep run on the first frames would read every atlas
      // cell as a painter cell. Give the load real async time to land
      // (bounded: the assertions below still fail loudly if it never
      // does) before asking which art source each built cell uses.
      for (var i = 0; i < 20; i++) {
        final coveredPainters = tester.widgetList<CustomPaint>(
          find.descendant(
            of: grid,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  w.painter is CosmeticIconPainter &&
                  DresserCosmeticAtlasConfig.cosmeticIds.contains(
                    (w.painter as CosmeticIconPainter).itemId,
                  ),
            ),
          ),
        );
        if (coveredPainters.isEmpty) break;
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pump();
      }

      final stages = tester.widgetList<GameSpriteStage>(
        find.descendant(of: grid, matching: find.byType(GameSpriteStage)),
      );
      expect(
        stages,
        isNotEmpty,
        reason: 'the body tab holds atlas-covered items',
      );
      for (final stage in stages) {
        expect(stage.assetPath, DresserCosmeticAtlasConfig.asset);
        expect(
          stage.startFrame,
          inInclusiveRange(0, 15),
          reason: 'a grid atlas cell must point at a real atlas frame',
        );
        expect(
          stage.frameCount,
          1,
          reason:
              'a dresser icon is a single static cell, not an '
              'animation',
        );
      }

      final painters = tester.widgetList<CustomPaint>(
        find.descendant(
          of: grid,
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is CosmeticIconPainter,
          ),
        ),
      );
      expect(
        painters,
        isNotEmpty,
        reason: 'the body tab holds items the atlas does not cover',
      );
      for (final cell in painters) {
        final id = (cell.painter as CosmeticIconPainter).itemId;
        expect(
          DresserCosmeticAtlasConfig.cosmeticIds.contains(id),
          isFalse,
          reason:
              '$id IS in the atlas — it must render the atlas cell, '
              'not the painter',
        );
      }
      expect(tester.takeException(), isNull);
    });
  });
}
