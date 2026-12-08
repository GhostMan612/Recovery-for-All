// lib/services/journal_crypto_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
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

  /// PIN-wrapped copy of the master key (T5): the 32-byte master key
  /// AES-GCM-encrypted under a PIN-derived wrapping key, stored as
  /// `WRAP1_<base64(nonce | ciphertext | mac)>`. The wrapping key is
  /// derived from the PIN at unlock time and is never stored. See
  /// [migrateMasterKeyToPinWrap].
  static const String _keyMasterWrapped = 'journal_master_key_wrapped_v1';

  /// Salt for the PIN-to-wrapping-key derivation. Distinct from the PIN
  /// auth salt: the wrapping key must not be derivable from the stored
  /// auth hash, so it gets its own salt and its own domain-separated
  /// secret (`recovery-journal:wrap:$pin`).
  static const String _keyPinWrapSalt = 'journal_pin_wrap_salt_v1';

  static const _storage = FlutterSecureStorage();

  static final Pbkdf2 _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 150000,
    bits: 256,
  );

  /// Wrapping-key derivation: same cost as the auth KDF (150k iterations),
  /// different secret label and different salt, so the wrapping key is
  /// computationally independent of the stored auth hash. Knowing the
  /// stored hash must never be enough to unwrap the master key.
  static final Pbkdf2 _kdfWrap = Pbkdf2(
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

  /// PIN-derived wrapping key for this session, held in memory only.
  /// Set by [verifyPin] (wrapped installs) and by [setPin] /
  /// [migrateMasterKeyToPinWrap] when they wrap a key. Cleared by
  /// [lockSession] — which the app lifecycle observer calls on
  /// backgrounding — so a locked session holds no key material at all.
  /// Never persisted: re-deriving it is what the PIN entry is for.
  static Uint8List? _sessionWrapKey;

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
  /// Drops the in-memory wrapping key with the session: a locked session
  /// holds no key material, so [loadMasterKey] cannot unwrap a wrapped
  /// master key until the PIN is entered again.
  static void lockSession() {
    _sessionUnlocked = false;
    _sessionWrapKey = null;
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
    // PIN change on a migrated install: re-wrap the master key under the
    // new PIN BEFORE the stored hash rotates, so a failed re-wrap leaves
    // the old PIN verifying and the journal readable. Pre-migration
    // installs (raw key only, no wrapped copy) pay no second derivation
    // here; the first journal unlock wraps via
    // [migrateMasterKeyToPinWrap]. The re-wrap resolves the key from the
    // cached session wrapping key when one exists, else from the retained
    // raw copy (see the recovery note on [_keyMaster]). The wrapped-copy
    // read throws on a storage error rather than silently skipping the
    // re-wrap: a stale wrapped copy under the old PIN would lock the
    // journal after the hash rotates.
    String? existingWrapped;
    try {
      existingWrapped = await _storage.read(key: _keyMasterWrapped);
    } catch (e) {
      throw StateError(
        'Cannot change PIN while secure storage is unreadable: $e',
      );
    }
    if (existingWrapped != null && existingWrapped.isNotEmpty) {
      final masterKey = await _resolveMasterKeyForRewrap();
      if (masterKey != null) {
        final wrapSalt = await _ensureWrapSalt();
        final wrapKey = await _deriveWrapKey(pin, wrapSalt);
        final wrappedValue = await _wrapKey(masterKey, wrapKey);
        await _storage.write(key: _keyMasterWrapped, value: wrappedValue);
        final check = await _unwrapKey(wrappedValue, wrapKey);
        if (check == null || !_bytesEqual(check, masterKey)) {
          try {
            await _storage.delete(key: _keyMasterWrapped);
          } catch (_) {}
          throw StateError(
            'PIN change aborted: the re-wrapped master key failed '
            'verification. The previous PIN still works.',
          );
        }
        _sessionWrapKey = wrapKey;
      }
      // masterKey == null (wrapped copy unreadable AND no raw copy):
      // the journal was already unrecoverable before this call. Leave the
      // stale wrapped copy alone; do not delete the only remaining copy.
    }
    await _storage.write(key: _keyPinSalt, value: base64Encode(salt));
    await _storage.write(key: _keyPinHash, value: base64Encode(hash));
    unlockSession();
  }

  static Future<void> clearPin() async {
    try {
      await _storage.delete(key: _keyPinHash);
      await _storage.delete(key: _keyPinSalt);
      // The wrapped copy dies with the PIN: without the PIN its wrapping
      // key is unrecoverable. The raw copy is deliberately KEPT — it is
      // the recovery path for the biometric forgotten-PIN reset (the
      // journal survives a reset and re-enrollment re-wraps it via
      // [migrateMasterKeyToPinWrap]). Deleting the raw copy here would
      // make a forgotten PIN a permanent journal lockout.
      await _storage.delete(key: _keyMasterWrapped);
      await _storage.delete(key: _keyPinWrapSalt);
    } catch (_) {}
    lockSession();
  }

  static Future<bool> verifyPin(String pin) async {
    try {
      final status = await checkPinStatus();
      if (status != JournalPinStatus.configured) return false;

      // Wrapped installs: the wrapped master key itself is the verifier.
      // Deriving the wrapping key from the entered PIN and unwrapping is
      // one KDF derivation — the same budget as the legacy hash check —
      // and success proves the PIN while also caching the session
      // wrapping key, so the unlock after this call needs no second
      // derivation. A wrong PIN fails the AES-GCM authentication and
      // returns false exactly like a hash mismatch.
      final wrapped = await _readWrappedOrNull();
      if (wrapped != null) {
        final wrapSaltB64 = await _storage.read(key: _keyPinWrapSalt);
        if (wrapSaltB64 == null || wrapSaltB64.isEmpty) return false;
        final wrapKey =
            await _deriveWrapKey(pin, base64Decode(wrapSaltB64));
        final key = await _unwrapKey(wrapped, wrapKey);
        if (key == null) return false;
        _sessionWrapKey = wrapKey;
        return true;
      }

      // Legacy hash path (pre-migration installs, no wrapped copy yet).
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
  /// Resolution order:
  /// 1. Wrapped copy ([_keyMasterWrapped]) + cached session wrapping key
  ///    — the primary path once [migrateMasterKeyToPinWrap] has run. The
  ///    key is unwrapped in memory; the PIN-derived wrapping key is never
  ///    stored.
  /// 2. Raw copy ([_keyMaster]) — pre-wrap installs, and the recovery path
  ///    for the biometric forgotten-PIN reset (see [clearPin]). Kept
  ///    deliberately: deleting it would make a forgotten PIN a permanent
  ///    journal lockout, and gratitude / tickets / export callers load the
  ///    key without a journal unlock. Removing this fallback is a product
  ///    decision (it requires gating those callers behind a journal
  ///    unlock), not a migration detail.
  ///
  /// Fail-closed safety property:
  /// If existing encrypted entries or a configured PIN are present, and the key
  /// cannot be retrieved from secure storage (due to storage error, Keystore
  /// lockout, or missing key), this method throws [MasterKeyInaccessibleException]
  /// instead of generating a new random key that would corrupt or lock out existing
  /// journal entries. A new key is generated ONLY for a fresh installation.
  ///
  /// [requireUnlocked] turns the journal's UI gate into a real decryption
  /// gate at this layer: when a wrapped copy exists but the session holds
  /// no wrapping key (locked, or never unlocked), the call throws instead
  /// of silently falling back to the raw copy. Journal callers pass true;
  /// gratitude / tickets / export callers use the default false until
  /// they are gated behind a journal unlock.
  static Future<Uint8List> loadMasterKey({
    bool? hasExistingEntries,
    bool requireUnlocked = false,
  }) async {
    String? wrapped;
    try {
      wrapped = await _storage.read(key: _keyMasterWrapped);
    } catch (e) {
      throw MasterKeyInaccessibleException(
        'Failed to read journal master key from secure storage: $e',
        cause: e,
      );
    }
    if (wrapped != null && wrapped.isNotEmpty) {
      final sessionKey = _sessionWrapKey;
      if (sessionKey != null) {
        final key = await _unwrapKey(wrapped, sessionKey);
        if (key != null) return key;
        // A cached session key that cannot unwrap the stored copy means
        // the wrapped copy is corrupt. The journal gate fails closed;
        // legacy callers fall through to the raw recovery copy.
        if (requireUnlocked) {
          throw const MasterKeyInaccessibleException(
            'Stored PIN-wrapped master key could not be unwrapped with '
            'the current session key.',
          );
        }
      } else if (requireUnlocked) {
        throw const MasterKeyInaccessibleException(
          'Journal is PIN-wrapped and the session is locked. Verify the '
          'PIN before loading the master key.',
        );
      }
    }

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

  /// One-time migration: wraps the legacy raw master key under the
  /// PIN-derived wrapping key (T5).
  ///
  /// Runs on the first journal unlock after upgrade (called from the
  /// journal screen with the PIN the user just entered). Idempotent:
  /// a wrapped copy already present returns true immediately, and a
  /// second call costs no derivation. Best-effort: storage failures
  /// return false and the next unlock retries; the journal still opens
  /// on the raw copy, so a failed migration never locks a user out.
  ///
  /// The raw copy is NOT deleted (see [loadMasterKey]): it is the
  /// recovery path for the biometric forgotten-PIN reset, and the
  /// fallback for callers that load the key without a journal unlock.
  /// The wrapped copy becomes the primary path; the raw copy is only
  /// read when no session wrapping key is cached.
  static Future<bool> migrateMasterKeyToPinWrap({String? pin}) async {
    try {
      final existingWrapped = await _readWrappedOrNull();
      if (existingWrapped != null) return true;

      // Resolve the wrapping key: prefer the cached session key (zero
      // derivations), else derive from the PIN the caller just verified.
      Uint8List? wrapKey = _sessionWrapKey;
      if (wrapKey == null) {
        if (pin == null) return false;
        _assertPinFormat(pin);
        final wrapSalt = await _ensureWrapSalt();
        wrapKey = await _deriveWrapKey(pin, wrapSalt);
      } else {
        // A cached session key is only trustworthy if its salt is still
        // stored; without it a later unlock could never re-derive the
        // same key, orphaning the wrapped copy. Defer instead.
        final storedSalt = await _storage.read(key: _keyPinWrapSalt);
        if (storedSalt == null || storedSalt.isEmpty) return false;
      }

      // Migration must never invent a key: no raw copy means there is
      // nothing to migrate (fresh install mints its key on open, and the
      // next unlock wraps it).
      final raw = await _readRawMasterKeyOrNull();
      if (raw == null) return false;

      final wrappedValue = await _wrapKey(raw, wrapKey);
      await _storage.write(key: _keyMasterWrapped, value: wrappedValue);
      // Verify the round-trip before trusting the wrapped copy.
      final check = await _unwrapKey(wrappedValue, wrapKey);
      if (check == null || !_bytesEqual(check, raw)) {
        try {
          await _storage.delete(key: _keyMasterWrapped);
        } catch (_) {}
        return false;
      }
      _sessionWrapKey = wrapKey;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Re-encrypts every journal row under a fresh master key and persists
  /// the new key (T5 key rotation).
  ///
  /// Safety contract: all rows are decrypted and re-encrypted in memory
  /// first; ANY row that cannot be decrypted with the current key aborts
  /// the rotation before a single write, so a corrupt row can never leave
  /// the journal half-rotated. The rewritten rows land in one transaction
  /// and the result is verified by reading them back under the new key.
  /// The new key is persisted (wrapped when a PIN is configured, raw
  /// otherwise) before the row rewrite; the sub-second window between the
  /// key persist and the transaction commit is the same class of window
  /// [upgradeHistoricalEntries] already carries, and the app's
  /// `VACUUM INTO` backup is the recovery path if the device dies inside
  /// it.
  ///
  /// [pin] supplies the PIN for re-wrapping when a PIN is configured and
  /// no session wrapping key is cached (e.g. rotation triggered from a
  /// settings flow that just verified the PIN). Callers must pass the
  /// just-verified PIN, not a guessed one: a wrong PIN wraps the new key
  /// under the wrong key (the raw recovery copy still restores access
  /// via a biometric PIN reset). Rotation with a configured PIN and
  /// neither a cached session key nor [pin] throws instead of
  /// downgrading the new key to raw-only storage.
  ///
  /// No UI trigger is wired in this change: there is no natural settings
  /// entry for rotation yet. The function + tests are the deliverable;
  /// the settings entry is specced for a follow-up.
  static Future<Uint8List> rotateMasterKey(
    RecoveryDatabase database, {
    String? pin,
  }) async {
    final oldKey = await loadMasterKey();
    final newKey = Uint8List.fromList(_randomBytes(32));

    // Phase 1: re-encrypt everything in memory. Any failure aborts
    // BEFORE any write (no key persist, no row rewrite).
    final entries = await database.select(database.journalEntries).get();
    final toUpdate = <JournalEntry>[];
    for (final entry in entries) {
      final plain = entry.contentEncrypted.startsWith('ENC2_')
          ? await decrypt(entry.contentEncrypted, oldKey)
          : _readLegacyPlaintext(entry.contentEncrypted);
      if (plain == null) {
        throw StateError(
          'Key rotation aborted: entry ${entry.id} could not be '
          'decrypted with the current key. No rows were modified.',
        );
      }
      var updated =
          entry.copyWith(contentEncrypted: await encrypt(plain, newKey));
      if (entry.labelsEncrypted != null) {
        final labelPlain =
            await decrypt(entry.labelsEncrypted!, oldKey);
        if (labelPlain == null) {
          throw StateError(
            'Key rotation aborted: labels for entry ${entry.id} could '
            'not be decrypted with the current key. No rows were modified.',
          );
        }
        updated = updated.copyWith(
          labelsEncrypted: Value(await encrypt(labelPlain, newKey)),
        );
      }
      toUpdate.add(updated);
    }

    // Phase 2: persist the new key (wrapped when a PIN is configured).
    await _persistMasterKey(newKey, pin: pin);

    // Phase 3: rewrite the rows in one transaction.
    if (toUpdate.isNotEmpty) {
      await database.transaction(() async {
        for (final updated in toUpdate) {
          await database.updateJournalEntry(updated);
        }
      });
    }

    // Phase 4: verify by reading every row back under the new key.
    final verifyRows = await database.select(database.journalEntries).get();
    for (final row in verifyRows) {
      final plain = await decrypt(row.contentEncrypted, newKey);
      if (plain == null) {
        throw StateError(
          'Key rotation verification failed for entry ${row.id} after '
          'the rewrite. The new key is persisted; restore from backup '
          'if entries do not open.',
        );
      }
      if (row.labelsEncrypted != null &&
          await decrypt(row.labelsEncrypted!, newKey) == null) {
        throw StateError(
          'Key rotation verification failed for labels of entry '
          '${row.id} after the rewrite.',
        );
      }
    }
    return newKey;
  }

  /// Persists [newKey] as the current master key: raw copy always, plus
  /// the PIN-wrapped copy when a PIN is configured. Throws instead of
  /// downgrading to raw-only storage when a PIN is configured but no
  /// wrapping key can be resolved.
  static Future<void> _persistMasterKey(
    Uint8List newKey, {
    String? pin,
  }) async {
    final status = await checkPinStatus();
    if (status == JournalPinStatus.corruptedOrInaccessible) {
      throw StateError(
        'Key rotation refused: PIN metadata is corrupted or inaccessible.',
      );
    }
    if (status == JournalPinStatus.configured) {
      Uint8List? wrapKey = _sessionWrapKey;
      if (wrapKey == null) {
        if (pin == null) {
          throw StateError(
            'Key rotation with a configured PIN requires the PIN (or an '
            'unlocked session) to re-wrap the new master key.',
          );
        }
        _assertPinFormat(pin);
        final wrapSalt = await _ensureWrapSalt();
        wrapKey = await _deriveWrapKey(pin, wrapSalt);
      }
      final wrappedValue = await _wrapKey(newKey, wrapKey);
      final check = await _unwrapKey(wrappedValue, wrapKey);
      if (check == null || !_bytesEqual(check, newKey)) {
        throw StateError(
          'Key rotation aborted: wrapped-key verification failed. No key '
          'material was changed.',
        );
      }
      await _storage.write(key: _keyMasterWrapped, value: wrappedValue);
      _sessionWrapKey = wrapKey;
    } else {
      // No PIN: a wrapped copy without a PIN cannot be unwrapped, so any
      // stale one is removed rather than left to confuse later loads.
      try {
        await _storage.delete(key: _keyMasterWrapped);
      } catch (_) {}
    }
    await _storage.write(key: _keyMaster, value: base64Encode(newKey));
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

  /// Legacy payload reader. Fail-closed (T3): an unprefixed row is
  /// plaintext that was never encrypted, and returning it as-is let
  /// locked screens read journal content without the PIN. Unprefixed
  /// rows now return null; they are recovered only by the migration in
  /// [upgradeHistoricalEntries], which reads them through the
  /// migration-only [_readLegacyPlaintext] and rewrites them as ENC2_.
  /// The retired `ENC_` base64 format still decodes: it is obfuscation,
  /// not encryption, and it is also migrated by
  /// [upgradeHistoricalEntries], but decoding it here preserves the
  /// pre-migration read path for rows the migration has not reached yet.
  static String? decryptLegacy(String ciphertext) {
    if (!ciphertext.startsWith('ENC_')) return null;
    try {
      return utf8.decode(base64Decode(ciphertext.substring(4)));
    } catch (_) {
      return null;
    }
  }

  /// Migration-only legacy reader (T3): returns the plaintext behind a
  /// pre-encryption row so [upgradeHistoricalEntries] can re-encrypt it.
  /// Unprefixed rows are returned as-is (they ARE the plaintext);
  /// `ENC_` rows are base64-decoded. Returns null for ENC2_ rows and for
  /// undecodable payloads. Never called from a read path — only the
  /// migration may treat a stored value as plaintext.
  static String? _readLegacyPlaintext(String ciphertext) {
    if (ciphertext.startsWith('ENC2_')) return null;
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
  /// 4. Fail-closed read path: legacy rows are read through the
  ///    migration-only [_readLegacyPlaintext], never through [decrypt] —
  ///    [decrypt] returns null for unprefixed rows since T3, so routing
  ///    the migration through it would silently skip every plaintext row.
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
      final plain = _readLegacyPlaintext(entry.contentEncrypted);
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

  /// Derives the master-key wrapping key from the PIN. Domain-separated
  /// from [_hashPin] (different secret label, different salt) so the
  /// wrapping key cannot be recomputed from the stored auth hash.
  static Future<Uint8List> _deriveWrapKey(
      String pin, List<int> wrapSalt) async {
    final key = await _kdfWrap.deriveKey(
      secretKey: SecretKey(utf8.encode('recovery-journal:wrap:$pin')),
      nonce: wrapSalt,
    );
    return Uint8List.fromList(await key.extractBytes());
  }

  /// AES-GCM-encrypts [masterKey] under [wrapKey].
  /// Format: `WRAP1_<base64(nonce | ciphertext | mac)>`, mirroring ENC2_.
  static Future<String> _wrapKey(
      Uint8List masterKey, Uint8List wrapKey) async {
    final secretBox = await _aes.encrypt(
      masterKey,
      secretKey: SecretKey(wrapKey),
    );
    final payload = <int>[
      ...secretBox.nonce,
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ];
    return 'WRAP1_${base64Encode(payload)}';
  }

  /// AES-GCM-decrypts a [wrapped] master key under [wrapKey].
  /// Returns null for a malformed payload, a wrong key, or a payload
  /// whose length is not exactly one 32-byte key.
  static Future<Uint8List?> _unwrapKey(
      String wrapped, Uint8List wrapKey) async {
    if (!wrapped.startsWith('WRAP1_')) return null;
    try {
      final raw = base64Decode(wrapped.substring(6));
      final box = SecretBox(
        raw.sublist(12, raw.length - 16),
        nonce: raw.sublist(0, 12),
        mac: Mac(raw.sublist(raw.length - 16)),
      );
      final clear = await _aes.decrypt(
        box,
        secretKey: SecretKey(wrapKey),
      );
      if (clear.length != 32) return null;
      return Uint8List.fromList(clear);
    } catch (_) {
      return null;
    }
  }

  /// Reads the stored wrap salt, or mints + stores one (16 random bytes).
  static Future<List<int>> _ensureWrapSalt() async {
    final stored = await _storage.read(key: _keyPinWrapSalt);
    if (stored != null && stored.isNotEmpty) {
      final salt = base64Decode(stored);
      if (salt.length == 16) return salt;
    }
    final salt = _randomBytes(16);
    await _storage.write(key: _keyPinWrapSalt, value: base64Encode(salt));
    return salt;
  }

  /// Reads the raw legacy master key without minting or throwing for a
  /// missing key. Null means "no raw copy exists".
  static Future<Uint8List?> _readRawMasterKeyOrNull() async {
    try {
      final existing = await _storage.read(key: _keyMaster);
      if (existing == null || existing.isEmpty) return null;
      return Uint8List.fromList(base64Decode(existing));
    } catch (_) {
      return null;
    }
  }

  /// Reads the stored PIN-wrapped master key, or null when absent/empty.
  /// Storage errors also read as null: callers that need fail-closed
  /// semantics ([loadMasterKey]) do their own throwing read.
  static Future<String?> _readWrappedOrNull() async {
    try {
      final wrapped = await _storage.read(key: _keyMasterWrapped);
      if (wrapped == null || wrapped.isEmpty) return null;
      return wrapped;
    } catch (_) {
      return null;
    }
  }

  /// Resolves the current master key for a PIN-change re-wrap: the
  /// cached session wrapping key first, else the retained raw copy.
  /// Returns null when neither can produce the key.
  static Future<Uint8List?> _resolveMasterKeyForRewrap() async {
    final sessionKey = _sessionWrapKey;
    if (sessionKey != null) {
      final wrapped = await _readWrappedOrNull();
      if (wrapped != null) {
        final key = await _unwrapKey(wrapped, sessionKey);
        if (key != null) return key;
      }
    }
    return _readRawMasterKeyOrNull();
  }

  static bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static List<int> _randomBytes(int length) => List<int>.generate(
      length, (_) => Random.secure().nextInt(256),
      growable: false);
}
