// test/rp05_journal_labels_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/journal/application/journal_label_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List key;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 13) % 251));
    await db.into(db.journalEntries).insert(JournalEntriesCompanion.insert(
          id: 'j1',
          timestamp: 1000,
          moodRating: 4,
          contentEncrypted: 'ENC2_fake',
        ));
  });

  tearDown(() async {
    await db.close();
  });

  test('labels are AES-GCM ciphertext, never plaintext metadata', () async {
    await JournalLabelService.setLabels(
      db,
      'j1',
      const <JournalLabel>[JournalLabel.trauma, JournalLabel.gratitude],
      overrideKey: key,
    );
    final row = (await db.select(db.journalEntries).get()).single;
    expect(row.labelsEncrypted, isNotNull);
    expect(row.labelsEncrypted!.contains('trauma'), isFalse);
    expect(row.labelsEncrypted!.startsWith('ENC2_'), isTrue);

    expect(
      await JournalLabelService.labelsFor(db, 'j1', overrideKey: key),
      <JournalLabel>{JournalLabel.gratitude, JournalLabel.trauma},
    );
    expect(
      (await JournalLabelService.filter(db, JournalLabel.trauma,
              overrideKey: key))
          .length,
      1,
    );
    expect(
      (await JournalLabelService.filter(db, JournalLabel.work,
              overrideKey: key))
          .isEmpty,
      isTrue,
    );
  });

  test('labelsForAll returns one map entry per row in a single pass', () async {
    await JournalLabelService.setLabels(
      db,
      'j1',
      const <JournalLabel>[JournalLabel.work],
      overrideKey: key,
    );
    await db.into(db.journalEntries).insert(JournalEntriesCompanion.insert(
          id: 'j2',
          timestamp: 2000,
          moodRating: 3,
          contentEncrypted: 'ENC2_fake',
        ));
    final all = await JournalLabelService.labelsForAll(db, overrideKey: key);
    expect(all['j1'], <JournalLabel>{JournalLabel.work});
    expect(all['j2'], isEmpty);
    expect(all.keys, <String>{'j1', 'j2'});
  });

  test('malformed or unknown label payloads fail soft to an empty set', () async {
    await (db.update(db.journalEntries)..where((t) => t.id.equals('j1')))
        .write(const JournalEntriesCompanion(
            labelsEncrypted: Value('not-a-valid-ciphertext')));
    expect(await JournalLabelService.labelsFor(db, 'j1', overrideKey: key),
        isEmpty);

    await JournalLabelService.setLabels(
      db,
      'j1',
      const <JournalLabel>[JournalLabel.meeting],
      overrideKey: key,
    );
    expect(
      await JournalLabelService.labelsFor(db, 'missing', overrideKey: key),
      isEmpty,
    );
  });
}
