// lib/features/sync/domain/sync_delta.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

/// Result of the RP-04 count check. Local rows are always the source of truth;
/// a divergence clears only the affected owner's rows and reloads them.
enum CountCheck { match, divergence, unknown }

class SyncDelta {
  const SyncDelta._();

  /// Explicit product decision 2026-11-29: RP-04 cloud writes are enabled for
  /// the PRIVATE outbox only. This is NOT a blanket Phase 0/Circle authorisation
  /// — moderation, reactions and shared-feed writes remain untouched.
  ///
  /// The write path is still fail-closed at runtime unless all three conditions
  /// hold: active cloudSync consent, a signed-in Firebase user, and a uid path
  /// segment equal to that user's uid (enforced by firestore_v2.rules).
  static const bool remoteWritesEnabled = true;

  static void assertRemoteWritesAllowed({
    required bool consentGranted,
    required bool authenticated,
    required bool uidPathBound,
  }) {
    if (!remoteWritesEnabled ||
        !consentGranted ||
        !authenticated ||
        !uidPathBound) {
      throw StateError(
        'RP-04 cloud write refused: requires cloudSync consent, an '
        'authenticated Firebase user, and a path bound to that user\'s uid.',
      );
    }
  }

  static CountCheck compareCounts({
    required int localCount,
    required int? remoteCount,
  }) {
    if (remoteCount == null || remoteCount < 0) return CountCheck.unknown;
    if (localCount == remoteCount) return CountCheck.match;
    return CountCheck.divergence;
  }

  /// Pages rows in stable order. The caller supplies rows already ordered by
  /// `(ownerKeyHash, sequence)` so paging cannot skip or duplicate a delta.
  static List<T> page<T>(List<T> rows, {required int offset, required int size}) {
    if (size <= 0 || offset >= rows.length) return <T>[];
    final end = (offset + size > rows.length) ? rows.length : offset + size;
    return rows.sublist(offset, end);
  }

  /// An owner key must be a server-shaped 32-byte identifier encoded as base64
  /// — never a peer-chosen alias. Local producers use an app-owned stable
  /// identifier; remote ownership is enforced by the Firestore uid path.
  /// This is the same lesson as Invariant 11: the caller must not choose the
  /// string that scopes their rows.
  static bool isValidOwnerKey(String key) {
    if (key.length != 44 || !key.endsWith('=')) return false;
    try {
      return base64.decode(key).length == 32;
    } catch (_) {
      return false;
    }
  }
}
