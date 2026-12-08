// lib/services/chat_context_compactor.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Chat session context compactors for the GGUF chatbot.
//
// Adapted from AI Edge Gallery (google-ai-edge/gallery, Apache-2.0):
//   Android/src/app/src/main/java/com/google/ai/edge/gallery/agent/sessions/ContextCompactor.kt
//   Android/src/app/src/main/java/com/google/ai/edge/gallery/agent/sessions/TruncationContextCompactor.kt
//   Android/src/app/src/main/java/com/google/ai/edge/gallery/agent/sessions/SummarizationContextCompactor.kt
//   Android/src/app/src/main/java/com/google/ai/edge/gallery/agent/sessions/Types.kt
// read at commit f9e09e1d291346415be32dfe8a0ea4d92d9cc83d (2026-12-08).
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
// http://www.apache.org/licenses/LICENSE-2.0
//
// Adaptation notes (what changed vs upstream, and why):
// - Upstream is Kotlin + LiteRT: it reads persisted proto messages and
//   resets the native conversation KV cache. This port is a pure-Dart
//   list transform over [ChatTurn]s — [GgufInferenceService.generate]
//   builds a fresh prompt per call (`setPrompt`), so there is no
//   persistent KV cache to reset; the "reset" here is rebuilding the
//   prompt from the kept turns. The caller owns the prompt rebuild.
// - The system instruction is a prompt prefix, not a turn, so every
//   [ChatTurn] here is a non-system turn; truncation drops the oldest
//   of them, oldest-first, exactly as upstream drops the oldest
//   non-system messages.
// - Token counts are estimates, not tokenizer counts — upstream's
//   formula, kept verbatim: 4 chars per token plus 8 template-overhead
//   tokens per message.
// - The caller passes the turns already in the session, EXCLUDING the
//   pending user turn, which it sends separately (upstream drops a
//   trailing user turn from its candidates for the same reason).
// - [SummarizationContextCompactor] takes its summarizer as an injected
//   callback. No summarizer is wired yet: without one it reports
//   [CompactionResult.failed] so the caller can fall back to truncation,
//   exactly as upstream reports FAILED when summarization cannot run.
//   A later PR wires a real summarizer; none is invented here.

import 'dart:math' as math;

/// Outcome of a context compaction call.
enum CompactionResult {
  /// Context was compacted; the conversation continues with the kept turns.
  compacted,

  /// Compaction was not needed, e.g. because token usage is below the
  /// compactor's threshold.
  notNeeded,

  /// Compaction was needed (or forced) and attempted, but it failed.
  /// The kept turns are unchanged, so the caller can fall back to
  /// another compaction strategy (e.g. truncation after summarization).
  failed,
}

/// Algorithm used to compact conversation context.
enum ContextCompactionAlgorithm { summarization, truncation }

/// One turn of a chat session: a user message or a model reply.
class ChatTurn {
  const ChatTurn({required this.isUser, required this.text});

  /// True for a user turn, false for a model turn.
  final bool isUser;

  /// The turn's text content.
  final String text;
}

/// Result of a context compaction call together with the turns forming
/// the compacted history.
class CompactionReport {
  const CompactionReport({
    required this.result,
    required this.keptTurns,
    this.compactedCharCount,
  });

  /// The [CompactionResult] of the compaction call.
  final CompactionResult result;

  /// The turns the conversation continues with. Unchanged from the input
  /// when the result is [CompactionResult.notNeeded] or
  /// [CompactionResult.failed].
  final List<ChatTurn> keptTurns;

  /// Total characters of the compacted history the conversation was reset
  /// with (for summarization, the summary text only; for truncation, the
  /// content of every kept turn), or null when the conversation was not
  /// compacted.
  final int? compactedCharCount;
}

/// Strategy interface for compacting active chat context when token usage
/// approaches the model's context window. Mirrors upstream's
/// `ContextCompactor`, with the session/model arguments replaced by the
/// turns and window the caller already has.
abstract class ContextCompactor {
  /// The [ContextCompactionAlgorithm] performed by this compactor.
  ContextCompactionAlgorithm get algorithm;

  /// Inspects the session's estimated token usage and compacts context if
  /// the token budget threshold is exceeded.
  ///
  /// [turns] is the session history excluding the pending user turn.
  /// [maxContextTokens] is the model's context window in tokens.
  /// [systemTokens] is the estimated token cost of the system instruction
  /// (a prompt prefix, not a turn) and counts against the same budget.
  /// [force] compacts regardless of the threshold.
  Future<CompactionReport> compactIfNeeded(
    List<ChatTurn> turns, {
    required int maxContextTokens,
    int systemTokens = 0,
    bool force = false,
  });

  /// Whether the session has reached or is approaching the model's token
  /// limit. The default implementation never reports a limit; concrete
  /// compactors override it.
  bool isTokenLimitReached(
    List<ChatTurn> turns, {
    required int maxContextTokens,
    int systemTokens = 0,
  }) => false;
}

/// Per-message template overhead in estimated tokens (upstream
/// `MESSAGE_TEMPLATE_OVERHEAD_TOKENS`).
const int _messageTemplateOverheadTokens = 8;

/// Characters per estimated token (upstream `CHARS_PER_TOKEN_ESTIMATE`).
const int _charsPerTokenEstimate = 4;

/// Estimates the token cost of [text]: 4 chars per token plus the
/// per-message template overhead, exactly as upstream estimates a message.
int estimateTextTokens(String text) =>
    (text.length + _charsPerTokenEstimate - 1) ~/ _charsPerTokenEstimate +
    _messageTemplateOverheadTokens;

/// Estimates the token cost of one [turn].
int estimateChatTurnTokens(ChatTurn turn) => estimateTextTokens(turn.text);

/// Estimates the token cost of a whole session history.
int estimateChatTokens(List<ChatTurn> turns) =>
    turns.fold(0, (sum, turn) => sum + estimateChatTurnTokens(turn));

/// [ContextCompactor] that compacts context by dropping the oldest turns
/// and keeping the most recent ones that fit within a target token budget.
/// Mirrors upstream's `TruncationContextCompactor`.
class TruncationContextCompactor implements ContextCompactor {
  /// Fraction of the context window at which compaction triggers
  /// (upstream `TOKEN_LIMIT_THRESHOLD_RATIO`).
  static const double tokenLimitThresholdRatio = 0.9;

  /// Fraction of the context window the kept history targets (upstream
  /// `TRUNCATION_TARGET_RATIO`).
  static const double truncationTargetRatio = 0.5;

  @override
  ContextCompactionAlgorithm get algorithm =>
      ContextCompactionAlgorithm.truncation;

  @override
  Future<CompactionReport> compactIfNeeded(
    List<ChatTurn> turns, {
    required int maxContextTokens,
    int systemTokens = 0,
    bool force = false,
  }) async {
    if (turns.isEmpty || maxContextTokens <= 0) {
      return CompactionReport(
        result: CompactionResult.notNeeded,
        keptTurns: turns,
      );
    }
    final currentTokens = systemTokens + estimateChatTokens(turns);
    if (!force && !_isOverThreshold(currentTokens, maxContextTokens)) {
      return CompactionReport(
        result: CompactionResult.notNeeded,
        keptTurns: turns,
      );
    }

    final rawTargetBudget = (maxContextTokens * truncationTargetRatio).toInt();
    final targetTokenBudget = systemTokens < rawTargetBudget
        ? rawTargetBudget - systemTokens
        : math.max(
            ((maxContextTokens - systemTokens) * truncationTargetRatio).toInt(),
            0,
          );

    // Newest first: keep the most recent turns that fit the budget.
    final selectedReversed = <ChatTurn>[];
    var accumulatedTokens = 0;
    for (var i = turns.length - 1; i >= 0; i--) {
      final turnTokens = estimateChatTurnTokens(turns[i]);
      if (accumulatedTokens + turnTokens > targetTokenBudget) break;
      accumulatedTokens += turnTokens;
      selectedReversed.add(turns[i]);
    }

    final kept = selectedReversed.reversed.toList();
    // Compaction must actually compact: if everything fit the target
    // budget, drop the oldest turn anyway.
    if (kept.length == turns.length && kept.isNotEmpty) {
      kept.removeAt(0);
    }
    // A kept history must start with a user turn — a leading model turn
    // has lost the user turn it answered.
    while (kept.isNotEmpty && !kept.first.isUser) {
      kept.removeAt(0);
    }

    return CompactionReport(
      result: CompactionResult.compacted,
      keptTurns: kept,
      compactedCharCount: kept.fold<int>(
        0,
        (sum, turn) => sum + turn.text.length,
      ),
    );
  }

  @override
  bool isTokenLimitReached(
    List<ChatTurn> turns, {
    required int maxContextTokens,
    int systemTokens = 0,
  }) => _isOverThreshold(
    systemTokens + estimateChatTokens(turns),
    maxContextTokens,
  );

  bool _isOverThreshold(int currentTokens, int maxTokens) =>
      currentTokens > 0 &&
      maxTokens > 0 &&
      currentTokens > maxTokens * tokenLimitThresholdRatio;
}

/// Summarizes a session history into a short summary text, or returns
/// null when no summary could be produced. Wired by a later PR — for
/// example to a GgufInferenceService.generate call with a
/// summarize-the-conversation prompt. [wordLimit] caps the summary
/// length in words.
typedef ChatSummarizer =
    Future<String?> Function(List<ChatTurn> turns, int wordLimit);

/// [ContextCompactor] that compacts context by summarizing the history
/// with the model and restarting the conversation from the summary.
/// Mirrors upstream's `SummarizationContextCompactor`, with the
/// model call itself injected as [ChatSummarizer].
///
/// Summarization needs enough token headroom to generate the summary; it
/// reports [CompactionResult.failed] when compaction is needed but cannot
/// be completed, so the caller can fall back to truncation.
class SummarizationContextCompactor implements ContextCompactor {
  /// Creates a summarization compactor. With no summarizer callback,
  /// compaction always reports [CompactionResult.failed] when it is
  /// needed — no summarizer is invented here.
  SummarizationContextCompactor([this._summarize]);

  final ChatSummarizer? _summarize;

  /// Fraction of the context window at which compaction triggers
  /// (upstream `SummarizationContextCompactor.TOKEN_LIMIT_THRESHOLD_RATIO`).
  static const double tokenLimitThresholdRatio = 0.75;

  /// Words per token when sizing the summary (upstream
  /// `WORD_TO_TOKEN_RATIO`).
  static const double wordToTokenRatio = 0.75;

  /// Minimum/maximum summary length in words (upstream
  /// `MIN_SUMMARY_WORD_LIMIT` / `MAX_SUMMARY_WORD_LIMIT`).
  static const int minSummaryWordLimit = 50;
  static const int maxSummaryWordLimit = 1000;

  /// Token overhead of the summarization prompt (upstream
  /// `SUMMARY_PROMPT_OVERHEAD_TOKENS`).
  static const int summaryPromptOverheadTokens = 64;

  /// Minimum output tokens a summary needs (upstream
  /// `MIN_SUMMARY_OUTPUT_TOKENS`).
  static const int minSummaryOutputTokens = 64;

  /// Maximum output tokens a summary may use (upstream
  /// `MAX_SUMMARY_OUTPUT_TOKENS`).
  static const int maxSummaryOutputTokens = 1350;

  @override
  ContextCompactionAlgorithm get algorithm =>
      ContextCompactionAlgorithm.summarization;

  @override
  Future<CompactionReport> compactIfNeeded(
    List<ChatTurn> turns, {
    required int maxContextTokens,
    int systemTokens = 0,
    bool force = false,
  }) async {
    if (turns.isEmpty || maxContextTokens <= 0) {
      return CompactionReport(
        result: CompactionResult.notNeeded,
        keptTurns: turns,
      );
    }
    final currentTokens = systemTokens + estimateChatTokens(turns);
    if (currentTokens == 0) {
      // No token usage to summarize (e.g. nothing prefilled yet).
      return CompactionReport(
        result: force ? CompactionResult.failed : CompactionResult.notNeeded,
        keptTurns: turns,
      );
    }
    if (!force && !_isOverThreshold(currentTokens, maxContextTokens)) {
      return CompactionReport(
        result: CompactionResult.notNeeded,
        keptTurns: turns,
      );
    }

    final tokensLeft = maxContextTokens - currentTokens;
    const minTokensLeftForSummarization =
        summaryPromptOverheadTokens + minSummaryOutputTokens;
    if (tokensLeft < minTokensLeftForSummarization) {
      // Not enough headroom to generate a summary; the caller falls back.
      return CompactionReport(
        result: CompactionResult.failed,
        keptTurns: turns,
      );
    }

    final summarizer = _summarize;
    if (summarizer == null) {
      // No summarizer wired yet — a later PR wires one.
      return CompactionReport(
        result: CompactionResult.failed,
        keptTurns: turns,
      );
    }

    final availableSummaryTokens = math.min(
      tokensLeft - summaryPromptOverheadTokens,
      maxSummaryOutputTokens,
    );
    final wordLimit = math.min(
      math.max(
        (availableSummaryTokens * wordToTokenRatio).toInt(),
        minSummaryWordLimit,
      ),
      maxSummaryWordLimit,
    );

    final summary = await summarizer(turns, wordLimit);
    final summaryText = summary?.trim() ?? '';
    if (summaryText.isEmpty) {
      return CompactionReport(
        result: CompactionResult.failed,
        keptTurns: turns,
      );
    }

    // Upstream restarts the conversation with this pair: a user turn
    // introducing the summary, then the summary as the model turn.
    return CompactionReport(
      result: CompactionResult.compacted,
      keptTurns: [
        const ChatTurn(
          isUser: true,
          text: 'Here is a summary of our past conversation for context:',
        ),
        ChatTurn(isUser: false, text: summaryText),
      ],
      compactedCharCount: summaryText.length,
    );
  }

  @override
  bool isTokenLimitReached(
    List<ChatTurn> turns, {
    required int maxContextTokens,
    int systemTokens = 0,
  }) => _isOverThreshold(
    systemTokens + estimateChatTokens(turns),
    maxContextTokens,
  );

  bool _isOverThreshold(int currentTokens, int maxTokens) =>
      currentTokens > 0 &&
      maxTokens > 0 &&
      currentTokens > maxTokens * tokenLimitThresholdRatio;
}
