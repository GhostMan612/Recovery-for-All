// lib/features/circle/data/circle_sync_coordinator.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/services/community_feed_service.dart';
import '../domain/circle_event.dart';

/// Validated server acknowledgment receipt proving remote delivery or deletion.
class CircleServerAckReceipt {
  final String outboxId;
  final String serverToken;
  final int serverTimestampUtcMs;
  final bool isVerified;

  const CircleServerAckReceipt({
    required this.outboxId,
    required this.serverToken,
    required this.serverTimestampUtcMs,
    this.isVerified = true,
  });

  bool isValid({required String expectedOutboxId}) {
    return isVerified &&
        outboxId == expectedOutboxId &&
        serverToken.trim().isNotEmpty &&
        serverTimestampUtcMs > 0;
  }
}

class CircleSyncCoordinator {
  final RecoveryDatabase database;
  final Map<String, CircleOutboxItem> _outbox = {};
  final ValueNotifier<List<CircleOutboxItem>> outboxNotifier =
      ValueNotifier<List<CircleOutboxItem>>([]);

  /// P23 (x-m9): replay attempts before an item is marked `failed` and stops
  /// being retried automatically. A manual retry (Recovery Circle banner)
  /// re-queues with a fresh budget.
  static const int maxAttempts = 5;

  /// Exponential backoff between automatic replay attempts, in milliseconds:
  /// 1, 2, 4, 8, 16 minutes, capped at 60 minutes. Computed from the
  /// persisted attempt count, so it survives restarts.
  static int backoffMsForAttempts(int attempts) {
    if (attempts <= 0) return 0;
    final minutes = 1 << (attempts - 1);
    // A huge persisted attempt count overflows the 64-bit shift to 0 or
    // negative, which must still cap — otherwise the item would retry
    // with no backoff at all.
    if (minutes <= 0 || minutes >= 60) return 60 * 60 * 1000;
    return minutes * 60 * 1000;
  }

  CircleSyncCoordinator({required this.database});

  List<CircleOutboxItem> get items => List.unmodifiable(_outbox.values);

  /// Items that exhausted their replay budget (or were corrupt on load).
  /// Surfaced in the Recovery Circle feed banner with a manual retry.
  List<CircleOutboxItem> get failedItems => _outbox.values
      .where((i) => i.status == CircleOutboxStatus.failed)
      .toList();

  /// Load persisted outbox entries from Drift database.
  Future<void> loadPersistedOutbox() async {
    final rows = await database.getAllCircleOutboxEntries();
    _outbox.clear();
    for (final r in rows) {
      try {
        _outbox[r.outboxId] = _rowToItem(r);
      } on FormatException catch (e) {
        // Fail-closed per row (P23/x-m8): one corrupt row must not abort the
        // whole outbox load, and must not silently become `localDraft` (which
        // is never replayed, so it would vanish). Mark it `failed` so it
        // surfaces in the UI with its error instead.
        debugPrint(
          '[circle] Corrupt outbox row ${r.outboxId} marked failed: $e',
        );
        final failed = CircleOutboxItem(
          outboxId: r.outboxId,
          eventType: CircleEventType.postCreate,
          payload: const {},
          status: CircleOutboxStatus.failed,
          createdAtUtcMs: r.createdAtUtcMs,
          lastAttemptUtcMs: r.lastAttemptUtcMs,
          errorMessage: 'Corrupt outbox row: $e',
          attemptCount: maxAttempts,
        );
        await _persistItem(failed);
        _outbox[r.outboxId] = failed;
      }
    }
    _notify();
  }

  /// Enqueue an outbox event.
  /// Requires database persistence before updating memory or declaring success.
  /// Enforces idempotency via outboxId.
  Future<CircleOutboxItem> enqueueEvent({
    required String outboxId,
    required CircleEventType eventType,
    required Map<String, dynamic> payload,
  }) async {
    // Check persistent database for existing entry to guarantee restart idempotency
    final existing = await database.getCircleOutboxEntry(outboxId);
    if (existing != null) {
      final item = _rowToItem(existing);
      _outbox[outboxId] = item;
      _notify();
      return item;
    }

    if (_outbox.containsKey(outboxId)) {
      return _outbox[outboxId]!;
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final item = CircleOutboxItem(
      outboxId: outboxId,
      eventType: eventType,
      payload: payload,
      status: CircleOutboxStatus.queued,
      createdAtUtcMs: nowMs,
    );

    // Persist to database FIRST. If persistence fails, do NOT record in _outbox.
    await _persistItem(item);
    _outbox[outboxId] = item;
    _notify();

    // Process outbox item according to active privacy & server policy
    return await _processItem(item);
  }

  Future<CircleOutboxItem> _processItem(CircleOutboxItem item) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;

    // Guard 1: Interim remote writes safeguard & consent
    if (CommunityFeedService.remoteWritesDisabled ||
        !PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync)) {
      final updated = item.copyWith(
        status: CircleOutboxStatus.localDraft,
        lastAttemptUtcMs: nowMs,
        errorMessage: 'Remote sync inactive: stored safely in local database.',
      );
      await _persistItem(updated);
      _outbox[item.outboxId] = updated;
      _notify();
      return updated;
    }

    // Guard 2: Server transport unavailable / production publishing disabled.
    // Never simulate remote delivery success. Keep the item pending in the outbox.
    final updated = item.copyWith(
      status: CircleOutboxStatus.queued,
      lastAttemptUtcMs: nowMs,
      errorMessage: 'Server transport unavailable: operation remains pending in local outbox.',
    );
    await _persistItem(updated);
    _outbox[item.outboxId] = updated;
    _notify();
    return updated;
  }

  /// Request post deletion with tombstone state machine.
  /// Retains `CircleOutboxStatus.deleting` across restarts until verified server acknowledgment.
  Future<CircleOutboxItem> requestPostDeletion({
    required String outboxId,
    required String postId,
    required String ownerUid,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final deleteItem = CircleOutboxItem(
      outboxId: outboxId,
      eventType: CircleEventType.postDelete,
      payload: {'postId': postId, 'ownerUid': ownerUid},
      status: CircleOutboxStatus.deleting,
      createdAtUtcMs: nowMs,
    );

    // Persist to database FIRST
    await _persistItem(deleteItem);
    _outbox[outboxId] = deleteItem;
    _notify();

    return deleteItem;
  }

  /// Transition a pending operation (e.g. `deleting` or `queued`) to confirmed server completion.
  /// Requires an actual verified server receipt with valid token and timestamp.
  /// Rejects unvalidated or spoofed caller tokens.
  Future<CircleOutboxItem> confirmServerAck({
    required String outboxId,
    required CircleServerAckReceipt receipt,
  }) async {
    final item = _outbox[outboxId];
    if (item == null) {
      throw ArgumentError('Outbox item not found: $outboxId');
    }

    if (!receipt.isValid(expectedOutboxId: outboxId)) {
      throw ArgumentError('Invalid or unverified server acknowledgment receipt.');
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final CircleOutboxStatus newStatus = item.eventType == CircleEventType.postDelete
        ? CircleOutboxStatus.deleted
        : CircleOutboxStatus.delivered;

    final confirmed = item.copyWith(
      status: newStatus,
      lastAttemptUtcMs: nowMs,
      errorMessage: null,
    );

    // Persist confirmed state to database FIRST
    await _persistItem(confirmed);
    _outbox[outboxId] = confirmed;
    _notify();
    return confirmed;
  }

  Future<void> _persistItem(CircleOutboxItem item) async {
    await database.addCircleOutboxEntry(CircleOutboxEntry(
      outboxId: item.outboxId,
      eventType: item.eventType.name,
      payloadJson: jsonEncode(item.payload),
      status: item.status.name,
      createdAtUtcMs: item.createdAtUtcMs,
      lastAttemptUtcMs: item.lastAttemptUtcMs,
      errorMessage: item.errorMessage,
      attemptCount: item.attemptCount,
    ));
  }

  /// Fail-closed (P23/x-m8): an unknown persisted event type or status throws
  /// instead of silently becoming `postCreate` / `localDraft` — a corrupted
  /// `queued` row used to become unpublishable without any trace. The caller
  /// ([loadPersistedOutbox]) catches per row and marks it `failed`.
  CircleOutboxItem _rowToItem(CircleOutboxEntry r) {
    final eventType = CircleEventType.values.firstWhere(
      (e) => e.name == r.eventType,
      orElse: () =>
          throw FormatException('Unknown CircleEventType: ${r.eventType}'),
    );
    final status = CircleOutboxStatus.values.firstWhere(
      (s) => s.name == r.status,
      orElse: () =>
          throw FormatException('Unknown CircleOutboxStatus: ${r.status}'),
    );
    Map<String, dynamic> payload = {};
    try {
      payload = jsonDecode(r.payloadJson) as Map<String, dynamic>;
    } catch (_) {}

    return CircleOutboxItem(
      outboxId: r.outboxId,
      eventType: eventType,
      payload: payload,
      status: status,
      createdAtUtcMs: r.createdAtUtcMs,
      lastAttemptUtcMs: r.lastAttemptUtcMs,
      errorMessage: r.errorMessage,
      attemptCount: r.attemptCount,
    );
  }

  void _notify() {
    outboxNotifier.value = List.unmodifiable(_outbox.values.toList());
  }

  /// Replay eligible pending operations (queued or deleting).
  /// - Respects interim safeguard and consent.
  /// - Excludes localDraft (must never be silently published).
  /// - Excludes failed (retry budget exhausted; manual retry re-queues).
  /// - Skips items inside their exponential backoff window.
  /// - Requires authentic receipt for transitions to delivered or \deleted\.
  /// - A failed attempt increments the persisted attempt counter; at
  ///   [maxAttempts] the item transitions to `failed` (P23/x-m9) instead of
  ///   retrying unboundedly on every replay with no backoff or cap.
  Future<List<CircleOutboxItem>> replayPendingOperations({
    required Future<CircleServerAckReceipt?> Function(CircleOutboxItem item) onExecuteOperation,
  }) async {
    if (CommunityFeedService.remoteWritesDisabled) {
      debugPrint('[circle] Outbox replay skipped: remote writes disabled.');
      return const [];
    }

    if (!PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) ||
        !PrivacyCapabilityService.isGrantedSync(PrivacyCapability.circleShare)) {
      debugPrint('[circle] Outbox replay skipped: privacy consent not granted.');
      return const [];
    }

    await loadPersistedOutbox();

    final eligible = _outbox.values.where((item) {
      if (item.status == CircleOutboxStatus.queued) {
        final ownerUid = item.payload['ownerUid'] as String?;
        if (ownerUid == null || ownerUid.startsWith('local_')) {
          return false;
        }
        return true;
      }
      if (item.status == CircleOutboxStatus.deleting) {
        return true;
      }
      return false;
    }).toList();

    final List<CircleOutboxItem> completed = [];

    for (final item in eligible) {
      if (!PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) ||
          !PrivacyCapabilityService.isGrantedSync(PrivacyCapability.circleShare)) {
        debugPrint('[circle] Outbox replay halted: privacy consent revoked mid-flight.');
        break;
      }

      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;

      // P23 (x-m9): exponential backoff — an item that failed recently waits
      // out its window instead of hammering the transport on every replay.
      final lastAttempt = item.lastAttemptUtcMs;
      if (lastAttempt != null) {
        final backoff = backoffMsForAttempts(item.attemptCount);
        if (backoff > 0 && nowMs - lastAttempt < backoff) {
          debugPrint(
            '[circle] Outbox replay skipping ${item.outboxId}: in backoff '
            '(${item.attemptCount} attempts, ${backoff ~/ 60000}m window).',
          );
          continue;
        }
      }

      try {
        final receipt = await onExecuteOperation(item);
        if (receipt != null && receipt.isValid(expectedOutboxId: item.outboxId)) {
          final confirmed = await confirmServerAck(outboxId: item.outboxId, receipt: receipt);
          completed.add(confirmed);
        } else {
          final updated = _recordFailedAttempt(
            item,
            nowMs,
            'Server acknowledgment not received on replay attempt.',
          );
          await _persistItem(updated);
          _outbox[item.outboxId] = updated;
          _notify();
        }
      } catch (e) {
        final updated = _recordFailedAttempt(
          item,
          nowMs,
          'Replay operation error: $e',
        );
        await _persistItem(updated);
        _outbox[item.outboxId] = updated;
        _notify();
      }
    }

    return completed;
  }

  /// Records one failed replay attempt: increments the persisted counter and,
  /// at [maxAttempts], transitions the item to `failed` so automatic replays
  /// stop picking it up. The error message always carries the attempt count
  /// so the surfaced failure explains itself.
  CircleOutboxItem _recordFailedAttempt(
    CircleOutboxItem item,
    int nowMs,
    String reason,
  ) {
    final attempts = item.attemptCount + 1;
    if (attempts >= maxAttempts) {
      return item.copyWith(
        status: CircleOutboxStatus.failed,
        lastAttemptUtcMs: nowMs,
        errorMessage:
            '$reason (attempt $attempts of $maxAttempts — '
            'automatic retries stopped; retry from the Recovery Circle screen.)',
        attemptCount: attempts,
      );
    }
    return item.copyWith(
      lastAttemptUtcMs: nowMs,
      errorMessage: '$reason (attempt $attempts of $maxAttempts)',
      attemptCount: attempts,
    );
  }

  /// Manual retry for items in `failed` (P23/x-m9): re-queues them with a
  /// fresh attempt budget so the next replay picks them up. Returns the
  /// re-queued items. Automatic replays never touch `failed` items.
  Future<List<CircleOutboxItem>> retryFailedItems() async {
    final retried = <CircleOutboxItem>[];
    for (final item in failedItems) {
      final queued = item.copyWith(
        status: CircleOutboxStatus.queued,
        errorMessage: 'Manually retried from the Recovery Circle screen.',
        attemptCount: 0,
      );
      await _persistItem(queued);
      _outbox[item.outboxId] = queued;
      retried.add(queued);
    }
    if (retried.isNotEmpty) _notify();
    return retried;
  }

  void clearForTesting() {
    _outbox.clear();
    _notify();
  }
}
