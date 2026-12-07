// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../database/recovery_database.dart';

class MasterKeyInaccessibleException implements Exception {
  final String message;
  final Object? cause;
  const MasterKeyInaccessibleException(this.message, {this.cause});
  @override
  String toString() => 'MasterKeyInaccessibleException: $message';
}

enum JournalPinStatus {
  /// Both hash and salt keys are completely absent from secure storage, and no
  /// historical journal records exist. Represents a fresh install without configured PIN.
  unconfigured,

  /// Both hash and salt keys are absent, BUT historical journal entries exist in the database.
  /// Requires explicit PIN enrollment before revealing history to prevent unauthorized access.
  unconfiguredWithHistory,

  /// Both hash and salt keys are present, well-formed, and valid.
  configured,

  /// Storage read failed, or PIN metadata is partial / corrupted / inaccessible.
  /// Must fail closed: do not permit PIN setup and do not reveal journal entries.
  corruptedOrInaccessible,
}

class JournalCryptoService {
  JournalCryptoService._();

  static const String _keyMaster = 'journal_master_key_v1';
  static const String _keyPinHash = 'journal_pin_hash_v1';
  static const String _keyPinSalt = 'journal_pin_salt_v1';

  static const _storage = FlutterSecureStorage();

  static final Pbkdf2 _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 150000,
    bits: 256,
  );
  static final AesGcm _aes = AesGcm.with256bits();

  static const int pinLength = 6;

  /// Test-only count of [decrypt] invocations (P13). The journal list
  /// caches one decrypt future per entry id; the widget test asserts this
  /// count does not grow across rebuilds. Never read in production code.
  @visibleForTesting
  static int decryptCallCount = 0;

  /// Resets [decryptCallCount]. Test-only.
  @visibleForTesting
  static void resetDecryptCallCount() {
    decryptCallCount = 0;
  }

  static bool _sessionUnlocked = false;

  /// Notifier for journal session unlock state across the app.
  static final ValueNotifier<bool> sessionUnlockedNotifier = ValueNotifier<bool>(false);

  /// Whether the journal has been verified and unlocked during this active app session.
  static bool get isSessionUnlocked => _sessionUnlocked;

  /// Marks the active session as unlocked (e.g. after successful PIN verification).
  static void unlockSession() {
    _sessionUnlocked = true;
    sessionUnlockedNotifier.value = true;
  }

  /// Centralized app-wide lifecycle observer that automatically locks the journal session
  /// whenever the application transitions to background, paused, or hidden state.
  /// Works globally across the entire app even when neither journal screen is mounted.
  static AppLifecycleListener? _lifecycleListener;

  static void initLifecycleObserver() {
    _lifecycleListener?.dispose();
    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden ||
            state == AppLifecycleState.inactive) {
          lockSession();
        }
      },
    );
  }

  static void disposeLifecycleObserver() {
    _lifecycleListener?.dispose();
    _lifecycleListener = null;
  }

  /// Locks the active session, requiring PIN verification before decrypting or viewing journal history.
  static void lockSession() {
    _sessionUnlocked = false;
    sessionUnlockedNotifier.value = false;
  }

  /// Inspects secure storage to determine PIN status with fail-closed semantics.
  static Future<JournalPinStatus> checkPinStatus({bool hasExistingEntries = false}) async {
    try {
      final hashB64 = await _storage.read(key: _keyPinHash);
      final saltB64 = await _storage.read(key: _keyPinSalt);

      final hasHash = hashB64 != null && hashB64.isNotEmpty;
      final hasSalt = saltB64 != null && saltB64.isNotEmpty;

      // Both missing => unconfigured (differentiated by whether history exists)
      if (!hasHash && !hasSalt) {
        if (hasExistingEntries) {
          return JournalPinStatus.unconfiguredWithHistory;
        }
        return JournalPinStatus.unconfigured;
      }

      // One present without the other => partial/corrupted
      if (!hasHash || !hasSalt) {
        return JournalPinStatus.corruptedOrInaccessible;
      }

      final hash = base64Decode(hashB64);
      final salt = base64Decode(saltB64);
      if (hash.length != 32 || salt.length != 16) {
        return JournalPinStatus.corruptedOrInaccessible;
      }

      return JournalPinStatus.configured;
    } catch (_) {
      // Secure storage read error (e.g. KeyStore lock) fails closed
      return JournalPinStatus.corruptedOrInaccessible;
    }
  }

  /// Backward-compatible check that fails closed:
  /// Returns false ONLY when the PIN is genuinely unconfigured on a clean install.
  /// Returns true when the PIN is configured, when metadata is corrupted/inaccessible,
  /// or when historical entries exist requiring PIN enrollment before reveal.
  static Future<bool> hasPin({bool hasExistingEntries = false}) async {
    final status = await checkPinStatus(hasExistingEntries: hasExistingEntries);
    return status != JournalPinStatus.unconfigured;
  }

  static Future<void> setPin(String pin) async {
    _assertPinFormat(pin);
    final status = await checkPinStatus();
    if (status == JournalPinStatus.corruptedOrInaccessible) {
      throw StateError(
        'Cannot configure new PIN while existing PIN metadata is corrupted or inaccessible.',
      );
    }
    final salt = _randomBytes(16);
    final hash = await _hashPin(pin, salt);
    await _storage.write(key: _keyPinSalt, value: base64Encode(salt));
    await _storage.write(key: _keyPinHash, value: base64Encode(hash));
    unlockSession();
  }

  static Future<void> clearPin() async {
    try {
      await _storage.delete(key: _keyPinHash);
      await _storage.delete(key: _keyPinSalt);
    } catch (_) {}
    lockSession();
  }

  static Future<bool> verifyPin(String pin) async {
    try {
      final status = await checkPinStatus();
      if (status != JournalPinStatus.configured) return false;

      final saltB64 = await _storage.read(key: _keyPinSalt);
      final hashB64 = await _storage.read(key: _keyPinHash);
      if (saltB64 == null || saltB64.isEmpty) return false;
      if (hashB64 == null || hashB64.isEmpty) return false;
      final candidate = await _hashPin(pin, base64Decode(saltB64));
      var diff = 0;
      final stored = base64Decode(hashB64);
      if (stored.length != candidate.length) return false;
      for (var i = 0; i < stored.length; i++) {
        diff |= stored[i] ^ candidate[i];
      }
      return diff == 0;
    } catch (_) {
      return false;
    }
  }

  /// Loads the journal master key from secure storage.
  ///
  /// Fail-closed safety property:
  /// If existing encrypted entries or a configured PIN are present, and the key
  /// cannot be retrieved from secure storage (due to storage error, Keystore
  /// lockout, or missing key), this method throws [MasterKeyInaccessibleException]
  /// instead of generating a new random key that would corrupt or lock out existing
  /// journal entries. A new key is generated ONLY for a fresh installation.
  static Future<Uint8List> loadMasterKey({bool? hasExistingEntries}) async {
    String? existing;
    try {
      existing = await _storage.read(key: _keyMaster);
    } catch (e) {
      throw MasterKeyInaccessibleException(
        'Failed to read journal master key from secure storage: $e',
        cause: e,
      );
    }

    if (existing != null && existing.isNotEmpty) {
      return Uint8List.fromList(base64Decode(existing));
    }

    // Key is missing or empty in secure storage.
    // Verify whether existing journal history is present.
    if (hasExistingEntries == true) {
      throw const MasterKeyInaccessibleException(
        'Existing journal history found, but master key was not found in secure storage. '
        'Refusing to generate a replacement key to prevent user data loss.',
      );
    }

    // Clean first-time installation: generate and persist fresh key.
    final key = _randomBytes(32);
    try {
      await _storage.write(key: _keyMaster, value: base64Encode(key));
    } catch (e) {
      throw MasterKeyInaccessibleException(
        'Failed to persist new journal master key to secure storage: $e',
        cause: e,
      );
    }
    return Uint8List.fromList(key);
  }

  static Future<String> encrypt(String plaintext, Uint8List masterKey) async {
    final secretBox = await _aes.encrypt(
      utf8.encode(plaintext),
      secretKey: SecretKey(masterKey),
    );
    final payload = <int>[
      ...secretBox.nonce,
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ];
    return 'ENC2_${base64Encode(payload)}';
  }

  static Future<String?> decrypt(
      String ciphertext, Uint8List masterKey) async {
    decryptCallCount++;
    if (!ciphertext.startsWith('ENC2_')) {
      return decryptLegacy(ciphertext);
    }
    try {
      final raw = base64Decode(ciphertext.substring(5));
      final box = SecretBox(
        raw.sublist(12, raw.length - 16),
        nonce: raw.sublist(0, 12),
        mac: Mac(raw.sublist(raw.length - 16)),
      );
      final clear = await _aes.decrypt(
        box,
        secretKey: SecretKey(masterKey),
      );
      return utf8.decode(clear);
    } catch (_) {
      return null;
    }
  }

  static String? decryptLegacy(String ciphertext) {
    if (!ciphertext.startsWith('ENC_')) return ciphertext;
    try {
      return utf8.decode(base64Decode(ciphertext.substring(4)));
    } catch (_) {
      return null;
    }
  }

  /// Safely upgrades historical unencrypted (or legacy ENC_) journal entries to ENC2_ encryption.
  ///
  /// Invariants:
  /// 1. Idempotent: entries already prefixed with 'ENC2_' are left untouched.
  /// 2. Non-destructive: if decryption or re-encryption fails, the entry is NOT modified.
  /// 3. Dependent on successful master key recovery: if key cannot be loaded or is invalid,
  ///    no database records are modified.
  static Future<int> upgradeHistoricalEntries(
    RecoveryDatabase database,
    Uint8List masterKey,
  ) async {
    final entries = await database.select(database.journalEntries).get();
    // Decrypt + re-encrypt first, outside any transaction: crypto is
    // in-memory work that must not hold the SQLite write lock. Only the
    // writes run in one transaction, so a failure mid-upgrade can no
    // longer leave a mixed ENC_/ENC2_ state (previously every row was its
    // own auto-commit).
    final toUpdate = <JournalEntry>[];
    for (final entry in entries) {
      if (entry.contentEncrypted.startsWith('ENC2_')) {
        continue;
      }
      final plain = await decrypt(entry.contentEncrypted, masterKey);
      if (plain != null && plain.isNotEmpty) {
        final reEncrypted = await encrypt(plain, masterKey);
        toUpdate.add(entry.copyWith(contentEncrypted: reEncrypted));
      }
    }
    if (toUpdate.isEmpty) {
      return 0;
    }
    await database.transaction(() async {
      for (final updated in toUpdate) {
        await database.updateJournalEntry(updated);
      }
    });
    return toUpdate.length;
  }

  static void _assertPinFormat(String pin) {
    if (pin.length != pinLength || int.tryParse(pin) == null) {
      throw ArgumentError('PIN must be exactly $pinLength digits');
    }
  }

  static Future<List<int>> _hashPin(String pin, List<int> salt) async {
    final key = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode('recovery-journal:$pin')),
      nonce: salt,
    );
    return key.extractBytes();
  }

  static List<int> _randomBytes(int length) => List<int>.generate(
      length, (_) => Random.secure().nextInt(256),
      growable: false);
}
