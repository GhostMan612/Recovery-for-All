// test/spark_cap_single_ledger_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// M4: the 150/day Spark cap is enforced by ONE ledger — the Drift
// `pet_events` sum — shared by the coordinator path and the direct
// `RecoveryPetService.log*` path. Previously the pet service kept a
// separate SharedPreferences string (`recovery_pet_earn_day_v1`) that
// coordinator grants never touched, so each path could pay 150/day.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/progression/application/recovery_action_coordinator.dart';
import 'package:recovery_for_all/features/progression/domain/recovery_action.dart';
import 'package:recovery_for_all/features/progression/domain/reward_policy.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prefs_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() async {
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
    setMockPrefsValues({});
  });

  tearDown(() async {
    await db.close();
  });

  Future<RewardResult> coordinatorJournal(
    RecoveryActionCoordinator coordinator,
    String eventId,
  ) {
    return coordinator.processAction(RecoveryAction(
      eventId: eventId,
      actionType: RecoveryActionType.journal,
      createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
      origin: ActionOrigin.localUi,
    ));
  }

  test('coordinator grants then direct log* grants cap at 150 in one day',
      () async {
    await RecoveryPetService.ensureHatched();
    final coordinator = RecoveryActionCoordinator(database: db);

    // Coordinator's own sub-cap is 60 (RewardPolicy.dailySparkCap):
    // 6 journal grants x 10 Sparks.
    var coordinatorSparks = 0;
    for (var i = 0; i < 6; i++) {
      final r = await coordinatorJournal(coordinator, 'm4_journal_$i');
      coordinatorSparks += r.sparksAwarded;
    }
    expect(coordinatorSparks, 60);
    expect(await RecoveryPetService.earnedToday(), 60,
        reason: 'coordinator grants must be visible to the pet service');

    // Direct path fills only what remains of the single 150 allowance:
    // 11 groundings x 8 = 88 (60 + 88 = 148), the 12th grants the last 2.
    for (var i = 0; i < 11; i++) {
      await RecoveryPetService.logGrounding();
    }
    expect(await RecoveryPetService.earnedToday(), 148);
    final pet = await RecoveryPetService.logGrounding();
    expect(pet.sparks, 150);
    expect(await RecoveryPetService.earnedToday(), 150);

    // Both paths now taper to zero for the rest of the day.
    final afterDirect = await RecoveryPetService.logGratitude();
    expect(afterDirect.sparks, 150,
        reason: 'direct path must see the coordinator grants in the ledger');
    final afterCoordinator =
        await coordinatorJournal(coordinator, 'm4_journal_capped');
    expect(afterCoordinator.outcome, RewardOutcome.granted);
    expect(afterCoordinator.sparksAwarded, 0,
        reason: 'coordinator must see the direct grants in the ledger');
    expect(await RecoveryPetService.earnedToday(), 150);
  });

  test('direct log* grants first, coordinator grants then taper at 150',
      () async {
    await RecoveryPetService.ensureHatched();

    // 18 groundings x 8 = 144, the 19th grants the last 6.
    for (var i = 0; i < 19; i++) {
      await RecoveryPetService.logGrounding();
    }
    expect(await RecoveryPetService.earnedToday(), 150);

    final coordinator = RecoveryActionCoordinator(database: db);
    final r = await coordinatorJournal(coordinator, 'm4_journal_after_cap');
    expect(r.outcome, RewardOutcome.granted);
    expect(r.sparksAwarded, 0,
        reason: 'a full shared ledger leaves nothing for the coordinator');
    expect(await RecoveryPetService.earnedToday(), 150);
  });

  test('pre-M4 prefs earn-day balance migrates into the Drift ledger',
      () async {
    await RecoveryPetService.ensureHatched();
    // A pre-M4 build left today's total in the retired prefs ledger
    // with no matching Drift row (e.g. granted while no DB was bound).
    final now = DateTime.now();
    final dayKey = '${now.year}-${now.month}-${now.day}';
    final prefs = SharedPreferencesAsync();
    await prefs.setString('recovery_pet_earn_day_v1', '$dayKey:40');

    expect(await RecoveryPetService.earnedToday(), 40,
        reason: 'the legacy balance must count toward today\'s cap');
    expect(await prefs.getString('recovery_pet_earn_day_v1'), isNull,
        reason: 'migration removes the legacy key once carried over');
    expect(await RecoveryPetService.earnedToday(), 40,
        reason: 'migration is idempotent — no double-count on re-read');

    // The carried-over balance consumes allowance on the next grant.
    final pet = await RecoveryPetService.logGrounding(); // asks 8
    expect(pet.sparks, 8);
    expect(await RecoveryPetService.earnedToday(), 48);
  });

  test('legacy balance already in Drift is not double-counted', () async {
    await RecoveryPetService.ensureHatched();
    await db.addPetEvent(PetEventRow(
      id: 'pet_event_seed_legacy_40',
      petId: RecoveryPetService.defaultPetId,
      eventType: 'grounding',
      sparksDelta: 40,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    ));
    final now = DateTime.now();
    final dayKey = '${now.year}-${now.month}-${now.day}';
    final prefs = SharedPreferencesAsync();
    await prefs.setString('recovery_pet_earn_day_v1', '$dayKey:40');

    expect(await RecoveryPetService.earnedToday(), 40,
        reason: 'the balance is already in Drift — no carry-over event');
    expect(await prefs.getString('recovery_pet_earn_day_v1'), isNull,
        reason: 'migration removes the legacy key once reconciled');
  });

  test('coordinator-first action after upgrade sees the migrated legacy balance',
      () async {
    await RecoveryPetService.ensureHatched();
    // A pre-M4 build left today's total in the retired prefs ledger
    // with no matching Drift row — and this session's FIRST grant goes
    // through the coordinator, which sums Drift directly and never
    // called the pet-service cap read that runs the migration.
    final now = DateTime.now();
    final dayKey = '${now.year}-${now.month}-${now.day}';
    // Seeded through the async store: `migrateLegacyEarnDayLedger`
    // reads via SharedPreferencesAsync (P26), and the two APIs do NOT
    // share an in-memory store in tests (see prefs_test_helper.dart).
    // On device they share platform storage, so a pre-M4 legacy write
    // is still visible to the async read there.
    final prefs = SharedPreferencesAsync();
    await prefs.setString('recovery_pet_earn_day_v1', '$dayKey:55');

    final coordinator = RecoveryActionCoordinator(database: db);
    final r = await coordinatorJournal(coordinator, 'm4_journal_first_after_upgrade');
    expect(r.outcome, RewardOutcome.granted);
    expect(
      r.sparksAwarded,
      5,
      reason: 'coordinator sub-cap 60 minus the 55 migrated legacy '
          'sparks leaves 5 — without the migration the grant pays 10 '
          'and the day over-grants',
    );
    expect(await RecoveryPetService.earnedToday(), 60,
        reason: 'the migrated 55 plus the 5 granted fill the sub-cap');
    expect(await prefs.getString('recovery_pet_earn_day_v1'), isNull,
        reason: 'migration removes the legacy key once carried over');
  });

  test('a stale pre-M4 prefs earn-day value is dropped, not carried over',
      () async {
    await RecoveryPetService.ensureHatched();
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final dayKey = '${yesterday.year}-${yesterday.month}-${yesterday.day}';
    final prefs = SharedPreferencesAsync();
    await prefs.setString('recovery_pet_earn_day_v1', '$dayKey:140');

    expect(await RecoveryPetService.earnedToday(), 0,
        reason: 'yesterday\'s allowance must not consume today\'s cap');
    expect(await prefs.getString('recovery_pet_earn_day_v1'), isNull,
        reason: 'migration removes the stale legacy key');
  });
}
