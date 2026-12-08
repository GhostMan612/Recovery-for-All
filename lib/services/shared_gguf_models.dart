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
