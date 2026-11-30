// lib/features/sync/application/sync_outbox_coordinator.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/sync/application/remote_outbox_writer.dart';

class SyncOutboxCoordinator {
  SyncOutboxCoordinator._();

  static final SyncOutboxCoordinator instance = SyncOutboxCoordinator._();

  RecoveryDatabase? _db;
  bool _attached = false;
  bool _flushing = false;
  AppLifecycleListener? _lifecycle;

  void Function(PrivacyCapability, ConsentState)? _consentCallback;

  /// Stable, app-owned 32-byte owner identifier. Not a caller-chosen alias;
  /// remote ownership is enforced separately by the Firestore uid path.
  static String get localOwnerKeyHash =>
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
  }) async {
    final db = _db;
    if (db == null || _flushing) return 0;
    _flushing = true;
    try {
      return await RemoteOutboxWriter.flush(
        db: db,
        consentOverride: consentOverride,
        authenticatedOverride: authenticatedOverride,
        uidOverride: uidOverride,
      );
    } catch (_) {
      return 0;
    } finally {
      _flushing = false;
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
