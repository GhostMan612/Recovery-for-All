// test/sponsor_secure_storage_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Host tests for M9: the sponsor pairing code lives in flutter_secure_storage
// (next to the keypair), never in plaintext SharedPreferences. Covers the new
// secure-storage write/read, the one-time migration of a legacy prefs entry
// (and deletion of the plaintext copy), and the writer/reader `publicKey`
// shape fix — the writer used to omit the key the reader reads, so
// `publicKeyB64` always came back '' even when a key was on file.
//
// Run: flutter test test/sponsor_secure_storage_test.dart
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/sponsor_link_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A deterministic 32-byte Ed25519-shaped public key, base64. Only the
/// fingerprint/checksum shape matters to the pairing-code tests.
const _pubKeyB64 =
    'C2Vzc2F0ZWRSZWFsS2V5Rm9yVGVzdGluZ1B1cnBvc2VzT25seQ==';

/// A valid pairing code, in the normalized form `registerSponsor` stores:
/// the service uppercases codes on registration, while
/// `pairingCodeFromPublicKey` returns mixed-case base64url.
String _validCode() =>
    SponsorLinkService.pairingCodeFromPublicKey(_pubKeyB64).toUpperCase();

const _secure = FlutterSecureStorage();

Future<String?> _secureSponsorRaw() =>
    _secure.read(key: 'sponsor_registered_v1');

Future<String?> _prefsSponsorRaw() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('sponsor_registered_v1');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    SharedPreferences.setMockInitialValues({});
  });

  group('registerSponsor stores the pairing code in secure storage', () {
    test('pairing code lands in secure storage, never in SharedPreferences',
        () async {
      final code = _validCode();

      final identity =
          await SponsorLinkService.registerSponsor('Ada', code);

      expect(identity, isNotNull);
      expect(identity!.alias, 'Ada');
      expect(identity.pairingCode, code);

      final secureRaw = await _secureSponsorRaw();
      expect(secureRaw, isNotNull);
      final stored = jsonDecode(secureRaw!) as Map<String, dynamic>;
      expect(stored['alias'], 'Ada');
      expect(stored['pairingCode'], code);
      expect(await _prefsSponsorRaw(), isNull,
          reason: 'the pairing code must not remain in plaintext prefs');
    });

    test('an invalid code writes nothing anywhere', () async {
      final identity =
          await SponsorLinkService.registerSponsor('Ada', 'not-a-code');

      expect(identity, isNull);
      expect(await _secureSponsorRaw(), isNull);
      expect(await _prefsSponsorRaw(), isNull);
    });

    test('writer and reader agree on the publicKey shape', () async {
      final code = _validCode();
      await SponsorLinkService.registerSponsor('Ada', code);

      // The writer used to omit `publicKey` entirely while the reader read
      // it, so the round-trip always lost the field. Now the stored JSON
      // carries the key the reader reads.
      final stored =
          jsonDecode((await _secureSponsorRaw())!) as Map<String, dynamic>;
      expect(stored.containsKey('publicKey'), isTrue);

      final readBack = await SponsorLinkService.registeredSponsor();
      expect(readBack, isNotNull);
      expect(readBack!.alias, 'Ada');
      expect(readBack.pairingCode, code);
      // A code-only registration carries no public key (the code is a
      // fingerprint, not the key), so this is '' — but it is the '' the
      // writer wrote, not a field the writer dropped.
      expect(readBack.publicKeyB64, '');
    });
  });

  group('legacy plaintext prefs entry migrates once, then is deleted', () {
    test('a legacy entry moves to secure storage on first read', () async {
      final code = _validCode();
      SharedPreferences.setMockInitialValues({
        'sponsor_registered_v1': jsonEncode({
          'alias': 'Ada',
          'pairingCode': code,
        }),
      });

      final migrated = await SponsorLinkService.registeredSponsor();

      expect(migrated, isNotNull);
      expect(migrated!.alias, 'Ada');
      expect(migrated.pairingCode, code);
      expect(await _prefsSponsorRaw(), isNull,
          reason: 'the plaintext copy must be deleted after migration');
      final stored =
          jsonDecode((await _secureSponsorRaw())!) as Map<String, dynamic>;
      expect(stored['alias'], 'Ada');
      expect(stored['pairingCode'], code);

      // A second read comes from secure storage, not the (now gone) prefs.
      final again = await SponsorLinkService.registeredSponsor();
      expect(again, isNotNull);
      expect(again!.pairingCode, code);
    });

    test('a legacy entry that carries a publicKey keeps it', () async {
      final code = _validCode();
      SharedPreferences.setMockInitialValues({
        'sponsor_registered_v1': jsonEncode({
          'alias': 'Ada',
          'pairingCode': code,
          'publicKey': _pubKeyB64,
        }),
      });

      final migrated = await SponsorLinkService.registeredSponsor();

      expect(migrated, isNotNull);
      expect(migrated!.publicKeyB64, _pubKeyB64,
          reason: 'migration must not drop a public key the old entry had');
      expect(await _prefsSponsorRaw(), isNull);
      expect(await _secureSponsorRaw(), isNotNull);
    });

    test('an unreadable legacy entry is deleted, not kept in plaintext',
        () async {
      SharedPreferences.setMockInitialValues({
        'sponsor_registered_v1': 'not-json{{{',
      });

      expect(await SponsorLinkService.registeredSponsor(), isNull);
      expect(await _prefsSponsorRaw(), isNull);
      expect(await _secureSponsorRaw(), isNull);
    });
  });

  test('unregisterSponsor clears both secure storage and prefs', () async {
    final code = _validCode();
    await SponsorLinkService.registerSponsor('Ada', code);
    expect(await SponsorLinkService.registeredSponsor(), isNotNull);

    await SponsorLinkService.unregisterSponsor();

    expect(await SponsorLinkService.registeredSponsor(), isNull);
    expect(await _secureSponsorRaw(), isNull);
    expect(await _prefsSponsorRaw(), isNull);
  });
}
