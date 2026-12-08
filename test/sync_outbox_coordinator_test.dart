// test/sync_outbox_coordinator_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/sync/application/encrypted_outbox_service.dart';
import 'package:recovery_for_all/features/sync/application/remote_outbox_writer.dart';
import 'package:recovery_for_all/features/sync/application/sync_outbox_coordinator.dart';
import 'package:recovery_for_all/features/sync/domain/sync_delta.dart';
import 'package:recovery_for_all/services/fellowship_attestation_service.dart';
import 'prefs_test_helper.dart';

/// A store per simulated device.
class _MemStore implements AttestationKeyStore {
  final Map<String, String> _m = {};
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
  @override
  Future<void> delete(String key) async => _m.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List key;
  late String owner;
  late String otherOwner;

  setUp(() {
    setMockPrefsValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 3) % 251));
    owner = base64Encode(
        Uint8List.fromList(List<int>.generate(32, (i) => (i * 7) % 251)));
    otherOwner = base64Encode(
        Uint8List.fromList(List<int>.generate(32, (i) => (i * 11) % 251)));
    RemoteOutboxWriter.writeOverride = null;
    RemoteOutboxWriter.remoteCountOverride = (_) async => null;
    SyncOutboxCoordinator.instance.attach(db);
  });

  tearDown(() async {
    SyncOutboxCoordinator.instance.dispose();
    RemoteOutboxWriter.writeOverride = null;
    RemoteOutboxWriter.remoteCountOverride = null;
    await db.close();
  });

  Future<void> enqueue({String? ownerKeyHash, String entityId = 'c1'}) =>
      EncryptedOutboxService.append(
        db: db,
        ownerKeyHash: ownerKeyHash ?? owner,
        entityType: 'wellness_check_in',
        entityId: entityId,
        deltaJson: '{"spiritual":8}',
        nowMs: 1,
        overrideKey: key,
      );

  Future<int> flush({String? ownerKeyHashOverride}) =>
      SyncOutboxCoordinator.instance.flushNow(
        consentOverride: true,
        authenticatedOverride: true,
        uidOverride: 'uid-1',
        ownerKeyHashOverride: ownerKeyHashOverride ?? owner,
      );

  test('consent OFF performs zero remote writes', () async {
    await enqueue();
    final writes = <String>[];
    RemoteOutboxWriter.writeOverride = (uid, row) async {
      writes.add('$uid/${row.id}');
    };

    final result = await SyncOutboxCoordinator.instance.flushNow(
      consentOverride: false,
      authenticatedOverride: true,
      uidOverride: 'uid-1',
      ownerKeyHashOverride: owner,
    );

    expect(result, 0);
    expect(writes, isEmpty);
    expect((await db.select(db.syncOutboxEntries).get()).single.synced, isFalse);
  });

  test('write error leaves row unsynced and does not escape', () async {
    await enqueue();
    RemoteOutboxWriter.writeOverride = (uid, row) async {
      throw StateError('offline');
    };

    final result = await SyncOutboxCoordinator.instance.flushNow(
      consentOverride: true,
      authenticatedOverride: true,
      uidOverride: 'uid-1',
      ownerKeyHashOverride: owner,
    );

    expect(result, 0);
    expect((await db.select(db.syncOutboxEntries).get()).single.synced, isFalse);
  });

  test('consent and uid flush once; a later resume does not re-emit', () async {
    await enqueue();
    final writes = <String>[];
    RemoteOutboxWriter.writeOverride = (uid, row) async {
      writes.add('$uid/${row.id}');
    };

    final first = await SyncOutboxCoordinator.instance.flushNow(
      consentOverride: true,
      authenticatedOverride: true,
      uidOverride: 'uid-1',
      ownerKeyHashOverride: owner,
    );
    expect(first, 1);
    expect(writes.length, 1);
    expect(writes.single, startsWith('uid-1/'));

    final second = await SyncOutboxCoordinator.instance.flushNow(
      consentOverride: true,
      authenticatedOverride: true,
      uidOverride: 'uid-1',
      ownerKeyHashOverride: owner,
    );
    expect(second, 0);
    expect(writes.length, 1);
    expect((await db.select(db.syncOutboxEntries).get()).single.synced, isTrue);
  });

  test('owner key is the fellowship public key, never the legacy constant',
      () async {
    final prev = FellowshipAttestationService.keyStore;
    FellowshipAttestationService.keyStore = _MemStore();
    try {
      final first = await SyncOutboxCoordinator.localOwnerKeyHash();
      final second = await SyncOutboxCoordinator.localOwnerKeyHash();
      expect(first, second);
      expect(SyncDelta.isValidOwnerKey(first), isTrue);
      expect(first,
          isNot(SyncOutboxCoordinator.legacyLocalOwnerKeyHash));
      expect(SyncDelta.isValidOwnerKey(
          SyncOutboxCoordinator.legacyLocalOwnerKeyHash), isTrue);
    } finally {
      FellowshipAttestationService.keyStore = prev;
    }
  });

  test('flush writes only this owner\'s rows', () async {
    await enqueue(entityId: 'mine');
    await enqueue(ownerKeyHash: otherOwner, entityId: 'theirs');
    final writes = <String>[];
    RemoteOutboxWriter.writeOverride = (uid, row) async {
      writes.add(row.ownerKeyHash);
    };

    expect(await flush(), 1);
    expect(writes, <String>[owner]);

    final rows = await db.select(db.syncOutboxEntries).get();
    expect(rows.singleWhere((r) => r.ownerKeyHash == owner).synced, isTrue);
    expect(
        rows.singleWhere((r) => r.ownerKeyHash == otherOwner).synced, isFalse);
  });

  test('legacy-constant rows are re-keyed and flushed', () async {
    await enqueue(
        ownerKeyHash: SyncOutboxCoordinator.legacyLocalOwnerKeyHash,
        entityId: 'legacy-1');
    final writes = <String>[];
    RemoteOutboxWriter.writeOverride = (uid, row) async {
      writes.add(row.ownerKeyHash);
    };

    expect(await flush(), 1);
    expect(writes, <String>[owner]);

    final row = (await db.select(db.syncOutboxEntries).get()).single;
    expect(row.ownerKeyHash, owner);
    expect(row.synced, isTrue);
  });

  test('post-flush reconcile on match keeps rows', () async {
    await enqueue();
    RemoteOutboxWriter.writeOverride = (uid, row) async {};
    RemoteOutboxWriter.remoteCountOverride = (_) async => 1;

    expect(await flush(), 1);
    expect(await EncryptedOutboxService.countForOwner(db, owner), 1);
  });

  test('post-flush reconcile on divergence clears only this owner', () async {
    await enqueue(entityId: 'mine');
    await enqueue(ownerKeyHash: otherOwner, entityId: 'theirs');
    RemoteOutboxWriter.writeOverride = (uid, row) async {};
    RemoteOutboxWriter.remoteCountOverride = (_) async => 99;

    expect(await flush(), 1);
    expect(await EncryptedOutboxService.countForOwner(db, owner), 0);
    expect(await EncryptedOutboxService.countForOwner(db, otherOwner), 1);
  });

  test('partial flush never calls reconcile', () async {
    await enqueue();
    RemoteOutboxWriter.writeOverride = (uid, row) async {
      throw StateError('offline');
    };
    var remoteCountCalls = 0;
    RemoteOutboxWriter.remoteCountOverride = (_) async {
      remoteCountCalls++;
      return 1;
    };

    expect(await flush(), 0);
    expect(remoteCountCalls, 0);
    expect(await EncryptedOutboxService.countForOwner(db, owner), 1);
  });

  group('dispose (T2)', () {
    // The coordinator owns a consent-callback registration and an
    // AppLifecycleListener; dispose must release both and reset the
    // singleton so a later attach (hot restart, next test) binds the new
    // database instead of no-op-ing on the stale `_attached` flag.
    test('dispose removes the consent callback and re-attach re-registers it',
        () async {
      final before =
          PrivacyCapabilityService.onConsentChangedCallbacks.length;
      expect(before, greaterThan(0),
          reason: 'setUp attaches, so the coordinator callback is registered');

      SyncOutboxCoordinator.instance.dispose();
      expect(PrivacyCapabilityService.onConsentChangedCallbacks.length,
          before - 1);
      // With no database bound, a flush is a silent no-op, not a crash.
      expect(
        await SyncOutboxCoordinator.instance.flushNow(
          consentOverride: true,
          authenticatedOverride: true,
          uidOverride: 'uid-1',
          ownerKeyHashOverride: owner,
        ),
        0,
      );

      SyncOutboxCoordinator.instance.attach(db);
      expect(PrivacyCapabilityService.onConsentChangedCallbacks.length,
          before);
    });

    test('dispose is idempotent', () {
      SyncOutboxCoordinator.instance.dispose();
      expect(
        () => SyncOutboxCoordinator.instance.dispose(),
        returnsNormally,
      );
    });
  });
}
