// test/rp04_sync_outbox_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/sync/application/encrypted_outbox_service.dart';
import 'package:recovery_for_all/features/sync/application/remote_outbox_writer.dart';
import 'package:recovery_for_all/features/sync/domain/sync_delta.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List key;
  late String ownerKey;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 7) % 251));
    ownerKey = base64Encode(Uint8List.fromList(
        List<int>.generate(32, (i) => (i * 11) % 251)));
  });

  tearDown(() async {
    await db.close();
  });

  test('owner keys are server-shaped public keys, never caller aliases', () {
    expect(SyncDelta.isValidOwnerKey(ownerKey), isTrue);
    expect(SyncDelta.isValidOwnerKey('my_alias'), isFalse);
    expect(SyncDelta.isValidOwnerKey('x' * 44), isFalse);
  });

  test('deltas are encrypted at rest and sequenced per owner', () async {
    for (var i = 1; i <= 3; i++) {
      await EncryptedOutboxService.append(
        db: db,
        ownerKeyHash: ownerKey,
        entityType: 'counter',
        entityId: 'counter-$i',
        deltaJson: '{"count":$i,"secret":"never plaintext"}',
        nowMs: 1000 + i,
        overrideKey: key,
      );
    }
    final rows = await EncryptedOutboxService.pageForOwner(
      db, ownerKey, offset: 0, size: 10);
    expect(rows.map((r) => r.sequence), <int>[1, 2, 3]);
    for (final row in rows) {
      expect(row.deltaEncrypted.contains('never plaintext'), isFalse);
      expect(row.deltaEncrypted.startsWith('ENC2_'), isTrue);
    }
    expect(
      await EncryptedOutboxService.decryptDelta(rows.first, overrideKey: key),
      contains('"count":1'),
    );
    final page = await EncryptedOutboxService.pageForOwner(
      db, ownerKey, offset: 1, size: 1);
    expect(page.single.sequence, 2);
  });

  test('count check keeps local truth on match and clears only this owner on divergence',
      () async {
    await EncryptedOutboxService.append(
      db: db,
      ownerKeyHash: ownerKey,
      entityType: 'counter',
      entityId: 'c1',
      deltaJson: '{"count":1}',
      nowMs: 1,
      overrideKey: key,
    );
    final otherOwner = base64Encode(
        Uint8List.fromList(List<int>.generate(32, (i) => i + 1)));
    await EncryptedOutboxService.append(
      db: db,
      ownerKeyHash: otherOwner,
      entityType: 'counter',
      entityId: 'c2',
      deltaJson: '{"count":2}',
      nowMs: 2,
      overrideKey: key,
    );

    expect(
      await EncryptedOutboxService.reconcile(
          db: db, ownerKeyHash: ownerKey, remoteCount: 1),
      CountCheck.match,
    );
    expect(await EncryptedOutboxService.countForOwner(db, ownerKey), 1);

    expect(
      await EncryptedOutboxService.reconcile(
          db: db, ownerKeyHash: ownerKey, remoteCount: 9),
      CountCheck.divergence,
    );
    expect(await EncryptedOutboxService.countForOwner(db, ownerKey), 0);
    expect(await EncryptedOutboxService.countForOwner(db, otherOwner), 1);

    expect(
      await EncryptedOutboxService.reconcile(
          db: db, ownerKeyHash: ownerKey, remoteCount: null),
      CountCheck.unknown,
    );
  });

  test('rejects aliases and fail-closes the remote path unless all gates hold',
      () async {
    expect(
      () => EncryptedOutboxService.append(
        db: db,
        ownerKeyHash: 'peer_alias',
        entityType: 'counter',
        entityId: 'c',
        deltaJson: '{}',
        nowMs: 1,
        overrideKey: key,
      ),
      throwsArgumentError,
    );
    expect(SyncDelta.remoteWritesEnabled, isTrue);

    // Consent, authentication and uid path binding are each mandatory.
    for (final flags in <Map<String, bool>>[
      {'consentGranted': false, 'authenticated': true, 'uidPathBound': true},
      {'consentGranted': true, 'authenticated': false, 'uidPathBound': true},
      {'consentGranted': true, 'authenticated': true, 'uidPathBound': false},
    ]) {
      expect(
        () => SyncDelta.assertRemoteWritesAllowed(
          consentGranted: flags['consentGranted']!,
          authenticated: flags['authenticated']!,
          uidPathBound: flags['uidPathBound']!,
        ),
        throwsA(isA<StateError>()),
      );
    }
    expect(
      () => SyncDelta.assertRemoteWritesAllowed(
        consentGranted: true,
        authenticated: true,
        uidPathBound: true,
      ),
      returnsNormally,
    );
  });

  test('remote payload is ciphertext-only and never includes journal content',
      () async {
    final entry = await EncryptedOutboxService.append(
      db: db,
      ownerKeyHash: ownerKey,
      entityType: 'counter',
      entityId: 'c1',
      deltaJson: '{"secret":"never plaintext"}',
      nowMs: 1,
      overrideKey: key,
    );
    final payload = RemoteOutboxWriter.payload(entry);
    expect(payload.keys.toSet(), <String>{
      'ownerKeyHash', 'entityType', 'deltaEncrypted', 'sequence', 'createdAtMs'
    });
    expect(payload.values.any((v) => v.toString().contains('never plaintext')),
        isFalse);
  });
}
