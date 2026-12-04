// lib/features/sync/application/sync_outbox_coordinator.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/widgets.dart';

import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/sync/application/encrypted_outbox_service.dart';
import 'package:recovery_for_all/features/sync/application/remote_outbox_writer.dart';
import 'package:recovery_for_all/features/sync/domain/sync_delta.dart';
import 'package:recovery_for_all/services/fellowship_attestation_service.dart';

class SyncOutboxCoordinator {
  SyncOutboxCoordinator._();

  static final SyncOutboxCoordinator instance = SyncOutboxCoordinator._();

  RecoveryDatabase? _db;
  bool _attached = false;
  bool _flushing = false;
  AppLifecycleListener? _lifecycle;

  void Function(PrivacyCapability, ConsentState)? _consentCallback;

  /// The owner key for THIS install: the fellowship Ed25519 public key
  /// (base64, 32 bytes) held in secure storage under `fellowship_id_public_v1`.
  ///
  /// Deliberately the FELLOWSHIP key, not the sponsor key
  /// (`sponsor_link_public_v1` in `SponsorLinkService`): the sponsor keypair
  /// means "I am a sponsor signing clinical step-work" and must never double
  /// as an attendance / outbox identity — a leaked attendance key must not
  /// also be a leaked signing key. See `FellowshipAttestationService`.
  ///
  /// Named `localOwnerKeyHash` to match the `SyncOutboxEntries.ownerKeyHash`
  /// column; the value is the public key itself, not a hash of it. Creating
  /// the keypair on first use is the fellowship identity path
  /// (`FellowshipAttestationService.publicKeyB64`).
  static Future<String> localOwnerKeyHash() =>
      FellowshipAttestationService.publicKeyB64();

  /// The pre-fix owner key: a deterministic constant, identical on every
  /// install. Rows stamped with it predate this fix; they are re-keyed to
  /// the real owner key on flush (see `flushNow`) so pending rows are not
  /// stranded, then never written again.
  static String get legacyLocalOwnerKeyHash =>
      base64Encode(List<int>.generate(32, (i) => (i * 17 + 11) % 256));

  void attach(RecoveryDatabase db) {
    if (_attached) return;
    _db = db;
    _attached = true;

    _consentCallback = (capability, state) {
      if (capability != PrivacyCapability.cloudSync || !state.isGranted) return;
      if (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser == null) {
        FirebaseAuth.instance
            .signInAnonymously()
            .then((_) => flushNow())
            .catchError((Object _) => 0);
        return;
      }
      flushNow();
    };
    PrivacyCapabilityService.onConsentChangedCallbacks.add(_consentCallback!);

    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.resumed) flushNow();
      },
    );

    if (PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) &&
        Firebase.apps.isNotEmpty &&
        FirebaseAuth.instance.currentUser != null) {
      flushNow();
    }
  }

  void triggerFlush() => flushNow();

  Future<int> flushNow({
    bool? consentOverride,
    bool? authenticatedOverride,
    String? uidOverride,
    String? ownerKeyHashOverride,
  }) async {
    final db = _db;
    if (db == null || _flushing) return 0;
    _flushing = true;
    try {
      final owner = ownerKeyHashOverride ?? await localOwnerKeyHash();
      // One-time, idempotent: rows stamped with the pre-fix constant belong
      // to this install (the constant was local-only) — re-key them so they
      // flush under the real owner instead of stalling forever.
      await EncryptedOutboxService.rekeyOwner(
        db,
        fromOwnerKeyHash: legacyLocalOwnerKeyHash,
        toOwnerKeyHash: owner,
      );
      final written = await RemoteOutboxWriter.flush(
        db: db,
        ownerKeyHash: owner,
        consentOverride: consentOverride,
        authenticatedOverride: authenticatedOverride,
        uidOverride: uidOverride,
      );
      await _reconcileAfterFlush(
        db: db,
        ownerKeyHash: owner,
        written: written,
        authenticatedOverride: authenticatedOverride,
        uidOverride: uidOverride,
      );
      return written;
    } catch (_) {
      return 0;
    } finally {
      _flushing = false;
    }
  }

  /// Post-flush divergence check: the first production caller of
  /// `EncryptedOutboxService.reconcile()`.
  ///
  /// Runs ONLY when the flush just drained the queue (`written > 0` and zero
  /// unsynced rows left for this owner). A partial flush must never
  /// reconcile: local rows are the source of truth, and reconcile clears
  /// this owner's rows on divergence — including rows that never reached
  /// the server. An unreachable remote count yields `unknown` and is a
  /// no-op by construction. A failed check never fails the flush that
  /// already succeeded.
  Future<void> _reconcileAfterFlush({
    required RecoveryDatabase db,
    required String ownerKeyHash,
    required int written,
    bool? authenticatedOverride,
    String? uidOverride,
  }) async {
    if (written <= 0) return;
    try {
      final unsynced =
          await EncryptedOutboxService.countUnsyncedForOwner(db, ownerKeyHash);
      if (unsynced != 0) return;
      final authenticated = authenticatedOverride ??
          (Firebase.apps.isNotEmpty &&
              FirebaseAuth.instance.currentUser != null);
      final uid = uidOverride ??
          (authenticated ? FirebaseAuth.instance.currentUser!.uid : '');
      if (uid.isEmpty) return;
      final remoteCount = await RemoteOutboxWriter.remoteCount(uid: uid);
      final result = await EncryptedOutboxService.reconcile(
        db: db,
        ownerKeyHash: ownerKeyHash,
        remoteCount: remoteCount,
      );
      if (result == CountCheck.divergence) {
        debugPrint(
            '[outbox] post-flush count diverged; cleared local rows for this owner');
      }
    } catch (_) {
      // A failed consistency check must never fail the flush that succeeded.
    }
  }

  void dispose() {
    if (_consentCallback != null) {
      PrivacyCapabilityService.onConsentChangedCallbacks.remove(_consentCallback);
      _consentCallback = null;
    }
    _lifecycle?.dispose();
    _lifecycle = null;
    _db = null;
    _attached = false;
  }
}
