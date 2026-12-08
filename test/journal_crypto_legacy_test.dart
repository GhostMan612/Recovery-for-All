// test/journal_crypto_legacy_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q17: legacy-payload half of the split `journal_crypto_test.dart`.
//
// Zero PBKDF2 derivations in this file: legacy decryption is pure
// base64/passthrough, and the `decrypt()` routing check needs only a
// master key, which `loadMasterKey` mints on an empty platform without
// touching the PIN KDF.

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

    test('historical plaintext passes through untouched', () {
      expect(JournalCryptoService.decryptLegacy('plain as day'),
          'plain as day');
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
