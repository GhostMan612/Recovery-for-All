// lib/features/sync/application/outbox_producer.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:typed_data';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/quests/domain/quest_instance.dart';
import 'package:recovery_for_all/features/sync/application/encrypted_outbox_service.dart';
import 'package:recovery_for_all/features/sync/application/sync_outbox_coordinator.dart';

/// M6: one home for every producer that enqueues into the encrypted
/// outbox.
///
/// Before this file the outbox was single-producer: only the wellness
/// check-in screen called `EncryptedOutboxService.append`. Journal,
/// quests, and fellowship each wrote locally and never staged a delta,
/// so a second device never saw them. Each producer below appends its
/// payload through the same `append` + owner key + reconcile/flush path
/// that #70 built; nothing here changes flush or reconcile behaviour.
///
/// Rules every seam follows (same as the wellness precedent):
/// - The local write happens FIRST, at the call site. Enqueue runs
///   after the row is durable, never inside the producer's transaction.
/// - Enqueue is best-effort: it returns `false` instead of throwing,
///   so an outbox failure can never fail the save / completion /
///   handshake that already succeeded.
/// - No producer's user-visible behaviour changes: same data, same
///   timing, just routed through the outbox. The flush itself stays
///   gated on cloudSync consent + an authenticated Firebase user
///   (`RemoteOutboxWriter.flush`), so enqueueing stages a delta
///   locally and sends nothing on its own.
/// - Deltas carry only what a peer needs to reconstruct the row. The
///   journal delta carries the entry's AES-GCM ciphertext
///   (`contentEncrypted`), never plaintext; `append` encrypts the
///   whole delta again under the same master key.
///
/// Deliberately NOT a producer: support tickets. `SupportTicketsScreen`
/// promises "stored only on this device ... nothing here is sent
/// anywhere" and the RP-05b design has no remote writer on that path
/// (C5). Enqueueing tickets would stage them for cloud flush and break
/// that shipped guarantee — a product decision, not a wiring gap.
class OutboxProducer {
  const OutboxProducer._();

  /// Append one delta and trigger a flush. Best-effort: returns `true`
  /// when the row landed, `false` (never a throw) on any failure.
  ///
  /// [ownerKeyHashOverride] is a test seam mirroring
  /// `SyncOutboxCoordinator.flushNow`'s override: production callers
  /// never pass it and the install's fellowship key is used.
  static Future<bool> enqueue({
    required RecoveryDatabase db,
    required String entityType,
    required String entityId,
    required String deltaJson,
    required int nowMs,
    Uint8List? overrideKey,
    String? ownerKeyHashOverride,
  }) async {
    try {
      await EncryptedOutboxService.append(
        db: db,
        ownerKeyHash:
            ownerKeyHashOverride ?? await SyncOutboxCoordinator.localOwnerKeyHash(),
        entityType: entityType,
        entityId: entityId,
        deltaJson: deltaJson,
        nowMs: nowMs,
        overrideKey: overrideKey,
      );
      SyncOutboxCoordinator.instance.triggerFlush();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Journal producer: one delta per saved entry (new entries from
  /// `JournalScreen._saveEntry`, edits from the edit sheet). The delta
  /// is the stored row — id, timestamp, mood, and the AES-GCM
  /// ciphertext — so a peer can reconstruct the entry. Labels are NOT
  /// in the v1 delta (they ride `labelsEncrypted` on the row, not the
  /// entry insert); syncing them is a follow-up, not a silent omission.
  ///
  /// [masterKey] is the session key the caller already holds, so the
  /// append does not re-read (or mint) a key behind the screen's back.
  static Future<bool> enqueueJournalEntry({
    required RecoveryDatabase db,
    required JournalEntry entry,
    Uint8List? masterKey,
  }) {
    return enqueue(
      db: db,
      entityType: 'journal_entry',
      entityId: entry.id,
      deltaJson: jsonEncode(<String, Object>{
        'id': entry.id,
        'timestamp': entry.timestamp,
        'moodRating': entry.moodRating,
        'contentEncrypted': entry.contentEncrypted,
      }),
      nowMs: entry.timestamp,
      overrideKey: masterKey,
    );
  }

  /// Wellness check-in producer. This is the original M6 producer
  /// (previously inlined in `WellnessCheckInScreen._save`); the delta
  /// string is byte-identical to the one it built there.
  static Future<bool> enqueueWellnessCheckIn({
    required RecoveryDatabase db,
    required WellnessCheckIn checkIn,
  }) {
    return enqueue(
      db: db,
      entityType: 'wellness_check_in',
      entityId: checkIn.id,
      deltaJson:
          '{"timestamp":${checkIn.timestamp},"spiritual":${checkIn.spiritual},"intellectual":${checkIn.intellectual},"emotional":${checkIn.emotional},"physical":${checkIn.physical},"social":${checkIn.social},"occupational":${checkIn.occupational}}',
      nowMs: checkIn.timestamp,
    );
  }

  /// Quest producer: one delta per COMPLETED quest, from both
  /// completion paths (`QuestProgressor.onActionCommitted` and
  /// `completeViaAlternative`). Progress increments are not deltas —
  /// only the durable completed state (plus the completion event id,
  /// so a peer can dedupe the reward) is worth syncing.
  static Future<bool> enqueueQuestCompleted({
    required RecoveryDatabase db,
    required QuestInstance instance,
    required int nowMs,
  }) {
    return enqueue(
      db: db,
      entityType: 'quest_completed',
      entityId: instance.instanceId,
      deltaJson: jsonEncode(<String, Object?>{
        'instanceId': instance.instanceId,
        'definitionId': instance.definitionId,
        'dateBucket': instance.dateBucket,
        'status': instance.status.name,
        'currentProgress': instance.currentProgress,
        'targetCount': instance.targetCount,
        'completedAtMs':
            instance.completedAt?.millisecondsSinceEpoch ?? nowMs,
        'completionEventId': instance.completionEventId,
      }),
      nowMs: nowMs,
    );
  }

  /// Fellowship producer: one delta per verified handshake, enqueued
  /// by `FellowshipSyncScreen._completeHandshake` after
  /// `recordHandshake` commits. The delta reuses the stored row's id
  /// (`syncId`) as its entity id so a peer applies the same handshake
  /// exactly once. The peer key is a public key by construction —
  /// it is shown as a QR code during the exchange.
  static Future<bool> enqueueFellowshipHandshake({
    required RecoveryDatabase db,
    required String syncId,
    required String peerAlias,
    required String peerKey,
    required String role,
    required int timestampMs,
    required int xpAwarded,
  }) {
    return enqueue(
      db: db,
      entityType: 'fellowship_handshake',
      entityId: syncId,
      deltaJson: jsonEncode(<String, Object>{
        'syncId': syncId,
        'peerAlias': peerAlias,
        'peerKeyB64': peerKey,
        'role': role,
        'timestampMs': timestampMs,
        'xpAwarded': xpAwarded,
        'attested': true,
      }),
      nowMs: timestampMs,
    );
  }
}
