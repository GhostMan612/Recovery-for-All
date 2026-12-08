// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/raid_boss_card_test.dart
//
// U10: the raid card flashes + shakes on a damage strike, and stays still
// under reduce-motion (HP still updates). A strike arrives as a new
// [ActiveRaid] with lower HP — the same way the dashboard rebuilds the card
// after `RaidService.dealDamage` — so the tests re-pump the card with a
// lower-HP raid rather than tapping the button (the button's `onStrike` is
// the dashboard's sheet, not the damage itself).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/services/raid_service.dart';
import 'package:recovery_for_all/widgets/raid_boss_card.dart';

ActiveRaid _raid({required int hp, String id = 'raid_test'}) {
  return ActiveRaid(
    id: id,
    bossName: 'Test Boss',
    maxHp: 1000,
    currentHp: hp,
    endTime: DateTime.now().millisecondsSinceEpoch + 3600000,
    userContribution: 0,
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  ActiveRaid raid, {
  bool reduceMotion = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(body: RaidBossCard(raid: raid)),
      ),
    ),
  );
  await tester.pump();
}

/// The hit shake: the card's own [Transform] displaced horizontally.
Finder _shakenCard() => find.byWidgetPredicate(
  (w) => w is Transform && w.transform.getTranslation().x != 0.0,
);

/// The hit flash overlay, keyed in the implementation so the test finds
/// the flash itself — the card's tree also holds framework
/// `IgnorePointer`s (`ignoring: false`) at rest, so `find.byType` would
/// count widgets the card never added.
Finder _hitFlash() => find.byKey(const ValueKey('raidBossHitFlash'));

void main() {
  group('raid boss card hit feedback (U10)', () {
    testWidgets('shows HP and the strike button', (tester) async {
      await _pumpCard(tester, _raid(hp: 1000));
      expect(find.text('1000/1000 HP'), findsOneWidget);
      expect(
        find.text('Strike Boss (+${RaidService.strikeDamage} DMG)'),
        findsOneWidget,
      );
      expect(_shakenCard(), findsNothing);
      expect(_hitFlash(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a damage strike shakes the card and flashes, then settles', (
      tester,
    ) async {
      await _pumpCard(tester, _raid(hp: 1000));
      await _pumpCard(tester, _raid(hp: 950));
      // 40 ms into the 320 ms hit: sin(pi/2) peak of the damped shake.
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        _shakenCard(),
        findsOneWidget,
        reason: 'a strike that drops HP must shake the card',
      );
      expect(
        _hitFlash(),
        findsOneWidget,
        reason: 'a strike that drops HP must flash the card',
      );
      // Past the end of the hit the card is back to exactly the old tree.
      await tester.pump(const Duration(milliseconds: 400));
      expect(_shakenCard(), findsNothing);
      expect(_hitFlash(), findsNothing);
      expect(find.text('950/1000 HP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no shake or flash under reduce-motion, HP still updates', (
      tester,
    ) async {
      await _pumpCard(tester, _raid(hp: 1000), reduceMotion: true);
      await _pumpCard(tester, _raid(hp: 950), reduceMotion: true);
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        _shakenCard(),
        findsNothing,
        reason: 'reduce-motion must suppress the hit shake',
      );
      expect(
        _hitFlash(),
        findsNothing,
        reason: 'reduce-motion must suppress the hit flash',
      );
      expect(find.text('950/1000 HP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a fresh full-HP raid does not shake', (tester) async {
      await _pumpCard(tester, _raid(hp: 500));
      await _pumpCard(tester, _raid(hp: 1000, id: 'raid_test_2'));
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        _shakenCard(),
        findsNothing,
        reason:
            'only damage shakes the card — a new raid at full HP '
            'must not',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
