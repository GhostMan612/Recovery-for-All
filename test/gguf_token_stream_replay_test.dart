// test/gguf_token_stream_replay_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Q4 replay fixture for the GGUF token stream (B-M5).
//
// The recorded output lives in `test/fixtures/gguf_token_stream.json`
// (the ordered token list a native `generateText()` stream yields for one
// prompt). The native stream itself cannot run on the host — no model, no
// native llama context — so the fixture replays through
// `GgufInferenceService.foldTokenStreamForTest`, the accumulation half of
// `generate()` extracted for exactly this purpose. It pins the folding
// rules: join in order, stop at `maxTokens`, yield every 15 tokens, trim,
// empty → null. No live model is ever in the loop.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/gguf_inference_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<List<String>> fixtureTokens() async {
    final file = File('test/fixtures/gguf_token_stream.json');
    expect(file.existsSync(), isTrue,
        reason: 'missing test/fixtures/gguf_token_stream.json');
    final decoded = jsonDecode(await file.readAsString());
    expect(decoded, isA<Map<String, dynamic>>());
    return (decoded['tokens'] as List).map((t) => t.toString()).toList();
  }

  group('GGUF token-stream replay (Q4)', () {
    test('recorded tokens fold to the full response, trimmed', () async {
      final tokens = await fixtureTokens();
      expect(tokens.length, greaterThan(15),
          reason: 'fixture must cross the 15-token cooperative-yield point');

      final result = await GgufInferenceService.foldTokenStreamForTest(
        Stream<String>.fromIterable(tokens),
      );
      expect(
        result,
        "Hi, I'm here. One day at a time. You can call your sponsor.",
      );
    });

    test('maxTokens stops the stream after exactly that many tokens',
        () async {
      final tokens = await fixtureTokens();

      final result = await GgufInferenceService.foldTokenStreamForTest(
        Stream<String>.fromIterable(tokens),
        maxTokens: 5,
      );
      expect(result, "Hi, I'm here.");
    });

    test('a cancelled fold stops at the tokens received so far', () async {
      final tokens = await fixtureTokens();
      var calls = 0;
      final result = await GgufInferenceService.foldTokenStreamForTest(
        Stream<String>.fromIterable(tokens),
        isCancelled: () => ++calls > 3,
      );
      // The cancel check fires at the top of each loop turn, so the 4th
      // token is never written: tokens 0..2 only.
      expect(result, "Hi, I'm");
    });

    test('empty and whitespace-only token streams fold to null', () async {
      expect(
        await GgufInferenceService.foldTokenStreamForTest(
          Stream<String>.fromIterable(const []),
        ),
        isNull,
      );
      expect(
        await GgufInferenceService.foldTokenStreamForTest(
          Stream<String>.fromIterable(const [' ', '  ', '']),
        ),
        isNull,
      );
    });
  });
}
