// test/helpers/journal_crypto_test_helpers.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Shared expensive-setup-once helpers for the journal crypto tests (Q17).
//
// The production KDF is PBKDF2-HMAC-SHA256 at 150,000 iterations — a
// security decision that is NOT changed here. At ~1–14 s per derivation
// under host load, a test that calls `setPin`/`verifyPin` several times
// blows the 30 s default test timeout (the old single-file suite failed
// exactly that way: `setPin then verify` paid 4 derivations and timed
// out). So no test pays for the same setup derivation twice:
//
//   * [_seededPinHashB64]/[_seededPinSaltB64] are ONE precomputed
//     (salt, hash) pair for PIN `123456`, produced by the real
//     `JournalCryptoService.setPin` path (see "Regenerating" below).
//     Seeding a fresh in-memory platform from the pair costs two map
//     writes and zero derivations, so every test starts from a
//     configured-PIN state for free.
//   * Each test then pays at most ONE derivation: the `setPin` or
//     `verifyPin` call it actually exists to exercise. The live-KDF
//     path is still covered — `setPin` derives on every call and
//     `verifyPin` derives on every call; only the repeated *setup*
//     derivations are replaced by the vector.
//   * A stale vector fails loudly: if the KDF parameters, the
//     `recovery-journal:$pin` secret format, or the storage keys ever
//     change, the seeded tests fail on `verifyPin`/status checks
//     instead of silently passing against a fiction.
//
// Regenerating the vector: restore the scratch generator
// (`test/q17_gen_vector_test.dart`, deleted after first use — it calls
// `setPin('123456')` once and prints the stored hash/salt), run it,
// and paste the printed pair below. The salt is random per generation;
// any valid pair for PIN `123456` works.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

/// PIN the seeded vector configures.
const String seededPin = '123456';

/// PIN `play_store_upgrade_preservation_test.dart` enrolls in its setUp.
/// Same shape as the `123456` vector above; a second vector is needed
/// because the hash is PIN-specific and that file's pre-upgrade PIN is
/// `842109`. Produced by the real `JournalCryptoService.setPin` path
/// (scratch generator `test/q17_gen_vector842109_test.dart`, run
/// 2026-12-07, deleted after first use).
const String seededPin842109 = '842109';

// Q17 vector for PIN `842109` (see above).
const String _seededPin842109HashB64 =
    'yfMJveOIckFnnn1hPYrnv3v7RJQsBZ5EK4y/bJxckyA=';
const String _seededPin842109SaltB64 = 'iee5dgaatehrYojsBh/D1Q==';

// Q17 vector for PIN `123456`, produced by the real
// `JournalCryptoService.setPin` path (scratch generator
// `test/q17_gen_vector_test.dart`, run 2026-12-07).
const String _seededPinHashB64 = 'dE5kzQJWaY/TS/KfSQcqfPYmb9tbRmpImshcb9vLv+A=';
const String _seededPinSaltB64 = 'NCdR2H2423df92kG7HZP9w==';

/// Installs a fresh in-memory secure-storage platform pre-seeded with
/// the configured-PIN vector, and locks the journal session. Zero
/// PBKDF2 derivations: the hash/salt pair is copied, not re-derived.
void seedConfiguredPinStorage() {
  FlutterSecureStoragePlatform.instance =
      TestFlutterSecureStoragePlatform(<String, String>{
    'journal_pin_hash_v1': _seededPinHashB64,
    'journal_pin_salt_v1': _seededPinSaltB64,
  });
  JournalCryptoService.lockSession();
}

/// Same as [seedConfiguredPinStorage] for PIN `842109` — the pre-upgrade
/// PIN of the Play Store upgrade suite. Zero PBKDF2 derivations.
void seedConfiguredPinStorage842109() {
  FlutterSecureStoragePlatform.instance =
      TestFlutterSecureStoragePlatform(<String, String>{
    'journal_pin_hash_v1': _seededPin842109HashB64,
    'journal_pin_salt_v1': _seededPin842109SaltB64,
  });
  JournalCryptoService.lockSession();
}

/// Installs a fresh, empty in-memory secure-storage platform and locks
/// the journal session: the unconfigured (fresh-install) state.
void seedEmptyPinStorage() {
  FlutterSecureStoragePlatform.instance =
      TestFlutterSecureStoragePlatform(<String, String>{});
  JournalCryptoService.lockSession();
}

/// Reads the currently stored PIN hash (test assertion aid: proving a
/// `setPin` call rotated the stored hash without paying a second
/// `verifyPin` derivation for the old PIN).
Future<String?> readStoredPinHash() async {
  const storage = FlutterSecureStorage();
  return storage.read(key: 'journal_pin_hash_v1');
}
