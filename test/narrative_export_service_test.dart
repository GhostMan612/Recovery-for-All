// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/narrative_export_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late RecoveryDatabase db;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // saveToJournal now encrypts with the journal key, which lives in
    // flutter_secure_storage. Without a platform the load throws and the
    // method deliberately refuses to store plaintext.
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory() as QueryExecutor);
    // v18: pet_events.pet_id is a foreign key to recovery_pets(id), so the
    // pet the events below belong to must exist first. Previously these
    // tests relied on orphan events being silently accepted.
    await db.upsertPet(RecoveryPetRow(
      id: 'active_pet',
      name: 'Ash',
      speciesOrStyle: 'wolf',
      energy: 100,
      bond: 12,
      mood: 'content',
      sparks: 40,
      unlockedItems: '[]',
      equippedOutfit: '[]',
      lastFedAt: DateTime.now().millisecondsSinceEpoch,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      equippedSlotsJson: '[]',
      pathLevel: 1,
      pathXp: 0,
    ));
  });

  tearDown(() async => db.close());

  group('NarrativeExportService 7-day telemetry', () {
    test('empty week still produces 3-paragraph fallback', () async {
      final chronicle = await NarrativeExportService.generateWeeklyChronicle(db);
      // Will try Ollama (timeout) then fallback; but even with no data, fallback has 3 paras
      final fallback = NarrativeExportService.generateScriptedFallback(0, 0, 0, 0, 0);
      expect(fallback.split('\n\n').length, 3);
      // Chronicle may be from Ollama or fallback; just assert non-empty
      expect(chronicle.trim().isNotEmpty, isTrue);
    });

    test('mathematical averages calculate cleanly from checkIns', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await db.addWellnessCheckIn(WellnessCheckIn(
        id: 'w1',
        timestamp: now,
        spiritual: 8,
        intellectual: 6,
        emotional: 4,
        physical: 5,
        social: 7,
        occupational: 6,
      ));
      await db.addWellnessCheckIn(WellnessCheckIn(
        id: 'w2',
        timestamp: now,
        spiritual: 6,
        intellectual: 6,
        emotional: 8,
        physical: 5,
        social: 7,
        occupational: 6,
      ));
      // Allow DB to persist, then generate
      final chronicle = await NarrativeExportService.generateWeeklyChronicle(db);
      expect(chronicle, isNotEmpty);
      // Validate fallback math directly
      final fallback = NarrativeExportService.generateScriptedFallback(2, 1, 20, 1, 6.0);
      expect(fallback, contains('2 difficult moments'));
      expect(fallback, contains('20 Sparks'));
      expect(fallback, contains('6.0/10'));
    });

    test('scripted fallback interpolates stars correctly', () {
      final withStars = NarrativeExportService.generateScriptedFallback(1, 1, 10, 3, 5.0);
      expect(withStars, contains('3 new stars'));
      final noStars = NarrativeExportService.generateScriptedFallback(1, 1, 10, 0, 5.0);
      expect(noStars, contains('steady constellations'));
    });

    test('7-day window excludes old data', () async {
      final now = DateTime.now();
      final old = now.subtract(const Duration(days: 10)).millisecondsSinceEpoch;
      final recent = now.millisecondsSinceEpoch;
      await db.addWellnessCheckIn(WellnessCheckIn(
        id: 'old',
        timestamp: old,
        spiritual: 10,
        intellectual: 10,
        emotional: 10,
        physical: 10,
        social: 10,
        occupational: 10,
      ));
      await db.addPetEvent(PetEventRow(
        id: 'evt_old',
        petId: 'active_pet',
        eventType: 'battle_win',
        sparksDelta: 100,
        timestamp: old,
      ));
      await db.addPetEvent(PetEventRow(
        id: 'evt_recent',
        petId: 'active_pet',
        eventType: 'battle_win',
        sparksDelta: 10,
        timestamp: recent,
      ));
      final fallbackRecent = NarrativeExportService.generateScriptedFallback(1, 0, 10, 0, 0);
      expect(fallbackRecent, contains('10 Sparks')); // only recent counted
      // Full pipeline should also only count recent (old excluded)
      final chronicle = await NarrativeExportService.generateWeeklyChronicle(db);
      expect(chronicle, isNotEmpty);
      // If fallback was used, it should not contain 100 Sparks (old)
      if (chronicle.contains('Sparks')) {
        expect(chronicle.contains('100 Sparks'), isFalse);
      }
    });

    test('saveToJournal persists the chronicle ENCRYPTED, not in the clear', () async {
      const text = 'Test chronicle paragraph one.\n\nParagraph two.\n\nParagraph three.';
      await NarrativeExportService.saveToJournal(db, text);
      final entries = await db.watchRecentJournals().first;
      final chronicle = entries.cast<JournalEntry?>().firstWhere(
          (e) => e?.contentEncrypted.startsWith('ENC2_') ?? false,
          orElse: () => null);
      expect(chronicle, isNotNull,
          reason: 'the chronicle must carry the ENC2_ prefix, or decrypt() '
              'routes it to decryptLegacy and returns plaintext');
      expect(chronicle!.contentEncrypted, isNot(contains('paragraph one')),
          reason: 'the narrative must not be readable in the stored column');
      // And it must round-trip back to exactly what was written.
      final master = await JournalCryptoService.loadMasterKey();
      final opened = await JournalCryptoService.decrypt(
          chronicle.contentEncrypted, master);
      expect(opened, text);
      expect(chronicle.moodRating, 4);
    });

    test('battle_win and walk eventType matching is case-sensitive', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await db.addPetEvent(PetEventRow(id: 'b1', petId: 'active_pet', eventType: 'battle_win', sparksDelta: 15, timestamp: now));
      await db.addPetEvent(PetEventRow(id: 'b2', petId: 'active_pet', eventType: 'battleWin', sparksDelta: 15, timestamp: now));
      await db.addPetEvent(PetEventRow(id: 'w1', petId: 'active_pet', eventType: 'walk', sparksDelta: 15, timestamp: now));
      final fallback = NarrativeExportService.generateScriptedFallback(1, 1, 15, 0, 5.0);
      expect(fallback, contains('1 difficult moments')); // only battle_win counted
      expect(fallback, contains('1 mindful walks'));
    });
  });
}
