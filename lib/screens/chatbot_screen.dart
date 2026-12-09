// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/screens/chatbot_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'avatar_dresser_screen.dart';
import 'craving_urge_screen.dart';
import 'grounding_screen.dart';
import 'harm_reduction_screen.dart';
import 'meeting_map_screen.dart';
import 'relapse_plan_screen.dart';
import 'settings_screen.dart';
import 'steps_viewer_screen.dart';
import 'wellness_check_in_screen.dart';
import 'worksheets_screen.dart';

import '../core/dashboard_providers.dart';
import '../core/motion/app_motion.dart';
import '../database/recovery_database.dart';
import '../features/coach/domain/coach_prompt_state.dart';
import '../services/chat_context_compactor.dart';
import '../services/recovery_coach_service.dart';
import '../services/coach_tflite_intent_service.dart';
import '../services/gguf_inference_service.dart';
import '../services/gguf_model_service.dart';
import '../services/model_downloader.dart';
import '../services/shared_gguf_store_service.dart';
import '../services/ollama_service.dart';
import '../services/safety_guardrail_service.dart';
import '../services/journal_crypto_service.dart';
import '../widgets/app_primitives.dart';
import '../widgets/coach_prompt_card.dart';
import '../widgets/sos_hub_sheet.dart';

class ChatbotScreen extends ConsumerStatefulWidget {
  final RecoveryDatabase database;

  const ChatbotScreen({
    super.key,
    required this.database,
  });

  @override
  ConsumerState<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends ConsumerState<ChatbotScreen> {
  final TextEditingController _messageController = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  bool _isLoading = false;
  bool _preferDeepChat = false;

  // R24 Adaptive Router state
  static const String _keyDownloadDismissed = 'gguf_download_dismissed_v1';
  DeviceTier? _tier;
  GgufModelInfo? _suggestedModel;
  bool _needsDownload = false;
  bool _isDownloading = false;
  double _downloadProgress = 0;
  String? _downloadError;
  // M16: set by the Cancel button (and by dispose) and read by
  // [GgufModelService.downloadModel] before each chunk, so a tap stops the
  // transfer and the service deletes the partial `.tmp` file.
  bool _downloadCancelled = false;

  // X-M1: fingerprint (`<modelId>@<file mtime>`) of the model file whose
  // load last failed. A failed load is reported once and not retried on
  // every message — revalidating the digest would re-hash up to 2.7 GB
  // per message — but a re-downloaded file (new mtime) is retried, so the
  // Settings recovery flow the notice points at actually works.
  //
  // #113 follow-up (Dec 2026): the mtime used to come only from
  // [GgufModelService.getModelFileModified], which stats the legacy
  // app-private file, so a shared-only model fingerprinted as
  // `<modelId>@null` and an in-session re-download from Settings never
  // reset it. The fingerprint now falls back to the shared scan's
  // mtime ([SharedGgufStoreService.sharedModelModified], carried on
  // `SharedModelInfo.lastModified` — the channel already returned it,
  // the Dart scan just dropped it). A re-download invalidates the
  // cached scan, so the next message re-scans and sees the new mtime.
  String? _ggufLoadFailedFingerprint;

  // REA P3-28 (AI Edge Gallery ContextCompactor, Apache-2.0): the GGUF
  // prompt is the system instruction + session history + current turn,
  // and the native llama context is 2048 tokens, so the history is
  // compacted when it approaches that window. Truncation drops the
  // oldest non-system turns; the summarization compactor is the hook
  // for a later PR (no summarizer wired yet).
  final ContextCompactor _contextCompactor = TruncationContextCompactor();

  /// System instruction prefixing every GGUF prompt.
  static const String _ggufSystemInstruction =
      'You are a supportive recovery companion. Be warm, direct, and '
      'hopeful. Never diagnose or prescribe. If the user mentions '
      'suicide or self-harm, tell them to call 988 immediately.';

  @override
  void initState() {
    super.initState();
    _checkGgufPrompt();
  }

  Future<void> _checkGgufPrompt() async {
    final svc = GgufModelService();
    await svc.detectDeviceTier();
    await svc.ensureDefaultModelForTier();
    final tier = svc.deviceTier;
    final suggested = svc.suggestedModelForTier;
    final needsFile = suggested != null &&
        !(await SharedGgufStoreService().isModelAvailable(suggested.id));
    final dismissed = (await SharedPreferencesAsync().getBool(_keyDownloadDismissed)) ?? false;
    final needs = needsFile && tier != DeviceTier.low && !dismissed;
    if (!mounted) return;
    setState(() {
      _tier = tier;
      _suggestedModel = suggested;
      _needsDownload = needs;
    });
  }

  Future<void> _startGgufDownload() async {
    final svc = GgufModelService();
    final model = _suggestedModel;
    if (model == null) return;
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
      _downloadError = null;
      _downloadCancelled = false;
    });
    // Downloads route through the shared store: into `.Sovereign_GGUFs`
    // when set up, legacy app-private only when never set up, and a lost
    // grant refuses instead of silently downloading privately. The
    // download runs through the runtime-keyed downloader (REA steal
    // #26, AI Edge Gallery, Apache-2.0), so the "cancelled" report
    // below is gated on the runtime actually supporting cancel.
    final downloader = modelDownloaderFor(ModelRuntime.gguf);
    final ok = await downloader.download(
      model.id,
      onStatusUpdated: (status) {
        if (status.state != ModelDownloadState.inProgress) return;
        if (!mounted) return;
        setState(() => _downloadProgress = status.progress);
      },
      isCancelled: () => _downloadCancelled,
    );
    if (!mounted) return;
    if (ok) {
      await svc.setEnabled(true);
      // Clear persistent dismissal on successful download
      final prefs = SharedPreferencesAsync();
      await prefs.remove(_keyDownloadDismissed);
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _needsDownload = false;
        _downloadProgress = 1;
        // A fresh file supersedes any earlier load failure.
        _ggufLoadFailedFingerprint = null;
      });
      // X-M1: warm the model now, off the message path, so the next
      // message gets a GGUF reply instead of paying the native load
      // then. Fire-and-forget on purpose: a load failure here is not
      // fatal — the first message retries it and reports it.
      unawaited(GgufInferenceService.loadModel(model.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${model.name} ready — offline AI enabled'), backgroundColor: Theme.of(context).colorScheme.surfaceContainer),
        );
      }
    } else {
      setState(() {
        _isDownloading = false;
        _downloadError = downloader.supportsCancel && _downloadCancelled
            ? 'Download cancelled'
            : GgufModelService.lastDownloadError ?? 'Download failed';
      });
    }
  }

  /// M16: stop an in-flight model download. The service checks its
  /// `isCancelled` callback before writing each chunk and deletes the
  /// partial `.tmp` file, so setting this flag is enough — the failure
  /// branch above then reports the cancellation through the normal path.
  void _cancelGgufDownload() {
    if (!_isDownloading || _downloadCancelled) return;
    setState(() => _downloadCancelled = true);
  }

  @override
  void dispose() {
    // M16: leaving the screen stops an in-flight download instead of
    // letting a 350 MB–2.7 GB transfer run on with nowhere to report to.
    _downloadCancelled = true;
    _messageController.dispose();
    super.dispose();
  }

  /// Builds the GGUF prompt from the compacted session history.
  ///
  /// The pending user turn is already the last entry of [_messages]; it
  /// is sent separately below, so compaction runs on the prior turns
  /// only — upstream's TruncationContextCompactor drops a trailing user
  /// turn from its candidates for the same reason. When compaction drops
  /// turns, the displayed transcript drops with them (the kept turns are
  /// a suffix, so the original message maps — with their action and
  /// prompt keys — are preserved, not rebuilt), and the user is told
  /// with a SnackBar, mirroring upstream's ContextCompactionBanner.
  Future<String> _buildGgufPrompt(String currentText) async {
    final priorCount = _messages.length - 1;
    if (priorCount > 0) {
      final turns = _messages
          .sublist(0, priorCount)
          .map(
            (message) => ChatTurn(
              isUser: message['sender'] == 'user',
              text: message['text'] as String,
            ),
          )
          .toList();
      final report = await _contextCompactor.compactIfNeeded(
        turns,
        maxContextTokens: GgufInferenceService.contextWindowTokens,
        systemTokens: estimateTextTokens(_ggufSystemInstruction),
      );
      if (report.result == CompactionResult.compacted) {
        final dropCount = priorCount - report.keptTurns.length;
        if (dropCount > 0 && mounted) {
          setState(() => _messages.removeRange(0, dropCount));
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Older chat history was trimmed to fit the offline model.',
              ),
            ),
          );
        }
      }
    }
    final prompt = StringBuffer(_ggufSystemInstruction);
    for (var i = 0; i < _messages.length - 1; i++) {
      final message = _messages[i];
      prompt.write(
        message['sender'] == 'user' ? '\n\nUser: ' : '\nAssistant: ',
      );
      prompt.write(message['text'] as String);
    }
    prompt.write('\n\nUser: $currentText\nAssistant:');
    return prompt.toString();
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();
    setState(() {
      _messages.add({'sender': 'user', 'text': text});
      _isLoading = true;
    });

    final SafetyAssessment assessment = SafetyGuardrailService.assessInput(text);
    if (assessment.isCrisisTriggered) {
      setState(() {
        _isLoading = false;
        if (assessment.guidanceMessage.isNotEmpty) {
          _messages.add({
            'sender': 'bot',
            'text':
                '${assessment.recommendedResource}\n\n${assessment.guidanceMessage}',
            'action': assessment.isMedicalEmergency
                ? CoachActionType.openHarmReduction
                : CoachActionType.openSos,
            'actionLabel': assessment.isMedicalEmergency
                ? 'Overdose & Withdrawal Guide'
                : 'Open SOS & Helplines',
          });
        }
      });
      if (mounted) {
        SosHubSheet.show(
          context,
          database: widget.database,
          onActivateCareAlert: () => unawaited(SosHubSheet.writeCareAlert()),
        );
      }
      return;
    }

    try {
      // Safety pipeline: guardrail → crisis → GGUF → TFLite → skills → keywords
      // The GGUF model (if loaded) generates richer replies, but its output
      // still passes through the safety filter. Scripted coach is the floor.

      // 1. Try GGUF deeper chat (if model downloaded + enabled)
      String? ggufResponse;
      if (await GgufModelService().isEnabled()) {
        final modelId = await GgufModelService().getSelectedModelId();
        if (modelId != null) {
          // X-M1: loadModel was never called from production code, so
          // generate() always returned null and every message silently
          // fell through to the scripted coach. Load lazily on the first
          // GGUF-enabled message (and once right after a successful
          // download, above). A failed load is reported once per model
          // file — see [_ggufLoadFailedFingerprint] — and the message
          // still gets its scripted-coach reply below.
          final needsLoad = !GgufInferenceService.isLoaded ||
              GgufInferenceService.loadedModelId != modelId;
          var loadOk = !needsLoad;
          if (needsLoad) {
            var modified =
                await GgufModelService().getModelFileModified(modelId);
            // A shared-only model has no legacy file: fall back to the
            // shared scan's mtime, so an in-session re-download from
            // Settings resets the fingerprint and the load is retried
            // instead of staying suppressed until an app restart.
            modified ??=
                await SharedGgufStoreService().sharedModelModified(modelId);
            final fingerprint =
                '$modelId@${modified?.millisecondsSinceEpoch}';
            if (fingerprint != _ggufLoadFailedFingerprint) {
              loadOk = await GgufInferenceService.loadModel(modelId);
              if (!loadOk) {
                _ggufLoadFailedFingerprint = fingerprint;
                if (mounted) {
                  setState(() {
                    _messages.add({
                      'sender': 'bot',
                      'text':
                          'The offline AI model couldn\'t load, so I\'m using the built-in coach for now. You can re-download it from Settings if this keeps happening.',
                    });
                  });
                }
              }
            }
          }
          if (loadOk) {
            ggufResponse = await GgufInferenceService.generate(
              await _buildGgufPrompt(text),
              maxTokens: 256,
            );
          }

          // Safety check on model output. The input-side guardrail above is a
          // *recall* filter — it catches known phrases. That is not enough for
          // free-form model text reaching a user in recovery, so the reply is
          // additionally required to be non-empty after trimming, and it is
          // never allowed to be the last word: a crisis-worded reply is
          // discarded and falls through to the scripted coach below.
          if (ggufResponse != null) {
            final trimmed = ggufResponse.trim();
            final outputCheck =
                SafetyGuardrailService.assessInput(trimmed);
            if (outputCheck.isCrisisTriggered || trimmed.isEmpty) {
              ggufResponse = null; // Model generated something unsafe — discard
            } else {
              ggufResponse = trimmed;
            }
          }
        }
      }

      if (ggufResponse != null) {
        if (!mounted) return;
        setState(() {
          _messages.add({
            'sender': 'bot',
            'text': ggufResponse!,
          });
          _isLoading = false;
        });
        return;
      }

      // 2. Fall back to TFLite intent + skills + personalized scripted coach
      final modelIntent = await CoachTfliteIntentService.classify(text);
      final CoachReply coachReply =
          (modelIntent == null || modelIntent == CoachIntent.unknown)
              ? (RecoveryCoachService.matchSkill(text) ??
                  await RecoveryCoachService.replyPersonalized(
                    text,
                    database: widget.database,
                  ))
              : await RecoveryCoachService.replyFromIntent(modelIntent);

      if (coachReply.isCrisis) {
        if (!mounted) return;
        setState(() {
          _messages.add({
            'sender': 'bot',
            'text': coachReply.message,
            'action': coachReply.action,
            'actionLabel': coachReply.actionLabel,
          });
          _isLoading = false;
        });
        if (mounted) {
          SosHubSheet.show(
            context,
            database: widget.database,
            onActivateCareAlert: () =>
                unawaited(SosHubSheet.writeCareAlert()),
          );
        }
        return;
      }

      String botText = coachReply.message;

      if (_preferDeepChat) {
        try {
          final ollama = OllamaService();
          final chatPrompt = '''
REALITY FILTER: ON
You are a non-sycophantic recovery companion chatbot.
Adhere strictly to evidence-based modalities like Motivational Interviewing (MI), CBT, and Wellbriety.
Do not provide medical diagnoses or flatter the user. Challenge unhelpful assumptions.
Factual truth always takes precedence over user agreement.
Scripted intent hint: ${coachReply.intent.name}
Respond directly and concisely:
$text
''';
          final deep = await ollama.generateResponse(chatPrompt);
          if (deep.trim().isNotEmpty) {
            botText = deep.trim();
          }
        } catch (_) {
          // keep scripted reply
        }
      }

      if (!mounted) return;
      setState(() {
        _messages.add({
          'sender': 'bot',
          'text': botText,
          'action': coachReply.action,
          'actionLabel': coachReply.actionLabel,
          'prompt': coachReply.prompt,
          'saveText': text,
        });
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add({
          'sender': 'bot',
          'text': 'Coach unavailable. Try again or use SOS if you need help now.',
        });
        _isLoading = false;
      });
    }
  }

  Future<void> _saveMessageToJournal(String content) async {
    try {
      final existing = await widget.database.getRecentJournals();
      final key = await JournalCryptoService.loadMasterKey(
        hasExistingEntries: existing.isNotEmpty,
      );
      final encryptedChat = await JournalCryptoService.encrypt(content, key);
      await widget.database.addJournalEntry(
        JournalEntry(
          id: 'coach_${DateTime.now().millisecondsSinceEpoch}',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          moodRating: 3,
          contentEncrypted: encryptedChat,
          isSyncedToCloud: false,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            'Saved thought to encrypted Journal.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save to Journal: $e')),
      );
    }
  }

  Future<void> _runAction(CoachActionType action) async {
    await RecoveryCoachService.runAction(action);
    if (!mounted) return;
    switch (action) {
      case CoachActionType.openSos:
        await SosHubSheet.show(
          context,
          database: widget.database,
          onActivateCareAlert: () => unawaited(SosHubSheet.writeCareAlert()),
        );
        break;
      case CoachActionType.openDresser:
        // Invariant 8: the pet comes from dashboardDataProvider, the
        // single owner of pet state — never a one-shot service/DB read.
        // refreshPet() first so the dresser still opens when the notifier
        // has not loaded yet (it ensureHatches inside the notifier, exactly
        // as the dashboard does at startup).
        await ref.read(dashboardDataProvider.notifier).refreshPet();
        if (!mounted) return;
        final pet = ref.read(dashboardDataProvider).pet;
        if (pet == null) return;
        await Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (_) => AvatarDresserScreen(
              initialPet: pet,
            ),
          ),
        );
        break;
      case CoachActionType.openSettings:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (_) => SettingsScreen(database: widget.database),
          ),
        );
        break;
      case CoachActionType.openSteps:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (context) =>
                StepsViewerScreen(database: widget.database),
          ),
        );
        break;
      case CoachActionType.openWorksheets:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (context) => const WorksheetsScreen(),
          ),
        );
        break;
      case CoachActionType.openMeetings:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (context) => MeetingMapScreen(
              initialMeetings: const [],
              database: widget.database,
            ),
          ),
        );
        break;
      case CoachActionType.logGrounding:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (_) => const GroundingScreen(),
          ),
        );
        break;
      case CoachActionType.suggestCheckIn:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (_) => WellnessCheckInScreen(database: widget.database),
          ),
        );
        break;
      case CoachActionType.suggestWalk:
      case CoachActionType.openCravingSurf:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (_) => CravingUrgeScreen(database: widget.database),
          ),
        );
        break;
      case CoachActionType.openRelapsePlan:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (_) => RelapsePlanScreen(database: widget.database),
          ),
        );
        break;
      case CoachActionType.openHarmReduction:
        Navigator.push(
          context,
          AppMotion.pageRoute(
            context,
            builder: (_) => const HarmReductionScreen(),
          ),
        );
        break;
      case CoachActionType.none:
        break;
    }
  }

  void _insertQuickPrompt(String prompt) {
    _messageController.text = prompt;
    _messageController.selection = TextSelection.fromPosition(
      TextPosition(offset: prompt.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prompts = RecoveryCoachService.quickPrompts();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: const Text('Recovery Companion'),
        actions: [
          IconButton(
            tooltip: _preferDeepChat
                ? 'Optional Ollama: requires Network & Privacy consent and a configured server'
                : 'Scripted coach only',
            onPressed: () {
              setState(() => _preferDeepChat = !_preferDeepChat);
            },
            icon: Icon(
              _preferDeepChat ? Icons.psychology : Icons.chat_bubble_outline,
              color: _preferDeepChat ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              itemCount: prompts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                return ActionChip(
                  label: Text(prompts[i], style: const TextStyle(fontSize: 12)),
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                  labelStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                  onPressed: () => _insertQuickPrompt(prompts[i]),
                );
              },
            ),
          ),
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Offline coach ready. Ask about your companion, urges, SOS, or check-in.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      final isUser = message['sender'] == 'user';
                      final action = message['action'] as CoachActionType?;
                      final actionLabel = message['actionLabel'] as String?;
                      final prompt = message['prompt'] as CoachPromptState?;
                      final showPrompt = !isUser &&
                          prompt != null &&
                          !prompt.isPlain;

                      return Align(
                        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                          ),
                          decoration: BoxDecoration(
                            color: isUser ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                message['text'] as String,
                                style: TextStyle(
                                  // onPrimary, not Colors.white. M3 primary is
                                  // a LIGHT tone in dark theme and a dark tone
                                  // in light theme, so a hardcoded white
                                  // label is unreadable in light mode. This is
                                  // the coach's own transcript — the single
                                  // most-read surface in the app.
                                  color: isUser
                                      ? Theme.of(context).colorScheme.onPrimary
                                      : Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                              if (!isUser && message['saveText'] is String)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                      minimumSize: const Size(0, 32),
                                    ),
                                    onPressed: () => _saveMessageToJournal(
                                      message['saveText'] as String,
                                    ),
                                    icon: const Icon(Icons.bookmark_add_outlined, size: 14),
                                    label: const Text(
                                      'Save to Journal',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ),
                              if (showPrompt)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: CoachPromptCard(
                                    state: prompt,
                                    onAction: (chosen) => _runAction(chosen),
                                  ),
                                )
                              else if (!isUser &&
                                  action != null &&
                                  action != CoachActionType.none &&
                                  actionLabel != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: Theme.of(context).colorScheme.primary,
                                      padding: EdgeInsets.zero,
                                      // Was minimumSize 32 with shrinkWrap,
                                      // a 32dp target for the inline coach
                                      // action chip.
                                      minimumSize: const Size(0, 48),
                                      tapTargetSize: MaterialTapTargetSize.padded,
                                    ),
                                    onPressed: () => _runAction(action),
                                    child: Text(actionLabel),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_isLoading)
            Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
            ),
          // R24 metered-data trust: interception card when tier qualifies but .gguf missing
          if (_needsDownload && _tier != null && _tier != DeviceTier.low && _suggestedModel != null)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                // U7: the interception card is the AppCard pattern — same
                // surface, radius, padding and primary-tint border.
                child: AppCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.memory, color: Theme.of(context).colorScheme.primary, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Enable Offline AI Companion — ${_suggestedModel!.fileSizeMb} Download',
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_suggestedModel!.name} runs on your device, private & offline. No background data — tap to download on Wi-Fi.',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, height: 1.4),
                      ),
                      const SizedBox(height: 10),
                      if (_isDownloading) ...[
                        LinearProgressIndicator(value: _downloadProgress, backgroundColor: Theme.of(context).colorScheme.outlineVariant, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(height: 6),
                        Text('${(_downloadProgress * 100).toStringAsFixed(0)}% — keep app open',
                            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11), textAlign: TextAlign.center),
                        const SizedBox(height: 4),
                        TextButton.icon(
                          onPressed: _downloadCancelled ? null : _cancelGgufDownload,
                          icon: const Icon(Icons.close, size: 18),
                          label: Text(_downloadCancelled ? 'Cancelling…' : 'Cancel download'),
                        ),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _startGgufDownload,
                                icon: const Icon(Icons.download, size: 18),
                                label: Text('Download ${_suggestedModel!.fileSizeMb}'),
                                style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Theme.of(context).colorScheme.onPrimary),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () async {
                                final prefs = SharedPreferencesAsync();
                                await prefs.setBool(_keyDownloadDismissed, true);
                                if (!mounted) return;
                                setState(() => _needsDownload = false);
                              },
                              child: Text('Not now', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                            ),
                          ],
                        ),
                        if (_downloadError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(_downloadError!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 11)),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            )
          else
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        onSubmitted: (_) => _isLoading ? null : _sendMessage(),
                        decoration: InputDecoration(
                          hintText: 'Type a message...',
                          hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surfaceContainer,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FloatingActionButton(
                      tooltip: 'Send message',
                      onPressed: _isLoading ? null : _sendMessage,
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      child: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
