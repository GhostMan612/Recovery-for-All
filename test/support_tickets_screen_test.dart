// test/support_tickets_screen_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Widget coverage for the wired RP-05b support-ticket inbox (D3): create a
// ticket through the UI, see it listed, advance it through the detail sheet
// using only FSM-legal transitions, and reopen it from done.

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
import 'package:recovery_for_all/features/tickets/application/ticket_service.dart';
import 'package:recovery_for_all/screens/support_tickets_screen.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List key;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    JournalCryptoService.lockSession();
    key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 5) % 251));
    const storage = FlutterSecureStorage();
    await storage.write(
        key: 'journal_master_key_v1', value: base64Encode(key));

    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    JournalCryptoService.lockSession();
    await db.close();
  });

  Widget buildScreen() {
    return MaterialApp(
      home: SupportTicketsScreen(database: db),
    );
  }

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

  testWidgets('create flow lists the new ticket with a visible char counter',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildScreen());
    await pumpUntil(
        tester, () => find.textContaining('No tickets yet').evaluate().isNotEmpty);
    expect(find.textContaining('stored only on this device'), findsWidgets);

    await tester.tap(find.text('New ticket'));
    await pumpUntil(
        tester, () => find.text('New support ticket').evaluate().isNotEmpty);
    // The sheet text exists from the first animation frame, while the sheet
    // is still sliding in — let the entrance animation finish so the buttons
    // are inside the viewport before tapping them.
    await tester.pump(const Duration(milliseconds: 500));

    const note = 'Need help finding a meeting near me';
    await tester.enterText(find.byType(TextField), note);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('${note.length} / 280'), findsOneWidget);

    await tester.tap(find.text('Create ticket'));
    // Wait for the list row itself: 'Safety' also matches the dropdown's
    // selected value while the sheet is still popping, so it cannot be the
    // wait condition — the 'FAQ ·' subtitle exists only in the list.
    await pumpUntil(tester,
        () => find.textContaining('FAQ ·').evaluate().isNotEmpty);
    expect(find.textContaining('FAQ ·'), findsOneWidget);

    // The stored note is encrypted, never plaintext.
    final rows = await db.select(db.supportTickets).get();
    expect(rows, hasLength(1));
    expect(rows.first.category, 'safety');
    expect(rows.first.noteEncrypted.contains(note), isFalse);
    expect(await TicketService.decryptNote(rows.first, overrideKey: key),
        note);
  });

  testWidgets('detail sheet advances only through legal steps, then reopens',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await TicketService.create(
      db: db,
      id: 't-sheet',
      category: 'meeting',
      note: 'Need a ride to the meeting',
      nowMs: 100,
      overrideKey: key,
    );

    await tester.pumpWidget(buildScreen());
    await pumpUntil(
        tester, () => find.text('Meeting').evaluate().isNotEmpty);

    await tester.tap(find.byType(ListTile).first);
    await pumpUntil(tester,
        () => find.text('Need a ride to the meeting').evaluate().isNotEmpty);
    // Same entrance-animation settle as the create sheet: the note text
    // exists before the sheet has finished sliding in.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Status: FAQ'), findsOneWidget);

    const steps = <String>[
      'Move to Queued',
      'Move to In progress',
      'Move to Waiting for you',
      'Move to Done — unconfirmed',
      'Move to Done',
    ];
    for (var i = 0; i < steps.length; i++) {
      await tester.tap(find.text(steps[i]));
      if (i < steps.length - 1) {
        await pumpUntil(tester,
            () => find.text(steps[i + 1]).evaluate().isNotEmpty);
      } else {
        await pumpUntil(tester,
            () => find.text('Reopen ticket').evaluate().isNotEmpty);
      }
    }
    expect(find.text('Status: Done'), findsOneWidget);

    // An illegal jump is never offered: no direct route back to FAQ.
    expect(find.text('Move to FAQ'), findsNothing);

    await tester.tap(find.text('Reopen ticket'));
    await pumpUntil(tester,
        () => find.text('Status: Queued').evaluate().isNotEmpty);

    final current = await TicketService.byId(db, 't-sheet');
    expect(current!.status, 'queued');
    expect(current.reopenCount, 1);

    await tester.tap(find.text('Close'));
    // The list refreshes only once the sheet has fully popped, so wait for
    // the refreshed row instead of a single pump.
    await pumpUntil(tester,
        () => find.textContaining('Queued ·').evaluate().isNotEmpty);
    expect(find.textContaining('Queued ·'), findsOneWidget);
  });
}
