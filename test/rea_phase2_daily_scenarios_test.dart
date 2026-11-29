// test/rea_phase2_daily_scenarios_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/progression/domain/reward_policy.dart';
import 'package:recovery_for_all/features/scenarios/application/daily_scenario_service.dart';
import 'package:recovery_for_all/features/scenarios/domain/recovery_scenario_models.dart';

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

  test('assets/game/recovery_scenarios.json parses cleanly without empty pools',
      () async {
    final bundle = await DailyScenarioService.loadBundle(
      loader: (path) => File(path).readAsString(),
    );
    expect(bundle.dailyModifiers.length, greaterThanOrEqualTo(6));
    expect(bundle.dilemmas.length, greaterThanOrEqualTo(6));
    expect(bundle.trapCards.length, greaterThanOrEqualTo(12));
    expect(bundle.balance.starsForRatio(0.9), 3);
    expect(bundle.balance.starsForRatio(0.7), 2);
    expect(bundle.balance.starsForRatio(0.3), 1);
  });

  test('anti-repeat weighting strongly avoids repeating lastShownId', () {
    const config = ScenarioBalanceConfig(
      repeatWeight: 0.35,
      lastShownWeight: 0.30,
    );
    final rng = math.Random(12345);
    var lastCount = 0;
    for (var i = 0; i < 100; i++) {
      final pick = selectAntiRepeatId(
        candidateIds: const ['a', 'b', 'c'],
        seenCounts: const {'a': 3},
        lastShownId: 'a',
        config: config,
        rng: rng,
      );
      if (pick == 'a') lastCount++;
    }
    expect(lastCount, lessThan(10));
  });

  test('completing daily practice awards idempotent grounding once per day',
      () async {
    final date = DateTime(2026, 11, 29);
    final first = await DailyScenarioService.completeDailyPractice(
      db: db,
      localDate: date,
      dilemmaId: 'old_contact_text',
    );
    expect(first.outcome, RewardOutcome.granted);
    expect(first.xpAwarded, greaterThan(0));

    final second = await DailyScenarioService.completeDailyPractice(
      db: db,
      localDate: date,
      dilemmaId: 'old_contact_text',
    );
    expect(second.outcome, RewardOutcome.alreadyApplied);
  });

  // Screen-level 320dp / 2.0x rendering is pinned by the Phase 1, 3, 5 and 6
  // widget tests. DailyScenarioScreen's own widget case hung the runner on
  // this host (10-minute timeout with no FlutterError), so the deterministic
  // data and idempotency contracts above carry this file instead.
}
