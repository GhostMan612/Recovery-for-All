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

  /// Remote writes stay disabled until BOTH remaining gates close:
  /// Circle Phase 0 trust and verified Firestore path-binding to auth uid.
  /// This is a compile-time refusal, not a settings toggle that a refactor can
  /// flip by accident.
  static const bool remoteWritesDisabled = true;

  static void assertRemoteWritesAllowed() {
    if (remoteWritesDisabled) {
      throw StateError(
        'RP-04 cloud writes are fail-closed: Circle trust gates and Firestore '
        'path-binding must be verified before any remote write is enabled.',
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

  /// An owner key must be a 32-byte Ed25519 public key encoded as base64 —
  /// never a peer-chosen alias. This is the same lesson as Invariant 11: the
  /// caller must not be able to choose the string that scopes their rows.
  static bool isValidOwnerKey(String key) {
    if (key.length != 44 || !key.endsWith('=')) return false;
    try {
      return base64.decode(key).length == 32;
    } catch (_) {
      return false;
    }
  }
}
