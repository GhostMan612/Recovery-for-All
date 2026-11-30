// test/sync_outbox_coordinator_test.dart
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
import 'package:recovery_for_all/features/sync/application/sync_outbox_coordinator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List key;
  late String owner;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 3) % 251));
    owner = base64Encode(
        Uint8List.fromList(List<int>.generate(32, (i) => (i * 7) % 251)));
    RemoteOutboxWriter.writeOverride = null;
    SyncOutboxCoordinator.instance.attach(db);
  });

  tearDown(() async {
    SyncOutboxCoordinator.instance.dispose();
    RemoteOutboxWriter.writeOverride = null;
    await db.close();
  });

  Future<void> enqueue() => EncryptedOutboxService.append(
        db: db,
        ownerKeyHash: owner,
        entityType: 'wellness_check_in',
        entityId: 'c1',
        deltaJson: '{"spiritual":8}',
        nowMs: 1,
        overrideKey: key,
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
    );
    expect(first, 1);
    expect(writes.length, 1);
    expect(writes.single, startsWith('uid-1/'));

    final second = await SyncOutboxCoordinator.instance.flushNow(
      consentOverride: true,
      authenticatedOverride: true,
      uidOverride: 'uid-1',
    );
    expect(second, 0);
    expect(writes.length, 1);
    expect((await db.select(db.syncOutboxEntries).get()).single.synced, isTrue);
  });
}
