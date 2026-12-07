// test/rea_phase3_tactical_playbook_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/playbook/domain/tactical_playbook.dart';
import 'package:recovery_for_all/screens/tactical_playbook_screen.dart';
import 'package:recovery_for_all/services/encrypted_worksheet_service.dart';

import 'bounded_pump.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List key;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 3) % 251));
  });

  tearDown(() async {
    await db.close();
  });

  test('encrypts tactical playbooks in SQLCipher without storing plaintext',
      () async {
    final original = TacticalPlaybook.starterTemplates.first.copyWith(
      id: 'wedding_secret_test',
      eventName: 'Sister Wedding Saturday Night',
      goBravoScript: 'Sparkling water only please!',
    );

    await EncryptedWorksheetService.saveTacticalPlaybooks(
      db,
      [original],
      overrideKey: key,
    );

    final row = await db.getEncryptedWorksheet(
      EncryptedWorksheetService.tacticalPlaybooksRecordId,
    );
    expect(row, isNotNull);
    expect(row!.payloadEncrypted.startsWith('ENC2_'), isTrue);
    expect(row.payloadEncrypted.contains('Sister Wedding'), isFalse);

    final loaded = await EncryptedWorksheetService.loadTacticalPlaybooks(
      db,
      overrideKey: key,
    );
    expect(loaded.length, 1);
    expect(loaded.first.eventName, 'Sister Wedding Saturday Night');
    expect(loaded.first.goBravoScript, 'Sparkling water only please!');
  });

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('TacticalPlaybookScreen renders without overflow at ${scale}x',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 640),
              textScaler: TextScaler.linear(scale),
            ),
            child: TacticalPlaybookScreen(database: db),
          ),
        ),
      );
      // Bounded pump, NOT pumpAndSettle (P16): TacticalPlaybookScreen
      // mounts AppScreenLoader while the vault loads, and its pulse/shimmer
      // repeat forever — pumpAndSettle only settled because the load
      // happened to finish mid-settle.
      await pumpUntil(
        tester,
        () => find.text('Tactical Event Playbook').evaluate().isNotEmpty,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Tactical Event Playbook'), findsOneWidget);
    });
  }
}
