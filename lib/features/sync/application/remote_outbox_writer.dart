// lib/features/sync/application/remote_outbox_writer.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/sync/domain/sync_delta.dart';

/// RP-04 remote flush for the PRIVATE encrypted outbox.
///
/// Deliberately narrow: it writes only `syncOutboxes/{uid}/deltas/{docId}`,
/// where `{uid}` comes from the signed-in Firebase user (never a caller-chosen
/// alias) and is compared to `request.auth.uid` by `firestore_v2.rules`.
/// It does not touch the Circle feed, moderation, reactions or journal content.
class RemoteOutboxWriter {
  const RemoteOutboxWriter._();

  static const String collection = 'syncOutboxes';
  static const String deltas = 'deltas';

  @visibleForTesting
  static Future<void> Function(String uid, SyncOutboxEntry row)? writeOverride;

  @visibleForTesting
  static Future<int?> Function(String uid)? remoteCountOverride;

  /// Number of delta docs under `syncOutboxes/{uid}/deltas`, or null when
  /// the count cannot be fetched. Null means "unknown", never zero.
  static Future<int?> remoteCount({required String uid}) async {
    if (remoteCountOverride != null) return remoteCountOverride!(uid);
    try {
      final snap = await FirebaseFirestore.instance
          .collection(collection)
          .doc(uid)
          .collection(deltas)
          .count()
          .get();
      return snap.count;
    } catch (_) {
      return null;
    }
  }

  /// Ciphertext-only payload. Field names match the v2 rules `hasOnly` list.
  static Map<String, Object> payload(SyncOutboxEntry row) => <String, Object>{
        'ownerKeyHash': row.ownerKeyHash,
        'entityType': row.entityType,
        'deltaEncrypted': row.deltaEncrypted,
        'sequence': row.sequence,
        'createdAtMs': row.createdAtMs,
      };

  /// Flushes this owner's unsynced local deltas. Returns the number written.
  /// Local rows are the source of truth: a failed write leaves them unsynced
  /// for retry. Rows stamped with another owner's key are never touched —
  /// owner scoping is real, not just a column on the row.
  static Future<int> flush({
    required RecoveryDatabase db,
    required String ownerKeyHash,
    bool? consentOverride,
    bool? authenticatedOverride,
    String? uidOverride,
  }) async {
    final consent = consentOverride ??
        await PrivacyCapabilityService.isGranted(PrivacyCapability.cloudSync);
    final authenticated = authenticatedOverride ??
        (Firebase.apps.isNotEmpty &&
            FirebaseAuth.instance.currentUser != null);
    final uid = uidOverride ??
        (authenticated ? FirebaseAuth.instance.currentUser!.uid : '');

    // The path is built from the authenticated uid, so path binding is true by
    // construction; the rules independently enforce it server-side.
    SyncDelta.assertRemoteWritesAllowed(
      consentGranted: consent,
      authenticated: authenticated,
      uidPathBound: uid.isNotEmpty,
    );

    final pending = await (db.select(db.syncOutboxEntries)
          ..where((t) =>
              t.synced.equals(false) &
              t.ownerKeyHash.equals(ownerKeyHash))
          ..orderBy([
            (t) => OrderingTerm.asc(t.sequence),
          ]))
        .get();

    var written = 0;
    for (final row in pending) {
      try {
        if (writeOverride != null) {
          await writeOverride!(uid, row);
        } else {
          await FirebaseFirestore.instance
              .collection(collection)
              .doc(uid)
              .collection(deltas)
              .doc(row.id)
              .set(payload(row));
        }
        await (db.update(db.syncOutboxEntries)..where((t) => t.id.equals(row.id)))
            .write(const SyncOutboxEntriesCompanion(synced: Value(true)));
        written++;
      } catch (_) {
        // Keep the row unsynced. Never claim delivery that did not happen.
      }
    }
    return written;
  }
}
