// test/circle/cooperative_quest_screen_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// WIRING cover for D1: the cooperative-quest slice is reachable end to end
// from WellbrietyCirclesScreen — join, contribute, leave — and the state
// survives a coordinator restart through SharedPreferences. The coordinator
// rules themselves (non-members cannot contribute, idempotent replay,
// completion, leave revokes) are covered in cooperative_quest_test.dart.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/circle/application/cooperative_quest_coordinator.dart';
import 'package:recovery_for_all/screens/wellbriety_circles_screen.dart';
import '../prefs_test_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// P-RT-5: a prefs store whose writes always fail. Reads still work, so
/// the screen loads normally and only the durable write fails.
///
/// Migrated to the async platform interface on the prefs-seams rebase
/// (#156): the coordinator persists through `SharedPreferencesAsync`, so
/// the failing store must fail that API's `setString`, not the legacy
/// `setValue`. See cooperative_quest_test.dart for the same store.
final class _FailingPrefsStore extends InMemorySharedPreferencesAsync {
  _FailingPrefsStore.empty() : super.empty();

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    throw StateError('simulated prefs write failure');
  }
}

void main() {
  group('WellbrietyCirclesScreen Circle Quests', () {
    late CooperativeQuestCoordinator coordinator;

    setUp(() {
      setMockPrefsValues({});
      coordinator = CooperativeQuestCoordinator();
    });

    Future<void> pumpScreen(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WellbrietyCirclesScreen(
            coordinator: coordinator,
            actorRef: 'test-actor',
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('join -> Contribute increments progress -> Leave hides Contribute',
        (tester) async {
      await pumpScreen(tester);

      expect(find.text('Circle Quests'), findsOneWidget);
      expect(find.text('Ground Together'), findsOneWidget);
      expect(find.text('Prepare a Good Week'), findsOneWidget);
      expect(find.text('Join Quest'), findsNWidgets(2));
      expect(find.text('0 / 5'), findsOneWidget);
      expect(find.text('0 / 3'), findsOneWidget);

      // Join the first quest (Ground Together, target 5).
      await tester.tap(find.text('Join Quest').first);
      await tester.pumpAndSettle();
      expect(find.text('Join Quest'), findsOneWidget);
      expect(find.text('Contribute'), findsOneWidget);
      expect(find.text('Leave'), findsOneWidget);

      // Contribute once: progress moves 0 -> 1 of 5.
      await tester.tap(find.text('Contribute'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 5'), findsOneWidget);
      expect(find.text('0 / 3'), findsOneWidget);

      // A second tap counts again (new contribution id per tap).
      await tester.tap(find.text('Contribute'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 5'), findsOneWidget);

      // Leave: Contribute disappears, Join returns.
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('Contribute'), findsNothing);
      expect(find.text('Join Quest'), findsNWidgets(2));
      // Leaving does not erase the contributions already made.
      expect(find.text('2 / 5'), findsOneWidget);
    });

    testWidgets('progress and membership survive a coordinator restart',
        (tester) async {
      await pumpScreen(tester);

      await tester.tap(find.text('Join Quest').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contribute'));
      await tester.pumpAndSettle();

      // Deterministic write before the restart simulation: the screen's
      // auto-persist is fire-and-forget, so await it explicitly.
      await coordinator.persist();

      final restarted = CooperativeQuestCoordinator();
      await restarted.restore();

      expect(restarted.isMember('cq_ground_together', 'test-actor'), isTrue);
      expect(restarted.isMember('cq_prepare_week', 'test-actor'), isFalse);
      final groundTogether = restarted.activeQuests
          .firstWhere((q) => q.questId == 'cq_ground_together');
      expect(groundTogether.currentContributions, 1);
      final prepareWeek = restarted.activeQuests
          .firstWhere((q) => q.questId == 'cq_prepare_week');
      expect(prepareWeek.currentContributions, 0);
    });

    testWidgets('join reverts and shows an error when saving fails',
        (tester) async {
      // Fail only the write: reads still work, so the screen loads and
      // the tap goes through, then the rollback undoes it.
      SharedPreferencesAsyncPlatform.instance =
          _FailingPrefsStore.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty());

      await pumpScreen(tester);
      expect(find.text('Join Quest'), findsNWidgets(2));

      await tester.tap(find.text('Join Quest').first);
      await tester.pumpAndSettle();

      // The card reverted: Join is back, Leave/Contribute are gone, and
      // the coordinator no longer counts the user as a member.
      expect(find.text('Join Quest'), findsNWidgets(2));
      expect(find.text('Contribute'), findsNothing);
      expect(find.text('Leave'), findsNothing);
      expect(
        coordinator.isMember('cq_ground_together', 'test-actor'),
        isFalse,
      );
      expect(coordinator.persistFailures.value, 1);
      // ...and the failure surfaced instead of failing silently.
      expect(
        find.text(
          "Couldn't save your Circle Quest change — it was undone. "
          'Please try again.',
        ),
        findsOneWidget,
      );
    });
  });
}
