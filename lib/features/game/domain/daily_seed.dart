// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/features/game/domain/daily_seed.dart
//
// RP-02. RFA's battle engine is already deterministic for a given seed; the
// missing piece is a daily seed that survives a restart and can be recorded in
// the session JSON. Space Grunts seeds a 60,000-entry xorshift table from a
// per-run value; here the salt is per-install and kept in the platform
// keystore, never in SharedPreferences and never reusing the fellowship signing
// identity. Deterministic means reproducible, NOT tamper-proof.

import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const String dailyTrialSaltKey = 'daily_trial_salt_v1';

/// Minimal injectable store so the seed derivation is testable off-device.
abstract class SecureValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class FlutterSecureValueStore implements SecureValueStore {
  const FlutterSecureValueStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}

/// Loads the install salt, generating it once on first use.
Future<String> loadOrCreateDailyTrialSalt({
  SecureValueStore store = const FlutterSecureValueStore(),
}) async {
  final existing = await store.read(dailyTrialSaltKey);
  if (existing != null && existing.isNotEmpty) return existing;

  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  final salt = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  await store.write(dailyTrialSaltKey, salt);
  return salt;
}

/// Stable 31-bit seed for one local calendar day and one install salt.
///
/// FNV-1a over `yyyy-MM-dd|salt`, followed by an xorshift finalizer so nearby
/// dates do not produce nearby seeds. Pure: no clock, no platform channel.
int dailyTrialSeed({
  required DateTime date,
  required String installSalt,
}) {
  final day = '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
  final input = '$day|$installSalt';

  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }

  var x = hash;
  x ^= x << 13;
  x ^= x >> 17;
  x ^= x << 5;
  return x & 0x7fffffff;
}
