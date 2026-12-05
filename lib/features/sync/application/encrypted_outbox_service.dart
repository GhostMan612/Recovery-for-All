// lib/features/sync/application/encrypted_outbox_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:drift/drift.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/sync/domain/sync_delta.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

/// RP-04: encrypted local delta outbox inside the single SQLCipher connection.
///
/// Local rows are the source of truth. Nothing here opens a second database,
/// writes a plaintext cache file, or exports journal content. Cloud flush is a
/// hard refusal until both trust gates are verified.
class EncryptedOutboxService {
  const EncryptedOutboxService._();

  static Future<int> nextSequence(RecoveryDatabase db, String ownerKeyHash) async {
    final rows = await _ordered(db, ownerKeyHash);
    if (rows.isEmpty) return 1;
    return rows.last.sequence + 1;
  }

  static Future<int> countForOwner(
      RecoveryDatabase db, String ownerKeyHash) async {
    return (await _ordered(db, ownerKeyHash)).length;
  }

  static Future<List<SyncOutboxEntry>> pageForOwner(
    RecoveryDatabase db,
    String ownerKeyHash, {
    required int offset,
    required int size,
  }) async {
    return SyncDelta.page(await _ordered(db, ownerKeyHash),
        offset: offset, size: size);
  }

  static Future<SyncOutboxEntry> append({
    required RecoveryDatabase db,
    required String ownerKeyHash,
    required String entityType,
    required String entityId,
    required String deltaJson,
    required int nowMs,
    Uint8List? overrideKey,
  }) async {
    if (!SyncDelta.isValidOwnerKey(ownerKeyHash)) {
      throw ArgumentError.value(ownerKeyHash, 'ownerKeyHash',
          'must be a 32-byte base64 Ed25519 public key, never an alias');
    }
    final key = overrideKey ??
        await JournalCryptoService.loadMasterKey(
          // Any stored row for this owner means a key was minted before: a
          // missing key must throw rather than mint a replacement that would
          // orphan old deltas. A fresh install has no rows, so the first
          // append still mints its key.
          hasExistingEntries: await countForOwner(db, ownerKeyHash) > 0,
        );
    final ciphertext = await JournalCryptoService.encrypt(deltaJson, key);
    final sequence = await nextSequence(db, ownerKeyHash);
    final entry = SyncOutboxEntriesCompanion.insert(
      id: '${ownerKeyHash.substring(0, 8)}-$sequence-$entityId',
      ownerKeyHash: ownerKeyHash,
      entityType: entityType,
      entityId: entityId,
      deltaEncrypted: ciphertext,
      sequence: sequence,
      createdAtMs: nowMs,
    );
    await db.into(db.syncOutboxEntries).insert(entry);
    return (await _ordered(db, ownerKeyHash)).last;
  }

  static Future<CountCheck> reconcile({
    required RecoveryDatabase db,
    required String ownerKeyHash,
    required int? remoteCount,
  }) async {
    final local = await countForOwner(db, ownerKeyHash);
    final result = SyncDelta.compareCounts(
        localCount: local, remoteCount: remoteCount);
    if (result == CountCheck.divergence) {
      // Clear only this owner's rows. Peer-chosen aliases can never be used as
      // the scoping key (see SyncDelta.isValidOwnerKey).
      await clearOwner(db, ownerKeyHash);
    }
    return result;
  }

  /// Re-keys every row stamped with [fromOwnerKeyHash] to [toOwnerKeyHash].
  /// Idempotent: once no rows carry the old key it updates zero rows.
  /// Used once, on flush, to adopt rows stamped with the pre-fix constant
  /// owner key (identical on every install) under the real per-install key.
  static Future<int> rekeyOwner(
    RecoveryDatabase db, {
    required String fromOwnerKeyHash,
    required String toOwnerKeyHash,
  }) async {
    if (fromOwnerKeyHash == toOwnerKeyHash) return 0;
    return (db.update(db.syncOutboxEntries)
          ..where((t) => t.ownerKeyHash.equals(fromOwnerKeyHash)))
        .write(SyncOutboxEntriesCompanion(ownerKeyHash: Value(toOwnerKeyHash)));
  }

  /// Unsynced rows for one owner — the gate for the post-flush reconcile:
  /// reconcile must never run while rows are still pending, because a
  /// divergence clears this owner's rows, including undelivered ones.
  static Future<int> countUnsyncedForOwner(
      RecoveryDatabase db, String ownerKeyHash) async {
    final rows = await (db.select(db.syncOutboxEntries)
          ..where((t) =>
              t.ownerKeyHash.equals(ownerKeyHash) & t.synced.equals(false)))
        .get();
    return rows.length;
  }

  static Future<int> clearOwner(
      RecoveryDatabase db, String ownerKeyHash) async {
    return (db.delete(db.syncOutboxEntries)
          ..where((t) => t.ownerKeyHash.equals(ownerKeyHash)))
        .go();
  }

  static Future<String> decryptDelta(
    SyncOutboxEntry entry, {
    Uint8List? overrideKey,
  }) async {
    // The entry carries ciphertext, so history exists by construction: a
    // missing key must throw rather than mint a replacement.
    final key = overrideKey ??
        await JournalCryptoService.loadMasterKey(hasExistingEntries: true);
    return (await JournalCryptoService.decrypt(entry.deltaEncrypted, key)) ?? '';
  }

  static Future<List<SyncOutboxEntry>> _ordered(
      RecoveryDatabase db, String ownerKeyHash) {
    return (db.select(db.syncOutboxEntries)
          ..where((t) => t.ownerKeyHash.equals(ownerKeyHash))
          ..orderBy([
            (t) => OrderingTerm.asc(t.sequence),
          ]))
        .get();
  }
}
