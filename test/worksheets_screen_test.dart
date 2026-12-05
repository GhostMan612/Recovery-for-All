// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/worksheets_screen.dart';
import 'package:recovery_for_all/services/encrypted_worksheet_service.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List masterKey;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform({});
    JournalCryptoService.lockSession();
    masterKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 10));
    const storage = FlutterSecureStorage();
    await storage.write(key: 'journal_master_key_v1', value: base64Encode(masterKey));

    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    JournalCryptoService.lockSession();
    await db.close();
  });

  Widget buildEditor() {
    return MaterialApp(
      home: WorksheetsScreen(id: 'cba', database: db),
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

  group('WorksheetsScreen editor (M15)', () {
    testWidgets('typed answers survive a rebuild', (tester) async {
      await tester.pumpWidget(buildEditor());
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );

      // 'cba' (Cost-Benefit Analysis) has 4 prompts.
      expect(find.byType(TextField), findsNWidgets(4));

      const typed = 'A quiet evening with no cravings';
      await tester.enterText(find.byType(TextField).first, typed);
      await tester.pump();

      // Force a full rebuild of the screen — the same thing rotation, a
      // theme change, or an ancestor setState does: re-pump the widget tree
      // so build() runs again on the same State.
      await tester.pumpWidget(buildEditor());
      await tester.pump();

      expect(find.text(typed), findsOneWidget);
    });

    testWidgets('saved answers seed the editor fields', (tester) async {
      await EncryptedWorksheetService.saveToolWorksheets(
        db,
        {
          'cba': {
            '0': 'Saved short-term benefit',
            '1': 'Saved short-term cost',
            '2': '',
            '3': '',
          },
        },
        overrideKey: masterKey,
      );

      await tester.pumpWidget(buildEditor());
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );

      expect(find.text('Saved short-term benefit'), findsOneWidget);
      expect(find.text('Saved short-term cost'), findsOneWidget);
    });
  });
}
