// test/qa_concurrent_write_soak_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q8 WAL / concurrent-write soak (C-M3).
//
// The pragma values are pinned as config (`database_pragmas_test.dart`),
// but that proves the pragmas are *set*, not that concurrent writes
// *survive*. Production is single-connection by design, so the soak is
// interleaved async writers through the one connection — the shape no
// test exercised before this file.
//
// Every test here hammers one in-memory DB from two `Future.wait`
// writers (or a `Completer`-gated pair) and asserts the same three
// things: no exception escapes, no `SQLITE_BUSY` / "database is locked"
// surfaces, and every row lands exactly once. A `SQLITE_BUSY` shows up
// as a thrown `SqliteException`, so "no exception" is the assertion —
// the error-counting test additionally names the failure it would be.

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

  FeedPost racePost() => FeedPost(
        id: 'soak_same_id',
        authorAlias: 'SoakPeer',
        kind: 'story',
        body: 'Identical concurrent post',
        status: 'visible',
        flagCount: 0,
        strengthCount: 0,
        proudCount: 0,
        respectCount: 0,
        isMine: false,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        needsSupport: false,
      );

  Future<void> enqueue(String entityId) =>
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

  group('Concurrent-write soak (C-M3, Q8)', () {
    test('16 concurrent addFeedPost calls with the same id land exactly one row',
        () async {
      // Replays the race the comment at `recovery_database.dart:964-967`
      // records: two concurrent inserts of the same id used to both
      // read "no existing post" and race past the check. The
      // existence-check-plus-insert transaction is the guard; this soak
      // proves it holds when 16 writers arrive at once.
      final gate = Completer<void>();
      final attempts = List.generate(
        16,
        (_) async {
          await gate.future;
          return db.addFeedPost(racePost());
        },
      );
      gate.complete();
      final results = await Future.wait(attempts);

      expect(results.where((r) => r == 1), hasLength(1),
          reason: 'exactly one writer inserts the post');
      expect(results.where((r) => r == 0), hasLength(15),
          reason: 'the other fifteen are idempotent retries, not errors');

      final rows = await db.select(db.feedPosts).get();
      expect(rows, hasLength(1));
      expect(rows.single.id, 'soak_same_id');
      expect(rows.single.body, 'Identical concurrent post');
    });

    test('concurrent same-id posts with DIFFERENT bodies collide loudly, never silently',
        () async {
      // The flip side of the idempotent retry: a different post reusing
      // an id must fail with the collision error, not overwrite the
      // first post and not surface SQLITE_BUSY.
      FeedPost variant(String body) => FeedPost(
            id: 'soak_collision_id',
            authorAlias: 'SoakPeer',
            kind: 'story',
            body: body,
            status: 'visible',
            flagCount: 0,
            strengthCount: 0,
            proudCount: 0,
            respectCount: 0,
            isMine: false,
            createdAt: DateTime.now().millisecondsSinceEpoch,
            needsSupport: false,
          );

      final gate = Completer<void>();
      Future<String> attempt(String body) async {
        await gate.future;
        try {
          await db.addFeedPost(variant(body));
          return 'inserted';
        } catch (e) {
          return e.toString();
        }
      }

      final futures = List.generate(
        8,
        (i) => attempt('Variant body $i'),
      );
      gate.complete();
      final outcomes = await Future.wait(futures);

      expect(outcomes.where((o) => o == 'inserted'), hasLength(1));
      final failures = outcomes.where((o) => o != 'inserted').toList();
      expect(failures, hasLength(7));
      for (final failure in failures) {
        expect(failure, contains('Post collision detected'));
        expect(failure, isNot(contains('SQLITE_BUSY')));
        expect(failure, isNot(contains('database is locked')));
      }

      final rows = await db.select(db.feedPosts).get();
      expect(rows, hasLength(1));
    });

    test('outbox flush racing enqueue across three rounds writes each row exactly once',
        () async {
      final writes = <String>[];
      RemoteOutboxWriter.writeOverride = (uid, row) async {
        writes.add('$uid/${row.id}');
      };

      // Three rounds: enqueue a batch, flush it while the next batch is
      // already being enqueued, and keep going. A row must be written
      // once however the flush and the enqueues interleave.
      for (var round = 0; round < 3; round++) {
        final gate = Completer<void>();
        final enqueuing = Future.wait(
          List.generate(
            4,
            (i) async {
              await gate.future;
              return enqueue('soak-r$round-$i');
            },
          ),
        );
        final flushing = () async {
          await gate.future;
          return flush();
        }();
        gate.complete();
        await Future.wait([enqueuing, flushing]);
      }

      // Drain whatever the racing flushes did not pick up.
      var drained = 0;
      while ((await flush()) > 0) {
        drained++;
        expect(drained, lessThan(5),
            reason: 'the queue must drain, not need endless flushes');
      }

      expect(writes, hasLength(12));
      expect(writes.toSet(), hasLength(12),
          reason: 'each of the 12 rows is written exactly once');
      final rows = await db.select(db.syncOutboxEntries).get();
      expect(rows, hasLength(12));
      expect(rows.every((r) => r.synced), isTrue);
    });

    test('two writers hammering overlapping tables never see SQLITE_BUSY',
        () async {
      // Writer A: feed posts (same id, idempotent) + journal entries
      // (distinct ids). Writer B: outbox enqueues + flushes. One
      // connection, overlapping tables, released together.
      final gate = Completer<void>();

      Future<void> writerA() async {
        await gate.future;
        await Future.wait([
          Future.wait(List.generate(
              8, (_) => db.addFeedPost(racePost()))),
          Future.wait(List.generate(
            8,
            (i) => db.addJournalEntry(JournalEntry(
              id: 'soak_journal_$i',
              timestamp: DateTime.now().millisecondsSinceEpoch,
              moodRating: 4,
              contentEncrypted: 'soak entry $i',
              isSyncedToCloud: false,
            )),
          )),
        ]);
      }

      final writes = <String>[];
      RemoteOutboxWriter.writeOverride = (uid, row) async {
        writes.add('$uid/${row.id}');
      };

      Future<void> writerB() async {
        await gate.future;
        await Future.wait([
          Future.wait(
              List.generate(8, (i) => enqueue('soak-overlap-$i'))),
          flush(),
        ]);
      }

      gate.complete();
      // Any SQLITE_BUSY (or any other exception) escapes here and fails
      // the test outright — that is the assertion.
      await Future.wait([writerA(), writerB()]);
      await flush();

      expect((await db.select(db.feedPosts).get()), hasLength(1));
      expect((await db.select(db.journalEntries).get()), hasLength(8));
      expect(writes, hasLength(8));
      expect(writes.toSet(), hasLength(8));
      expect(
          (await db.select(db.syncOutboxEntries).get())
              .every((r) => r.synced),
          isTrue);
    });
  });
}
