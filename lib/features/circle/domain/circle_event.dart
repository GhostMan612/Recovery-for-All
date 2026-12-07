// lib/features/circle/domain/circle_event.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

enum CircleEventType {
  postCreate,
  postDelete,
  reactionAdd,
  reportSubmit,
}

enum CircleOutboxStatus {
  localDraft,
  queued,
  delivered,
  failed,
  deleting,
  deleted,
}

/// P23 (x-m9): `failed` is now a wired terminal state, not a dead value.
/// A replay attempt that fails increments [attemptCount]; at
/// [CircleSyncCoordinator.maxAttempts] the item transitions to `failed` and
/// stops being retried. A corrupt persisted row is also marked `failed` on
/// load so it surfaces in the UI instead of silently becoming `localDraft`.
/// The UI surfaces failed items (Recovery Circle banner) with a manual retry,
/// which re-queues them with a fresh attempt budget.
@immutable
class CircleOutboxItem {
  final String outboxId;
  final CircleEventType eventType;
  final Map<String, dynamic> payload;
  final CircleOutboxStatus status;
  final int createdAtUtcMs;
  final int? lastAttemptUtcMs;
  final String? errorMessage;

  /// Replay attempts consumed so far. Persisted on the outbox row
  /// (`circle_outbox_entries.attempt_count`, schema v19) so the cap survives
  /// restarts — an in-memory counter would reset on every app start, which
  /// is exactly when replays run.
  final int attemptCount;

  const CircleOutboxItem({
    required this.outboxId,
    required this.eventType,
    required this.payload,
    required this.status,
    required this.createdAtUtcMs,
    this.lastAttemptUtcMs,
    this.errorMessage,
    this.attemptCount = 0,
  });

  CircleOutboxItem copyWith({
    CircleOutboxStatus? status,
    int? lastAttemptUtcMs,
    String? errorMessage,
    int? attemptCount,
  }) {
    return CircleOutboxItem(
      outboxId: outboxId,
      eventType: eventType,
      payload: payload,
      status: status ?? this.status,
      createdAtUtcMs: createdAtUtcMs,
      lastAttemptUtcMs: lastAttemptUtcMs ?? this.lastAttemptUtcMs,
      errorMessage: errorMessage ?? this.errorMessage,
      attemptCount: attemptCount ?? this.attemptCount,
    );
  }
}
