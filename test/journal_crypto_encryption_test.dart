// test/journal_crypto_encryption_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q17: entry-encryption half of the split `journal_crypto_test.dart`.
//
// Zero PBKDF2 derivations in this file: every test starts from the
// precomputed configured-PIN vector via `seedConfiguredPinStorage()`
// (see `test/helpers/journal_crypto_test_helpers.dart`). AES-GCM itself
// is cheap; the PIN KDF was the only slow part, and it is exercised in
// `journal_crypto_pin_test.dart`.

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

import 'helpers/journal_crypto_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(seedConfiguredPinStorage);

  group('entry encryption', () {
    test('round-trips through AES-GCM', () async {
      final key = await JournalCryptoService.loadMasterKey();

      const secret =
          'Day 40. Craving hit hard after the phone call, but I called '
          'my sponsor instead and it passed.';
      final cipher = await JournalCryptoService.encrypt(secret, key);

      expect(cipher, startsWith('ENC2_'));
      expect(cipher.contains('sponsor'), isFalse,
          reason: 'ciphertext must not leak plaintext');
      expect(
        await JournalCryptoService.decrypt(cipher, key),
        secret,
      );
    });

    test('unique nonces — identical texts produce different ciphertexts',
        () async {
      final key = await JournalCryptoService.loadMasterKey();
      final a = await JournalCryptoService.encrypt('same text', key);
      final b = await JournalCryptoService.encrypt('same text', key);
      expect(a, isNot(b));
    });

    test('wrong key fails authentication, never throws garbage', () async {
      final realKey = await JournalCryptoService.loadMasterKey();
      final cipher =
          await JournalCryptoService.encrypt('private', realKey);

      // A different vault's key. The old test derived one via a second
      // setPin on a fresh platform (a full PBKDF2 derivation); a random
      // 32-byte key exercises the same AES-GCM authentication failure
      // with zero derivations — the PIN-to-key path is covered in the
      // PIN file.
      final otherKey = Uint8List.fromList(
          List<int>.generate(32, (_) => Random.secure().nextInt(256)));

      expect(otherKey, isNot(realKey));
      expect(await JournalCryptoService.decrypt(cipher, otherKey), isNull);
    });
  });
}
