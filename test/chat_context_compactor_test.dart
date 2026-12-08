// test/chat_context_compactor_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Unit tests for the chat session context compactors
// (`lib/services/chat_context_compactor.dart`), the Dart adaptation of
// AI Edge Gallery's Truncation/SummarizationContextCompactor
// (google-ai-edge/gallery, Apache-2.0, commit f9e09e1d).
//
// Token math under test is upstream's estimate: 4 chars per token plus
// 8 template-overhead tokens per turn, so a 100-char turn costs 33
// estimated tokens and an 88-char turn costs 30.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/chat_context_compactor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ChatTurn userTurn(String text) => ChatTurn(isUser: true, text: text);
  ChatTurn modelTurn(String text) => ChatTurn(isUser: false, text: text);

  group('estimateTextTokens', () {
    test('empty text costs only the per-message overhead', () {
      expect(estimateTextTokens(''), 8);
    });

    test('4 chars cost 1 token plus overhead', () {
      expect(estimateTextTokens('abcd'), 9);
    });

    test('100 chars cost 25 tokens plus overhead', () {
      expect(estimateTextTokens('x' * 100), 33);
    });
  });

  group('TruncationContextCompactor', () {
    final compactor = TruncationContextCompactor();

    test('algorithm is truncation', () {
      expect(compactor.algorithm, ContextCompactionAlgorithm.truncation);
    });

    test('short history under the threshold is not compacted', () async {
      final turns = List<ChatTurn>.generate(
        10,
        (i) => i.isEven ? userTurn('x' * 100) : modelTurn('x' * 100),
      );
      final report = await compactor.compactIfNeeded(
        turns,
        maxContextTokens: 2048,
      );
      expect(report.result, CompactionResult.notNeeded);
      expect(report.keptTurns, turns);
      expect(report.compactedCharCount, isNull);
    });

    test('empty history is not compacted', () async {
      final report = await compactor.compactIfNeeded(
        const [],
        maxContextTokens: 2048,
      );
      expect(report.result, CompactionResult.notNeeded);
      expect(report.keptTurns, isEmpty);
    });

    test('zero context window is not compacted', () async {
      final report = await compactor.compactIfNeeded([
        userTurn('hello'),
      ], maxContextTokens: 0);
      expect(report.result, CompactionResult.notNeeded);
    });

    test(
      'long history keeps the newest turns inside the target budget',
      () async {
        // 11 turns x 33 tokens = 363, over the 0.9 x 200 = 180 threshold.
        // Target budget is 0.5 x 200 = 100 tokens: the newest 3 turns
        // (99 tokens) fit, a 4th (132) does not.
        final turns = List<ChatTurn>.generate(
          11,
          (i) => i.isEven ? userTurn('x' * 100) : modelTurn('x' * 100),
        );
        final report = await compactor.compactIfNeeded(
          turns,
          maxContextTokens: 200,
        );
        expect(report.result, CompactionResult.compacted);
        expect(report.keptTurns.length, 3);
        expect(report.keptTurns.first.isUser, isTrue);
        expect(report.keptTurns, turns.sublist(8));
        expect(report.compactedCharCount, 300);
      },
    );

    test(
      'forced compaction on a short history still drops the oldest turn',
      () async {
        final turns = <ChatTurn>[
          userTurn('x' * 100),
          modelTurn('x' * 100),
          userTurn('x' * 100),
          modelTurn('x' * 100),
        ];
        final report = await compactor.compactIfNeeded(
          turns,
          maxContextTokens: 2048,
          force: true,
        );
        expect(report.result, CompactionResult.compacted);
        // Everything fit the target budget, so the oldest turn is dropped
        // anyway — and the kept history must start with a user turn, so
        // the dangling leading model turn goes too.
        expect(report.keptTurns.map((t) => t.isUser), [true, false]);
      },
    );

    test('system tokens count against the same budget', () async {
      // 5 turns x 30 tokens = 150, under the 180 threshold on their own;
      // +40 system tokens = 190, over it. Target budget is
      // 100 - 40 = 60 tokens, so only the newest turn survives the
      // leading-model trim.
      final turns = List<ChatTurn>.generate(
        5,
        (i) => i.isEven ? userTurn('x' * 88) : modelTurn('x' * 88),
      );
      final report = await compactor.compactIfNeeded(
        turns,
        maxContextTokens: 200,
        systemTokens: 40,
      );
      expect(report.result, CompactionResult.compacted);
      expect(report.keptTurns.length, 1);
      expect(report.keptTurns.first.isUser, isTrue);
    });

    test('kept history never starts with a dangling model turn', () async {
      // 208 + 208 + 18 + 18 = 452 tokens, over the 0.9 x 500 = 450
      // threshold. Target budget is 250: the newest model turn (18) +
      // user turn (18) + older model turn (208) = 244 fit, so the kept
      // history starts with a model turn — which is then trimmed.
      final turns = <ChatTurn>[
        modelTurn('m' * 800),
        modelTurn('m' * 800),
        userTurn('u' * 40),
        modelTurn('m' * 40),
      ];
      final report = await compactor.compactIfNeeded(
        turns,
        maxContextTokens: 500,
      );
      expect(report.result, CompactionResult.compacted);
      expect(report.keptTurns.length, 2);
      expect(report.keptTurns.first.text, 'u' * 40);
      expect(report.keptTurns.last.text, 'm' * 40);
    });

    test('isTokenLimitReached follows the 0.9 threshold', () {
      final long = List<ChatTurn>.generate(
        11,
        (i) => i.isEven ? userTurn('x' * 100) : modelTurn('x' * 100),
      );
      expect(
        compactor.isTokenLimitReached(long, maxContextTokens: 200),
        isTrue,
      );
      expect(
        compactor.isTokenLimitReached([userTurn('hi')], maxContextTokens: 2048),
        isFalse,
      );
    });
  });

  group('SummarizationContextCompactor', () {
    test('algorithm is summarization', () {
      expect(
        SummarizationContextCompactor().algorithm,
        ContextCompactionAlgorithm.summarization,
      );
    });

    test('short history under the threshold is not compacted', () async {
      final compactor = SummarizationContextCompactor();
      final report = await compactor.compactIfNeeded([
        userTurn('hello'),
        modelTurn('hi there'),
      ], maxContextTokens: 2048);
      expect(report.result, CompactionResult.notNeeded);
    });

    test('no summarizer wired reports failed and keeps history', () async {
      // 24 turns x 33 tokens = 792, over the 0.75 x 1000 = 750
      // threshold, with 208 tokens of headroom — enough to summarize,
      // but there is no summarizer to call.
      final compactor = SummarizationContextCompactor();
      final turns = List<ChatTurn>.generate(
        24,
        (i) => i.isEven ? userTurn('x' * 100) : modelTurn('x' * 100),
      );
      final report = await compactor.compactIfNeeded(
        turns,
        maxContextTokens: 1000,
      );
      expect(report.result, CompactionResult.failed);
      expect(report.keptTurns, turns);
    });

    test(
      'too little headroom reports failed without calling the summarizer',
      () async {
        var called = false;
        final compactor = SummarizationContextCompactor((
          turns,
          wordLimit,
        ) async {
          called = true;
          return 'summary';
        });
        // 6 turns x 33 tokens = 198, over the 0.75 x 200 = 150 threshold,
        // but only 2 tokens are left — far under the 128 needed to
        // generate a summary.
        final turns = List<ChatTurn>.generate(
          6,
          (i) => i.isEven ? userTurn('x' * 100) : modelTurn('x' * 100),
        );
        final report = await compactor.compactIfNeeded(
          turns,
          maxContextTokens: 200,
        );
        expect(report.result, CompactionResult.failed);
        expect(called, isFalse);
        expect(report.keptTurns, turns);
      },
    );

    test('wired summarizer restarts from the summary pair', () async {
      var capturedWordLimit = -1;
      final compactor = SummarizationContextCompactor((turns, wordLimit) async {
        capturedWordLimit = wordLimit;
        return 'Summary text here.';
      });
      // 24 turns x 33 tokens = 792 of a 1000-token window: 208 tokens
      // left, so the summary may use min(208 - 64, 1350) = 144 tokens,
      // i.e. min(max(144 x 0.75 = 108, 50), 1000) = 108 words.
      final turns = List<ChatTurn>.generate(
        24,
        (i) => i.isEven ? userTurn('x' * 100) : modelTurn('x' * 100),
      );
      final report = await compactor.compactIfNeeded(
        turns,
        maxContextTokens: 1000,
      );
      expect(report.result, CompactionResult.compacted);
      expect(capturedWordLimit, 108);
      expect(report.keptTurns.length, 2);
      expect(report.keptTurns.first.isUser, isTrue);
      expect(
        report.keptTurns.first.text,
        'Here is a summary of our past conversation for context:',
      );
      expect(report.keptTurns.last.isUser, isFalse);
      expect(report.keptTurns.last.text, 'Summary text here.');
      expect(report.compactedCharCount, 'Summary text here.'.length);
    });

    test('blank summary reports failed and keeps history', () async {
      final compactor = SummarizationContextCompactor(
        (turns, wordLimit) async => '   ',
      );
      final turns = List<ChatTurn>.generate(
        24,
        (i) => i.isEven ? userTurn('x' * 100) : modelTurn('x' * 100),
      );
      final report = await compactor.compactIfNeeded(
        turns,
        maxContextTokens: 1000,
      );
      expect(report.result, CompactionResult.failed);
      expect(report.keptTurns, turns);
    });
  });
}
