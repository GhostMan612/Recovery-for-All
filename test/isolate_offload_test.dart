// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// P24 (x-m12): isolate-offload equivalence tests.
//
// Every computation moved off the main isolate is run BOTH ways here —
// inline (the old path) and via `Isolate.run` (the new path) — and the
// results must be identical: same data, same order. These tests pin the
// "no behaviour change" half of P24; the "off the main isolate" half is
// the call-site code itself (`lib/services/isolate_work.dart`).

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;

import 'package:recovery_for_all/core/meeting_radius_logic.dart';
import 'package:recovery_for_all/services/coach_tflite_intent_service.dart';
import 'package:recovery_for_all/services/isolate_work.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/meeting_finder_service.dart';

RecoveryMeeting _meeting({
  required String id,
  required double lat,
  required double lng,
  int? day,
  int? minutes,
}) =>
    RecoveryMeeting(
      id: id,
      name: 'M$id',
      latitude: lat,
      longitude: lng,
      type: 'AA',
      time: '00:00',
      address: 'x',
      day: day,
      minutes: minutes,
    );

final _ref = ll.LatLng(44.9778, -93.2650);
final _wedNoon = DateTime(2026, 9, 9, 12, 0);

/// Small TSML payload: an AA sheet-style entry, a BMLT-style entry with a
/// `"lat,lng"` string and the renamed `meeting_name` key, a nameless entry
/// (skipped), and a non-map entry (skipped).
const _feedPayload = '''
[
  {
    "slug": "aa-downtown-noon",
    "name": "Downtown Noon",
    "day": 3,
    "time": "12:00 PM",
    "coordinates": {"latitude": 44.9778, "longitude": -93.2650},
    "types": ["O", "D"],
    "address": "123 Main St",
    "city": "Minneapolis",
    "state": "MN"
  },
  {
    "meeting_name": "BMLT Evening",
    "day": 3,
    "time": "7:00 PM",
    "coordinates": "45.0778,-93.2650",
    "types": ["C"],
    "formatted_address": "456 Oak Ave, St Paul, MN"
  },
  {"day": 3, "time": "6:00 PM"},
  "not a meeting object"
]
''';

void main() {
  group('P24 feed parse (meeting_finder refresh)', () {
    test('isolate parse returns the same meetings as the inline parse', () async {
      final bytes = utf8.encode(_feedPayload);
      final expected = [
        for (final m in MeetingFinderService.parseTsmlFeed(
          jsonDecode(_feedPayload) as List,
          fellowship: 'AA',
        ))
          m.toJson(),
      ];
      expect(expected, hasLength(2));
      final actual = await parseFeedOnIsolate(bytes, 'AA');
      expect(actual, expected);
    });

    test('non-list payload returns null (Unexpected payload branch)', () async {
      final actual = await parseFeedOnIsolate(
        utf8.encode('{"not": "a list"}'),
        'AA',
      );
      expect(actual, isNull);
    });
  });

  group('P24 cache decode (_cachedMeetings)', () {
    test('isolate decode returns the same meetings as the inline decode', () async {
      final meetings = [
        _meeting(id: 'a', lat: 44.9778, lng: -93.2650, day: 3, minutes: 690),
        _meeting(id: 'b', lat: 45.0778, lng: -93.2650, day: 3, minutes: 780),
        _meeting(id: 'c', lat: 0, lng: 0),
      ];
      final raw = jsonEncode([for (final m in meetings) m.toJson()]);
      final expected = [
        for (final j in jsonDecode(raw) as List)
          RecoveryMeeting.fromJson(j as Map<String, dynamic>).toJson(),
      ];
      final actual = await decodeCacheOnIsolate(raw);
      expect(actual, expected);
    });

    test('corrupt blob decodes to an empty list', () async {
      expect(await decodeCacheOnIsolate('not json{'), isEmpty);
      expect(await decodeCacheOnIsolate('{"a": 1}'), isEmpty);
      expect(await decodeCacheOnIsolate('[]'), isEmpty);
    });
  });

  group('P24 dashboard sort (sortMeetings)', () {
    test('isolate sort returns the same order as the inline sort', () async {
      const lat = 45.0778;
      const lng = -93.2650;
      final live = _meeting(id: 'live', lat: lat, lng: lng, day: 3, minutes: 690);
      final soon = _meeting(id: 'soon', lat: lat, lng: lng, day: 3, minutes: 780);
      final later =
          _meeting(id: 'later', lat: lat, lng: lng, day: 3, minutes: 900);
      final ghost = _meeting(id: 'ghost', lat: 0, lng: 0);
      final input = [later, ghost, soon, live];

      final expected = [
        for (final m in sortMeetings(input, _ref, _wedNoon)) m.toJson(),
      ];
      expect(
        [for (final j in expected) j['id']],
        ['live', 'soon', 'later', 'ghost'],
      );

      final actual = await sortMeetingsOnIsolate(
        [for (final m in input) m.toJson()],
        _ref.latitude,
        _ref.longitude,
        _wedNoon.millisecondsSinceEpoch,
      );
      expect(actual, expected);
    });

    test('empty input sorts to empty', () async {
      expect(
        await sortMeetingsOnIsolate(
          const [],
          _ref.latitude,
          _ref.longitude,
          _wedNoon.millisecondsSinceEpoch,
        ),
        isEmpty,
      );
    });
  });

  group('P24 journal decrypt batch (export + daily reflection)', () {
    test('isolate decrypt returns the same plaintexts as the inline loop',
        () async {
      final key = Uint8List.fromList(List.generate(32, (i) => (i * 7) % 256));
      final ciphertexts = <String>[
        await JournalCryptoService.encrypt('First entry', key),
        await JournalCryptoService.encrypt(
          'Second entry with unicode \u2014 \u00e5\u00df',
          key,
        ),
        'ENC_${base64Encode(utf8.encode('Legacy entry'))}',
        'Plain old entry',
        'ENC2_!!!not-base64!!!',
      ];
      final expected = <String?>[];
      for (final c in ciphertexts) {
        expected.add(await JournalCryptoService.decrypt(c, key));
      }
      // T3 (fail-closed, #165): an unprefixed row is plaintext that was
      // never encrypted, so decrypt() returns null for it; it is recovered
      // only by the migration in upgradeHistoricalEntries.
      expect(expected, [
        'First entry',
        'Second entry with unicode \u2014 \u00e5\u00df',
        'Legacy entry',
        isNull,
        isNull,
      ]);

      final actual = await decryptEntriesOnIsolate(ciphertexts, key);
      expect(actual, expected);
    });

    test('empty batch decrypts to empty', () async {
      final key = Uint8List.fromList(List.generate(32, (i) => i));
      expect(await decryptEntriesOnIsolate(const [], key), isEmpty);
    });
  });

  group('P24 coach vocab parse (TFLite load)', () {
    test('isolate vocab parse returns the same map as the inline parse',
        () async {
      const vocabRaw = '''
<pad> 0
<unk> 1
<START> 2
hello 3

badline
also-bad 4 extra
nonnumeric abc
hello 30
world 5
''';
      final expected = CoachTfliteIntentService.parseVocabForTest(vocabRaw);
      expect(expected, {
        '<pad>': 0,
        '<unk>': 1,
        '<START>': 2,
        'hello': 30,
        'world': 5,
      });

      final actual = await parseCoachVocabOnIsolate(vocabRaw);
      expect(actual, expected);
    });
  });
}
