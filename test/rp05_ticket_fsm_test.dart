// test/rp05_ticket_fsm_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/tickets/application/ticket_service.dart';
import 'package:recovery_for_all/features/tickets/domain/ticket_fsm.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List key;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 5) % 251));
  });

  tearDown(() async {
    await db.close();
  });

  test('TicketCategory owns the fixed picker list and its labels', () {
    expect(
      TicketCategory.values.map((c) => c.name).toList(),
      ['safety', 'meeting', 'app', 'fellowship', 'other'],
    );
    expect(
      TicketCategory.values.map((c) => c.label).toList(),
      ['Safety', 'Meeting', 'App help', 'Fellowship', 'Other'],
    );
    expect(TicketCategory.tryParse('safety'), TicketCategory.safety);
    expect(TicketCategory.tryParse('meeting'), TicketCategory.meeting);
    // An unknown stored value parses to null, so the UI renders the raw
    // string instead of relabelling it as `other`.
    expect(TicketCategory.tryParse('retired-category'), isNull);
    expect(TicketCategory.tryParse(''), isNull);
  });

  test('full FSM chain includes unconfirmedDone and allows cancel branches', () {
    expect(
      TicketFsm.forwardChain,
      <TicketStatus>[
        TicketStatus.faq,
        TicketStatus.queued,
        TicketStatus.inProgress,
        TicketStatus.waitingForYou,
        TicketStatus.unconfirmedDone,
        TicketStatus.done,
      ],
    );
    var status = TicketStatus.faq;
    for (final next in TicketFsm.forwardChain.skip(1)) {
      expect(TicketFsm.transition(status, next), next);
      status = next;
    }
    expect(TicketFsm.transition(TicketStatus.done, TicketStatus.queued), isNull);
    expect(TicketFsm.transition(TicketStatus.queued, TicketStatus.canceled),
        TicketStatus.canceled);
    expect(TicketFsm.transition(TicketStatus.faq, TicketStatus.done), isNull);
  });

  test('reopen re-enters queued from done or canceled only', () {
    expect(TicketFsm.reopen(TicketStatus.done), TicketStatus.queued);
    expect(TicketFsm.reopen(TicketStatus.canceled), TicketStatus.queued);
    expect(TicketFsm.reopen(TicketStatus.unconfirmedDone), isNull);
    expect(TicketFsm.reopen(TicketStatus.faq), isNull);
  });

  test('local ticket notes are capped and encrypted; remote status writes refused',
      () async {
    final ticket = await TicketService.create(
      db: db,
      id: 't1',
      category: 'safety',
      note: 'Private detail about a high-risk situation',
      nowMs: 100,
      overrideKey: key,
    );
    expect(ticket.status, TicketStatus.faq.name);
    expect(ticket.noteEncrypted.contains('Private detail'), isFalse);
    expect(await TicketService.decryptNote(ticket, overrideKey: key),
        'Private detail about a high-risk situation');

    expect(
      () => TicketService.create(
        db: db,
        id: 't2',
        category: 'safety',
        note: 'x' * (TicketService.maxNoteLength + 1),
        nowMs: 1,
        overrideKey: key,
      ),
      throwsArgumentError,
    );
    expect(() => TicketService.assertNoRemoteWrites(), throwsA(isA<StateError>()));
  });

  test('service persists the full chain and increments reopen count', () async {
    await TicketService.create(
      db: db,
      id: 't3',
      category: 'meeting',
      note: '',
      nowMs: 100,
      overrideKey: key,
    );
    for (final next in TicketFsm.forwardChain.skip(1)) {
      expect(
        await TicketService.transition(
            db: db, id: 't3', to: next, nowMs: 200,),
        next,
      );
    }
    var current = await TicketService.byId(db, 't3');
    expect(current!.status, TicketStatus.done.name);
    expect(current.reopenCount, 0);

    expect(await TicketService.reopen(db: db, id: 't3', nowMs: 300),
        TicketStatus.queued);
    current = await TicketService.byId(db, 't3');
    expect(current!.reopenCount, 1);
    expect((await TicketService.list(db)).length, 1);
  });
}
