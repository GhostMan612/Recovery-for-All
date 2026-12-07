// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/gguf_model_service.dart
//
// Deeper chat model manager. Handles:
//   * Device RAM detection → tier gate (hidden below 3 GB)
//   * Model catalog tiered by device capability
//   * Download with progress + cancel + delete
//   * Storage management (private app dir, not Downloads)
//
// SAFETY: This feature is OPTIONAL. Off by default. The scripted coach
// remains the default and the safety pipeline (guardrail → crisis →
// model → keywords) is never reordered.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'heavy_op_guard.dart';

// ---- device tier ----

enum DeviceTier {
  low, // < 3 GB — deeper chat hidden
  medium, // 3–6 GB — small models only
  high, // 6–8 GB — standard models
  premium, // 8+ GB — larger models
}

// ---- model catalog entry ----

class GgufModelInfo {
  final String id;
  final String name;
  final String description;
  final String downloadUrl;
  final int fileSizeBytes;
  final DeviceTier minTier;
  final int contextWindow;
  final String quantization;
  /// SHA-256 hex for integrity check after download (Gap B).
  /// When null, verification is skipped (legacy catalog entries).
  final String? sha256Hex;

  /// Parameter count in billions, used by the shared-store fit math.
  /// Null means "derive from file size + quant bits" (approximate).
  final double? paramsB;

  const GgufModelInfo({
    required this.id,
    required this.name,
    required this.description,
    required this.downloadUrl,
    required this.fileSizeBytes,
    required this.minTier,
    required this.contextWindow,
    required this.quantization,
    this.sha256Hex,
    this.paramsB,
  });

  String get fileSizeMb => '${(fileSizeBytes / (1024 * 1024)).round()} MB';
}

// ---- download state ----

enum DownloadState { idle, downloading, completed, failed, notDownloaded }

class DownloadProgress {
  final DownloadState state;
  final int downloadedBytes;
  final int totalBytes;

  const DownloadProgress({
    required this.state,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
  });

  double get progress =>
      totalBytes > 0 ? downloadedBytes / totalBytes : 0.0;
}

// ---- service ----

class GgufModelService {
  static const String _keyEnabled = 'gguf_enabled_v1';
  static const String _keySelectedModel = 'gguf_selected_model_v1';
  static const String _keyDownloadedModels = 'gguf_downloaded_v1';

  static final GgufModelService _instance = GgufModelService._();
  factory GgufModelService() => _instance;
  GgufModelService._();

  DeviceTier _deviceTier = DeviceTier.low;
  bool _tierDetected = false;

  // ---- model catalog (2026 research, ASK-1 + Gap B) ----
  // Adaptive defaulting (Gemini ASK-1 Option 3): Gemma 3 270M QAT fits ~350 MB RSS
  // on 4 GB Moto G 2025. We KEEP opt-in (privacy/metered-data) but surface a
  // one-time suggestion for medium tier instead of silent auto-download.
  // SHA-256 values are pinned to the published Hugging Face file metadata.
  // downloadModel streams SHA-256 verification before promoting a .tmp file.
  // An upstream replacement fails verification rather than silently changing
  // the on-device model. Cached older files still need separate revalidation.

  static const List<GgufModelInfo> catalog = [
    GgufModelInfo(
      id: 'gemma3_270m',
      name: 'Gemma 3 270M',
      description:
          'Google\'s smallest instruct model. Fast, lightweight, good for short replies.',
      // NOTE: HF resolve URLs are case-sensitive — quant suffix must be
      // uppercase exactly as published (Q4_K_M, not q4_k_m).
      downloadUrl:
          'https://huggingface.co/lmstudio-community/gemma-3-270m-it-GGUF/resolve/main/gemma-3-270m-it-Q4_K_M.gguf',
      fileSizeBytes: 253 * 1024 * 1024, // ~253 MB per HF files table
      minTier: DeviceTier.medium,
      contextWindow: 4096,
      quantization: 'Q4_K_M',
      sha256Hex:
          '9b06391b17444a1ea4d0747145b54722b57bd32df715cc436d6011b8c356622a',
      paramsB: 0.27,
    ),
    GgufModelInfo(
      id: 'qwen35_08b',
      name: 'Qwen3.5 0.8B',
      description:
          'Alibaba\'s 2026 compact model. Best balance of quality and size for 4–6 GB devices.',
      downloadUrl:
          'https://huggingface.co/unsloth/Qwen3.5-0.8B-GGUF/resolve/main/Qwen3.5-0.8B-Q4_K_M.gguf',
      fileSizeBytes: 530 * 1024 * 1024, // ~530 MB
      minTier: DeviceTier.medium,
      contextWindow: 8192,
      quantization: 'Q4_K_M',
      sha256Hex: 'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517',
      paramsB: 0.8,
    ),
    GgufModelInfo(
      id: 'smollm2_17b',
      name: 'SmolLM2 1.7B',
      description:
          'Hugging Face\'s 1.7B model. Best quality for 8 GB devices. Apache 2.0.',
      downloadUrl:
          'https://huggingface.co/HuggingFaceTB/SmolLM2-1.7B-Instruct-GGUF/resolve/main/smollm2-1.7b-instruct-q4_k_m.gguf',
      fileSizeBytes: 1100 * 1024 * 1024, // ~1.1 GB
      minTier: DeviceTier.high,
      contextWindow: 8192,
      quantization: 'Q4_K_M',
      sha256Hex: 'decd2598bc2c8ed08c19adc3c8fdd461ee19ed5708679d1c54ef54a5a30d4f33',
      paramsB: 1.7,
    ),
    GgufModelInfo(
      id: 'phi4mini',
      name: 'Phi-4 Mini',
      description:
          'Microsoft\'s 3.8B reasoning model. Best quality sub-4B. MIT license.',
      downloadUrl:
          'https://huggingface.co/bartowski/microsoft_Phi-4-mini-instruct-GGUF/resolve/main/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf',
      fileSizeBytes: 2700 * 1024 * 1024, // ~2.7 GB
      minTier: DeviceTier.premium,
      contextWindow: 16384,
      quantization: 'Q4_K_M',
      sha256Hex: '01999f17c39cc3074afae5e9c539bc82d45f2dd7faa3917c66cbef76fce8c0c2',
      paramsB: 3.8,
    ),
  ];

  /// Models available for this device (filtered by tier).
  List<GgufModelInfo> get availableModels => catalog
      .where((m) => m.minTier.index <= _deviceTier.index)
      .toList();

  // ---- device tier detection ----

  Future<DeviceTier> detectDeviceTier() async {
    if (_tierDetected) return _deviceTier;
    try {
      if (Platform.isAndroid) {
        final memInfo = await File('/proc/meminfo').readAsString();
        final match =
            RegExp(r'MemTotal:\s+(\d+)\s+kB').firstMatch(memInfo);
        if (match != null) {
          final totalGb =
              int.parse(match.group(1)!) / (1024 * 1024);
          _deviceTier = totalGb < 3
              ? DeviceTier.low
              : totalGb < 6
                  ? DeviceTier.medium
                  : totalGb < 8
                      ? DeviceTier.high
                      : DeviceTier.premium;
        }
      } else {
        // Non-Android (dev/testing) — assume high tier
        _deviceTier = DeviceTier.high;
      }
    } catch (_) {
      _deviceTier = DeviceTier.medium; // conservative fallback
    }
    _tierDetected = true;
    debugPrint('[gguf] device tier: $_deviceTier');
    return _deviceTier;
  }

  DeviceTier get deviceTier => _deviceTier;

  /// True when the device can support deeper chat at all.
  bool get isSupported => _deviceTier != DeviceTier.low;

  /// R24 Adaptive Router: suggested model for this tier (no auto-download).
  /// Medium+ gets Gemma 3 270M QAT; low gets null (locked to TFLite).
  GgufModelInfo? get suggestedModelForTier {
    if (_deviceTier == DeviceTier.low) return null;
    // Smallest available for tier — Gemma 270M for medium, larger for high/premium if needed
    final avail = availableModels;
    if (avail.isEmpty) return null;
    // Prefer Gemma 270M on medium (smallest, ~350 MB RSS), else smallest
    return avail.firstWhere((m) => m.id == 'gemma3_270m', orElse: () => avail.first);
  }

  /// Ensure a default model is selected for qualifying tiers (no download).
  /// Call after detectDeviceTier(). Leaves existing selection untouched.
  Future<void> ensureDefaultModelForTier() async {
    await detectDeviceTier();
    if (_deviceTier == DeviceTier.low) return;
    final existing = await getSelectedModelId();
    if (existing != null && existing.isNotEmpty) {
      // Populate the synchronous cache so selectedModel agrees with storage.
      _cacheSelected(existing);
      return;
    }
    final suggested = suggestedModelForTier;
    if (suggested != null) {
      await setSelectedModelId(suggested.id);
      debugPrint('[gguf] auto-assigned default model ${suggested.id} for tier $_deviceTier');
    }
  }

  /// True if tier qualifies but suggested model file is missing (show download card).
  Future<bool> needsDownloadForSuggested() async {
    final suggested = suggestedModelForTier;
    if (suggested == null) return false;
    return !(await isModelDownloaded(suggested.id));
  }

  // ---- enabled toggle ----

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyEnabled) ?? false;
  }

  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyEnabled, value);
  }

  // ---- model selection ----

  Future<String?> getSelectedModelId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keySelectedModel);
  }

  Future<void> setSelectedModelId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySelectedModel, id);
    _cacheSelected(id);
  }

  /// The model the user actually chose.
  ///
  /// This getter's comment claimed "the last selected, or the smallest
  /// available" but the body only ever returned `models.first` — it never read
  /// `_keySelectedModel`. Every surface showing "current model" therefore
  /// displayed Gemma 270M regardless of the picker's selection, and
  /// disagreed with the id that `chatbot_screen` passes to inference.
  ///
  /// Synchronous by design: `getSelectedModelId()` is async, and this is called
  /// from build(). The cached field is refreshed by [setSelectedModelId] and by
  /// [ensureDefaultModelForTier], and falls back to the smallest available when
  /// nothing has been chosen yet.
  GgufModelInfo? _selectedModelCache;
  bool _selectedCacheLoaded = false;

  GgufModelInfo? get selectedModel {
    final models = availableModels;
    if (models.isEmpty) return null;
    if (_selectedCacheLoaded && _selectedModelCache != null) {
      // Guard against a cached id that the current tier does not offer.
      return models.firstWhere(
        (m) => m.id == _selectedModelCache!.id,
        orElse: () => models.first,
      );
    }
    return models.first;
  }

  /// Called by [setSelectedModelId] and [ensureDefaultModelForTier] so
  /// [selectedModel] stops disagreeing with the persisted choice.
  void _cacheSelected(String? id) {
    if (id == null) {
      _selectedModelCache = null;
      _selectedCacheLoaded = false;
      return;
    }
    GgufModelInfo? found;
    for (final m in catalog) {
      if (m.id == id) {
        found = m;
        break;
      }
    }
    _selectedModelCache = found;
    _selectedCacheLoaded = found != null;
  }

  // ---- download management ----

  /// Human-readable reason the last [downloadModel] failed, for UI
  /// surfacing — "try again later" alone hides real causes (404s,
  /// missing INTERNET permission, timeouts).
  static String? lastDownloadError;

  Future<Set<String>> getDownloadedModels() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyDownloadedModels);
    if (raw == null) return {};
    // `.toString()`, not `as String`: one non-String element used to throw with
    // no catch, which took down isModelDownloaded → needsDownloadForSuggested
    // → the GGUF chat path, from a single bad prefs value.
    final List<dynamic> list;
    try {
      list = jsonDecode(raw) as List;
    } catch (_) {
      return {};
    }
    return list.where((e) => e != null).map((e) => e.toString()).toSet();
  }

  /// A preference marker is not proof that the bytes on disk are genuine.
  Future<bool> isModelDownloaded(String modelId) async {
    final registered = await getDownloadedModels();
    if (!registered.contains(modelId)) return false;
    final valid = await getModelPath(modelId) != null;
    if (!valid) {
      registered.remove(modelId);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _keyDownloadedModels, jsonEncode(registered.toList()));
    }
    return valid;
  }

  /// Every disk load revalidates the pinned catalog digest. This includes
  /// files installed before SHA-256 pins were introduced in PR #5.
  Future<File?> getModelPath(String modelId) async {
    final model = _catalogModel(modelId);
    if (model == null) return null;
    final dir = await _modelDir();
    final file = File('${dir.path}/$modelId.gguf');
    try {
      if (!await file.exists() || await file.length() <= 1000000) return null;
      if (!await _fileMatchesDigest(file, model.sha256Hex)) return null;
      return file;
    } on FileSystemException {
      return null;
    }
  }

  static GgufModelInfo? _catalogModel(String id) {
    if (!RegExp(r'^[a-z0-9_]+$').hasMatch(id)) return null;
    for (final model in testCatalogOverride ?? catalog) {
      if (model.id == id) return model;
    }
    return null;
  }

  /// Test-only catalog override (QA-A2).
  ///
  /// A download test cannot serve bytes whose SHA-256 equals a pinned
  /// catalog digest — the pinned values are the real Hugging Face files,
  /// and a fake cannot preimage them. The override lets a test register a
  /// small catalog model whose digest IS the served bytes' digest, so the
  /// accept path of [downloadModel] is exercised end to end instead of
  /// only the digest helper. Production never sets it; when null,
  /// [_catalogModel] reads the pinned [catalog].
  @visibleForTesting
  static List<GgufModelInfo>? testCatalogOverride;

  @visibleForTesting
  static void resetTestCatalogOverride() {
    testCatalogOverride = null;
  }

  /// Stream the hash, never load a multi-GB model into memory.
  Future<bool> _fileMatchesDigest(File file, String? expected) async {
    if (expected == null ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(expected)) {
      return false;
    }
    try {
      return (await sha256.bind(file.openRead()).first).toString() == expected;
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  Future<bool> verifyFileDigestForTest(File file, String sha256Hex) =>
      _fileMatchesDigest(file, sha256Hex);


  Future<Directory> _modelDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/gguf_models');
    await dir.create(recursive: true);
    return dir;
  }

  /// Ceiling on the total bytes this feature may occupy.
  ///
  /// The catalog holds four models totalling ~4.6 GB. A user who downloads all
  /// four fills a phone that also holds their journal, their images and the OS
  /// itself, and the failure lands mid-transfer as an opaque ENOSPC. A budget
  /// turns that into a decision made before the transfer starts.
  ///
  /// 3 GB is chosen against the target hardware rather than a round number: the
  /// largest single model is 2.7 GB, so every catalog entry fits, and the two
  /// most likely to be wanted together (Gemma 270M + Phi-4 Mini ≈ 2.6 GB) fit
  /// with room to spare.
  static const int storageBudgetBytes = 3 * 1024 * 1024 * 1024;

  /// Slack reserved for the `.tmp` file coexisting with its final name during
  /// the atomic rename, and for filesystem metadata.
  static const int _writeSlackBytes = 64 * 1024 * 1024;

  /// Total bytes of `.gguf` files currently in the model directory.
  ///
  /// Derived from the filesystem, not from the `gguf_downloaded_models_v1`
  /// prefs set. Prefs can disagree with disk — a user clearing app storage
  /// leaves the names behind, an interrupted download leaves a file without a
  /// prefs entry — and budgeting against a stale set is how you blow the budget.
  Future<int> _bytesUsedOnDisk() async {
    final dir = await _modelDir();
    var total = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final lower = entity.path.toLowerCase();
      // A `.tmp` in flight counts too: it occupies space and no prefs entry
      // names it, so excluding it is how two concurrent downloads each pass a
      // check the pair cannot satisfy.
      final isModel = lower.endsWith('.gguf') || lower.endsWith('.gguf.tmp');
      if (!isModel) continue;
      total += await entity.length();
    }
    return total;
  }

  /// Preflight a requested model without deleting other downloaded models.
  ///
  /// A valid model is an offline resource the user may depend on. A failed,
  /// cancelled or checksum-rejected replacement must never evict existing
  /// models simply because the user tapped Download.
  ///
  /// The budget accounts for peak usage: until the verified .tmp is promoted,
  /// both the old file and the new bytes can occupy the device. Existing files
  /// therefore cannot be subtracted from the disk census.
  ///
  /// This is a logical app budget, not OS free-space. A full filesystem can
  /// still raise ENOSPC while streaming; the download path handles that.
  Future<String?> _ensureBudget(
    GgufModelInfo model,
    String targetPath,
  ) async {
    final used = await _bytesUsedOnDisk();
    final needed = model.fileSizeBytes + _writeSlackBytes;
    if (used + needed <= storageBudgetBytes) return null;

    final available = storageBudgetBytes > used
        ? storageBudgetBytes - used
        : 0;
    final replacing = await File(targetPath).exists();
    return 'Not enough storage for ${model.name}: needs '
        '${(needed / (1024 * 1024)).ceil()} MB including temporary '
        'download overhead, but only '
        '${(available / (1024 * 1024)).floor()} MB remains in the '
        '${storageBudgetBytes ~/ (1024 * 1024)} MB app budget. '
        '${replacing ? 'Your existing model is preserved. ' : ''}'
        'No models were deleted. Delete a downloaded model explicitly '
        'in Settings or choose a smaller model, then retry.';
  }

  /// Whether [e] is an out-of-space failure from the write side.
  ///
  /// POSIX ENOSPC is errno 28 and EDQUOT is 122. `dart:io` surfaces the errno
  /// through `FileSystemException.osError.errorCode`, which is why this cannot
  /// be a substring match on `message`: the same condition reads as "No space
  /// left on device", "Disk quota exceeded", or a bare "Cannot write" depending
  /// on the platform and the FS driver.
  bool _isOutOfSpace(Object e) {
    if (e is! FileSystemException) return false;
    final code = e.osError?.errorCode;
    if (code == 28 || code == 122) return true;
    final m = e.message.toLowerCase();
    return m.contains('no space') || m.contains('quota exceeded');
  }

  /// Test seam for [_ensureBudget].
  ///
  /// Visible for testing because the alternative is a 2 GB download against a
  /// live HTTP host in the test suite — which is why the previous version of
  /// this check shipped broken with no test coverage: the only realistic test
  /// was too expensive to write, so the check was reasoned about instead of
  /// exercised. It returns the error message, or null when the download may
  /// proceed; it does not itself perform a download.
  @visibleForTesting
  Future<String?> ensureBudgetForTest(
    GgufModelInfo model,
    String targetPath,
  ) async {
    return _ensureBudget(model, targetPath);
  }

/// Downloads a model with streaming progress. Returns true on success.
  /// [onProgress] reports (downloaded, total). Cancel by setting
  /// [isCancelled] to true.
  ///
  /// Storage is governed by [_ensureBudget]: a self-imposed ceiling on total
  /// bytes in the private model directory. On insufficient headroom it refuses
  /// the transfer without deleting any installed model. The user may delete
  /// models explicitly from Settings before retrying.
  ///
  /// A genuinely full *volume* cannot be predicted from Dart, so the write
  /// stream is also watched for ENOSPC and reported as such rather than as
  /// "try again later".
  Future<bool> downloadModel(
    GgufModelInfo model, {
    void Function(int downloaded, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    lastDownloadError = null;
    try {
      // X-M2: a single slot for all heavy work (GGUF download, GGUF
      // inference, PDF acquisition). A second download while one is in
      // flight used to open a second writer on the same `.tmp` path; the
      // guard rejects it instead — the caller reports the reason and the
      // in-flight transfer is untouched.
      return await HeavyOpGuard.shared.runExclusive<bool>(
        'gguf-download',
        (guardToken) => _downloadModelGuarded(
          model,
          onProgress: onProgress,
          // The guard token joins the caller's cancel flag, so a
          // [HeavyOpGuard.cancelCurrent] stops the transfer at the next
          // chunk exactly like the Cancel button does.
          isCancelled: () =>
              (isCancelled?.call() ?? false) || guardToken.isCancelled,
        ),
      );
    } on HeavyOpBusyException catch (e) {
      debugPrint('[gguf] download rejected: $e');
      lastDownloadError = e.toString();
      return false;
    }
  }

  /// The transfer itself, behind the [HeavyOpGuard] slot claimed by
  /// [downloadModel]. Returns false (with [lastDownloadError] set) on any
  /// failure instead of throwing, so both download call sites keep their
  /// existing `if (ok)` handling.
  Future<bool> _downloadModelGuarded(
    GgufModelInfo model, {
    void Function(int downloaded, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    try {
      if (_catalogModel(model.id) == null ||
          _catalogModel(model.id)!.sha256Hex != model.sha256Hex) {
        throw StateError('Only pinned catalog models may be downloaded.');
      }
      final dir = await _modelDir();
      final file = File('${dir.path}/${model.id}.gguf');
      if (await file.exists()) {
        if (await _fileMatchesDigest(file, model.sha256Hex)) return true;
        // Existing files may predate catalog checksums, be interrupted, or
        // have suffered disk corruption. Never trust existence as readiness.
        await file.delete();
        final prefs = await SharedPreferences.getInstance();
        final registered = await getDownloadedModels();
        registered.remove(model.id);
        await prefs.setString(
            _keyDownloadedModels, jsonEncode(registered.toList()));
      }

      final tmpFile = File('${dir.path}/${model.id}.gguf.tmp');
      if (tmpFile.existsSync()) await tmpFile.delete(); // clean stale temp

      final budgetError = await _ensureBudget(model, file.path);
      if (budgetError != null) throw Exception(budgetError);

      final ok = await downloadAndVerifyToTemp(
        model,
        tmpFile,
        onProgress: onProgress,
        isCancelled: isCancelled,
      );
      if (!ok) return false;

      // Atomic rename: .tmp -> .gguf
      await tmpFile.rename(file.path);

      // Mark as downloaded
      await markModelDownloaded(model.id);

      return true;
    } catch (e) {
      debugPrint('[gguf] download failed: $e');
      lastDownloadError = e.toString();
      return false;
    }
  }

  /// Streams [model] from its catalog URL into [tmpFile] with progress +
  /// cancel, then SHA-256-verifies the temp file. Throws on any failure
  /// (bad status, cancel, ENOSPC, hash mismatch) and deletes [tmpFile]
  /// on the way out, so callers never promote a partial or tampered file.
  /// The caller owns the destination: [downloadModel] renames it into
  /// the app-private dir; the shared store copies it into
  /// `.Sovereign_GGUFs` via SAF.
  Future<bool> downloadAndVerifyToTemp(
    GgufModelInfo model,
    File tmpFile, {
    void Function(int downloaded, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (_catalogModel(model.id) == null ||
        _catalogModel(model.id)!.sha256Hex != model.sha256Hex) {
      throw StateError('Only pinned catalog models may be downloaded.');
    }
    final client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(model.downloadUrl));
      final response =
          await client.send(request).timeout(const Duration(minutes: 30));

      if (response.statusCode != 200) {
        throw HttpException('Download failed: ${response.statusCode}');
      }

      final totalBytes = response.contentLength ?? model.fileSizeBytes;
      final sink = tmpFile.openWrite();
      var downloaded = 0;

      try {
        await for (final chunk in response.stream) {
          if (isCancelled?.call() ?? false) {
            await sink.flush();
            await sink.close();
            if (tmpFile.existsSync()) await tmpFile.delete();
            throw Exception('Download cancelled by user');
          }
          sink.add(chunk);
          downloaded += chunk.length;
          onProgress?.call(downloaded, totalBytes);
        }
        await sink.flush();
        await sink.close();
      } catch (e) {
        await sink.close();
        if (tmpFile.existsSync()) await tmpFile.delete();
        // A full volume mid-transfer is the one storage failure the budget
        // cannot predict. Report it as such — "No space left on device"
        // instead of a bare ENOSPC string the user cannot act on.
        if (_isOutOfSpace(e)) {
          throw Exception(
              'Ran out of storage part-way through the download '
              '(${model.fileSizeMb} MB model). Free up device space and try '
              'again; the partial file has been deleted.');
        }
        rethrow;
      }
    } finally {
      // Every failure path above — bad status, a mid-stream drop, a user
      // cancel, ENOSPC — used to leave this client open, leaking the socket
      // on a transfer that may already have moved hundreds of MB. Cancelled
      // downloads were the common case: the user backs out of a 2.7 GB
      // model and the connection stays established.
      client.close();
    }

    // SHA-256 verification (Gap B).
    //
    // Streamed, not `readAsBytes()`. These files are up to 2.7 GB and the
    // target devices are the 4-6 GB ones this feature exists for, so loading
    // the whole thing into RAM to hash it is an OOM on exactly the hardware
    // that needs it most.
    if (model.sha256Hex != null) {
      final digest = await sha256.bind(tmpFile.openRead()).first;
      if (digest.toString() != model.sha256Hex) {
        await tmpFile.delete();
        throw Exception(
            'SHA-256 verification failed: expected ${model.sha256Hex}, got $digest');
      }
      debugPrint('[gguf] SHA-256 verified for ${model.id}');
    }
    return true;
  }

  /// Records [modelId] in the downloaded set. Used by [downloadModel]
  /// after its atomic rename, and by the shared store after a verified
  /// copy into `.Sovereign_GGUFs`, so both destinations agree on what
  /// is available.
  Future<void> markModelDownloaded(String modelId) async {
    final prefs = await SharedPreferences.getInstance();
    final downloadedSet = await getDownloadedModels();
    downloadedSet.add(modelId);
    await prefs.setString(
        _keyDownloadedModels, jsonEncode(downloadedSet.toList()));
  }

  /// Legacy `.gguf` files in the app-private models dir — the §9
  /// migration source. Never follows symlinks.
  Future<List<File>> listLegacyModelFiles() async {
    final dir = await _modelDir();
    final files = <File>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File &&
          entity.path.toLowerCase().endsWith('.gguf')) {
        files.add(entity);
      }
    }
    return files;
  }

  /// Existence and size alone cannot certify model integrity.
  Future<bool> isModelReady(String modelId) async =>
      await getModelPath(modelId) != null;

  Future<void> deleteModel(String modelId) async {
    if (_catalogModel(modelId) == null) return;
    final dir = await _modelDir();
    final file = File('${dir.path}/$modelId.gguf');
    if (file.existsSync()) await file.delete();
    final downloaded = await getDownloadedModels();
    downloaded.remove(modelId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _keyDownloadedModels, jsonEncode(downloaded.toList()));
  }

  Future<int> getModelSizeOnDisk(String modelId) async {
    if (_catalogModel(modelId) == null) return 0;
    final dir = await _modelDir();
    final file = File('${dir.path}/$modelId.gguf');
    return file.existsSync() ? file.length() : 0;
  }

  /// Last-modified time of the downloaded model file, or null when the
  /// file is absent. Cheap (stat only — no digest revalidation), so the
  /// chatbot can tell a re-downloaded file from the one that failed to
  /// load without re-hashing it on every message (X-M1).
  Future<DateTime?> getModelFileModified(String modelId) async {
    if (_catalogModel(modelId) == null) return null;
    final dir = await _modelDir();
    final file = File('${dir.path}/$modelId.gguf');
    try {
      if (!await file.exists()) return null;
      return await file.lastModified();
    } on FileSystemException {
      return null;
    }
  }
}
