// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/shared_gguf_index.dart
//
// `models.json` index for the shared GGUF store (spec §4, §7).
//
// Pure Dart: parse, merge, serialize. The index is advisory only — the
// loader always verifies SHA-256 against the catalog or the file itself
// (spec D4) — so a corrupt or hostile index can never cause a bad load:
// parse failures yield an empty index, entries without a SHA-256 are
// ignored, `file` must be a bare filename (never a path), and unknown
// fields are ignored (forward-compatible).
//
// Merge-on-read is keyed by sha256; last-writer-wins on `verified_at`
// (then `added_at`, then the incoming entry on a tie).

import 'dart:convert';

/// One D13 deletion-guard lease in `models.json` (spec §13): the app
/// [package] opened [file] most recently at [lastOpen]. One lease per
/// (package, file); refreshed on every model open. A lease is stale
/// when the model has not been opened in 30 days (spec value).
class SharedModelLease {
  const SharedModelLease({
    required this.package,
    required this.file,
    required this.lastOpen,
  });

  /// The leasing app's package (e.g. `com.recoveryforall`).
  final String package;

  /// Bare filename inside `.Sovereign_GGUFs`, never a path.
  final String file;

  /// UTC timestamp of the last open by [package].
  final DateTime lastOpen;

  /// Parses one lease. Returns null when the entry is unusable: missing
  /// or empty package, a `file` that is not a bare filename, or an
  /// unparseable `last_open`. Unknown fields are ignored.
  static SharedModelLease? fromJson(Map<String, dynamic> json) {
    final package = json['package'];
    final file = json['file'];
    final lastOpen = json['last_open'];
    if (package is! String || package.isEmpty) return null;
    if (file is! String ||
        file.isEmpty ||
        file.contains('/') ||
        file.contains('\\') ||
        file == '.' ||
        file == '..') {
      return null;
    }
    if (lastOpen is! String) return null;
    final parsed = DateTime.tryParse(lastOpen);
    if (parsed == null) return null;
    return SharedModelLease(
      package: package,
      file: file,
      lastOpen: parsed.toUtc(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'package': package,
      'file': file,
      'last_open': lastOpen.toUtc().toIso8601String(),
    };
  }
}

/// One entry in `models.json`.
class SharedIndexEntry {
  const SharedIndexEntry({
    required this.file,
    required this.sha256,
    this.name,
    this.sourceUrl,
    this.paramsB,
    this.quant,
    this.bytes,
    this.addedBy,
    this.addedAt,
    this.verifiedAt,
  });

  /// Bare filename inside `.Sovereign_GGUFs`, never a path.
  final String file;

  /// Lowercase hex SHA-256. Required — entries without one are ignored.
  final String sha256;

  final String? name;
  final String? sourceUrl;

  /// Parameter count in billions, when known.
  final double? paramsB;

  /// Quant name (`Q4_K_M`, …), when known.
  final String? quant;

  /// File size in bytes, when known.
  final int? bytes;

  /// Package that added the entry (e.g. `com.recoveryforall`).
  final String? addedBy;

  final DateTime? addedAt;
  final DateTime? verifiedAt;

  /// Parses one entry. Returns null when the entry is unusable: missing
  /// or malformed `sha256`, missing `file`, or a `file` that is not a
  /// bare filename. Unknown fields are ignored.
  static SharedIndexEntry? fromJson(Map<String, dynamic> json) {
    final file = json['file'];
    final sha256 = json['sha256'];
    if (file is! String ||
        file.isEmpty ||
        file.contains('/') ||
        file.contains('\\') ||
        file == '.' ||
        file == '..') {
      return null;
    }
    if (sha256 is! String ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256)) {
      return null;
    }
    DateTime? parseTime(Object? value) {
      if (value is! String) return null;
      return DateTime.tryParse(value);
    }

    double? parseDouble(Object? value) {
      if (value is num) return value.toDouble();
      return null;
    }

    int? parseInt(Object? value) {
      if (value is num) return value.toInt();
      return null;
    }

    return SharedIndexEntry(
      file: file,
      sha256: sha256,
      name: json['name'] is String ? json['name'] as String : null,
      sourceUrl:
          json['source_url'] is String ? json['source_url'] as String : null,
      paramsB: parseDouble(json['params_b']),
      quant: json['quant'] is String ? json['quant'] as String : null,
      bytes: parseInt(json['bytes']),
      addedBy:
          json['added_by'] is String ? json['added_by'] as String : null,
      addedAt: parseTime(json['added_at']),
      verifiedAt: parseTime(json['verified_at']),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'file': file,
      'sha256': sha256,
    };
    if (name != null) map['name'] = name;
    if (sourceUrl != null) map['source_url'] = sourceUrl;
    if (paramsB != null) map['params_b'] = paramsB;
    if (quant != null) map['quant'] = quant;
    if (bytes != null) map['bytes'] = bytes;
    if (addedBy != null) map['added_by'] = addedBy;
    if (addedAt != null) map['added_at'] = addedAt!.toUtc().toIso8601String();
    if (verifiedAt != null) {
      map['verified_at'] = verifiedAt!.toUtc().toIso8601String();
    }
    return map;
  }

  SharedIndexEntry copyWith({DateTime? verifiedAt, String? addedBy}) {
    return SharedIndexEntry(
      file: file,
      sha256: sha256,
      name: name,
      sourceUrl: sourceUrl,
      paramsB: paramsB,
      quant: quant,
      bytes: bytes,
      addedBy: addedBy ?? this.addedBy,
      addedAt: addedAt,
      verifiedAt: verifiedAt ?? this.verifiedAt,
    );
  }
}

/// The parsed `models.json` file (spec §4).
class SharedGgufIndex {
  const SharedGgufIndex({
    this.version = 1,
    this.updatedAt,
    this.updatedBy,
    this.models = const [],
    this.leases = const [],
  });

  final int version;
  final DateTime? updatedAt;
  final String? updatedBy;
  final List<SharedIndexEntry> models;

  /// D13 deletion-guard leases (spec §13): one per (package, file),
  /// refreshed on every model open. Additive — old clients ignore the
  /// field. A missing or corrupt `leases` array parses as empty (no
  /// guard), never a load failure.
  final List<SharedModelLease> leases;

  factory SharedGgufIndex.empty() => const SharedGgufIndex();

  /// Parses `models.json` text. Never throws: malformed JSON, a wrong
  /// shape, or a missing `models` list yields an empty index, because
  /// the index is advisory and a corrupt one must not break scanning.
  factory SharedGgufIndex.parse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return SharedGgufIndex.empty();
      final rawModels = decoded['models'];
      if (rawModels is! List) return SharedGgufIndex.empty();
      final entries = <SharedIndexEntry>[];
      for (final rawEntry in rawModels) {
        if (rawEntry is! Map<String, dynamic>) continue;
        final entry = SharedIndexEntry.fromJson(rawEntry);
        if (entry != null) entries.add(entry);
      }
      DateTime? updatedAt;
      final rawUpdatedAt = decoded['updated_at'];
      if (rawUpdatedAt is String) {
        updatedAt = DateTime.tryParse(rawUpdatedAt);
      }
      // A missing or corrupt `leases` array means no guard (D13) —
      // never a load failure. Unusable entries are skipped, not fatal.
      final leases = <SharedModelLease>[];
      final rawLeases = decoded['leases'];
      if (rawLeases is List) {
        for (final rawLease in rawLeases) {
          if (rawLease is! Map<String, dynamic>) continue;
          final lease = SharedModelLease.fromJson(rawLease);
          if (lease != null) leases.add(lease);
        }
      }
      return SharedGgufIndex(
        version: decoded['version'] is int ? decoded['version'] as int : 1,
        updatedAt: updatedAt,
        updatedBy:
            decoded['updated_by'] is String ? decoded['updated_by'] : null,
        models: entries,
        leases: leases,
      );
    } catch (_) {
      return SharedGgufIndex.empty();
    }
  }

  SharedIndexEntry? entryForFile(String file) {
    for (final entry in models) {
      if (entry.file == file) return entry;
    }
    return null;
  }

  SharedIndexEntry? entryForSha(String sha256) {
    for (final entry in models) {
      if (entry.sha256 == sha256) return entry;
    }
    return null;
  }

  /// Leases held on [file] (any package).
  List<SharedModelLease> leasesForFile(String file) {
    return leases.where((lease) => lease.file == file).toList();
  }

  /// Returns a copy with [lease] written in: one lease per (package,
  /// file), so a refresh replaces the previous lease for the same pair
  /// and leases from other apps are preserved.
  SharedGgufIndex withLease(
    SharedModelLease lease, {
    required String updatedBy,
  }) {
    final next = [
      for (final existing in leases)
        if (existing.package != lease.package ||
            existing.file != lease.file)
          existing,
      lease,
    ];
    return SharedGgufIndex(
      version: 1,
      updatedAt: DateTime.now().toUtc(),
      updatedBy: updatedBy,
      models: models,
      leases: next,
    );
  }

  /// Returns a copy with every lease on [file] removed (used when the
  /// file is deleted — a live lease the user confirmed past, and stale
  /// leases alike, go with the file).
  SharedGgufIndex withoutLeasesForFile(
    String file, {
    required String updatedBy,
  }) {
    return SharedGgufIndex(
      version: 1,
      updatedAt: DateTime.now().toUtc(),
      updatedBy: updatedBy,
      models: models,
      leases: [
        for (final lease in leases)
          if (lease.file != file) lease,
      ],
    );
  }

  /// Returns a copy with the index entry for [file] removed (used when
  /// the file itself is deleted, so `models.json` stays truthful).
  SharedGgufIndex withoutFile(String file, {required String updatedBy}) {
    return SharedGgufIndex(
      version: 1,
      updatedAt: DateTime.now().toUtc(),
      updatedBy: updatedBy,
      models: [
        for (final entry in models)
          if (entry.file != file) entry,
      ],
      leases: leases,
    );
  }

  /// Model-id lookup for download dedup.
  ///
  /// Adapted from PocketPal AI (MIT License; Copyright (c) 2024 Asghar
  /// Ghorbani) — src/store/ModelStore.ts (download dedup by model id):
  /// PocketPal dedups its model list by the full model id
  /// (author/repo/filename) so a kept download suppresses the stub for
  /// the same id. Here the same rule resolves a catalog model id to its
  /// index entry: by the catalog SHA-256 first (a shared file keeps its
  /// Hugging Face basename, which never equals the model id), else by
  /// the legacy `<id>.gguf` filename for a migrated file.
  SharedIndexEntry? entryForModelId(String modelId, {String? sha256Hex}) {
    if (sha256Hex != null) {
      final bySha = entryForSha(sha256Hex);
      if (bySha != null) return bySha;
    }
    return entryForFile('$modelId.gguf');
  }

  /// Merges [other] into this index, keyed by sha256. For a hash present
  /// in both, the entry with the later `verified_at` wins (then the later
  /// `added_at`, then the incoming entry — last-writer-wins, spec D7).
  /// Leases merge by (package, file) with the later `last_open` winning,
  /// so a merge-on-read never drops another app's live lease. The
  /// merged index is stamped with [updatedBy] and the current time.
  SharedGgufIndex merge(SharedGgufIndex other, {required String updatedBy}) {
    final bySha = <String, SharedIndexEntry>{
      for (final entry in models) entry.sha256: entry,
    };
    for (final incoming in other.models) {
      final existing = bySha[incoming.sha256];
      if (existing == null) {
        bySha[incoming.sha256] = incoming;
        continue;
      }
      bySha[incoming.sha256] =
          _laterEntry(existing, incoming) ? incoming : existing;
    }
    final byPair = <String, SharedModelLease>{
      for (final lease in leases)
        '${lease.package}|${lease.file}': lease,
    };
    for (final incoming in other.leases) {
      final key = '${incoming.package}|${incoming.file}';
      final existing = byPair[key];
      if (existing == null ||
          incoming.lastOpen.isAfter(existing.lastOpen)) {
        byPair[key] = incoming;
      }
    }
    return SharedGgufIndex(
      version: 1,
      updatedAt: DateTime.now().toUtc(),
      updatedBy: updatedBy,
      models: bySha.values.toList(),
      leases: byPair.values.toList(),
    );
  }

  /// True when [incoming] supersedes [existing] under the merge rule.
  static bool _laterEntry(SharedIndexEntry existing, SharedIndexEntry incoming) {
    final existingVerified =
        existing.verifiedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final incomingVerified =
        incoming.verifiedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    if (incomingVerified.isAfter(existingVerified)) return true;
    if (existingVerified.isAfter(incomingVerified)) return false;
    final existingAdded =
        existing.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final incomingAdded =
        incoming.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    // A tie on both timestamps is last-writer-wins: the incoming entry.
    return !incomingAdded.isBefore(existingAdded);
  }

  /// Serializes to the spec §4 shape.
  String toJsonString() {
    final map = <String, dynamic>{
      'version': 1,
      'updated_at':
          (updatedAt ?? DateTime.now().toUtc()).toIso8601String(),
      'updated_by': updatedBy,
      'models': models.map((entry) => entry.toJson()).toList(),
    };
    // Leases are additive (D13): old clients ignore the field, and an
    // empty lease list is omitted so the file keeps its old shape until
    // a model is actually opened.
    if (leases.isNotEmpty) {
      map['leases'] = leases.map((lease) => lease.toJson()).toList();
    }
    return jsonEncode(map);
  }
}
