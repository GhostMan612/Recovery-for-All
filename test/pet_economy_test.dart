// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Host tests for the Sparks economy laws (pet-store-rules.md):
// daily cap tapering, walk sub-cap, milestone cap-exemption, and the
// compassionate idle decay that makes Resting/Napping reachable.
// R28: Now tests use Drift NativeDatabase.memory for atomic pet state.

import 'dart:convert';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() async {
    db = RecoveryDatabase.forTesting(NativeDatabase.memory() as QueryExecutor);
    RecoveryPetService.bindDatabase(db);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await db.close();
  });

  group('decayedEnergy (pure math)', () {
    final now = DateTime(2026, 8, 25, 12, 0);
    int ms(DateTime d) => d.millisecondsSinceEpoch;

    test('energy at or below the floor never decays further', () {
      expect(
        RecoveryPetService.decayedEnergy(
            RecoveryPetService.restingFloor,
            ms(now.subtract(const Duration(days: 30))),
            now),
        RecoveryPetService.restingFloor,
      );
    });

    test('within the 48 h grace period nothing decays', () {
      expect(
        RecoveryPetService.decayedEnergy(
            100, ms(now.subtract(const Duration(hours: 47))), now),
        100,
      );
      expect(
        RecoveryPetService.decayedEnergy(
            100, ms(now.subtract(const Duration(hours: 48))), now),
        100,
      );
    });

    test('decay starts a full day after grace (4/day)', () {
      // 72 h idle → 1 decay day.
      expect(
        RecoveryPetService.decayedEnergy(
            100, ms(now.subtract(const Duration(hours: 72))), now),
        96,
      );
      // 71 h → not yet a full post-grace day.
      expect(
        RecoveryPetService.decayedEnergy(
            100, ms(now.subtract(const Duration(hours: 71))), now),
        100,
      );
    });

    test('long abandonment floors at rest — never zero, never death', () {
      expect(
        RecoveryPetService.decayedEnergy(
            100, ms(now.subtract(const Duration(days: 30))), now),
        RecoveryPetService.restingFloor,
      );
      expect(
        RecoveryPetService.restingFloor,
        lessThan(25),
        reason: 'floor must sit inside the resting zone (< 25)',
      );
    });
  });

group('ensureHatched idle decay (Drift-backed)', () {
    Future<void> seedPet({
      required int energy,
      required DateTime lastFedAt,
    }) async {
      // Seed via Drift (R28: Drift is now source of truth)
      final pet = RecoveryPet(
        id: 'active_pet',
        name: 'Kin',
        energy: energy,
        bond: 40,
        mood: PetMoodX.neutral,
        sparks: 77,
        unlockedItems: ['starter_glow'],
        equippedOutfit: 'default',
        equippedSlots: <String, String>{},
        speciesId: 'ember_kit',
        lastFedAt: lastFedAt.millisecondsSinceEpoch,
        createdAt: lastFedAt.millisecondsSinceEpoch,
        pathLevel: 1,
        pathXp: 0,
      );
      // Manually upsert to Drift (bypassing service to set specific state)
      await RecoveryPetService.database!.upsertPet(
        RecoveryPetService.rowFromPet(pet),
      );
    }

    test('a week of quiet days winds the companion down', () async {
      await seedPet(
          energy: 60,
          lastFedAt:
              DateTime.now().subtract(const Duration(days: 7)));
      final pet = await RecoveryPetService.ensureHatched();
      // 7 days idle → 5 post-grace decay days → 60 − 20 = 40.
      expect(pet.energy, 40);
      expect(pet.isResting, isFalse);
      expect(pet.bond, 40, reason: 'Bond never decays');
      expect(pet.sparks, 77, reason: 'Sparks never decay');

      // Decay persists in Drift so every surface agrees.
      final row = await db.getPet('active_pet');
      expect(row!.energy, 0.4); // DB stores 0.0-1.0 scale
    });

    test('long absence reaches Resting — glad you are back', () async {
      await seedPet(
          energy: 40,
          lastFedAt:
              DateTime.now().subtract(const Duration(days: 12)));
      final pet = await RecoveryPetService.ensureHatched();
      // 12 days idle would be 40 − 40 → floored at 20 (resting zone).
      expect(pet.energy, RecoveryPetService.restingFloor);
      expect(pet.isResting, isTrue);
      expect(pet.mood, PetMoodX.neutral,
          reason: 'tone law: resting, never sad');
    });

    test('recent interaction leaves the pet untouched', () async {
      await seedPet(
          energy: 90,
          lastFedAt:
              DateTime.now().subtract(const Duration(hours: 10)));
      final pet = await RecoveryPetService.ensureHatched();
      expect(pet.energy, 90);
    });
  });

  group('Sparks daily cap (store-rule #1)', () {
    setUp(() async {
      // Ensure fresh pet for each test
      await db.deleteAllPetData();
    });

    test('capped streams taper at 150 across a day of care', () async {
      final pet0 = await RecoveryPetService.ensureHatched();
      expect(pet0.sparks, 0);

      // Two walks pay in full (2 × 15) — and are CAP-EXEMPT.
      await RecoveryPetService.logWalk(requireVerification: false);
      await RecoveryPetService.logWalk(requireVerification: false);
      var pet = await RecoveryPetService.ensureHatched();
      expect(pet.sparks, 30);

      // A third walk is walk-capped before economics even apply.
      await RecoveryPetService.logWalk(requireVerification: false);
      pet = await RecoveryPetService.ensureHatched();
      expect(pet.sparks, 30);

      // Groundings (capped stream) fill all 150 of the global cap:
      // 18 × 8 = 144, then the 19th partially grants the last 6.
      for (var i = 0; i < 19; i++) {
        await RecoveryPetService.logGrounding();
      }
      pet = await RecoveryPetService.ensureHatched();
      expect(pet.sparks, 30 + 150);

      // Further grounded earning is tapered to zero…
      await RecoveryPetService.logGrounding();
      pet = await RecoveryPetService.ensureHatched();
      expect(pet.sparks, 180);
      // …and the ledger records what was ACTUALLY GRANTED, not what was asked
      // for. It previously wrote `earned + sparksDelta`, so the 19th grounding
      // (which granted 6 of 8) and the 20th (which granted 0) both inflated
      // the ledger by the full 8 — leaving it at 160 for 150 real Sparks, and
      // making the cap bite early for the rest of the day.
      expect(await RecoveryPetService.earnedToday(), 150);
    });

    test('partial grant right under the cap', () async {
      // Seed the single Drift ledger at 146 (was: the retired prefs
      // string `recovery_pet_earn_day_v1`).
      //
      // v18: `pet_events.pet_id` references `recovery_pets(id)`, so the
      // parent pet must exist before its events. Seeded with 0 Sparks so
      // the grant below lands on the same total a fresh hatch would have.
      await db.upsertPet(RecoveryPetRow(
        id: RecoveryPetService.defaultPetId,
        name: 'Ash',
        speciesOrStyle: 'wolf',
        energy: 100,
        bond: 0,
        mood: 'neutral',
        sparks: 0,
        unlockedItems: '["starter_glow"]',
        equippedOutfit: 'starter_glow',
        lastFedAt: DateTime.now().millisecondsSinceEpoch,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        equippedSlotsJson: '{}',
        pathLevel: 1,
        pathXp: 0,
      ));
      await db.addPetEvent(PetEventRow(
        id: 'pet_event_seed_146',
        petId: RecoveryPetService.defaultPetId,
        eventType: 'grounding',
        sparksDelta: 146,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ));

      final pet = await RecoveryPetService.logGrounding(); // asks 8
      expect(pet.sparks, 4, reason: 'only 4 of the 150 remain today');
      expect(await RecoveryPetService.earnedToday(), 150);
    });

    test('milestones are CAP-EXEMPT — a chip always pays in full',
        () async {
      // Exhaust the normal cap first.
      for (var i = 0; i < 19; i++) {
        await RecoveryPetService.logGrounding();
      }
      final capped = await RecoveryPetService.ensureHatched();
      expect(capped.sparks, 150);
      final ledgerAtCap = await RecoveryPetService.earnedToday();

      final pet = await RecoveryPetService.logMilestone('1 Year');
      expect(pet.sparks, 250,
          reason:
              'milestone bypasses the taper entirely (store-rules §1)');
      expect(await RecoveryPetService.earnedToday(), ledgerAtCap,
          reason: 'exempt rewards never consume the daily allowance');
      expect(pet.bond, greaterThanOrEqualTo(5));
    });

    test('meetings are CAP-EXEMPT — showing up always counts', () async {
      for (var i = 0; i < 19; i++) {
        await RecoveryPetService.logGrounding();
      }
      final capped = await RecoveryPetService.ensureHatched();
      expect(capped.sparks, 150);

      final pet = await RecoveryPetService.logMeeting();
      expect(pet.sparks, 158,
          reason: '+8 meeting Sparks land on top of a full cap');
      expect(await RecoveryPetService.earnedToday(), 150,
          reason: 'exempt rewards never consume the daily allowance');
    });

    test('walks are CAP-EXEMPT — movement always counts', () async {
      for (var i = 0; i < 19; i++) {
        await RecoveryPetService.logGrounding();
      }
      final capped = await RecoveryPetService.ensureHatched();
      expect(capped.sparks, 150);

      final pet = await RecoveryPetService.logWalk(requireVerification: false);
      expect(pet.sparks, 165,
          reason: '+15 walk Sparks land on top of a full cap');
      expect(await RecoveryPetService.earnedToday(), 150,
          reason: 'exempt rewards never consume the daily allowance');
    });
  });

  group('walk sub-cap accounting', () {
    test('counter resets across days (keyed by date)', () async {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('recovery_pet_walk_day_v1',
          '${now.year}-${now.month}-${now.day}:2');

      final before = await RecoveryPetService.ensureHatched();
      final after = await RecoveryPetService.logWalk(requireVerification: false);
      expect(after.sparks, before.sparks,
          reason: 'third walk today earns nothing');
    });

    test("yesterday's walk count no longer binds", () async {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('recovery_pet_walk_day_v1',
          '${yesterday.year}-${yesterday.month}-${yesterday.day}:2');

      final before = await RecoveryPetService.ensureHatched();
      final after = await RecoveryPetService.logWalk(requireVerification: false);
      expect(after.sparks, before.sparks + 15,
          reason: 'new day, fresh walks');
    });
  });

  group('accessibility manual walk (ASK-4)', () {
    // `logWalkManualFallback` shipped with no caller, while the dashboard's
    // "Override" button on the unverified-walk snackbar used
    // `logWalk(requireVerification: false)` — the full walk-exempt 15 and one
    // of the two daily walk slots. So the accessibility path was the most
    // generously rewarded walk available, and farming it only required failing
    // the 500-step check and tapping a button.
    test('pays the REDUCED capped rate, not the walk-exempt rate', () async {
      final before = await RecoveryPetService.ensureHatched();
      final after = await RecoveryPetService.logWalkManualFallback();
      expect(after.sparks, before.sparks + RecoveryPetService.sparksWalkManual);
      expect(after.sparks - before.sparks, isNot(15),
          reason: 'a manual walk must not be paid the walk-exempt rate');
    });

    test('consumes the daily allowance — it is a capped stream, not exempt',
        () async {
      // Fill the daily cap with another capped stream, then the manual walk
      // must add nothing. Under the old routing it added 15 regardless.
      for (var i = 0; i < 19; i++) {
        await RecoveryPetService.logGrounding();
      }
      await RecoveryPetService.logGrounding();
      expect(await RecoveryPetService.earnedToday(), 150);

      final capped = await RecoveryPetService.ensureHatched();
      final after = await RecoveryPetService.logWalkManualFallback();
      expect(after.sparks, capped.sparks,
          reason: 'a capped stream must respect the cap; walk-exempt streams '
              'are the exception and this is deliberately not one');
      expect(await RecoveryPetService.earnedToday(), 150);
    });

    test('still consumes one of the two daily walk slots', () async {
      final first = await RecoveryPetService.logWalkManualFallback();
      expect(first.sparks, greaterThan(0));
      final before = await RecoveryPetService.ensureHatched();
      final second = await RecoveryPetService.logWalkManualFallback();
      expect(second.sparks, before.sparks + RecoveryPetService.sparksWalkManual,
          reason: 'second manual walk of the day is allowed');
      final third = await RecoveryPetService.logWalkManualFallback();
      expect(third.sparks, second.sparks,
          reason: 'the third is over the two-per-day walk limit');
    });

    test('records walk_verified_v1 so the UI reflects the logged walk',
        () async {
      // Without this the Sparks land while the Steps viewer still says no walk
      // happened — the user sees a reward the app does not acknowledge.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('walk_verified_v1', false);

      await RecoveryPetService.logWalkManualFallback();

      expect(prefs.getBool('walk_verified_v1'), isTrue);
    });

    // The `walk_manual` event type itself is exercised through Drift in
    // `test/audit_regressions_test.dart`. It is NOT asserted here because this
    // suite drives the service through its SharedPreferences mirror, and the
    // mirror deliberately does not carry pet_events — inventing a
    // `recentEvents` accessor purely so this assertion could live here would
    // add untested API to production for the benefit of a test.
  });

  group('daily gentle quest (P3.1)', () {
    test('returns a valid catalog invitation, stable within the day',
        () async {
      final a = await RecoveryPetService.todayQuest();
      final b = await RecoveryPetService.todayQuest();
      expect(RecoveryPetService.questCatalog.containsKey(a.id), isTrue);
      expect(a.id, b.id);
      expect(a.title, isNotEmpty);
      expect(a.done, isFalse);
    });

    test('completing the invited action grants +10 exactly once', () async {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'pet_quest_v1',
        jsonEncode({
          'date': '${now.year}-${now.month}-${now.day}',
          'id': 'gratitude',
          'done': false,
        }),
      );

      final first = await RecoveryPetService.logGratitude(); // 5 + 10
      expect(first.sparks, 15);

      final second = await RecoveryPetService.logGratitude(); // 5 only
      expect(second.sparks, 20,
          reason: 'quest bonus must not repeat within the day');
    });

    test('non-invited actions never consume the quest', () async {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'pet_quest_v1',
        jsonEncode({
          'date': '${now.year}-${now.month}-${now.day}',
          'id': 'journal',
          'done': false,
        }),
      );

      final pet = await RecoveryPetService.logGratitude(); // quest wants journal
      expect(pet.sparks, 5, reason: 'no bonus — wrong action');
      final after = await RecoveryPetService.todayQuest();
      expect(after.done, isFalse);
    });

    test('quest bonus respects the global cap (capped stream)', () async {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'pet_quest_v1',
        jsonEncode({
          'date': '${now.year}-${now.month}-${now.day}',
          'id': 'gratitude',
          'done': false,
        }),
      );
      // Seed the single Drift ledger at the cap (was: the retired prefs
      // string `recovery_pet_earn_day_v1`).
      //
      // v18: `pet_events.pet_id` references `recovery_pets(id)`, so the
      // parent pet must exist before its events. Seeded with 0 Sparks so
      // the capped grant below lands on the same total a fresh hatch
      // would have.
      await db.upsertPet(RecoveryPetRow(
        id: RecoveryPetService.defaultPetId,
        name: 'Ash',
        speciesOrStyle: 'wolf',
        energy: 100,
        bond: 0,
        mood: 'neutral',
        sparks: 0,
        unlockedItems: '["starter_glow"]',
        equippedOutfit: 'starter_glow',
        lastFedAt: DateTime.now().millisecondsSinceEpoch,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        equippedSlotsJson: '{}',
        pathLevel: 1,
        pathXp: 0,
      ));
      await db.addPetEvent(PetEventRow(
        id: 'pet_event_seed_150',
        petId: RecoveryPetService.defaultPetId,
        eventType: 'grounding',
        sparksDelta: 150,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ));

      final pet = await RecoveryPetService.logGratitude();
      expect(pet.sparks, 0,
          reason: 'cap full → action and bonus both taper to zero');
    });
  });
}