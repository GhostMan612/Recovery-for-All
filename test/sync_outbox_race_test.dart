// test/sync_outbox_race_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q7 barrier-forced race tests (C-m6) for the sync outbox.
//
// Every replay test in the suite was sequential: no test overlapped
// `enqueue` with `flush`, or ran two `flush` passes concurrently, to
// prove a row is emitted exactly once under overlap. The guards under
// test here are `SyncOutboxCoordinator.flushNow`'s `_flushing` flag
// (a second concurrent flush returns 0 instead of re-reading the queue)
// and `RemoteOutboxWriter.flush`'s per-row mark-synced step (a row
// enqueued mid-flush is not in the pass that already snapshotted its
// pending list, so it waits for the next flush instead of being written
// twice).
//
// The remote is a counting `writeOverride`; no test here touches
// Firestore. The owner key is injected, so no secure-storage identity
// is needed.

import 'dart:async';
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
    RemoteOutboxWriter.remoteCountOverride = (_) async => null;
    SyncOutboxCoordinator.instance.attach(db);
  });

  tearDown(() async {
    SyncOutboxCoordinator.instance.dispose();
    RemoteOutboxWriter.writeOverride = null;
    RemoteOutboxWriter.remoteCountOverride = null;
    await db.close();
  });

  Future<void> enqueue({String entityId = 'c1'}) =>
      EncryptedOutboxService.append(
        db: db,
        ownerKeyHash: owner,
        entityType: 'wellness_check_in',
        entityId: entityId,
        deltaJson: '{"spiritual":8}',
        nowMs: 1,
        overrideKey: key,
      );

  Future<int> flush() => SyncOutboxCoordinator.instance.flushNow(
        consentOverride: true,
        authenticatedOverride: true,
        uidOverride: 'uid-1',
        ownerKeyHashOverride: owner,
      );

  group('Outbox concurrent replay (C-m6, Q7)', () {
    test('two barrier-released flushes emit each row exactly once', () async {
      await enqueue(entityId: 'race-1');
      await enqueue(entityId: 'race-2');

      final writes = <String>[];
      RemoteOutboxWriter.writeOverride = (uid, row) async {
        writes.add('$uid/${row.id}');
      };

      // The barrier: both flushes are created first and released
      // together, so the second cannot win by starting after the first
      // already drained the queue.
      final gate = Completer<void>();
      final contenders = List.generate(
        2,
        (_) async {
          await gate.future;
          return flush();
        },
      );
      gate.complete();
      final results = await Future.wait(contenders);

      // One flush did the work; the other was refused by the `_flushing`
      // guard and reported 0, not a second pass over the same rows.
      expect(results.reduce((a, b) => a + b), 2);
      expect(results, contains(0));
      expect(writes, hasLength(2));
      expect(writes.toSet(), hasLength(2),
          reason: 'no row may be written twice across the two passes');

      final rows = await db.select(db.syncOutboxEntries).get();
      expect(rows, hasLength(2));
      expect(rows.every((r) => r.synced), isTrue);
    });

    test('enqueue overlapping a flush never loses or double-writes a row',
        () async {
      await enqueue(entityId: 'overlap-1');
      await enqueue(entityId: 'overlap-2');

      // Hold the flush open mid-write of the first row: the gate is the
      // overlap window in which the new rows are enqueued.
      final writeGate = Completer<void>();
      var writesStarted = 0;
      final writes = <String>[];
      RemoteOutboxWriter.writeOverride = (uid, row) async {
        writes.add('$uid/${row.id}');
        if (writesStarted == 0) {
          writesStarted++;
          await writeGate.future;
        }
      };

      final flushing = flush();
      // The flush has started its first write and is parked on the gate
      // before the overlap rows exist.
      final end = DateTime.now().add(const Duration(seconds: 10));
      while (writesStarted == 0 && DateTime.now().isBefore(end)) {
        await Future.delayed(const Duration(milliseconds: 20));
      }
      expect(writesStarted, 1);

      await enqueue(entityId: 'overlap-3');
      await enqueue(entityId: 'overlap-4');
      writeGate.complete();

      final firstPass = await flushing;
      // Only the two rows that existed when the flush snapshotted its
      // pending list were written; the overlap rows were not in that
      // pass, so they were not written — and must still be unsynced,
      // waiting for the next flush rather than lost.
      expect(firstPass, 2);
      expect(writes, hasLength(2));
      final afterFirst = await db.select(db.syncOutboxEntries).get();
      expect(afterFirst, hasLength(4));
      expect(afterFirst.where((r) => r.synced), hasLength(2));
      expect(afterFirst.where((r) => !r.synced), hasLength(2));

      // The next flush drains exactly the overlap rows, once each.
      final secondPass = await flush();
      expect(secondPass, 2);
      expect(writes, hasLength(4));
      expect(writes.toSet(), hasLength(4),
          reason: 'no row may be written twice across the two passes');
      final afterSecond = await db.select(db.syncOutboxEntries).get();
      expect(afterSecond.every((r) => r.synced), isTrue);
    });
  });
}
