// test/journal_decrypt_cache_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Widget coverage for P13 (X-M13): the journal list caches one decrypt
// future per entry id in the screen state, so rebuilds never re-run
// AES-GCM decryption per row. Follows the journal_labels_wiring_test
// harness (in-memory DB + test secure-storage platform + setPin unlock).

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/journal_screen.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() async {
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    SharedPreferences.setMockInitialValues({});
    JournalCryptoService.lockSession();
    JournalCryptoService.resetDecryptCallCount();
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    await JournalCryptoService.setPin('123456');
  });

  tearDown(() async {
    JournalCryptoService.lockSession();
    await db.close();
  });

  /// Pumps until [condition] holds, bounded to [maxPumps] frames.
  /// This is the settle mechanism: a bare pumpAndSettle never returns
  /// while a focused text field's cursor blinks (it reschedules a frame
  /// forever), which hung both tests in CI. Bounded pumps advance fake
  /// time the same way without ever spinning.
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
    await tester.pumpWidget(
      MaterialApp(home: JournalScreen(database: db)),
    );
    // Bounded wait for the write pane: the PIN gate is already open
    // (setUp unlocked the session), the list just needs its first
    // stream emission.
    await pumpUntil(tester, () => find.byType(TextField).evaluate().isNotEmpty);
    expect(find.byType(TextField), findsOneWidget);
  }

  /// Settles the tree with a fixed number of frames, first moving focus
  /// away from any text field. Enough for sheet animations (~300 ms)
  /// and the post-frame label refresh; never unbounded.
  Future<void> settle(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Unmounts the screen: cancelling the journal list's Drift watch
  /// stream schedules Drift's zero-duration markAsClosed timer, and the
  /// test framework fails the test if that timer is still pending when
  /// it disposes the tree itself. Unmounting here and pumping once lets
  /// the timer fire first. It also matters for tearDown: closing the
  /// database while the watch stream is still subscribed hangs the
  /// close, so every test body runs this in a finally.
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
    // The success snackbar sits over the write pane for 4s; pump past it
    // so the next save tap actually lands on the button.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  }

  testWidgets('rebuilds do not re-decrypt list entries', (tester) async {
    try {
      await pumpJournal(tester);

      await saveEntry(tester, 'First cached reflection');
      await saveEntry(tester, 'Second cached reflection');

      // Both entries decrypted exactly once on their first emission.
      final afterSave = JournalCryptoService.decryptCallCount;
      expect(afterSave, 2,
          reason: 'each entry decrypts once when it first appears');

      // Rebuild 1: tapping the already-active All filter still calls
      // setState, so the ListView itemBuilder re-runs for every row.
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await pumpUntil(tester,
          () => find.text('First cached reflection').evaluate().isNotEmpty);
      await settle(tester);
      expect(JournalCryptoService.decryptCallCount, afterSave,
          reason: 'a rebuild must reuse the cached futures, not decrypt');
      expect(find.text('First cached reflection'), findsOneWidget);
      expect(find.text('Second cached reflection'), findsOneWidget);

      // Rebuild 2: a mood tap is a pure setState rebuild of the screen.
      await tester.tap(find.byTooltip('Mood 3 of 5'));
      await settle(tester);
      expect(JournalCryptoService.decryptCallCount, afterSave,
          reason: 'a second rebuild must still not decrypt');
      expect(find.text('First cached reflection'), findsOneWidget);
      expect(find.text('Second cached reflection'), findsOneWidget);
    } finally {
      await unmountTree(tester);
    }
  });

  testWidgets('10 rebuild cycles do not re-decrypt list entries (C-M4, Q9)',
      (tester) async {
    try {
      await pumpJournal(tester);

      await saveEntry(tester, 'First soaked reflection');
      await saveEntry(tester, 'Second soaked reflection');

      // Warmup: both entries decrypted exactly once on their first
      // emission. The count from here is the flat line the soak must
      // hold.
      final afterSave = JournalCryptoService.decryptCallCount;
      expect(afterSave, 2,
          reason: 'each entry decrypts once when it first appears');

      // 10x: a rebuild per cycle (tapping the already-active All filter
      // still calls setState, so the ListView itemBuilder re-runs for
      // every row). A rebuild must reuse the cached futures, not
      // decrypt — so the count stays flat at 2 across all ten cycles,
      // instead of growing by 2 per cycle as it would with no cache.
      for (var i = 0; i < 10; i++) {
        await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
        await pumpUntil(tester,
            () => find.text('First soaked reflection').evaluate().isNotEmpty);
        await settle(tester);
        expect(JournalCryptoService.decryptCallCount, afterSave,
            reason: 'rebuild #$i must reuse the cached futures, not decrypt');
        expect(find.text('First soaked reflection'), findsOneWidget);
        expect(find.text('Second soaked reflection'), findsOneWidget);
      }
    } finally {
      await unmountTree(tester);
    }
  });

  testWidgets('editing an entry re-decrypts its content exactly once',
      (tester) async {
    try {
      await pumpJournal(tester);

      await saveEntry(tester, 'Editable cached reflection');

      await tester.tap(find.byTooltip('Edit reflection'));
      await pumpUntil(tester,
          () => find.byKey(const ValueKey('journal-edit-sheet')).evaluate().isNotEmpty);
      await settle(tester);

      // The sheet open itself decrypted once (to seed the editor); that
      // decrypt is done, so the count from here isolates the save.
      final beforeEditSave = JournalCryptoService.decryptCallCount;

      final sheet = find.byKey(const ValueKey('journal-edit-sheet'));
      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        'Edited cached reflection',
      );
      await tester.tap(find.text('Save changes'));
      await pumpUntil(tester,
          () => find.text('Edited cached reflection').evaluate().isNotEmpty);

      expect(find.text('Editable cached reflection'), findsNothing);
      // The edit save decrypts twice, and only twice: once for the new
      // content ciphertext (the edited id's new cache key) and once for
      // the label payload the save writes via JournalLabelService
      // (an encrypted empty set — the entry had no labels before, so its
      // labelsEncrypted column goes null -> payload and the one-pass
      // label refresh decrypts it). The label decrypt lands on a
      // post-frame pass after the new text appears, so wait for the
      // count instead of asserting it on the first frame. A second
      // content decrypt here would mean the cache served stale plaintext
      // or missed the new key.
      await pumpUntil(
          tester,
          () =>
              JournalCryptoService.decryptCallCount == beforeEditSave + 2);
      expect(JournalCryptoService.decryptCallCount, beforeEditSave + 2,
          reason: 'one content decrypt for the new ciphertext, one label '
              'decrypt for the newly written label payload');
      await settle(tester);

      // And a rebuild after the edit still re-decrypts nothing.
      final afterEdit = JournalCryptoService.decryptCallCount;
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await pumpUntil(tester,
          () => find.text('Edited cached reflection').evaluate().isNotEmpty);
      await settle(tester);
      expect(JournalCryptoService.decryptCallCount, afterEdit,
          reason: 'a rebuild after the edit must reuse the cached futures');
      expect(find.text('Edited cached reflection'), findsOneWidget);
    } finally {
      await unmountTree(tester);
    }
  });
}
