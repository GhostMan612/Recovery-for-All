// test/journal_labels_wiring_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Widget coverage for the RP-05a journal-labels wiring (D2): the label
// picker in the journal editor, label chips on list entries, the label
// filter, and the edit sheet seeded from saved labels. Follows the
// rp05 in-memory-DB pattern and the journal_crypto_test PIN harness
// (test secure-storage platform + setPin unlocks the session).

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

  Future<void> saveEntry(
    WidgetTester tester,
    String text, {
    List<String> labels = const <String>[],
  }) async {
    await tester.enterText(find.byType(TextField), text);
    for (final label in labels) {
      await tester.tap(find.widgetWithText(FilterChip, label));
      await tester.pump();
    }
    await tester.tap(find.byTooltip('Save reflection'));
    await pumpUntil(tester, () => find.text(text).evaluate().isNotEmpty);
    expect(find.text(text), findsOneWidget);
    // The success snackbar sits over the write pane for 4s; pump past it
    // so the next save tap actually lands on the button.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  }

  testWidgets('picker saves labels, list shows chips, filter narrows',
      (tester) async {
    try {
      await pumpJournal(tester);

      await saveEntry(tester, 'First reflection about a meeting',
          labels: const <String>['Meeting', 'Trauma']);
      expect(find.byKey(const ValueKey('journal-label-chip-meeting')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('journal-label-chip-trauma')),
          findsOneWidget);

      await saveEntry(tester, 'Second reflection, unlabelled');
      expect(find.text('Second reflection, unlabelled'), findsOneWidget);

      // Filter to Trauma: only the labelled entry remains. Wait for the
      // POSITIVE: the tap rebuilds the list, and each card re-decrypts
      // its text asynchronously (a spinner until the future lands), so
      // waiting only for the unlabelled entry to vanish returns on the
      // first frame, before the labelled entry's text is back.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Trauma'));
      await pumpUntil(tester,
          () => find.text('First reflection about a meeting').evaluate().isNotEmpty);
      expect(find.text('First reflection about a meeting'), findsOneWidget);
      expect(find.text('Second reflection, unlabelled'), findsNothing);

      // Back to All: both entries return.
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await pumpUntil(tester,
          () => find.text('Second reflection, unlabelled').evaluate().isNotEmpty);
      expect(find.text('First reflection about a meeting'), findsOneWidget);
      expect(find.text('Second reflection, unlabelled'), findsOneWidget);
    } finally {
      await unmountTree(tester);
    }
  });

  testWidgets('reopening the editor shows saved labels selected',
      (tester) async {
    try {
      await pumpJournal(tester);

      await saveEntry(tester, 'Editable reflection',
          labels: const <String>['Family']);

      await tester.tap(find.byTooltip('Edit reflection'));
      await pumpUntil(tester,
          () => find.byKey(const ValueKey('journal-edit-sheet')).evaluate().isNotEmpty);
      await settle(tester);

      // Exactly one Family chip is selected: the editor's. The write-pane
      // picker was cleared on save, so it must not be selected.
      final familyChips = tester
          .widgetList<FilterChip>(find.widgetWithText(FilterChip, 'Family'))
          .toList();
      expect(familyChips.where((c) => c.selected).length, 1);

      // Edit the text and swap the labels, then save from the sheet.
      final sheet = find.byKey(const ValueKey('journal-edit-sheet'));
      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        'Edited reflection',
      );
      await tester.tap(find.descendant(
          of: sheet, matching: find.widgetWithText(FilterChip, 'Family')));
      await tester.pump();
      await tester.tap(find.descendant(
          of: sheet, matching: find.widgetWithText(FilterChip, 'Work')));
      await tester.pump();
      await tester.tap(find.text('Save changes'));
      await pumpUntil(
          tester, () => find.text('Edited reflection').evaluate().isNotEmpty);
      // The label chips refresh on a separate post-frame pass from the
      // text decrypt, so wait for the new chip itself before asserting.
      await pumpUntil(tester,
          () => find.byKey(const ValueKey('journal-label-chip-work')).evaluate().isNotEmpty);

      expect(find.text('Edited reflection'), findsOneWidget);
      expect(find.text('Editable reflection'), findsNothing);
      expect(find.byKey(const ValueKey('journal-label-chip-work')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('journal-label-chip-family')),
          findsNothing);
    } finally {
      await unmountTree(tester);
    }
  });
}
