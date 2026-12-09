// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/model_downloader.dart
//
// Runtime-keyed model downloader strategy interface.
//
// Adapted from Google AI Edge Gallery (Apache License 2.0;
// Copyright 2026 Google LLC) —
// Android/src/app/src/main/java/com/google/ai/edge/gallery/data/ModelDownloader.kt
// at commit f9e09e1d291346415be32dfe8a0ea4d92d9cc83d (main, 8 Dec 2026):
// the `ModelDownloader` strategy interface keyed by runtime, with
// queryStatus / download / cancel / delete and the `supportsCancel`
// flag. Gallery's `ModelDownloadStatus` (status enum + progress
// fields) is trimmed to what Recovery needs: no partially-downloaded
// state (Recovery has no resumable downloads) and no unzipping state
// (no model ships as a zip).
//
// Dart adaptations, all deliberate deviations from the Kotlin shape:
//   * `cancel` returns bool instead of Unit, and `delete` returns
//     Future<bool> instead of Unit, so a caller can tell whether
//     anything was actually stopped or deleted. Gallery's contract is
//     "callers must not report cancellation when the runtime cannot
//     cancel" — a void return cannot carry that, so the bool is the
//     honesty mechanism, not decoration.
//   * The Dagger multibinding map keyed by `RuntimeType` becomes the
//     plain [modelDownloaderFor] factory below: two runtimes, no DI
//     framework in this app.
//   * Gallery's `Model` parameter becomes a model-id string: Recovery
//     has no shared model type across the GGUF catalog and the bundled
//     TFLite coach model, and the id is the key both sides already use.
//
// The two runtimes Recovery has:
//   * [ModelRuntime.gguf] — the GGUF chatbot models, downloaded into
//     the shared `.Sovereign_GGUFs` folder (or the legacy app-private
//     dir) through [SharedGgufStoreService]. Cancellation is real:
//     the transfer checks the cancel flag before every chunk.
//   * [ModelRuntime.liteRt] — the TFLite coach intent model, which
//     ships as a bundled asset (`assets/models/coach_intent.tflite`).
//     There is no download to cancel, so `supportsCancel` is false
//     and `cancel` is a no-op that returns false. A Cancel button must
//     never be offered for this runtime, and a "cancelled" message must
//     never be reported for it.

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'coach_tflite_intent_service.dart';
import 'gguf_model_service.dart';
import 'heavy_op_guard.dart';
import 'shared_gguf_store_service.dart';

/// Which on-device runtime a model belongs to. Gallery keys its
/// downloaders by `RuntimeType`; this is Recovery's equivalent.
enum ModelRuntime {
  /// GGUF chatbot models (llama.cpp via `llama_cpp_dart`).
  gguf,

  /// LiteRT / TFLite models (the bundled coach intent classifier).
  liteRt,
}

/// Download state for one model. Trimmed from Gallery's
/// `ModelDownloadStatusType`: no `PARTIALLY_DOWNLOADED` (no resume)
/// and no `UNZIPPING` (no zip models).
enum ModelDownloadState {
  /// No file for this model is on disk.
  notDownloaded,

  /// A transfer is in flight.
  inProgress,

  /// The model file is on disk (and verified, for GGUF).
  downloaded,

  /// The last download attempt failed; [ModelDownloadStatus.errorMessage]
  /// says why.
  failed,

  /// The model cannot be provided on this device or for this id;
  /// [ModelDownloadStatus.errorMessage] says why.
  unavailable,
}

/// Download + availability snapshot for one model. Gallery's
/// `ModelDownloadStatus` data class, trimmed to the fields Recovery
/// reports: state, byte counts, and one error string.
class ModelDownloadStatus {
  const ModelDownloadStatus({
    required this.state,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.errorMessage = '',
  });

  const ModelDownloadStatus.notDownloaded()
      : this(state: ModelDownloadState.notDownloaded);

  const ModelDownloadStatus.inProgress({
    required int receivedBytes,
    required int totalBytes,
  }) : this(
          state: ModelDownloadState.inProgress,
          receivedBytes: receivedBytes,
          totalBytes: totalBytes,
        );

  const ModelDownloadStatus.downloaded({int totalBytes = 0})
      : this(
          state: ModelDownloadState.downloaded,
          receivedBytes: totalBytes,
          totalBytes: totalBytes,
        );

  const ModelDownloadStatus.failed(String errorMessage)
      : this(state: ModelDownloadState.failed, errorMessage: errorMessage);

  const ModelDownloadStatus.unavailable(String errorMessage)
      : this(
          state: ModelDownloadState.unavailable,
          errorMessage: errorMessage,
        );

  final ModelDownloadState state;
  final int receivedBytes;
  final int totalBytes;
  final String errorMessage;

  /// 0..1 progress; 0 when the total is unknown.
  double get progress => totalBytes > 0 ? receivedBytes / totalBytes : 0;
}

/// Strategy interface for querying availability, downloading,
/// cancelling, and deleting a model for a specific [ModelRuntime].
///
/// Adapted from Gallery's `ModelDownloader`. Every method takes the
/// model id, not a model object: the GGUF catalog and the bundled
/// TFLite model share no model type, and the id is the key both sides
/// already use.
abstract class ModelDownloader {
  /// Which runtime this downloader serves.
  ModelRuntime get runtime;

  /// Queries the current availability and download status of [modelId].
  Future<ModelDownloadStatus> queryStatus(String modelId);

  /// Starts downloading [modelId] and reports progress and completion
  /// via [onStatusUpdated]. Returns true when the model ends up
  /// downloaded (or was already downloaded); false otherwise, with
  /// the reason reported through [onStatusUpdated] as a failed status.
  ///
  /// [isCancelled] is polled by the transfer; setting it stops a
  /// cancellable download. It is only honoured when [supportsCancel]
  /// is true.
  Future<bool> download(
    String modelId, {
    void Function(ModelDownloadStatus status)? onStatusUpdated,
    bool Function()? isCancelled,
  });

  /// Whether [cancel] actually stops an in-flight download. When
  /// false, a download keeps running once started — or, for the
  /// bundled LiteRT model, there is no download at all — so callers
  /// must not report it as cancelled. Gallery defaults this to true;
  /// the LiteRT implementation overrides it to false.
  bool get supportsCancel => true;

  /// Cancels an in-flight download for [modelId], if supported by the
  /// runtime. Returns true only when a download was actually in
  /// flight and the stop signal was delivered — false when there was
  /// nothing to stop, or when [supportsCancel] is false. Callers
  /// report "cancelled" only on a true return, never on the tap alone.
  bool cancel(String modelId);

  /// Deletes downloaded model files for [modelId], if supported by the
  /// runtime. Returns true only when every location that held the
  /// model is now clear; false when nothing was deleted (unknown id,
  /// nothing on disk, a delete the runtime cannot perform, or a
  /// shared-folder delete refused by the D13 guard — which this
  /// interface cannot prompt past, so the caller routes the user to
  /// the Settings delete flow instead). Throws
  /// [SharedGgufGrantLost] when the shared grant is gone.
  Future<bool> delete(String modelId);
}

/// GGUF chatbot models: downloaded through the shared store into
/// `.Sovereign_GGUFs` (or the legacy app-private dir when the shared
/// folder was never set up). Cancellation is real — the transfer
/// checks the cancel flag before every chunk and deletes the partial
/// `.tmp` file.
class GgufModelDownloader implements ModelDownloader {
  GgufModelDownloader({SharedGgufStoreService? store, HeavyOpGuard? guard})
      : _store = store ?? SharedGgufStoreService(),
        _guard = guard ?? HeavyOpGuard.shared;

  final SharedGgufStoreService _store;
  final HeavyOpGuard _guard;

  /// Owner string the GGUF download paths claim on the shared
  /// [HeavyOpGuard] slot (`GgufModelService.downloadModel` and
  /// `SharedGgufStoreService.downloadModelToShared`). [cancel] only
  /// fires when this owner holds the slot: the slot is shared with
  /// every heavy op (PDF fetches hold it as `'pdf-acquire'`), and a
  /// blind cancel would stop a PDF fetch and report it as a cancelled
  /// download.
  @visibleForTesting
  static const String downloadOwner = 'gguf-download';

  @override
  ModelRuntime get runtime => ModelRuntime.gguf;

  @override
  bool get supportsCancel => true;

  @override
  Future<ModelDownloadStatus> queryStatus(String modelId) async {
    if (_catalogById(modelId) == null) {
      return ModelDownloadStatus.unavailable('Unknown model id: $modelId');
    }
    final available = await _store.isModelAvailable(modelId);
    return available
        ? const ModelDownloadStatus.downloaded()
        : const ModelDownloadStatus.notDownloaded();
  }

  @override
  Future<bool> download(
    String modelId, {
    void Function(ModelDownloadStatus status)? onStatusUpdated,
    bool Function()? isCancelled,
  }) async {
    final model = _catalogById(modelId);
    if (model == null) {
      onStatusUpdated?.call(
        ModelDownloadStatus.unavailable('Unknown model id: $modelId'),
      );
      return false;
    }
    final ok = await _store.downloadModel(
      model,
      onProgress: (done, total) => onStatusUpdated?.call(
        ModelDownloadStatus.inProgress(
          receivedBytes: done,
          totalBytes: total,
        ),
      ),
      isCancelled: isCancelled,
    );
    if (ok) {
      onStatusUpdated?.call(
        ModelDownloadStatus.downloaded(totalBytes: model.fileSizeBytes),
      );
      return true;
    }
    onStatusUpdated?.call(
      ModelDownloadStatus.failed(
        GgufModelService.lastDownloadError ?? 'Download failed',
      ),
    );
    return false;
  }

  @override
  bool cancel(String modelId) {
    if (_guard.currentOwner != downloadOwner) return false;
    _guard.cancelCurrent();
    return true;
  }

  @override
  Future<bool> delete(String modelId) async {
    final model = _catalogById(modelId);
    if (model == null) return false;
    if (await _store.isSetup()) {
      final file = _sharedFileNameFor(model);
      final attempt = await _store.deleteSharedModel(file);
      switch (attempt.result) {
        case SharedDeleteResult.deleted:
        case SharedDeleteResult.notFound:
          break;
        case SharedDeleteResult.blockedByLease:
        case SharedDeleteResult.needsConfirmation:
        case SharedDeleteResult.failed:
          return false;
      }
    }
    await GgufModelService().deleteModel(modelId);
    return true;
  }

  static GgufModelInfo? _catalogById(String id) {
    for (final model in GgufModelService.catalog) {
      if (model.id == id) return model;
    }
    return null;
  }

  /// Shared-folder filename for a catalog model: the Hugging Face
  /// basename from its download URL (e.g.
  /// `Qwen3.5-0.8B-Q4_K_M.gguf`), or `<id>.gguf` when the URL has no
  /// usable basename. Mirrors the rule in
  /// `SharedGgufStoreService.sharedFileNameFor` — replicated here
  /// instead of calling it because that helper is `@visibleForTesting`
  /// (test-only by the repo's lint), and this is production code.
  static String _sharedFileNameFor(GgufModelInfo model) {
    final segments = Uri.parse(model.downloadUrl).pathSegments;
    final last = segments.isEmpty ? '' : segments.last;
    if (last.isEmpty || last.contains('/') || last.contains('\\')) {
      return '${model.id}.gguf';
    }
    return last;
  }
}

/// LiteRT / TFLite coach intent model. It ships as a bundled asset
/// (`assets/models/coach_intent.tflite` via
/// [CoachTfliteIntentService.modelAsset]) — there is nothing to
/// download, nothing to cancel, and nothing to delete. Every method
/// answers honestly on that basis: `supportsCancel` is false and
/// [cancel] always returns false, so no caller can ever report this
/// runtime's non-download as "cancelled".
class LiteRtModelDownloader implements ModelDownloader {
  /// The one model this runtime serves: the bundled coach intent
  /// classifier. Any other id is not a LiteRT model.
  static const String coachModelId = 'coach_intent';

  @override
  ModelRuntime get runtime => ModelRuntime.liteRt;

  @override
  bool get supportsCancel => false;

  @override
  Future<ModelDownloadStatus> queryStatus(String modelId) async {
    if (modelId != coachModelId) {
      return ModelDownloadStatus.unavailable('Unknown model id: $modelId');
    }
    // Bundled with the app: the file ships in the APK, so it is
    // always available. Load failures (missing asset, low RAM,
    // force-keyword opt-out) are the loader's concern, reported by
    // [CoachTfliteIntentService.isAvailable] — not download status.
    return const ModelDownloadStatus.downloaded();
  }

  @override
  Future<bool> download(
    String modelId, {
    void Function(ModelDownloadStatus status)? onStatusUpdated,
    bool Function()? isCancelled,
  }) async {
    if (modelId != coachModelId) {
      onStatusUpdated?.call(
        ModelDownloadStatus.unavailable('Unknown model id: $modelId'),
      );
      return false;
    }
    onStatusUpdated?.call(const ModelDownloadStatus.downloaded());
    return true;
  }

  @override
  bool cancel(String modelId) => false;

  @override
  Future<bool> delete(String modelId) async => false;
}

/// Returns the downloader for [runtime]. Gallery wires this with
/// Dagger multibindings keyed by `RuntimeType`; this app has two
/// runtimes and no DI framework, so a factory is the whole wiring.
ModelDownloader modelDownloaderFor(ModelRuntime runtime) {
  switch (runtime) {
    case ModelRuntime.gguf:
      return GgufModelDownloader();
    case ModelRuntime.liteRt:
      return LiteRtModelDownloader();
  }
}
