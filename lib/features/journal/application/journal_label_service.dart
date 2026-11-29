// lib/features/journal/application/journal_label_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

/// RP-05a: a small fixed label catalog. Labels are stored as AES-GCM ciphertext
/// in `journal_entries.labelsEncrypted`, never as plaintext metadata — a label
/// like "trauma" must not be readable from the database file.
enum JournalLabel {
  gratitude,
  meeting,
  craving,
  trauma,
  family,
  work,
}

class JournalLabelService {
  const JournalLabelService._();

  static Future<void> setLabels(
    RecoveryDatabase db,
    String entryId,
    Iterable<JournalLabel> labels, {
    Uint8List? overrideKey,
  }) async {
    final key = overrideKey ?? await JournalCryptoService.loadMasterKey();
    final ids = labels.map((l) => l.name).toList()..sort();
    final payload = await JournalCryptoService.encrypt(jsonEncode(ids), key);
    await (db.update(db.journalEntries)..where((t) => t.id.equals(entryId)))
        .write(JournalEntriesCompanion(labelsEncrypted: Value(payload)));
  }

  /// Tolerant by design: a malformed or unknown payload yields an empty set
  /// rather than throwing, matching `journal_presentation_formatter`'s rule
  /// that unknown content never breaks the journal list.
  static Future<Set<JournalLabel>> labelsFor(
    RecoveryDatabase db,
    String entryId, {
    Uint8List? overrideKey,
  }) async {
    final rows = await (db.select(db.journalEntries)
          ..where((t) => t.id.equals(entryId)))
        .get();
    if (rows.isEmpty || rows.first.labelsEncrypted == null) return <JournalLabel>{};
    try {
      final key = overrideKey ?? await JournalCryptoService.loadMasterKey();
      final plain = (await JournalCryptoService.decrypt(
          rows.first.labelsEncrypted!, key)) ?? '';
      final decoded = jsonDecode(plain);
      if (decoded is! List) return <JournalLabel>{};
      return decoded
          .whereType<String>()
          .map((s) => JournalLabel.values.firstWhere(
                (l) => l.name == s,
                orElse: () => throw const FormatException('unknown label'),
              ))
          .toSet();
    } catch (_) {
      return <JournalLabel>{};
    }
  }

  static Future<List<JournalEntry>> filter(
    RecoveryDatabase db,
    JournalLabel label, {
    Uint8List? overrideKey,
  }) async {
    final all = await db.select(db.journalEntries).get();
    final result = <JournalEntry>[];
    for (final entry in all) {
      final labels = await labelsFor(db, entry.id, overrideKey: overrideKey);
      if (labels.contains(label)) result.add(entry);
    }
    return result;
  }
}
