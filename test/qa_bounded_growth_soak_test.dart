// test/qa_bounded_growth_soak_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q9 bounded-growth soaks (C-M4): warmup → 10× → assert flat.
//
// Two soaks live here; the other two live where their harness already
// exists (meeting refresh in `meeting_finder_refresh_test.dart`, tile
// eviction in `map_tile_cache_soak_test.dart`, journal rebuilds in
// `journal_decrypt_cache_test.dart`).
//
// DailyReflection note — the audit's wording says "asserting a single
// row per day rather than one row per save", but the screen's contract
// is one row per SAVE: the id is a millisecond timestamp, and the
// screen itself offers both a Morning Intention and an Evening
// Inventory, so two same-day reflections are legitimate. Collapsing
// that to one row per day would OVERWRITE the morning reflection when
// the evening one is saved — data loss, not a bound. The invariant
// this soak asserts instead is the one the screen can actually keep:
// loads never add rows, and each save adds exactly one row.

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/daily_reflection_screen.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Journal encrypt-decrypt round-trip soak (C-M4, Q9)', () {
    late Uint8List masterKey;

    setUp(() {
      JournalCryptoService.lockSession();
      JournalCryptoService.resetDecryptCallCount();
      masterKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 10));
    });

    tearDown(() {
      JournalCryptoService.lockSession();
    });

    test('decrypting the same entry 10x returns identical plaintext with no hidden extra decrypts',
        () async {
      // Warmup: one encrypt + one decrypt, proving the round-trip works
      // at all before the soak counts anything.
      const warmupText = 'Warmup reflection: stillness is a practice.';
      final warmupCipher =
          await JournalCryptoService.encrypt(warmupText, masterKey);
      expect(await JournalCryptoService.decrypt(warmupCipher, masterKey),
          warmupText);
      expect(JournalCryptoService.decryptCallCount, 1);
      JournalCryptoService.resetDecryptCallCount();

      // 10x over a table that covers the shapes the cipher must survive:
      // empty, one char, Unicode/emoji, multi-KB. Each entry is
      // decrypted ten times; the count must grow by exactly ten per
      // entry — a hidden retry, cache rebuild, or re-decrypt on repeat
      // access would show up here as a count over 40. (`final`, not
      // `const`: `'Long reflection. ' * 200` is not a constant
      // expression.)
      final texts = [
        '',
        'a',
        'Gratitude 🙏 — café, naïve, ☕, stillness.',
        'Long reflection. ' * 200,
      ];
      for (final text in texts) {
        final cipher = await JournalCryptoService.encrypt(text, masterKey);
        for (var i = 0; i < 10; i++) {
          expect(await JournalCryptoService.decrypt(cipher, masterKey),
              text,
              reason: 'decrypt #$i of ${text.length} chars must round-trip');
        }
      }
      expect(JournalCryptoService.decryptCallCount, 40,
          reason: '4 entries x 10 decrypts, no more, no fewer');

      // And the other direction: encrypting the same plaintext 10x
      // (fresh nonce each time) still decrypts back every time.
      const repeated = 'Same words, fresh nonce every time.';
      for (var i = 0; i < 10; i++) {
        final cipher =
            await JournalCryptoService.encrypt(repeated, masterKey);
        expect(await JournalCryptoService.decrypt(cipher, masterKey),
            repeated);
      }
      expect(JournalCryptoService.decryptCallCount, 50);
    });
  });

  group('DailyReflection save/load soak (C-M4, Q9)', () {
    late RecoveryDatabase db;
    late Uint8List masterKey;

    setUp(() async {
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      JournalCryptoService.lockSession();
      SharedPreferences.setMockInitialValues({});
      masterKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 10));
      const storage = FlutterSecureStorage();
      await storage.write(
          key: 'journal_master_key_v1', value: base64Encode(masterKey));

      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
      await RecoveryPetService.ensureHatched();
    });

    tearDown(() async {
      JournalCryptoService.lockSession();
      RecoveryPetService.bindDatabase(null);
      await db.close();
    });

    /// Bounded pump loop (P16): never `pumpAndSettle` on a screen that
    /// can hold a repeating animation.
    Future<void> pumpUntil(
      WidgetTester tester,
      bool Function() condition, {
      Duration timeout = const Duration(seconds: 4),
    }) async {
      final end = DateTime.now().add(timeout);
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 100));
        if (condition()) return;
      }
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> unmountTree(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<int> rowCount() async =>
        (await db.select(db.journalEntries).get()).length;

    testWidgets('10 save/load cycles add exactly one row per save and zero per load',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(home: DailyReflectionScreen(database: db)),
      );
      try {
        await pumpUntil(tester,
            () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

        // Warmup: one save, proving the path works before the soak
        // counts anything.
        await tester.enterText(
            find.byType(TextField).first, 'Warmup reflection');
        await tester.pump(const Duration(milliseconds: 50));
        final saveButton =
            find.widgetWithText(ElevatedButton, 'Save Reflection');
        await tester.ensureVisible(saveButton);
        await tester.tap(saveButton);
        await pumpUntil(tester,
            () => find.text('Reflection saved to your journal')
                .evaluate().isNotEmpty);
        expect(await rowCount(), 1);
        await tester.pump(const Duration(seconds: 5));

        // 10x: save a reflection, assert the row count grew by exactly
        // one — no duplicate, no lost save, no extra row from the
        // reward or the reload that follows the save.
        for (var i = 0; i < 10; i++) {
          await tester.enterText(
              find.byType(TextField).first, 'Soak reflection $i');
          await tester.pump(const Duration(milliseconds: 50));
          await tester.ensureVisible(saveButton);
          await tester.tap(saveButton);
          await pumpUntil(tester,
              () => find.text('Reflection saved to your journal')
                  .evaluate().isNotEmpty);
          expect(await rowCount(), 2 + i,
              reason: 'save #$i must add exactly one row');
          // The success snackbar sits over the form for 4s; pump past
          // it so the next save tap actually lands on the button.
          await tester.pump(const Duration(seconds: 5));
        }
        expect(await rowCount(), 11);

        // 10x loads: re-mounting the screen re-runs `_loadJournalEntries`
        // each time. A load must never add a row — the count stays flat.
        for (var i = 0; i < 10; i++) {
          await tester.pumpWidget(
            MaterialApp(home: DailyReflectionScreen(database: db)),
          );
          await pumpUntil(tester,
              () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
          await tester.pump(const Duration(milliseconds: 300));
          expect(await rowCount(), 11,
              reason: 'load #$i must not add a row');
        }
      } finally {
        await unmountTree(tester);
      }
    });
  });
}
