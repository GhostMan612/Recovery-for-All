// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/heavy_op_guard.dart
//
// Single-slot guard for heavy work (X-M2, Dart/Flutter 10-pack Pack 8 §25a).
//
// A 2.7 GB GGUF download, GGUF inference, and a PDF fetch must never overlap
// on a 4 GB phone: two downloads used to open a second writer on the same
// `${model.id}.gguf.tmp` path (the SHA-256 check then failed on a mixed file,
// or worse passed on one), and a load during generation disposed the native
// llama context mid-generation. One slot, one owner, fail fast.
//
// Rejection, not queueing: a queue would let a second multi-GB transfer wait
// indefinitely behind the first with no user-visible state. The rejected
// caller reports the reason (`HeavyOpBusyException`, surfaced by each
// service in its own contract: `false` + `lastDownloadError` for downloads,
// `null` for generation, `PdfAcquisitionException` for PDF fetch) and the
// user retries.
//
// Cancellation is cooperative and owner-scoped. `cancelCurrent()` cancels
// the in-flight token; only work that checks the token stops early (the
// GGUF download checks it per chunk; the PDF fetch per chunk). Inference
// generation does not take a token and runs to its timeout.
//
// Stealing a cancelled slot: a holder whose token is already cancelled is
// draining by its owner's intent, and a replacement may take the slot
// instead of waiting for the drain — but ONLY when the owner opts in with
// `stealableWhenCancelled`. The PDF reader cancels-then-reacquires on every
// regeneration, so without stealing a re-tap would be refused while the old
// fetch drains (up to the 60 s transfer timeout on a stalled stream). PDF
// temp files are uniquely named per acquisition, so the overlap is safe.
// GGUF downloads do NOT opt in: two downloads share one `.tmp` path, and
// the old download's cleanup would delete the replacement's file. A
// cancelled download's slot stays held until the drain finishes (one chunk),
// and a second download in that window is rejected.

import 'package:flutter/foundation.dart';

import '../core/resources/pdf_acquirer.dart' show CancellationToken;

/// Thrown by [HeavyOpGuard.runExclusive] when the single slot is already
/// held. Carries both owners so the message can say what is actually
/// running instead of a bare "busy".
class HeavyOpBusyException implements Exception {
  final String currentOwner;
  final String attemptedOwner;

  const HeavyOpBusyException({
    required this.currentOwner,
    required this.attemptedOwner,
  });

  @override
  String toString() =>
      'Another heavy operation is already in progress '
      '($currentOwner); $attemptedOwner was refused. '
      'Wait for it to finish, then try again.';
}

class _Slot {
  final String owner;
  final CancellationToken token;
  final bool stealableWhenCancelled;

  const _Slot(this.owner, this.token, this.stealableWhenCancelled);
}

/// Single-slot semaphore for heavy operations.
///
/// Production call sites share [HeavyOpGuard.shared]; tests construct a
/// fresh guard per test so no global state leaks between them.
class HeavyOpGuard {
  static final HeavyOpGuard shared = HeavyOpGuard();

  HeavyOpGuard();

  _Slot? _slot;

  bool get isBusy => _slot != null;

  /// The owner holding the slot, or null when it is free.
  String? get currentOwner => _slot?.owner;

  /// Runs [body] with exclusive ownership of the slot.
  ///
  /// Throws [HeavyOpBusyException] immediately when the slot is held,
  /// unless the holder opted into [stealableWhenCancelled] and its token
  /// is already cancelled — in that case the holder is draining and the
  /// new caller takes the slot. The old holder's `finally` releases only
  /// its own token, so it cannot clear the replacement's slot.
  ///
  /// The slot is released when [body] completes or throws, even on
  /// cancellation.
  Future<T> runExclusive<T>(
    String owner,
    Future<T> Function(CancellationToken token) body, {
    bool stealableWhenCancelled = false,
  }) async {
    final current = _slot;
    if (current != null) {
      final draining = current.stealableWhenCancelled &&
          current.token.isCancelled;
      if (!draining) {
        throw HeavyOpBusyException(
          currentOwner: current.owner,
          attemptedOwner: owner,
        );
      }
    }
    final token = CancellationToken();
    _slot = _Slot(owner, token, stealableWhenCancelled);
    try {
      return await body(token);
    } finally {
      // Identity check: a stolen-from holder draining out must not clear
      // the replacement's slot.
      if (identical(_slot?.token, token)) _slot = null;
    }
  }

  /// Cancels the in-flight operation, if any.
  ///
  /// Cooperative only: work that never checks the token (GGUF generation)
  /// runs to completion and the slot stays held until then.
  void cancelCurrent() {
    _slot?.token.cancel();
  }

  /// Test-only escape hatch: drops the current slot without running the
  /// holder's cleanup. The M16 cancel widget tests deliberately orphan a
  /// download — the transfer sits awaiting a chunk the fake never sends,
  /// and its completion I/O stalls in the fake-async zone, so it never
  /// releases the slot on its own. tearDown calls this so the next test
  /// starts with a free slot. The orphaned holder's `finally` is
  /// identity-checked, so it cannot clear a slot a later caller claimed.
  /// Never called from production code.
  @visibleForTesting
  void resetForTesting() {
    _slot = null;
  }
}
