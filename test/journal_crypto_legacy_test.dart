// test/journal_crypto_legacy_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q17: legacy-payload half of the split `journal_crypto_test.dart`.
//
// Zero PBKDF2 derivations in this file: legacy decryption is pure
// base64 / fail-closed, and the `decrypt()` routing check needs only a
// master key, which `loadMasterKey` mints on an empty platform without
// touching the PIN KDF.
//
// T3: unprefixed (plaintext) rows FAIL CLOSED — `decryptLegacy` returns
// null for them. The old passthrough (`return ciphertext`) let a locked
// screen read journal content without the PIN. Plaintext rows are
// recovered only by the migration in `upgradeHistoricalEntries`
// (proven in `test/journal_crypto_legacy_migration_test.dart` and in
// `test/play_store_upgrade_preservation_test.dart`), never by a read.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

import 'helpers/journal_crypto_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(seedEmptyPinStorage);

  group('legacy payload compatibility', () {
    test('old ENC_ base64 entries stay readable', () {
      // "grateful for my dog" under the retired scheme.
      const legacy =
          'ENC_Z3JhdGVmdWwgZm9yIG15IGRvZw==';
      expect(JournalCryptoService.decryptLegacy(legacy),
          'grateful for my dog');
    });

    test('historical plaintext fails closed, never passes through', () {
      // T3: an unprefixed row is plaintext that was never encrypted.
      // Returning it as-is let locked screens read journal content
      // without the PIN. It now reads as null everywhere; the migration
      // in upgradeHistoricalEntries is the only path that recovers it.
      expect(JournalCryptoService.decryptLegacy('plain as day'), isNull);
    });

    test('decrypt() fails closed on unprefixed rows', () async {
      final key = await JournalCryptoService.loadMasterKey();
      expect(
        await JournalCryptoService.decrypt('plain as day', key),
        isNull,
      );
    });

    test('corrupted legacy payloads fail soft', () {
      expect(JournalCryptoService.decryptLegacy('ENC_!!!not-base64!'),
          isNull);
    });

    test('decrypt() routes legacy payloads without a key', () async {
      final key = await JournalCryptoService.loadMasterKey();
      expect(
        await JournalCryptoService.decrypt(
            'ENC_Z3JhdGVmdWwgZm9yIG15IGRvZw==', key),
        'grateful for my dog',
      );
    });
  });
}
