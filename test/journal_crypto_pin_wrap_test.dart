// test/journal_crypto_pin_wrap_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// T5 proof: the PIN wraps (encrypts) the master key, the wrap migrates
// on first unlock, the UI gate becomes a real decryption gate, and key
// rotation re-encrypts rows and reads back.
//
// Derivation budget (Q17): the KDF is PBKDF2-HMAC-SHA256 at 150,000
// iterations, ~1-14 s per derivation under host load, and the default
// test timeout is 30 s. Most tests below pay at most ONE derivation
// (the `migrateMasterKeyToPinWrap` or `setPin`/`verifyPin` call they
// exist to exercise) by starting from the precomputed configured-PIN
// vector via `seedConfiguredPinStorage()` (see
// `test/helpers/journal_crypto_test_helpers.dart`). The two tests that
// inherently need more — a migrated-state unlock proves both the
// migration derivation AND the verify derivation, a migrated PIN change
// pays migration + auth + re-wrap — carry an explicit long `timeout`
// instead of pretending the budget holds. That is the sanctioned
// exception, not an accident: the timeout is written on the test.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/journal/application/journal_label_service.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

import 'helpers/journal_crypto_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storage = FlutterSecureStorage();

  group('PIN wraps the master key', () {
    test('migration wraps the raw master key and the journal reads back',
        () async {
      seedConfiguredPinStorage();
      final key = await JournalCryptoService.loadMasterKey();
      final cipher =
          await JournalCryptoService.encrypt('keep me wrapped', key);

      // One derivation: the migration under test.
      final migrated = await JournalCryptoService.migrateMasterKeyToPinWrap(
        pin: seededPin,
      );
      expect(migrated, isTrue);

      final wrapped =
          await storage.read(key: 'journal_master_key_wrapped_v1');
      expect(wrapped, isNotNull);
      expect(wrapped, startsWith('WRAP1_'));
      expect(wrapped!.contains('keep me'), isFalse,
          reason: 'wrapped key must not leak journal plaintext');
      // The raw copy is deliberately RETAINED: it is the recovery path
      // for the biometric forgotten-PIN reset (see clearPin + the
      // clearPin test below). Removing it would make a forgotten PIN a
      // permanent journal lockout.
      expect(await storage.read(key: 'journal_master_key_v1'),
          isNotNull);

      // The session wrapping key cached by the migration unlocks the key.
      final reopened = await JournalCryptoService.loadMasterKey(
        requireUnlocked: true,
      );
      expect(reopened, key);
      expect(
        await JournalCryptoService.decrypt(cipher, reopened),
        'keep me wrapped',
      );
    });

    test('migration is idempotent and needs no PIN the second time',
        () async {
      seedConfiguredPinStorage();
      await JournalCryptoService.loadMasterKey();

      // One derivation: the first migration. The second call returns
      // true immediately on the stored wrapped copy (zero derivations).
      expect(
        await JournalCryptoService.migrateMasterKeyToPinWrap(
          pin: seededPin,
        ),
        isTrue,
      );
      expect(
        await JournalCryptoService.migrateMasterKeyToPinWrap(),
        isTrue,
      );
      expect(
        await JournalCryptoService.migrateMasterKeyToPinWrap(
          pin: seededPin,
        ),
        isTrue,
      );
    });

    test('locked session cannot load a wrapped key when requireUnlocked',
        () async {
      seedConfiguredPinStorage();
      final key = await JournalCryptoService.loadMasterKey();
      final cipher =
          await JournalCryptoService.encrypt('locked means locked', key);

      // One derivation: the migration under test.
      await JournalCryptoService.migrateMasterKeyToPinWrap(pin: seededPin);

      JournalCryptoService.lockSession();
      expect(JournalCryptoService.isSessionUnlocked, isFalse);
      await expectLater(
        () => JournalCryptoService.loadMasterKey(requireUnlocked: true),
        throwsA(isA<MasterKeyInaccessibleException>()),
        reason: 'a wrapped key without a session wrapping key must fail '
            'closed, not fall back to the raw copy',
      );

      // The default path keeps the legacy raw fallback: gratitude /
      // tickets / export load the key without a journal unlock, and the
      // biometric forgotten-PIN reset recovers through it. That fallback
      // is documented on loadMasterKey; removing it is a product
      // decision, not part of this migration.
      final legacy = await JournalCryptoService.loadMasterKey();
      expect(legacy, key);
      expect(await JournalCryptoService.decrypt(cipher, legacy),
          'locked means locked');
    });

    test('verifyPin unlocks a PIN-wrapped key and rejects a wrong PIN',
        timeout: const Timeout(Duration(minutes: 3)), () async {
      // Three derivations by construction: migration + correct verify +
      // wrong verify. The explicit timeout is the sanctioned exception
      // to the one-derivation budget (see the file header).
      seedConfiguredPinStorage();
      final key = await JournalCryptoService.loadMasterKey();
      final cipher =
          await JournalCryptoService.encrypt('wrapped unlock', key);
      await JournalCryptoService.migrateMasterKeyToPinWrap(pin: seededPin);
      JournalCryptoService.lockSession();

      expect(await JournalCryptoService.verifyPin('654321'), isFalse);
      expect(JournalCryptoService.isSessionUnlocked, isFalse);
      await expectLater(
        () => JournalCryptoService.loadMasterKey(requireUnlocked: true),
        throwsA(isA<MasterKeyInaccessibleException>()),
      );

      expect(await JournalCryptoService.verifyPin(seededPin), isTrue);
      final reopened = await JournalCryptoService.loadMasterKey(
        requireUnlocked: true,
      );
      expect(reopened, key);
      expect(await JournalCryptoService.decrypt(cipher, reopened),
          'wrapped unlock');
    });

    test('PIN change re-wraps the master key under the new PIN',
        timeout: const Timeout(Duration(minutes: 3)), () async {
      // Three derivations by construction: migration + setPin auth +
      // setPin re-wrap. Explicit timeout per the file header.
      seedConfiguredPinStorage();
      final keyBefore = await JournalCryptoService.loadMasterKey();
      final cipher =
          await JournalCryptoService.encrypt('survives the change', keyBefore);
      await JournalCryptoService.migrateMasterKeyToPinWrap(pin: seededPin);
      final wrappedBefore =
          await storage.read(key: 'journal_master_key_wrapped_v1');
      final hashBefore = await readStoredPinHash();

      await JournalCryptoService.setPin('222222');

      final hashAfter = await readStoredPinHash();
      expect(hashAfter, isNot(hashBefore),
          reason: 'old PIN must stop working once the stored hash rotates');
      final wrappedAfter =
          await storage.read(key: 'journal_master_key_wrapped_v1');
      expect(wrappedAfter, isNot(wrappedBefore),
          reason: 'the wrapped copy must be re-wrapped under the new PIN');

      // The session wrapping key cached by setPin unlocks the new wrap.
      final keyAfter = await JournalCryptoService.loadMasterKey(
        requireUnlocked: true,
      );
      expect(keyAfter, keyBefore,
          reason: 'PIN change must not rotate the key or orphan old entries');
      expect(await JournalCryptoService.decrypt(cipher, keyAfter),
          'survives the change');
    });

    test(
        'clearPin after migration keeps entries readable via the raw recovery copy',
        timeout: const Timeout(Duration(minutes: 2)), () async {
      // Two derivations by construction: migration + re-enrollment.
      // Explicit timeout per the file header.
      seedConfiguredPinStorage();
      final key = await JournalCryptoService.loadMasterKey();
      final cipher =
          await JournalCryptoService.encrypt('keep me after reset', key);
      await JournalCryptoService.migrateMasterKeyToPinWrap(pin: seededPin);
      expect(await storage.read(key: 'journal_master_key_wrapped_v1'),
          isNotNull);

      await JournalCryptoService.clearPin();
      expect(await JournalCryptoService.checkPinStatus(),
          JournalPinStatus.unconfigured);
      expect(await storage.read(key: 'journal_master_key_wrapped_v1'),
          isNull,
          reason: 'the wrapped copy dies with the PIN — its wrapping '
              'key is unrecoverable without it');
      expect(await storage.read(key: 'journal_master_key_v1'), isNotNull,
          reason: 'the raw copy is the biometric-reset recovery path');

      // Re-enroll; the master key survives, so the old entry reopens.
      await JournalCryptoService.setPin('654321');
      final reopened = await JournalCryptoService.loadMasterKey();
      expect(reopened, key);
      expect(await JournalCryptoService.decrypt(cipher, reopened),
          'keep me after reset');
    });
  });

  group('key rotation', () {
    late RecoveryDatabase db;

    setUp(() async {
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      JournalCryptoService.lockSession();
      await db.close();
    });

    test('rotation re-encrypts rows and reads back, old key fails',
        () async {
      seedEmptyPinStorage();
      final oldKey = await JournalCryptoService.loadMasterKey();
      final modernCipher =
          await JournalCryptoService.encrypt('modern entry', oldKey);
      await db.addJournalEntry(JournalEntry(
        id: 'rot_modern',
        timestamp: 1670000000000,
        moodRating: 4,
        contentEncrypted: modernCipher,
        isSyncedToCloud: false,
      ));
      await db.addJournalEntry(JournalEntry(
        id: 'rot_plain',
        timestamp: 1670000100000,
        moodRating: 3,
        contentEncrypted: 'plaintext row rotates too',
        isSyncedToCloud: false,
      ));
      await db.addJournalEntry(JournalEntry(
        id: 'rot_legacy',
        timestamp: 1670000200000,
        moodRating: 5,
        contentEncrypted:
            'ENC_${base64Encode(utf8.encode('legacy base64 row'))}',
        isSyncedToCloud: false,
      ));
      await db.addJournalEntry(JournalEntry(
        id: 'rot_labelled',
        timestamp: 1670000300000,
        moodRating: 4,
        contentEncrypted:
            await JournalCryptoService.encrypt('labelled entry', oldKey),
        isSyncedToCloud: false,
      ));
      await JournalLabelService.setLabels(
        db,
        'rot_labelled',
        const <JournalLabel>[JournalLabel.trauma, JournalLabel.gratitude],
        overrideKey: oldKey,
      );

      // Zero derivations: no PIN is configured, rotation stores raw only.
      final newKey = await JournalCryptoService.rotateMasterKey(db);
      expect(newKey, isNot(oldKey));

      final rows = await db.select(db.journalEntries).get();
      for (final row in rows) {
        expect(row.contentEncrypted.startsWith('ENC2_'), isTrue);
      }
      expect(
        await JournalCryptoService.decrypt(
          rows.firstWhere((e) => e.id == 'rot_modern').contentEncrypted,
          newKey,
        ),
        'modern entry',
      );
      expect(
        await JournalCryptoService.decrypt(
          rows.firstWhere((e) => e.id == 'rot_plain').contentEncrypted,
          newKey,
        ),
        'plaintext row rotates too',
      );
      expect(
        await JournalCryptoService.decrypt(
          rows.firstWhere((e) => e.id == 'rot_legacy').contentEncrypted,
          newKey,
        ),
        'legacy base64 row',
      );
      expect(
        await JournalCryptoService.decrypt(
          rows.firstWhere((e) => e.id == 'rot_labelled').contentEncrypted,
          newKey,
        ),
        'labelled entry',
      );
      expect(
        await JournalLabelService.labelsFor(db, 'rot_labelled',
            overrideKey: newKey),
        <JournalLabel>{JournalLabel.gratitude, JournalLabel.trauma},
      );

      // The old key opens nothing anymore.
      for (final row in rows) {
        expect(
          await JournalCryptoService.decrypt(
              row.contentEncrypted, oldKey),
          isNull,
        );
      }
      // And the persisted key is the new one.
      expect(await JournalCryptoService.loadMasterKey(), newKey);
    });

    test('rotation under a configured PIN re-wraps the new key', () async {
      seedConfiguredPinStorage();
      final oldKey = await JournalCryptoService.loadMasterKey();
      await db.addJournalEntry(JournalEntry(
        id: 'rot_pin',
        timestamp: 1670000000000,
        moodRating: 4,
        contentEncrypted:
            await JournalCryptoService.encrypt('pin-wrapped rotation', oldKey),
        isSyncedToCloud: false,
      ));

      // One derivation: the re-wrap under test.
      final newKey =
          await JournalCryptoService.rotateMasterKey(db, pin: seededPin);
      expect(newKey, isNot(oldKey));

      final wrapped =
          await storage.read(key: 'journal_master_key_wrapped_v1');
      expect(wrapped, startsWith('WRAP1_'));
      final reopened = await JournalCryptoService.loadMasterKey(
        requireUnlocked: true,
      );
      expect(reopened, newKey);
      final rows = await db.select(db.journalEntries).get();
      expect(
        await JournalCryptoService.decrypt(
            rows.single.contentEncrypted, reopened),
        'pin-wrapped rotation',
      );
    });

    test('rotation aborts when a row cannot be decrypted', () async {
      seedEmptyPinStorage();
      final oldKey = await JournalCryptoService.loadMasterKey();
      final otherKey = Uint8List.fromList(
          List<int>.generate(32, (_) => Random.secure().nextInt(256)));
      final foreignCipher =
          await JournalCryptoService.encrypt('not our key', otherKey);
      await db.addJournalEntry(JournalEntry(
        id: 'rot_foreign',
        timestamp: 1670000000000,
        moodRating: 4,
        contentEncrypted: foreignCipher,
        isSyncedToCloud: false,
      ));
      await db.addJournalEntry(JournalEntry(
        id: 'rot_good',
        timestamp: 1670000100000,
        moodRating: 4,
        contentEncrypted:
            await JournalCryptoService.encrypt('good row', oldKey),
        isSyncedToCloud: false,
      ));

      await expectLater(
        () => JournalCryptoService.rotateMasterKey(db),
        throwsStateError,
      );

      // Nothing was modified: the good row still decrypts with the old
      // key, the foreign row is byte-identical, and the stored key is
      // still the old one.
      final rows = await db.select(db.journalEntries).get();
      expect(
        rows.firstWhere((e) => e.id == 'rot_foreign').contentEncrypted,
        foreignCipher,
      );
      expect(
        await JournalCryptoService.decrypt(
          rows.firstWhere((e) => e.id == 'rot_good').contentEncrypted,
          oldKey,
        ),
        'good row',
      );
      expect(await JournalCryptoService.loadMasterKey(), oldKey);
    });

    test('rotation with a configured PIN but no PIN and no session throws',
        () async {
      seedConfiguredPinStorage();
      await JournalCryptoService.loadMasterKey();
      await db.addJournalEntry(JournalEntry(
        id: 'rot_nopin',
        timestamp: 1670000000000,
        moodRating: 4,
        contentEncrypted: await JournalCryptoService.encrypt(
            'needs a pin to re-wrap',
            await JournalCryptoService.loadMasterKey()),
        isSyncedToCloud: false,
      ));

      // Zero derivations: the throw happens before any KDF call, so the
      // new key is never downgraded to raw-only storage.
      await expectLater(
        () => JournalCryptoService.rotateMasterKey(db),
        throwsStateError,
      );
      expect(await storage.read(key: 'journal_master_key_wrapped_v1'),
          isNull);
    });
  });
}
