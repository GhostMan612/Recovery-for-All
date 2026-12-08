// test/fellowship_handshake_race_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q7 barrier-forced race tests (C-m5) for the fellowship handshake.
//
// The audit's contender pair: two simultaneous completions for the same
// peer key, and the same phone double-tapping complete. On one device
// both funnel through `_handleScanned`, and the race lived in
// `_completeHandshake`: the 24-hour cooldown was a check-then-act (read
// the recent syncs, then grant XP and insert), so two contenders both
// read "no recent sync" before either wrote, and both paid +50 XP.
//
// The race is proven at `FellowshipSyncScreen.recordHandshake` — the
// exact method the screen calls, extracted as a `@visibleForTesting`
// static so the test drives production code, not a replica of it. The
// widget itself cannot be driven concurrently from a test: `QrImageView`
// keeps its payload in a private field, so there is no seam to read the
// offer nonce the screen issued and forge the peer's answer leg. What
// the widget adds on top of this method is the `_isProcessing` guard
// (which only sets AFTER `await stop()`, so it cannot serialize two
// scans landing in the same turn) and the signature verification — the
// record step is where the double payment happened, and it is what this
// file proves.
//
// The peer key is a real Ed25519 public key minted by the attestation
// service with a per-device store, exactly as
// `fellowship_attestation_test.dart` mints its two identities.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/fellowship_sync_screen.dart';
import 'package:recovery_for_all/services/fellowship_attestation_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';

/// A store per simulated device (same shape as
/// `fellowship_attestation_test.dart`: two installs cannot be simulated
/// by swapping one process-global secure-storage mock).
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
  late String peerKey;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
    await RecoveryPetService.ensureHatched();

    // Mint the peer's identity: a real keypair in its own store, so the
    // cooldown is keyed on a genuine public key, not a fixture string.
    final peerStore = _MemStore();
    final prev = FellowshipAttestationService.keyStore;
    FellowshipAttestationService.keyStore = peerStore;
    try {
      peerKey = await FellowshipAttestationService.publicKeyB64();
    } finally {
      FellowshipAttestationService.keyStore = prev;
    }
    expect(peerKey, isNotEmpty);
  });

  tearDown(() async {
    RecoveryPetService.bindDatabase(null);
    await db.close();
  });

  Future<HandshakeRecord> record({String role = 'inviter'}) =>
      FellowshipSyncScreen.recordHandshake(
        database: db,
        peerAlias: 'BrightOak',
        peerKey: peerKey,
        role: role,
      );

  group('Fellowship concurrent completion (C-m5, Q7)', () {
    test('two barrier-released completions for the same peer key record exactly one handshake',
        () async {
      final petBefore =
          (await db.getPet(RecoveryPetService.defaultPetId))!;
      final initialXp = petBefore.pathXp;

      // The barrier: both completions are created first and released
      // together, so neither can win by being created first. Without
      // the gate the first call could already hold the transaction
      // before the second was even constructed.
      //
      // Mutation-proved 7 Dec 2026: with the `database.transaction`
      // wrapper removed from `recordHandshake` (body inline, the
      // pre-fix check-then-act shape), this test fails — both
      // contenders record. With the transaction it passes. (A
      // `Future(() async {...})` wrapper around the same body also
      // passes without the transaction: the extra microtask hop
      // serialises the two calls on the in-memory executor, so the
      // proof must use the inline shape.)
      final gate = Completer<void>();
      final contenders = List.generate(
        2,
        (_) async {
          await gate.future;
          return record();
        },
      );
      gate.complete();
      final results = await Future.wait(contenders);

      // Exactly one contender recorded and paid; the other was refused
      // by the cooldown inside the transaction, not by a second write
      // racing the first.
      expect(results.where((r) => r.recorded), hasLength(1));
      expect(results.where((r) => !r.recorded), hasLength(1));
      expect(results.singleWhere((r) => !r.recorded).blockedAlias,
          'BrightOak');

      final rows = await db.getAllFellowshipSyncs();
      expect(rows, hasLength(1));
      expect(rows.single.peerKeyB64, peerKey);
      expect(rows.single.attested, 1);
      expect(rows.single.xpAwarded, 50);

      // And the pet was paid exactly once — no double grant hiding
      // behind a deduped row.
      final petAfter =
          (await db.getPet(RecoveryPetService.defaultPetId))!;
      expect(petAfter.pathXp, initialXp + 50,
          reason: 'one handshake pays +50 XP once, not +100');
    });

    test('a second completion after the first is refused by the 24-hour cooldown',
        () async {
      final first = await record();
      expect(first.recorded, isTrue);

      final second = await record();
      expect(second.recorded, isFalse);
      expect(second.blockedAlias, 'BrightOak');

      // Same key under a different alias is still blocked: the cooldown
      // is keyed on the public key, which the peer cannot rename.
      final renamed = await FellowshipSyncScreen.recordHandshake(
        database: db,
        peerAlias: 'BrightOak2',
        peerKey: peerKey,
        role: 'invitee',
      );
      expect(renamed.recorded, isFalse);
      expect(renamed.blockedAlias, 'BrightOak');

      expect(await db.getAllFellowshipSyncs(), hasLength(1));
    });
  });
}
