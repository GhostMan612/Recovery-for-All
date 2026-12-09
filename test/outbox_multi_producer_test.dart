// test/outbox_multi_producer_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// M6: the outbox is multi-producer. One test per producer, asserting
// the outbox receives the payload — journal (real widget save),
// wellness check-in (real local write + seam), quests (real
// completion through QuestProgressor), fellowship (real handshake
// record + seam). Tickets are deliberately NOT here: they are
// device-local only by product decision (see OutboxProducer).
//
// Harness follows the repo's own patterns: in-memory Drift
// (`RecoveryDatabase.forTesting(NativeDatabase.memory())`, rp04),
// the journal-crypto PIN seed (`seedConfiguredPinStorage`, Q17 —
// zero derivations; `loadMasterKey` mints into the fake platform),
// the fellowship key-store swap (`_MemStore`, race test — the local
// owner identity and the peer identity live in separate stores), and
// the journal widget pump (`pumpJournal`/`saveEntry`, labels test —
// bounded pumps, never pumpAndSettle past a blinking cursor), pumped
// under a ProviderScope with a canned dashboard-data notifier (#168:
// JournalScreen is a Consumer widget).
//
// What these tests do NOT prove (stated, not hidden): the one-line
// call inside each UI handler (`JournalScreen._saveEntry`,
// `WellnessCheckInScreen._save`, `FellowshipSyncScreen
// ._completeHandshake`) is wired — except journal, which IS driven
// through the widget. The quest test drives the real progressor end
// to end; the wellness/fellowship tests drive the real local write
// plus the exact seam the handler calls.

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/progression/domain/recovery_action.dart';
import 'package:recovery_for_all/features/quests/application/quest_progressor.dart';
import 'package:recovery_for_all/features/quests/data/quest_catalog.dart';
import 'package:recovery_for_all/features/sync/application/encrypted_outbox_service.dart';
import 'package:recovery_for_all/features/sync/application/outbox_producer.dart';
import 'package:recovery_for_all/features/sync/application/sync_outbox_coordinator.dart';
import 'package:recovery_for_all/screens/fellowship_sync_screen.dart';
import 'package:recovery_for_all/screens/journal_screen.dart';
import 'package:recovery_for_all/services/fellowship_attestation_service.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';

import 'helpers/journal_crypto_test_helpers.dart';
import 'prefs_test_helper.dart';

/// In-memory attestation store (same shape as
/// `fellowship_handshake_race_test.dart`): the local owner identity
/// and the peer identity each get their own store, so minting one
/// never reads the other's key back.
class _MemStore implements AttestationKeyStore {
  final Map<String, String> _m = {};
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
  @override
  Future<void> delete(String key) async => _m.remove(key);
}

/// Canned dashboard-data notifier: JournalScreen is a Consumer widget
/// (#168 invariant-8 routing reads the pet through
/// dashboardDataProvider), so tests must pump it under a ProviderScope.
/// The canned state carries no pet and never opens the live Drift watch
/// stream — same pattern as _CannedDashboardDataNotifier in
/// test/journal_security_closure_test.dart.
class _CannedDashboardDataNotifier extends DashboardDataNotifier {
  @override
  DashboardDataState build() => const DashboardDataState(loading: false);

  @override
  Future<void> refreshPet() async {}

  @override
  Future<void> refreshProfile() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late QuestProgressor progressor;
  late Uint8List masterKey;
  late String ownerKey;
  late String peerKey;
  late AttestationKeyStore prevKeyStore;

  setUp(() async {
    seedConfiguredPinStorage();
    setMockPrefsValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
    await RecoveryPetService.ensureHatched();

    // Local owner identity in its own store: `localOwnerKeyHash()`
    // mints the install's fellowship keypair here, never in secure
    // storage.
    prevKeyStore = FellowshipAttestationService.keyStore;
    final localStore = _MemStore();
    FellowshipAttestationService.keyStore = localStore;
    ownerKey = await SyncOutboxCoordinator.localOwnerKeyHash();

    // Peer identity in a separate store, then back to the local one.
    final peerStore = _MemStore();
    FellowshipAttestationService.keyStore = peerStore;
    try {
      peerKey = await FellowshipAttestationService.publicKeyB64();
    } finally {
      FellowshipAttestationService.keyStore = localStore;
    }

    progressor = QuestProgressor(database: db);
    // Fresh-install mint into the fake secure-storage platform; the
    // same key the producers' append path loads.
    masterKey = await JournalCryptoService.loadMasterKey();
  });

  tearDown(() async {
    FellowshipAttestationService.keyStore = prevKeyStore;
    JournalCryptoService.lockSession();
    RecoveryPetService.bindDatabase(null);
    await db.close();
  });

  Future<List<SyncOutboxEntry>> outboxRows() =>
      EncryptedOutboxService.pageForOwner(db, ownerKey, offset: 0, size: 10);

  Future<Map<String, dynamic>> decrypted(SyncOutboxEntry row) async =>
      jsonDecode(await EncryptedOutboxService.decryptDelta(row,
          overrideKey: masterKey)) as Map<String, dynamic>;

  /// Pumps until [condition] holds, bounded to [maxPumps] frames.
  /// A bare pumpAndSettle never returns while a focused text field's
  /// cursor blinks; bounded pumps advance fake time the same way
  /// without ever spinning. (From `journal_labels_wiring_test.dart`.)
  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() condition, {
    int maxPumps = 40,
  }) async {
    for (var i = 0; i < maxPumps; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (condition()) return;
    }
    expect(condition(), isTrue);
  }

  Future<void> pumpJournal(WidgetTester tester) async {
    // #168 made JournalScreen a Consumer widget: pump under a
    // ProviderScope with the canned dashboard-data notifier, or the
    // pump throws (no ProviderScope ancestor). Pre-#168 the scope is
    // inert — nothing reads the provider on the journal-save path.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardDataProvider
              .overrideWith(_CannedDashboardDataNotifier.new),
        ],
        child: MaterialApp(home: JournalScreen(database: db)),
      ),
    );
    // The PIN gate is already open (this test unlocks the session with
    // setPin); the list just needs its first stream emission.
    await pumpUntil(tester, () => find.byType(TextField).evaluate().isNotEmpty);
    expect(find.byType(TextField), findsOneWidget);
  }

  /// Settles the tree with a fixed number of frames, first moving
  /// focus away from any text field. Enough for sheet animations
  /// (~300 ms) and the post-frame label refresh; never unbounded.
  Future<void> settle(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Unmounts the screen: cancelling the journal list's Drift watch
  /// stream schedules Drift's zero-duration markAsClosed timer, and
  /// the test framework fails the test if that timer is still pending
  /// when it disposes the tree itself. Also matters for tearDown:
  /// closing the database while the watch stream is still subscribed
  /// hangs the close.
  Future<void> unmountTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> saveEntry(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.byTooltip('Save reflection'));
    await pumpUntil(tester, () => find.text(text).evaluate().isNotEmpty);
    expect(find.text(text), findsOneWidget);
    // The success snackbar sits over the write pane for 4s; pump past
    // it so the next save tap actually lands on the button.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  }

  group('M6 outbox multi-producer', () {
    testWidgets('journal save enqueues a journal_entry delta',
        (tester) async {
      try {
        // One PBKDF2 derivation: configures PIN 123456 and unlocks
        // the session. It MUST run on real time: the cryptography
        // package's Pbkdf2 pauses with Future.delayed(1ms) every 2000
        // of its 150k iterations, and inside a testWidgets body those
        // delays run on fake time — they never fire without a pump, so
        // a bare await hangs the test forever (10-min timeout in CI).
        // runAsync escapes the fake-async zone; the labels test avoids
        // this the other way, by calling setPin from setUp.
        await tester
            .runAsync(() => JournalCryptoService.setPin('123456'));
        await pumpJournal(tester);
        const text = 'Day 40. Called my sponsor instead.';
        await saveEntry(tester, text);

        final rows = await outboxRows();
        // The journal save also advances quests: on days the daily
        // rotation lands on dailyReflection (quest_progressor
        // dailyPool[dayOfYear % 4]), this same save completes that
        // quest and enqueues a quest_completed row alongside the
        // journal_entry row. Asserting the journal row itself keeps
        // this test day-independent; the quest side effect has its
        // own test in this file. Issue #181.
        final journalRows =
            rows.where((r) => r.entityType == 'journal_entry').toList();
        expect(journalRows, hasLength(1));
        for (final r in rows) {
          expect(r.entityType, isIn(['journal_entry', 'quest_completed']));
        }
        final row = journalRows.single;
        expect(row.deltaEncrypted.contains('sponsor'), isFalse,
            reason: 'ciphertext must not leak plaintext');
        final delta = await decrypted(row);
        expect(delta['moodRating'], 3);
        final cipher = delta['contentEncrypted'] as String;
        expect(cipher, isNotEmpty);
        expect(await JournalCryptoService.decrypt(cipher, masterKey),
            contains('Called my sponsor'));
      } finally {
        await unmountTree(tester);
      }
    });

    test('wellness check-in save enqueues a wellness_check_in delta',
        () async {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final checkIn = WellnessCheckIn(
        id: 'checkin_$nowMs',
        timestamp: nowMs,
        spiritual: 7.0,
        intellectual: 6.0,
        emotional: 8.0,
        physical: 5.0,
        social: 6.0,
        occupational: 7.0,
      );
      await db.addWellnessCheckIn(checkIn);

      expect(
        await OutboxProducer.enqueueWellnessCheckIn(
            db: db, checkIn: checkIn),
        isTrue,
      );

      final rows = await outboxRows();
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row.entityType, 'wellness_check_in');
      expect(row.entityId, checkIn.id);
      // Byte-identical to the delta the screen built inline before
      // the M6 move into OutboxProducer.
      expect(
        await EncryptedOutboxService.decryptDelta(row,
            overrideKey: masterKey),
        '{"timestamp":$nowMs,"spiritual":7.0,"intellectual":6.0,'
        '"emotional":8.0,"physical":5.0,"social":6.0,"occupational":7.0}',
      );
    });

    test('completing a quest enqueues a quest_completed delta', () async {
      final quests = await progressor.getActiveQuests();
      final activeQuest = quests.first;
      final def = QuestCatalog.getDefinition(activeQuest.definitionId)!;
      final action = RecoveryAction(
        eventId: 'test_m6_quest_complete_1',
        actionType: def.allowedActionTypes.first,
        createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.locallyObserved,
      );

      final result = await progressor.onActionCommitted(action);
      expect(result.newlyCompletedQuests, hasLength(1));

      final rows = await outboxRows();
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row.entityType, 'quest_completed');
      expect(row.entityId, activeQuest.instanceId);
      final delta = await decrypted(row);
      expect(delta['instanceId'], activeQuest.instanceId);
      expect(delta['definitionId'], activeQuest.definitionId);
      expect(delta['status'], 'completed');
      expect(delta['completionEventId'],
          'quest_complete_${activeQuest.instanceId}');
    });

    test('verified handshake enqueues a fellowship_handshake delta',
        () async {
      final record = await FellowshipSyncScreen.recordHandshake(
        database: db,
        peerAlias: 'BrightOak',
        peerKey: peerKey,
        role: 'inviter',
      );
      expect(record.recorded, isTrue);
      expect(record.syncId, isNotNull);
      expect(record.timestampMs, isNotNull);

      expect(
        await OutboxProducer.enqueueFellowshipHandshake(
          db: db,
          syncId: record.syncId!,
          peerAlias: 'BrightOak',
          peerKey: peerKey,
          role: 'inviter',
          timestampMs: record.timestampMs!,
          xpAwarded: record.xp,
        ),
        isTrue,
      );

      final rows = await outboxRows();
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row.entityType, 'fellowship_handshake');
      expect(row.entityId, record.syncId);
      final delta = await decrypted(row);
      expect(delta['peerAlias'], 'BrightOak');
      expect(delta['peerKeyB64'], peerKey);
      expect(delta['role'], 'inviter');
      expect(delta['attested'], isTrue);
    });

    test('enqueue fails closed instead of throwing', () async {
      final ok = await OutboxProducer.enqueue(
        db: db,
        entityType: 'journal_entry',
        entityId: 'journal_nope',
        deltaJson: '{"id":"journal_nope"}',
        nowMs: 1,
        ownerKeyHashOverride: 'not-a-key',
      );
      expect(ok, isFalse);
      expect(await EncryptedOutboxService.countForOwner(db, ownerKey), 0);
    });
  });
}
