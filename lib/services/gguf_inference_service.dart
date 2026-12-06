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

import 'gguf_model_service.dart';
import 'shared_gguf_models.dart';
import 'shared_gguf_store_service.dart';

class GgufInferenceService {
  static Llama? _llama;
  static bool _isLoaded = false;
  static String? _loadedModelId;
  static bool _busy = false;

  /// Open fd for a model loaded from the shared folder (spec D5).
  /// Held for the model's lifetime; closed by [unload].
  static SharedFdHandle? _sharedFdHandle;

  static bool get isLoaded => _isLoaded;
  static String? get loadedModelId => _loadedModelId;

  /// Loads a GGUF model for inference. Returns true on success.
  ///
  /// A verified file in the shared folder is preferred over the legacy
  /// app-private copy (same model, one download). Either way the fd path
  /// or the file path feeds the single [_loadFromPath] construction —
  /// there is one loader, not two. A shared store that is unavailable
  /// (never set up, grant lost, no channel) falls through to the legacy
  /// path; the settings screen is where grant loss is surfaced.
  static Future<bool> loadModel(String modelId) async {
    if (_isLoaded && _loadedModelId == modelId) return true;
    try {
      final sharedFd =
          await SharedGgufStoreService().resolveSharedFd(modelId);
      if (sharedFd != null) {
        return await _loadFromFdPath(sharedFd, modelId);
      }
    } catch (_) {
      // Shared store unavailable — fall through to the legacy path.
    }
    await unload();
    try {
      final modelFile = await GgufModelService().getModelPath(modelId);
      if (modelFile == null) return false;
      return await _loadFromPath(modelFile.path, modelId);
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
    try {
      final fd = await SharedGgufStoreService().openModelFdFor(
        model,
        userConfirmedUnknownHash: userConfirmedUnknownHash,
      );
      if (fd == null) return false;
      return await _loadFromFdPath(fd, loadId);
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
  ///
  /// NOTE (P1 rebase): the parallel gguf-load-guard lane wraps the load
  /// in the HeavyOpGuard single slot with an in-flight dedup. When it
  /// lands, its `_loadModelOnce` should call this method for the
  /// `Llama(...)` construction instead of duplicating it.
  static Future<bool> _loadFromPath(String path, String modelId) async {
    try {
      _llama = Llama(
        path,
        contextParams: ContextParams()
          ..nCtx = 2048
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
    if (!_isLoaded || _llama == null || _busy) return null;
    _busy = true;
    // Cancellation is cooperative. `Future.timeout` does NOT stop the underlying
    // computation, so the old version left an orphaned `await for` still
    // pulling tokens out of the native context while `finally` had already
    // released `_busy`. The next generate() then called setPrompt() on a context
    // an orphan was mutating, and unload() could dispose() it underneath — a
    // native use-after-free (a process crash, not a Dart exception), reachable
    // on any mid-range phone for 256 tokens.
    var cancelled = false;
    final timer = Timer(timeout, () {
      cancelled = true;
      debugPrint('[gguf] generation timed out after $timeout');
    });
    try {
      _llama!.setPrompt(prompt);
      final buffer = StringBuffer();
      var tokenCount = 0;

      await for (final token in _llama!.generateText()) {
        if (cancelled) break;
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
      debugPrint('[gguf] generated $tokenCount tokens, ${result.length} chars');
      return result.isEmpty ? null : result;
    } catch (e) {
      debugPrint('[gguf] generation failed: $e');
      return null;
    } finally {
      timer.cancel();
      _busy = false;
    }
  }

  /// Clears the conversation context (start fresh).
  static void clearContext() {
    try {
      _llama?.clear();
    } catch (_) {}
  }

  /// Unloads the model to free RAM.
  static Future<void> unload() async {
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
  }
}
