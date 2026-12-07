// test/rea_phase5_resilience_vignettes_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/providers.dart' show databaseProvider;
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/progression/domain/reward_policy.dart';
import 'package:recovery_for_all/features/vignettes/application/resilience_modifier_service.dart';
import 'package:recovery_for_all/features/vignettes/data/vignette_catalog.dart';
import 'package:recovery_for_all/features/vignettes/domain/resilience_check_models.dart';
import 'package:recovery_for_all/screens/story_vignette_screen.dart';

import 'bounded_pump.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // P20 (PR #127): the vignette screen's load path reads the SOS
    // settings out of secure storage
    // (`ResilienceModifierService.buildContext` ->
    // `EncryptedWorksheetService.loadRelapsePlan` ->
    // `SosNotificationService.getStoredSettings` -> three sequential
    // `FlutterSecureStorage.read()` calls). The unmocked platform
    // channel never settles under FakeAsync, so the loader spins and
    // the screen never renders. Same in-memory mock the P22 test uses
    // (see `test/sos_secure_storage_test.dart` setUp).
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('evaluateResilienceCheck is deterministic and Advantage picks higher',
      () {
    const mods = [
      ResilienceModifierItem(label: 'Path', bonus: 2),
      ResilienceModifierItem(label: 'Plan', bonus: 2),
    ];
    final single = evaluateResilienceCheck(
      seed: 99,
      targetDc: 13,
      modifiers: mods,
      hasAdvantage: false,
    );
    final adv = evaluateResilienceCheck(
      seed: 99,
      targetDc: 13,
      modifiers: mods,
      hasAdvantage: true,
    );
    expect(adv.dieAdvantage, isNotNull);
    expect(adv.chosenDie, greaterThanOrEqualTo(single.chosenDie));
    expect(adv.total, adv.chosenDie + 4);
  });

  test('resolvePathwayKey selects accurate pathway overlay keys', () {
    expect(VignetteCatalog.resolvePathwayKey('SMART Recovery'), 'smart');
    expect(VignetteCatalog.resolvePathwayKey('12 Step / AA'), '12_step');
    expect(VignetteCatalog.resolvePathwayKey('Harm Reduction'), 'harm_reduction');
    expect(VignetteCatalog.resolvePathwayKey('Wellbriety'), 'wellbriety');
    expect(VignetteCatalog.resolvePathwayKey('Custom'), 'general');
  });

  test('Sanctuary Rest restores runes and vignette logs idempotent grounding',
      () async {
    expect(await ResilienceModifierService.loadRunes(), 2);
    expect(await ResilienceModifierService.consumeRune(), 1);
    expect(
      await ResilienceModifierService.restoreRunesViaSanctuaryRest(),
      2,
    );

    final day = DateTime(2026, 11, 29);
    final first = await ResilienceModifierService.recordVignetteCompletion(
      db,
      vignetteId: 'vig_station_rain',
      localDate: day,
    );
    expect(first.outcome, RewardOutcome.granted);

    final second = await ResilienceModifierService.recordVignetteCompletion(
      db,
      vignetteId: 'vig_station_rain',
      localDate: day,
    );
    expect(second.outcome, RewardOutcome.alreadyApplied);
  });

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('StoryVignetteScreen renders cleanly at ${scale}x',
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
              child: const StoryVignetteScreen(overrideSeed: 42),
            ),
          ),
        ),
      );
      // Bounded pump, NOT pumpAndSettle (P16): StoryVignetteScreen mounts
      // AppScreenLoader while loading; its pulse/shimmer repeat forever.
      await pumpUntil(
        tester,
        () => find.text('Resilience Vignettes').evaluate().isNotEmpty,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Resilience Vignettes'), findsOneWidget);
      expect(find.text('Sanctuary Rest'), findsOneWidget);
    });
  }
}
