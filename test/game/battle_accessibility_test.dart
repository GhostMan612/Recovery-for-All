// test/game/battle_accessibility_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/game/data/battle_catalog.dart';
import 'package:recovery_for_all/features/game/domain/battle_action.dart';
import 'package:recovery_for_all/features/game/domain/battle_state.dart';
import 'package:recovery_for_all/screens/pet_trials_screen.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/themed_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  RecoveryDatabase? previousDb;
  late ProviderContainer container;

  BattleState _battleState() {
    return BattleState(
      sessionId: 'test_a11y',
      seed: 42,
      turnNumber: 3,
      phase: BattlePhase.playerTurn,
      difficulty: BattleDifficulty.standard,
      resolve: 45,
      maxResolve: 50,
      focus: 4,
      maxFocus: 5,
      shieldActive: true,
      monster: BattleCatalog.cravingWraith,
      battleLog: const [
        'Grounding Shield raised.',
        'Craving Wraith deals 4 damage.',
      ],
    );
  }

  setUp(() async {
    // Restore the battle as the active session so the screen renders its
    // battle view, not the lobby, and skip the first-run tutorial sheet.
    SharedPreferences.setMockInitialValues({
      'seen_trials_tutorial': true,
      'pet_trials_active_session_v1': jsonEncode(_battleState().toJson()),
    });

    db = RecoveryDatabase.forTesting(NativeDatabase.memory() as QueryExecutor);
    previousDb = RecoveryPetService.database;
    RecoveryPetService.bindDatabase(db);
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.upsertPet(RecoveryPetRow(
      id: 'active_pet',
      name: 'Ash',
      speciesOrStyle: 'wolf',
      energy: 100,
      bond: 10,
      mood: 'content',
      sparks: 0,
      unlockedItems: '[]',
      equippedOutfit: '[]',
      lastFedAt: now,
      createdAt: now,
      equippedSlotsJson: '[]',
      pathLevel: 1,
      pathXp: 0,
    ));
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
  });

  tearDown(() async {
    RecoveryPetService.bindDatabase(previousDb);
    try {
      await db.close();
    } on Object {
      // Already closed by the test body.
    }
  });

  /// Pumps the REAL [PetTrialsScreen] — the monster card, Resolve/Focus
  /// status rows, battle log and ability buttons — at [scale] on a
  /// phone-sized surface. Bounded pumps only: `_breath.repeat()` never
  /// settles, so `pumpAndSettle` would time out.
  Future<void> _pumpBattleAt(
    WidgetTester tester,
    Size size,
    double scale,
  ) async {
    tester.view.physicalSize = size * 3.0;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppColors.themeDataFor(
              const ThemePreference(), Brightness.dark),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const PetTrialsScreen(),
          ),
        ),
      ),
    );
    // Flush the async session restore + metaprogression load.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  group('WO-1B — Combat Engine Accessibility & Ergonomics', () {
    test('All standard battle actions provide non-empty accessibility descriptions', () {
      for (final action in BattleAction.standardDeck) {
        expect(action.name, isNotEmpty);
        expect(action.description, isNotEmpty);
        expect(action.focusCost, greaterThanOrEqualTo(0));
      }
    });

    test('Quiet mode provides non-combat reflection alternatives', () {
      final quietActions = BattleCatalog.actionsForSession(isQuietMode: true);
      expect(quietActions.any((a) => a.isReflection), isTrue);
      expect(quietActions.any((a) => a.isEscape), isTrue);
      expect(quietActions.every((a) => a.minDamage == 0 && a.maxDamage == 0), isTrue);
    });

    testWidgets('Reduced motion environment is detected and respected', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (context) {
                final reduced = appReduceMotion(context);
                return Text('Reduced: $reduced');
              },
            ),
          ),
        ),
      );

      expect(find.text('Reduced: true'), findsOneWidget);
    });

    // Pumps the REAL battle screen, not bare Text widgets: the old version
    // of this test built `Text('Focus: 4/5')` by hand, so a RenderFlex
    // overflow in the actual monster card, status rows, or ability Wrap
    // passed the suite while breaking on a real phone. The screen's battle
    // column is scrollable (see `_buildBattle`) precisely so this holds.
    group('battle status at real text scales (real PetTrialsScreen)', () {
      const cases = <(Size, double)>[
        (Size(411, 731), 1.0),
        (Size(411, 731), 1.5),
        (Size(411, 731), 2.0),
        (Size(320, 568), 1.0),
      ];
      for (final entry in cases) {
        final (size, scale) = entry;
        testWidgets('${size.width.toInt()}x${size.height.toInt()} at ${scale}x text',
            (tester) async {
          await _pumpBattleAt(tester, size, scale);

          // The real status widgets, with their real strings.
          expect(find.text('Craving Wraith'), findsOneWidget);
          expect(find.text('40 / 40 HP'), findsOneWidget);
          expect(find.text('45 / 50'), findsOneWidget);
          expect(find.text('Focus'), findsOneWidget);
          expect(find.text('Grounding Shield raised.'), findsOneWidget);
          expect(tester.takeException(), isNull,
              reason: 'real battle status must not overflow at '
                  '${size.width.toInt()}dp / ${scale}x');
        });
      }
    });
  });
}
