// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/shared_gguf_models.dart
//
// Value types shared by the GGUF fit math and the shared-store service,
// kept in their own file so neither module imports the other.

/// Where a scanned model's facts came from (spec §5).
enum SharedModelSource {
  /// From `models.json` only (header unreadable or absent).
  indexOnly,

  /// From the GGUF header only (no index entry).
  headerOnly,

  /// Header and index agree on the file.
  both,
}

/// One file found by the shared-store scanner (spec §5).
class SharedModelInfo {
  const SharedModelInfo({
    required this.file,
    required this.uri,
    required this.recognized,
    this.name,
    this.architecture,
    this.quant,
    this.paramsB,
    this.paramsSource,
    this.bytes,
    this.sha256,
    this.lastModified,
    this.verified = false,
    this.source = SharedModelSource.headerOnly,
  });

  /// Bare filename inside `.Sovereign_GGUFs`.
  final String file;

  /// SAF content URI of the file, for channel calls.
  final String uri;

  /// False when the GGUF header could not be parsed — the file is listed
  /// as "unrecognized" and is never suggested or loaded.
  final bool recognized;

  /// `general.name` from the header, else the index name, else the file.
  final String? name;

  /// `general.architecture` from the header, when known.
  final String? architecture;

  /// Quant name (`Q4_K_M`, …) from the header, else the index / catalog.
  final String? quant;

  /// Parameter count in billions, when known.
  final double? paramsB;

  /// Which source [paramsB] came from: `header`, `index`, or `catalog`.
  /// Null when unknown.
  final String? paramsSource;

  /// File size in bytes, when known.
  final int? bytes;

  /// Lowercase hex SHA-256, when known.
  final String? sha256;

  /// File mtime from the SAF `listStoreFiles` payload
  /// (`DocumentFile.lastModified()`, epoch ms, UTC). Null when the
  /// provider does not report one (the channel sends 0). The chatbot's
  /// load-failure fingerprint keys off this for shared-only models,
  /// whose legacy app-private file has no mtime at all (#113 follow-up).
  final DateTime? lastModified;

  /// True when a SHA-256 is known for this file (from the index, or
  /// stream-hashed during this scan). The loader still re-verifies
  /// before first load — the index is advisory (spec D4).
  final bool verified;

  /// Which sources contributed facts about this file.
  final SharedModelSource source;

  /// Human-readable size, e.g. `0.6 GB`.
  String get sizeLabel {
    if (bytes == null) return 'unknown size';
    final gb = bytes! / (1024 * 1024 * 1024);
    if (gb >= 1) return '${gb.toStringAsFixed(1)} GB';
    return '${(bytes! / (1024 * 1024)).round()} MB';
  }
}

/// The shared folder the app is using (spec §2, D2).
class SharedFolderInfo {
  const SharedFolderInfo({
    required this.treeUri,
    required this.folderUri,
    required this.parentName,
  });

  /// The user-picked parent tree URI (persisted grant).
  final String treeUri;

  /// The `.Sovereign_GGUFs` folder URI inside the parent.
  final String folderUri;

  /// Display name of the parent (e.g. `Documents`).
  final String parentName;
}

/// An open file descriptor for a shared model, held for the model's
/// lifetime (spec D5). The Kotlin side owns the ParcelFileDescriptor;
/// [handle] closes it.
class SharedFdHandle {
  const SharedFdHandle({required this.handle, required this.fdPath});

  /// Opaque handle the Kotlin side maps to the open ParcelFileDescriptor.
  final String handle;

  /// `/proc/self/fd/<n>` — the path llama.cpp loads from.
  final String fdPath;
}

// ---- curated model allowlist (REA steal #29) ----
//
// SHAPE adapted from Google AI Edge Gallery (Apache License 2.0):
//   source repo: https://github.com/google-ai-edge/gallery
//   files: model_allowlist.json, model_allowlists/,
//     Android/src/app/src/main/java/com/google/ai/edge/gallery/data/ModelAllowlist.kt
//   commit: f9e09e1d291346415be32dfe8a0ea4d92d9cc83d (2026-12-08)
//   license: Apache License, Version 2.0
//     (http://www.apache.org/licenses/LICENSE-2.0)
//   What transfers is the SHAPE — a curated, versioned allowlist of
//   models with metadata (id, name, description, size, version,
//   disabled flag) that the suggester consults instead of an open
//   catalog. The CONTENT below is Recovery's own: it mirrors the
//   four entries of the suggester catalog in
//   lib/services/gguf_model_service.dart (GgufModelService.catalog),
//   so the allowlist and the catalog cannot drift apart silently —
//   a model is suggestible only when it is in BOTH. No Gallery model
//   is listed here: Gallery ships LiteRT `.task`/`.litertlm` models,
//   Recovery ships GGUF models, so importing Gallery's list would
//   suggest files this app cannot load.
//
//   Licensed under the Apache License, Version 2.0 (the "License");
//   you may not use this file except in compliance with the License.
//   You may obtain a copy of the License at
//   http://www.apache.org/licenses/LICENSE-2.0

/// One model entry in the curated allowlist.
///
/// Adapted from Gallery's `AllowedModel` (`ModelAllowlist.kt`):
/// same fields the suggester needs — identity, human-readable
/// metadata, size, and a `disabled` flag — trimmed to the GGUF
/// surface (no LiteRT runtime/config/task-type fields).
class AllowedGgufModel {
  const AllowedGgufModel({
    required this.id,
    required this.name,
    required this.description,
    required this.downloadUrl,
    required this.sizeInBytes,
    required this.quantization,
    required this.contextWindow,
    this.paramsB,
    this.sha256Hex,
    this.disabled = false,
  });

  /// Recovery catalog id (e.g. `gemma3_270m`). Must match a
  /// [GgufModelInfo.id] in `GgufModelService.catalog`.
  final String id;

  /// Display name, e.g. `Gemma 3 270M`.
  final String name;

  /// One-line description shown in the suggester.
  final String description;

  /// Hugging Face resolve URL of the GGUF file.
  final String downloadUrl;

  /// File size in bytes (from the HF files table).
  final int sizeInBytes;

  /// Quant name (`Q4_K_M`, …).
  final String quantization;

  /// Model context window in tokens.
  final int contextWindow;

  /// Parameter count in billions, when known.
  final double? paramsB;

  /// Pinned SHA-256 hex for post-download verification.
  /// When null, verification is skipped (legacy entries).
  final String? sha256Hex;

  /// Gallery's `disabled` flag: a disabled entry stays listed (so
  /// the version history is explicit) but is never suggested.
  /// Use it to pull a model without deleting its record.
  final bool disabled;
}

/// The curated, versioned allowlist for the GGUF suggester.
///
/// Adapted from Gallery's `ModelAllowlist` (`ModelAllowlist.kt`) and
/// its versioned files (`model_allowlists/1_0_24.json`, …): the list
/// carries a [version] that MUST be bumped on any entry change, so a
/// stale copy is detectable and a bad entry can be rolled back by
/// reverting to an earlier version.
class GgufModelAllowlist {
  const GgufModelAllowlist._();

  /// Allowlist version, `major.minor.patch` (cf. Gallery's
  /// `model_allowlists/1_0_24.json`). Bump on ANY entry change:
  /// patch for metadata fixes, minor for add/remove, major for a
  /// shape change.
  static const String version = '1.0.0';

  /// The curated entries, in suggester display order (smallest first).
  /// Seeded from Recovery's own suggester catalog — no Gallery model
  /// is listed. Sizes, digests, and URLs mirror
  /// `GgufModelService.catalog` at main `82a4f98`.
  static const List<AllowedGgufModel> models = [
    AllowedGgufModel(
      id: 'gemma3_270m',
      name: 'Gemma 3 270M',
      description:
          'Google\'s smallest instruct model. Fast, lightweight, good for short replies.',
      downloadUrl:
          'https://huggingface.co/lmstudio-community/gemma-3-270m-it-GGUF/resolve/main/gemma-3-270m-it-Q4_K_M.gguf',
      sizeInBytes: 253 * 1024 * 1024, // ~253 MB per HF files table
      quantization: 'Q4_K_M',
      contextWindow: 4096,
      paramsB: 0.27,
      sha256Hex:
          '9b06391b17444a1ea4d0747145b54722b57bd32df715cc436d6011b8c356622a',
    ),
    AllowedGgufModel(
      id: 'qwen35_08b',
      name: 'Qwen3.5 0.8B',
      description:
          'Alibaba\'s 2026 compact model. Best balance of quality and size for 4–6 GB devices.',
      downloadUrl:
          'https://huggingface.co/unsloth/Qwen3.5-0.8B-GGUF/resolve/main/Qwen3.5-0.8B-Q4_K_M.gguf',
      sizeInBytes: 530 * 1024 * 1024, // ~530 MB
      quantization: 'Q4_K_M',
      contextWindow: 8192,
      paramsB: 0.8,
      sha256Hex:
          'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517',
    ),
    AllowedGgufModel(
      id: 'smollm2_17b',
      name: 'SmolLM2 1.7B',
      description:
          'Hugging Face\'s 1.7B model. Best quality for 8 GB devices. Apache 2.0.',
      downloadUrl:
          'https://huggingface.co/HuggingFaceTB/SmolLM2-1.7B-Instruct-GGUF/resolve/main/smollm2-1.7b-instruct-q4_k_m.gguf',
      sizeInBytes: 1100 * 1024 * 1024, // ~1.1 GB
      quantization: 'Q4_K_M',
      contextWindow: 8192,
      paramsB: 1.7,
      sha256Hex:
          'decd2598bc2c8ed08c19adc3c8fdd461ee19ed5708679d1c54ef54a5a30d4f33',
    ),
    AllowedGgufModel(
      id: 'phi4mini',
      name: 'Phi-4 Mini',
      description:
          'Microsoft\'s 3.8B reasoning model. Best quality sub-4B. MIT license.',
      downloadUrl:
          'https://huggingface.co/bartowski/microsoft_Phi-4-mini-instruct-GGUF/resolve/main/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf',
      sizeInBytes: 2700 * 1024 * 1024, // ~2.7 GB
      quantization: 'Q4_K_M',
      contextWindow: 16384,
      paramsB: 3.8,
      sha256Hex:
          '01999f17c39cc3074afae5e9c539bc82d45f2dd7faa3917c66cbef76fce8c0c2',
    ),
  ];

  /// Entry for [id], or null when the id is not allowlisted.
  /// Disabled entries ARE returned here — callers that suggest must
  /// filter with [enabled] / [isAllowed].
  static AllowedGgufModel? byId(String id) {
    for (final model in models) {
      if (model.id == id) return model;
    }
    return null;
  }

  /// Entries the suggester may offer (disabled entries excluded).
  static List<AllowedGgufModel> get enabled =>
      models.where((m) => !m.disabled).toList();

  /// True when [id] is allowlisted AND not disabled.
  static bool isAllowed(String id) {
    final model = byId(id);
    return model != null && !model.disabled;
  }
}
