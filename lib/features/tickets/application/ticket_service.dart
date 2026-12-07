// lib/features/tickets/application/ticket_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:drift/drift.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/tickets/domain/ticket_fsm.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';

/// RP-05b: device-local support ticket FSM. There is intentionally no remote
/// status column and no remote writer — C5 forbids remote `status` writes until
/// a moderator claim exists. `assertNoRemoteWrites` is the single seam that
/// must be satisfied before that changes.
class TicketService {
  const TicketService._();

  static const int maxNoteLength = 280;

  static Future<SupportTicket> create({
    required RecoveryDatabase db,
    required String id,
    required String category,
    required String note,
    required int nowMs,
    Uint8List? overrideKey,
  }) async {
    if (note.length > maxNoteLength) {
      throw ArgumentError.value(note.length, 'note.length',
          'local ticket notes are capped at $maxNoteLength characters');
    }
    final key = overrideKey ??
        await JournalCryptoService.loadMasterKey(
          // Any stored ticket means a key was minted before: a missing key
          // must throw rather than mint a replacement that would orphan old
          // notes. A fresh install has no rows, so the first ticket still
          // mints its key.
          hasExistingEntries:
              (await (db.select(db.supportTickets)..limit(1)).get())
                  .isNotEmpty,
        );
    final encrypted = note.isEmpty ? '' : await JournalCryptoService.encrypt(note, key);
    await db.into(db.supportTickets).insert(SupportTicketsCompanion.insert(
          id: id,
          category: category,
          status: TicketStatus.faq.name,
          noteEncrypted: Value(encrypted),
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ));
    return (await byId(db, id))!;
  }

  static Future<TicketStatus?> transition({
    required RecoveryDatabase db,
    required String id,
    required TicketStatus to,
    required int nowMs,
  }) async {
    final current = await byId(db, id);
    if (current == null) return null;
    final from = _parse(current.status);
    final next = TicketFsm.transition(from, to);
    if (next == null) return null;
    await _writeStatus(db, id, next, nowMs, current.reopenCount);
    return next;
  }

  static Future<TicketStatus?> reopen({
    required RecoveryDatabase db,
    required String id,
    required int nowMs,
  }) async {
    final current = await byId(db, id);
    if (current == null) return null;
    final next = TicketFsm.reopen(_parse(current.status));
    if (next == null) return null;
    await _writeStatus(db, id, next, nowMs, current.reopenCount + 1);
    return next;
  }

  static Future<SupportTicket?> byId(RecoveryDatabase db, String id) async {
    final rows = await (db.select(db.supportTickets)
          ..where((t) => t.id.equals(id)))
        .get();
    return rows.isEmpty ? null : rows.first;
  }

  static Future<List<SupportTicket>> list(RecoveryDatabase db) =>
      (db.select(db.supportTickets)
            ..orderBy([
              (t) => OrderingTerm.desc(t.updatedAtMs),
            ]))
          .get();

  static Future<String> decryptNote(
    SupportTicket ticket, {
    Uint8List? overrideKey,
  }) async {
    if (ticket.noteEncrypted.isEmpty) return '';
    // The ticket carries ciphertext, so history exists by construction: a
    // missing key must throw rather than mint a replacement.
    final key = overrideKey ??
        await JournalCryptoService.loadMasterKey(hasExistingEntries: true);
    return (await JournalCryptoService.decrypt(ticket.noteEncrypted, key)) ?? '';
  }

  static void assertNoRemoteWrites() {
    throw StateError(
      'RP-05b tickets are local-only under C5: a moderator claim and an '
      'authorised path-bound status channel must exist before remote writes.',
    );
  }

  // Fail-closed (P23/x-m8): a corrupt status string in the local ticket row
  // throws instead of silently treating the ticket as an FAQ. Ticket rows
  // are written only by this service with valid values, so an unknown value
  // is corruption, not a legacy state.
  static TicketStatus _parse(String value) => TicketStatus.values.firstWhere(
    (s) => s.name == value,
    orElse: () => throw FormatException('Unknown TicketStatus: $value'),
  );

  static Future<void> _writeStatus(
    RecoveryDatabase db,
    String id,
    TicketStatus next,
    int nowMs,
    int reopenCount,
  ) async {
    await (db.update(db.supportTickets)..where((t) => t.id.equals(id))).write(
          SupportTicketsCompanion(
            status: Value(next.name),
            updatedAtMs: Value(nowMs),
            reopenCount: Value(reopenCount),
          ),
        );
  }
}
