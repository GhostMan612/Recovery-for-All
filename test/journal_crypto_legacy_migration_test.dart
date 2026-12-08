// test/journal_crypto_legacy_migration_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// T3 proof: a plaintext journal row migrates to ENC2_ and then reads
// back, and an unprefixed row fails closed on every read path until the
// migration runs.
//
// Zero PBKDF2 derivations in this file: the migration is pure AES-GCM
// plus the migration-only legacy reader, and the master key comes from
// `loadMasterKey` on an empty secure-storage platform.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

import 'helpers/journal_crypto_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() async {
    seedEmptyPinStorage();
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    JournalCryptoService.lockSession();
    await db.close();
  });

  group('T3 legacy-row migration', () {
    test('plaintext row migrates and then reads back', () async {
      final key = await JournalCryptoService.loadMasterKey();

      const plainText = 'Raw historical reflection text';
      const legacyText = 'Legacy base64 reflection';
      await db.addJournalEntry(JournalEntry(
        id: 'to_upgrade_plain',
        timestamp: 1670000000000,
        moodRating: 3,
        contentEncrypted: plainText,
        isSyncedToCloud: false,
      ));
      await db.addJournalEntry(JournalEntry(
        id: 'to_upgrade_legacy',
        timestamp: 1670000100000,
        moodRating: 4,
        contentEncrypted:
            'ENC_${base64Encode(utf8.encode(legacyText))}',
        isSyncedToCloud: false,
      ));
      final modernCipher =
          await JournalCryptoService.encrypt('Already modern', key);
      await db.addJournalEntry(JournalEntry(
        id: 'already_modern',
        timestamp: 1670000200000,
        moodRating: 5,
        contentEncrypted: modernCipher,
        isSyncedToCloud: false,
      ));

      // Pre-migration, the plaintext row fails closed on the read path.
      expect(
        await JournalCryptoService.decrypt(plainText, key),
        isNull,
        reason: 'unprefixed rows must not read back before migration',
      );

      // The migration rewrites exactly the two legacy rows.
      final count =
          await JournalCryptoService.upgradeHistoricalEntries(db, key);
      expect(count, equals(2));

      // Every row is ENC2_ now and decrypts to its original text.
      final allEntries = await db.select(db.journalEntries).get();
      for (final e in allEntries) {
        expect(e.contentEncrypted.startsWith('ENC2_'), isTrue);
      }
      final decryptedPlain = await JournalCryptoService.decrypt(
        allEntries
            .firstWhere((e) => e.id == 'to_upgrade_plain')
            .contentEncrypted,
        key,
      );
      expect(decryptedPlain, equals(plainText));
      final decryptedLegacy = await JournalCryptoService.decrypt(
        allEntries
            .firstWhere((e) => e.id == 'to_upgrade_legacy')
            .contentEncrypted,
        key,
      );
      expect(decryptedLegacy, equals(legacyText));

      // Idempotency: running again upgrades 0 entries.
      final secondCount =
          await JournalCryptoService.upgradeHistoricalEntries(db, key);
      expect(secondCount, equals(0));
    });

    test('corrupt legacy rows are left untouched, never deleted', () async {
      final key = await JournalCryptoService.loadMasterKey();

      await db.addJournalEntry(JournalEntry(
        id: 'corrupt_legacy',
        timestamp: 1670000000000,
        moodRating: 3,
        contentEncrypted: 'ENC_!!!not-base64!',
        isSyncedToCloud: false,
      ));

      final count =
          await JournalCryptoService.upgradeHistoricalEntries(db, key);
      expect(count, equals(0));

      final row =
          (await db.select(db.journalEntries).get()).single;
      expect(row.contentEncrypted, equals('ENC_!!!not-base64!'));
      expect(
        await JournalCryptoService.decrypt(row.contentEncrypted, key),
        isNull,
        reason: 'a corrupt row fails closed rather than returning garbage',
      );
    });

    test('empty plaintext rows are skipped, not encrypted into rows',
        () async {
      final key = await JournalCryptoService.loadMasterKey();

      await db.addJournalEntry(JournalEntry(
        id: 'empty_plain',
        timestamp: 1670000000000,
        moodRating: 3,
        contentEncrypted: '',
        isSyncedToCloud: false,
      ));

      final count =
          await JournalCryptoService.upgradeHistoricalEntries(db, key);
      expect(count, equals(0));
    });
  });
}
