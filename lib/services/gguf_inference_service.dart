// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/gguf_inference_service.dart
//
// GGUF on-device inference using llama_cpp_dart. Loads a downloaded
// .gguf model and generates text. Safety: output passes through
// SafetyGuardrailService before display. Falls back to scripted coach
// if model is missing, fails to load, or times out.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:llama_cpp_dart/llama_cpp_dart.dart';

import '../core/clock.dart';
import 'gguf_model_service.dart';
import 'heavy_op_guard.dart';
import 'shared_gguf_models.dart';
import 'shared_gguf_store_service.dart';

class GgufInferenceService {
  /// Native llama context window in tokens (nCtx). The GGUF chatbot
  /// prompt — system instruction + session history + current turn +
  /// generated reply — must fit inside it; the chatbot compacts its
  /// session history against this window (see
  /// `lib/services/chat_context_compactor.dart`).
  static const int contextWindowTokens = 2048;

  static Llama? _llama;
  static bool _isLoaded = false;
  static String? _loadedModelId;
  static bool _busy = false;

  /// Open fd for a model loaded from the shared folder (spec D5).
  /// Held for the model's lifetime; closed by [unload].
  static SharedFdHandle? _sharedFdHandle;

  static bool get isLoaded => _isLoaded;
  static String? get loadedModelId => _loadedModelId;

  /// Test-only view of the generation guard, so tests can assert the
  /// service is idle without staging a real generation.
  @visibleForTesting
  static bool get isBusyForTesting => _busy;

  /// Test-only reset of the static generation/load state, mirroring
  /// [CompanionGuideService.debugReset]. A stuck [_busy] (e.g. a test
  /// that abandoned a generation) otherwise refuses every later
  /// load/generate/unload for the rest of the process. Resets the guard
  /// only — never the native context; [unload] owns that.
  @visibleForTesting
  static void debugReset() {
    _busy = false;
    _inFlightLoad = null;
    _inFlightLoadModelId = null;
  }

  /// Q14 test-only timer factory (QA-A12): the generation timeout in
  /// [generate] is created through this factory. Defaults to the real
  /// [Timer] (null = production). The timeout path cannot be driven on
  /// the host — [generate] needs a loaded native model — so the seam is
  /// proven by the shared [TimerFactory] type's fake-timer test on the
  /// meeting journey planner, not by a test here; this hook exists so a
  /// device test can fire the timeout without waiting it out.
  @visibleForTesting
  static TimerFactory? timerFactoryForTesting;

  @visibleForTesting
  static void resetTimerFactoryForTesting() {
    timerFactoryForTesting = null;
  }

  /// Test-only: pretend a generation is in progress, so tests can prove
  /// [unload] refuses while busy without a loaded native model.
  /// Always paired with [debugReset] in the same test's tearDown.
  @visibleForTesting
  static void debugMarkBusyForTesting() {
    _busy = true;
  }

  /// In-flight load shared between concurrent callers for the same model
  /// (the `coach_tflite_intent_service.dart` `_inFlightLoad ??=` shape):
  /// two messages racing the first load must not build two native
  /// contexts. A load for a *different* model while one is in flight is
  /// refused — the caller retries on its next message.
  static Future<bool>? _inFlightLoad;
  static String? _inFlightLoadModelId;

  /// Loads a GGUF model for inference. Returns true on success.
  ///
  /// A verified file in the shared folder is preferred over the legacy
  /// app-private copy (same model, one download). Either way the fd path
  /// or the file path feeds the single [_loadFromPath] construction —
  /// there is one loader, not two. A shared store that is unavailable
  /// (never set up, grant lost, no channel) falls through to the legacy
  /// path; the settings screen is where grant loss is surfaced.
  ///
  /// Returns false, without touching the loaded model, when a generation
  /// is in progress, when another model's load is already in flight, or
  /// when the heavy-op slot is held by a download or PDF fetch (X-M2).
  static Future<bool> loadModel(String modelId) async {
    if (_isLoaded && _loadedModelId == modelId) return true;
    if (_busy) {
      debugPrint(
        '[gguf] loadModel refused for $modelId: generation in progress',
      );
      return false;
    }
    final inFlight = _inFlightLoad;
    if (inFlight != null) {
      if (_inFlightLoadModelId == modelId) return inFlight;
      debugPrint(
        '[gguf] loadModel refused for $modelId: '
        'load of $_inFlightLoadModelId already in flight',
      );
      return false;
    }
    final future = _loadModelOnce(modelId);
    _inFlightLoad = future;
    _inFlightLoadModelId = modelId;
    try {
      return await future;
    } finally {
      if (_inFlightLoad == future) {
        _inFlightLoad = null;
        _inFlightLoadModelId = null;
      }
    }
  }

  /// The load itself, behind the [HeavyOpGuard] slot: a download must not
  /// rewrite the model file while the native context is being built, and
  /// a second inference op must not run alongside it. The shared fd path
  /// is tried first, then the legacy app-private file — both feed the
  /// single [_loadFromPath] construction.
  static Future<bool> _loadModelOnce(String modelId) async {
    try {
      return await HeavyOpGuard.shared.runExclusive<bool>(
        'gguf-inference',
        (_) async {
          // Refused while a generation runs: unload() would dispose the
          // native context the generation is still pulling tokens from.
          // loadModel() already checked [_busy] before starting this, so
          // a refusal here means a generation started in between — the
          // load is abandoned, not forced through.
          if (!await unload()) return false;
          try {
            final sharedFd =
                await SharedGgufStoreService().resolveSharedFd(modelId);
            if (sharedFd != null) {
              return await _loadFromFdPath(sharedFd, modelId);
            }
          } catch (_) {
            // Shared store unavailable — fall through to the legacy path.
          }
          final modelFile = await GgufModelService().getModelPath(modelId);
          if (modelFile == null) {
            debugPrint(
              '[gguf] model load failed: no verified file for $modelId',
            );
            return false;
          }
          return await _loadFromPath(modelFile.path, modelId);
        },
      );
    } on HeavyOpBusyException catch (e) {
      debugPrint('[gguf] loadModel refused for $modelId: $e');
      return false;
    } catch (e) {
      debugPrint('[gguf] model load failed: $e');
      _isLoaded = false;
      return false;
    }
  }

  /// Loads a scanned shared-folder model (the settings "Load for chat"
  /// action, and the device test). [model] must come from a scan; a file
  /// whose hash is unknown to any catalog loads only after explicit user
  /// confirmation naming the file and its hash (spec §11) — pass
  /// [userConfirmedUnknownHash] after showing that confirmation.
  /// A shared file matching a catalog model keeps the catalog id, so the
  /// selected-model state and the chatbot keep working.
  ///
  /// Guarded like [loadModel]: a download must not rewrite the file
  /// while the native context is being built, and a load must not start
  /// while a generation is running. The guard (not the [_inFlightLoad]
  /// dedup, which is keyed on catalog ids) serialises this against a
  /// concurrent [loadModel] — a second load while one holds the slot is
  /// refused and the caller retries.
  static Future<bool> loadSharedModel(
    SharedModelInfo model, {
    bool userConfirmedUnknownHash = false,
  }) async {
    String? catalogId;
    for (final catalogModel in GgufModelService.catalog) {
      if (catalogModel.sha256Hex != null &&
          catalogModel.sha256Hex == model.sha256) {
        catalogId = catalogModel.id;
        break;
      }
    }
    final loadId = catalogId ?? 'shared:${model.file}';
    if (_isLoaded && _loadedModelId == loadId) return true;
    if (_busy) {
      debugPrint(
        '[gguf] loadSharedModel refused for $loadId: generation in progress',
      );
      return false;
    }
    try {
      return await HeavyOpGuard.shared.runExclusive<bool>(
        'gguf-inference',
        (_) async {
          if (!await unload()) return false;
          final fd = await SharedGgufStoreService().openModelFdFor(
            model,
            userConfirmedUnknownHash: userConfirmedUnknownHash,
          );
          if (fd == null) return false;
          return await _loadFromFdPath(fd, loadId);
        },
      );
    } on HeavyOpBusyException catch (e) {
      debugPrint('[gguf] loadSharedModel refused for $loadId: $e');
      return false;
    } catch (e) {
      debugPrint('[gguf] shared model load failed: $e');
      _isLoaded = false;
      return false;
    }
  }

  /// Loads from an open shared-store fd, owning the handle: on failure
  /// the fd is closed here; on success [unload] closes it.
  static Future<bool> _loadFromFdPath(
    SharedFdHandle fd,
    String modelId,
  ) async {
    await unload();
    final ok = await _loadFromPath(fd.fdPath, modelId);
    if (!ok) {
      await SharedGgufStoreService().closeModelFd(fd);
      return false;
    }
    _sharedFdHandle = fd;
    return true;
  }

  /// The single native load: build the llama context from [path] and own
  /// the loaded state. Both the legacy file path and the shared-store fd
  /// path (`/proc/self/fd/<n>`) feed this — there is one loader, not two.
  /// Callers run inside the [HeavyOpGuard] slot (see [_loadModelOnce]
  /// and [loadSharedModel]); never call this directly from a new site.
  static Future<bool> _loadFromPath(String path, String modelId) async {
    try {
      _llama = Llama(
        path,
        contextParams: ContextParams()
          ..nCtx = contextWindowTokens
          ..nBatch = 256,
        samplerParams: SamplerParams()
          ..temp = 0.7
          ..topP = 0.9,
        verbose: false,
      );
      _isLoaded = true;
      _loadedModelId = modelId;
      debugPrint('[gguf] model loaded: $modelId');
      return true;
    } catch (e) {
      debugPrint('[gguf] model load failed: $e');
      _isLoaded = false;
      return false;
    }
  }

  /// Generates a response for the given prompt.
  /// Returns null if the model isn't loaded or generation fails.
  /// Cooperative yielding every 15 tokens prevents ANR/watchdog kills
  /// on Samsung (ASK-1: background watchdog >90s on blocked UI thread).
  static Future<String?> generate(
    String prompt, {
    int maxTokens = 256,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (!_isLoaded || _llama == null) {
      // X-M1: this was the silent fall-through — every message took the
      // scripted-coach path with no log saying why. Say it, and say it
      // differently from a generation failure (logged in the catch
      // below), so a dead model load is visible in logs instead of
      // looking like a quiet fallback.
      debugPrint(
        '[gguf] generate skipped: no model loaded — loadModel was never '
        'called or failed; falling back to scripted coach',
      );
      return null;
    }
    if (_busy) {
      debugPrint(
        '[gguf] generate skipped: a generation is already in progress',
      );
      return null;
    }
    try {
      return await HeavyOpGuard.shared.runExclusive<String?>(
        'gguf-inference',
        (_) async {
          _busy = true;
          // Cancellation is cooperative. `Future.timeout` does NOT stop the underlying
          // computation, so the old version left an orphaned `await for` still
          // pulling tokens out of the native context while `finally` had already
          // released `_busy`. The next generate() then called setPrompt() on a context
          // an orphan was mutating, and unload() could dispose() it underneath — a
          // native use-after-free (a process crash, not a Dart exception), reachable
          // on any mid-range phone for 256 tokens.
          var cancelled = false;
          final timer = (timerFactoryForTesting ?? systemTimer)(timeout, () {
            cancelled = true;
            debugPrint('[gguf] generation timed out after $timeout');
          });
          try {
            _llama!.setPrompt(prompt);
            final result = await foldTokenStreamForTest(
              _llama!.generateText(),
              maxTokens: maxTokens,
              isCancelled: () => cancelled,
            );
            debugPrint(
                '[gguf] generated ${result?.length ?? 0} chars');
            return result;
          } catch (e) {
            debugPrint('[gguf] generation failed: $e');
            return null;
          } finally {
            timer.cancel();
            _busy = false;
          }
        },
      );
    } on HeavyOpBusyException catch (e) {
      debugPrint('[gguf] generate refused: $e');
      return null;
    }
  }

  /// Folds a native token stream into the final response string.
  ///
  /// This is the accumulation half of [generate], extracted so it can be
  /// replay-tested without a loaded model: the native `generateText()`
  /// stream cannot run on the host (no model, no native llama context),
  /// but the folding rules can — join in order, stop at [maxTokens] or
  /// when [isCancelled] fires, yield to the event loop every 15 tokens
  /// (cooperative yielding prevents ANR/watchdog kills on Samsung,
  /// ASK-1), trim, and return null for an empty/whitespace-only stream.
  /// Pinned by `test/fixtures/gguf_token_stream.json` (Q4).
  @visibleForTesting
  static Future<String?> foldTokenStreamForTest(
    Stream<String> tokens, {
    int maxTokens = 256,
    bool Function()? isCancelled,
  }) async {
    final buffer = StringBuffer();
    var tokenCount = 0;
    await for (final token in tokens) {
      if (isCancelled != null && isCancelled()) break;
      buffer.write(token);
      tokenCount++;
      // Yield to event loop every 15 tokens — keeps watchdog happy
      // and lets UI remain responsive on 4 GB Moto G 2025.
      if (tokenCount % 15 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      if (tokenCount >= maxTokens) break;
    }
    final result = buffer.toString().trim();
    return result.isEmpty ? null : result;
  }

  /// Clears the conversation context (start fresh).
  static void clearContext() {
    try {
      _llama?.clear();
    } catch (_) {}
  }

  /// Unloads the model to free RAM. Returns false, leaving the loaded
  /// model untouched, when a generation is in progress (X-M2): disposing
  /// the native context mid-generation is the use-after-free the
  /// [generate] comment documents. The caller that needs a fresh load
  /// retries after the generation finishes.
  static Future<bool> unload() async {
    if (_busy) {
      debugPrint('[gguf] unload refused: generation in progress');
      return false;
    }
    // Q22: unload leaves the service idle. The guard above already
    // proves [_busy] is false here; the assignment pins the post-unload
    // invariant so a future path can never leave a stale busy flag
    // behind a successful unload.
    _busy = false;
    try {
      _llama?.dispose();
    } catch (_) {}
    _llama = null;
    _isLoaded = false;
    _loadedModelId = null;
    // The fd stays open for the model's lifetime (spec D5); closing it
    // here releases the native side. Never fails the unload.
    final fd = _sharedFdHandle;
    _sharedFdHandle = null;
    if (fd != null) {
      await SharedGgufStoreService().closeModelFd(fd);
    }
    return true;
  }
}
