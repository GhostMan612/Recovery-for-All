// test/coach_vocab_fixture_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Q4 malformed-TFLite-vocab fixture (B-M5).
//
// The fixtures live in `test/fixtures/coach_vocab_malformed.txt` (valid
// rows mixed with malformed lines) and
// `test/fixtures/coach_vocab_no_start.txt` (well-formed rows, no
// `<START>`). They replay through
// `CoachTfliteIntentService.parseVocabForTest`, the parser extracted from
// `_loadModelOnce` for exactly this purpose. The committed model itself
// is never loaded here (the host may lack the native TFLite library);
// the test pins the parse contract the loader depends on: malformed
// lines are dropped, never fatal.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/coach_tflite_intent_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> fixture(String name) async {
    final file = File('test/fixtures/$name');
    expect(file.existsSync(), isTrue, reason: 'missing test/fixtures/$name');
    return file.readAsString();
  }

  group('TFLite vocab fixture replay (Q4)', () {
    test('malformed vocab lines are dropped, valid rows are kept', () async {
      final raw = await fixture('coach_vocab_malformed.txt');
      // Sanity: the fixture really contains every malformed shape, so
      // this test pins the parser rather than a clean file.
      expect(raw, contains('orphan-token'));
      expect(raw, contains('badid abc'));
      expect(raw, contains('three parts here'));

      final vocab = CoachTfliteIntentService.parseVocabForTest(raw);

      expect(vocab['<PAD>'], 0);
      expect(vocab['<UNKNOWN>'], 1);
      expect(vocab['<START>'], 2);
      expect(vocab['please'], 3);
      expect(vocab['a'], 9);
      // A trailing space is trimmed, not a third part.
      expect(vocab['spaced'], 12);
      expect(vocab['trailing-space-token'], 13);
      // A duplicate token keeps the LAST id.
      expect(vocab['duplicate'], 11);
      // Every malformed line is gone — none of them became a token.
      expect(vocab.containsKey('orphan-token'), isFalse);
      expect(vocab.containsKey('badid'), isFalse);
      expect(vocab.containsKey('three'), isFalse);
      expect(vocab, hasLength(13));
    });

    test('a vocab without <START> parses but fails the load gate',
        () async {
      final raw = await fixture('coach_vocab_no_start.txt');
      final vocab = CoachTfliteIntentService.parseVocabForTest(raw);

      // Parsing itself never throws on well-formed rows, even without the
      // sentinel — the rejection happens in `_loadModelOnce`, which
      // requires `<START>` present and ≥ 8 entries before the model is
      // trusted. Assert both halves of that gate here so a vocab that
      // parses is never mistaken for a vocab that loads.
      expect(vocab, hasLength(8));
      expect(vocab.containsKey('<START>'), isFalse);
      expect(
        vocab.containsKey('<START>') && vocab.length >= 8,
        isFalse,
        reason: 'this vocab must not satisfy the _loadModelOnce gate',
      );
    });

    test('the committed vocab still satisfies the load gate', () async {
      final file = File('assets/models/coach_intent_vocab.txt');
      expect(file.existsSync(), isTrue,
          reason: 'committed vocab asset must exist');
      final vocab = CoachTfliteIntentService.parseVocabForTest(
        await file.readAsString(),
      );
      expect(vocab.containsKey('<START>'), isTrue);
      expect(vocab.length, greaterThanOrEqualTo(8));
      expect(vocab['<START>'], CoachTfliteIntentService.startId);
      expect(vocab['<PAD>'], CoachTfliteIntentService.padId);
      expect(vocab['<UNKNOWN>'], CoachTfliteIntentService.unkId);
    });
  });
}
