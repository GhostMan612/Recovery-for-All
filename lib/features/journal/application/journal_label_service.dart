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
    final key = overrideKey ??
        await JournalCryptoService.loadMasterKey(
          // The labelled entry is itself journal history: a missing key must
          // throw rather than mint a replacement that would orphan it. A
          // missing entry has no history, so the key may still be minted.
          hasExistingEntries: await _entryExists(db, entryId),
        );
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
      // rows.first.labelsEncrypted is non-null here (checked above), so
      // ciphertext history exists: a missing key must throw rather than
      // mint a replacement.
      final key = overrideKey ??
          await JournalCryptoService.loadMasterKey(hasExistingEntries: true);
      return await _decodeLabels(rows.first.labelsEncrypted, key);
    } catch (_) {
      return <JournalLabel>{};
    }
  }

  /// Single-pass read of every entry's labels: one query, one key load, one
  /// decrypt per labelled row. The journal list uses this instead of one
  /// [labelsFor] call per row per filter change, so switching the filter is
  /// an in-memory lookup with no further decryption.
  static Future<Map<String, Set<JournalLabel>>> labelsForAll(
    RecoveryDatabase db, {
    Uint8List? overrideKey,
  }) async {
    final rows = await db.select(db.journalEntries).get();
    if (rows.isEmpty) return <String, Set<JournalLabel>>{};
    try {
      final key = overrideKey ??
          await JournalCryptoService.loadMasterKey(
            // Ciphertext history exists only where a row carries a payload:
            // a missing key must throw rather than mint a replacement that
            // would orphan it. With no labelled row, minting is harmless.
            hasExistingEntries:
                rows.any((row) => row.labelsEncrypted != null),
          );
      final result = <String, Set<JournalLabel>>{};
      for (final row in rows) {
        result[row.id] = await _decodeLabels(row.labelsEncrypted, key);
      }
      return result;
    } catch (_) {
      return <String, Set<JournalLabel>>{};
    }
  }

  /// Shared tolerant decode for [labelsFor] and [labelsForAll]: a null,
  /// malformed, or unknown payload yields an empty set, never a throw.
  static Future<Set<JournalLabel>> _decodeLabels(
    String? payload,
    Uint8List key,
  ) async {
    if (payload == null) return <JournalLabel>{};
    try {
      final plain = (await JournalCryptoService.decrypt(payload, key)) ?? '';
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

  static Future<bool> _entryExists(RecoveryDatabase db, String entryId) async {
    final rows = await (db.select(db.journalEntries)
          ..where((t) => t.id.equals(entryId))
          ..limit(1))
        .get();
    return rows.isNotEmpty;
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
