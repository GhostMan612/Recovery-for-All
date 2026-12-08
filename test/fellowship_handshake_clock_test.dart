// test/fellowship_handshake_clock_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q14 (QA-A5 / QA-A3 residual): the fellowship 24-hour cooldown reads
// the injected clock, so the boundary is provable to the millisecond
// instead of depending on when the suite runs. This is the widget half
// QA-A3 left open: no widget test exercises `_completeHandshake`, and
// the cooldown math it calls lives in `recordHandshake` — driven here
// directly, with a frozen clock, the same way the race test drives it.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/fellowship_sync_screen.dart';
import 'package:recovery_for_all/services/fellowship_attestation_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A store per simulated device (same shape as
/// `fellowship_handshake_race_test.dart`: two installs cannot be simulated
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

  // Frozen time for every handshake in this file.
  final fixed = DateTime.utc(2026, 12, 4, 12, 0);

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
    await db.close();
  });

  Future<bool> recordAt(DateTime at) async {
    final record = await FellowshipSyncScreen.recordHandshake(
      database: db,
      peerAlias: 'TestPeer',
      peerKey: peerKey,
      role: 'inviter',
      clock: () => at,
    );
    return record.recorded;
  }

  test('a handshake 1 ms inside the 24-hour cooldown is blocked', () async {
    expect(await recordAt(fixed), isTrue);
    expect(
      await recordAt(
        fixed.add(const Duration(hours: 24)).subtract(
              const Duration(milliseconds: 1),
            ),
      ),
      isFalse,
    );
  });

  test('a handshake 1 ms past the 24-hour cooldown is recorded', () async {
    expect(await recordAt(fixed), isTrue);
    expect(
      await recordAt(
        fixed.add(const Duration(hours: 24, milliseconds: 1)),
      ),
      isTrue,
    );
  });

  test('the recorded row carries the frozen timestamp, not the wall clock',
      () async {
    expect(await recordAt(fixed), isTrue);
    final rows = await db.getRecentFellowshipSyncsForPeerKey(peerKey, 0);
    expect(rows, hasLength(1));
    expect(rows.first.timestamp, fixed.millisecondsSinceEpoch);
  });
}
