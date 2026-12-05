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

  Future<void> pumpJournal(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: JournalScreen(database: db)),
    );
    await tester.pumpAndSettle();
    // The PIN gate is open: the write pane is visible.
    expect(find.byType(TextField), findsOneWidget);
  }

  /// Settles the tree, first moving focus away from any text field: a
  /// focused field's blinking cursor schedules frames forever, so a bare
  /// pumpAndSettle never returns while the editor holds focus.
  Future<void> settle(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pumpAndSettle();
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
    await settle(tester);
    expect(find.text(text), findsOneWidget);
    // The success snackbar sits over the write pane for 4s; pump past it
    // so the next save tap actually lands on the button.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  }

  testWidgets('picker saves labels, list shows chips, filter narrows',
      (tester) async {
    await pumpJournal(tester);

    await saveEntry(tester, 'First reflection about a meeting',
        labels: const <String>['Meeting', 'Trauma']);
    expect(find.byKey(const ValueKey('journal-label-chip-meeting')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('journal-label-chip-trauma')),
        findsOneWidget);

    await saveEntry(tester, 'Second reflection, unlabelled');
    expect(find.text('Second reflection, unlabelled'), findsOneWidget);

    // Filter to Trauma: only the labelled entry remains.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Trauma'));
    await settle(tester);
    expect(find.text('First reflection about a meeting'), findsOneWidget);
    expect(find.text('Second reflection, unlabelled'), findsNothing);

    // Back to All: both entries return.
    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await settle(tester);
    expect(find.text('First reflection about a meeting'), findsOneWidget);
    expect(find.text('Second reflection, unlabelled'), findsOneWidget);
  });

  testWidgets('reopening the editor shows saved labels selected',
      (tester) async {
    await pumpJournal(tester);

    await saveEntry(tester, 'Editable reflection',
        labels: const <String>['Family']);

    await tester.tap(find.byTooltip('Edit reflection'));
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
    await settle(tester);

    expect(find.text('Edited reflection'), findsOneWidget);
    expect(find.text('Editable reflection'), findsNothing);
    expect(find.byKey(const ValueKey('journal-label-chip-work')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('journal-label-chip-family')),
        findsNothing);
  });
}
