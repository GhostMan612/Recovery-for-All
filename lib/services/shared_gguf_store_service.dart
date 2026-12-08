// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/shared_gguf_store_service.dart
//
// Shared GGUF model store (spec §2–§10): one `.Sovereign_GGUFs` folder,
// picked once through the SAF tree picker, shared by every Sovereign app
// on the phone. Owns the grant state, the scanner, the `models.json`
// index, the suggester wiring, the shared-folder downloader, the fd
// loader helpers, and the one-time legacy migration.
//
// SAF only (spec D3): no MANAGE_EXTERNAL_STORAGE, no Android/data
// sharing. The shared folder is untrusted (D4): SHA-256 is verified
// before first load, always; the index is advisory only.
//
// Grant loss is fail-closed: after setup, a lost grant re-prompts. It
// never silently falls back to an app-private download. The legacy
// app-private path is used only when the user has never set the shared
// folder up.
//
// Hardened global path (adopted 7 Dec 2026, spec D9–D13):
//   D9  the tree picker opens at the canonical `Documents/.Sovereign_GGUFs`
//       folder (a display hint only — the Kotlin side passes
//       `EXTRA_INITIAL_URI`);
//   D10 the folder is resolved by its stored document ID, falling back to
//       the name lookup + adopt, so a rename does not orphan the models;
//   D11 on startup, a stored tree URI that is gone is recovered from the
//       OS-persisted grant list when the grant still lists the folder,
//       instead of re-prompting;
//   D12 single-writer convention — the app that downloads (or migrates) a
//       model writes its index entry; every other app merges on read.
//       There is no cross-process lock in the SAF API, so two apps
//       writing at once is last-writer-wins on `verified_at`; the index
//       is advisory and `rebuildIndexFromScan()` rebuilds it from the
//       folder, so a lost entry is metadata, never a lost model;
//   D13 deletion guard — a lease in `models.json` is written on every
//       model open (one per package + file); a live lease blocks deletion
//       until the user confirms a prompt naming the file and the leasing
//       app; a lease is stale after 30 days without an open; deleting the
//       only copy of a catalog entry needs explicit confirmation naming
//       the file.
//   D14 missing-model scan + free-space gate — the scanner diffs the
//       catalog against the folder inventory and lists missing catalog
//       models (absent, or wrong size/hash) with fit info and a download
//       button each; a download needs 2× the model size free (temp +
//       copy) and is blocked with the needed/available space named.
//
// The native side is `SharedGgufStoreChannel.kt`, following the
// `STEP_COUNTER_CHANNEL` MethodChannel pattern in MainActivity.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'gguf_fit.dart';
import 'gguf_header.dart';
import 'gguf_model_service.dart';
import 'hardware_tier_service.dart';
import 'heavy_op_guard.dart';
import 'shared_gguf_index.dart';
import 'shared_gguf_models.dart';

/// The shared folder was never set up on this install.
class SharedGgufNotSetup implements Exception {
  const SharedGgufNotSetup([this.message = 'Shared model folder not set up']);
  final String message;
  @override
  String toString() => 'SharedGgufNotSetup: $message';
}

/// The persisted SAF grant is gone (revoked, or app data cleared).
/// The UI re-prompts with the same setup flow — never silently falls back.
class SharedGgufGrantLost implements Exception {
  const SharedGgufGrantLost([this.message = 'Shared folder grant lost']);
  final String message;
  @override
  String toString() => 'SharedGgufGrantLost: $message';
}

/// A channel / I/O failure that is neither a lost grant nor a missing setup.
class SharedGgufIoError implements Exception {
  const SharedGgufIoError(this.message);
  final String message;
  @override
  String toString() => 'SharedGgufIoError: $message';
}

/// The native channel is absent (non-Android platform, or host tests
/// without a mock handler). The store is Android-only.
class SharedGgufUnavailable implements Exception {
  const SharedGgufUnavailable();
  @override
  String toString() => 'SharedGgufUnavailable: no native SAF channel';
}

/// Outcome of a guarded shared-model delete attempt (spec D13).
enum SharedDeleteResult {
  /// The file was deleted (its leases and index entry removed with it).
  deleted,

  /// A live lease blocks deletion; [SharedDeleteAttempt.leasingPackage]
  /// names the app holding it. The UI prompts naming the file and the
  /// package; retrying with `userConfirmed: true` deletes anyway.
  blockedByLease,

  /// The file is the only copy of its catalog entry; the UI confirms
  /// naming the file, then retries with `userConfirmed: true`.
  needsConfirmation,

  /// No such file in the shared folder.
  notFound,

  /// The delete itself failed (I/O). Nothing was deleted.
  failed,
}

/// One guarded delete attempt: the outcome plus, when blocked, the
/// leasing app's package for the prompt.
class SharedDeleteAttempt {
  const SharedDeleteAttempt(this.result, {this.leasingPackage});
  final SharedDeleteResult result;

  /// The package holding the live lease, when [result] is
  /// [SharedDeleteResult.blockedByLease].
  final String? leasingPackage;
}

/// Guard state for a shared file (spec D13), for the UI prompt.
class SharedDeleteGuard {
  const SharedDeleteGuard({
    required this.blockedByLease,
    required this.leasingPackage,
    required this.onlyCopy,
  });

  /// True when a live (opened within [SharedGgufStoreService.leaseStaleAfter])
  /// lease blocks deletion.
  final bool blockedByLease;

  /// The package holding the live lease, when [blockedByLease].
  final String? leasingPackage;

  /// True when the file is the only copy of its catalog entry in the
  /// folder (same sha256 appearing once; an unknown sha256 counts as
  /// only-copy).
  final bool onlyCopy;
}

/// Why a catalog model counts as missing from the shared folder (D14).
enum SharedMissingReason {
  /// No file matches the catalog entry.
  absent,

  /// A matching file exists but its size differs from the catalog.
  wrongSize,

  /// A matching file exists but its SHA-256 differs from the catalog.
  wrongHash,
}

/// One catalog model missing from the shared folder (spec D14).
class SharedMissingModel {
  const SharedMissingModel({
    required this.model,
    required this.reason,
    required this.estimatedRamGb,
    required this.fitsDevice,
    required this.isRecommended,
  });

  /// The catalog entry.
  final GgufModelInfo model;

  /// Why it counts as missing.
  final SharedMissingReason reason;

  /// Estimated RAM at load, in GB (from [GgufFit]).
  final double estimatedRamGb;

  /// True when the model fits this device (fit math, not a guarantee).
  final bool fitsDevice;

  /// True when this model is the suggester's current recommendation.
  final bool isRecommended;
}

class SharedGgufStoreService {
  static const String channelName = 'com.recoveryforall/shared_gguf_store';

  /// Exact folder name (spec D1), decided by Glenn — do not rename.
  static const String storeFolderName = '.Sovereign_GGUFs';

  static const String indexFileName = 'models.json';

  /// Package recorded as `added_by` on index entries this app writes.
  static const String packageName = 'com.recoveryforall';

  // SharedPreferences keys. The `gguf_` prefix keeps them visible to the
  // invariant-3 gate (tools/verify_invariants.py REQUIRED_KEYS).
  static const String keyTreeUri = 'gguf_shared_tree_uri_v1';
  static const String keySetup = 'gguf_shared_setup_v1';
  static const String keyMigrated = 'gguf_shared_migrated_v1';
  static const String keyDeclinedVersion = 'gguf_shared_migrate_declined_v1';

  /// D10: the `.Sovereign_GGUFs` folder's document ID, stored at setup
  /// and adopted on the next grant check, so the folder is resolved by
  /// ID rather than by name.
  static const String keyFolderDocId = 'gguf_shared_folder_doc_id_v1';

  /// D13 stale-lease window (spec value, decided by Glenn 7 Dec 2026):
  /// a lease is stale when the model has not been opened in 30 days. A
  /// stale lease does not block deletion, and the deleting app removes
  /// the stale lease entry when it deletes the file.
  static const Duration leaseStaleAfter = Duration(days: 30);

  /// Header bytes read per file during a scan (spec §5).
  static const int headerBytesToRead = 1024 * 1024;

  static final SharedGgufStoreService _instance =
      SharedGgufStoreService._();
  factory SharedGgufStoreService() => _instance;
  SharedGgufStoreService._();

  static const MethodChannel _channel = MethodChannel(channelName);

  SharedFolderInfo? _folderInfo;
  List<SharedModelInfo>? _lastScan;
  SharedGgufIndex? _lastIndex;
  String? _appVersion;

  /// Test-only reset: clears cached folder/scan state between cases.
  @visibleForTesting
  void resetForTest() {
    _folderInfo = null;
    _lastScan = null;
    _lastIndex = null;
    _appVersion = null;
  }

  // ---- grant state ----

  /// True when the shared folder is set up (a tree URI is stored).
  Future<bool> isSetup() async {
    final prefs = SharedPreferencesAsync();
    final setup = await prefs.getBool(keySetup) ?? false;
    final treeUri = await prefs.getString(keyTreeUri);
    return setup && treeUri != null && treeUri.isNotEmpty;
  }

  /// True when the user completed setup at least once — even if the
  /// grant has since been lost. Distinguishes "never set up" (legacy
  /// downloads still allowed) from "grant lost" (re-prompt, never
  /// silently download privately).
  Future<bool> wasSetup() async {
    final prefs = SharedPreferencesAsync();
    return await prefs.getBool(keySetup) ?? false;
  }

  Future<String?> _storedTreeUri() async {
    final prefs = SharedPreferencesAsync();
    return await prefs.getString(keyTreeUri);
  }

  /// True when a stored grant exists and the OS still honors it.
  /// D11: when the stored tree URI no longer checks out, the OS-side
  /// persisted grant may still list the folder (e.g. app data was
  /// cleared) — recover it instead of re-prompting. Re-prompt only when
  /// no persisted grant exists.
  Future<bool> hasGrant() async {
    final treeUri = await _storedTreeUri();
    if (treeUri != null && treeUri.isNotEmpty) {
      try {
        final granted =
            await _invoke('checkGrant', {'treeUri': treeUri}) as bool?;
        if (granted == true) return true;
      } on SharedGgufUnavailable {
        return false;
      } catch (_) {
        // Fall through to grant recovery below.
      }
    }
    return _tryRecoverGrant();
  }

  /// D11 grant-recovery: walk the OS-persisted grants and recover the
  /// first whose tree actually contains a `.Sovereign_GGUFs` folder
  /// (verified via the folder resolution, never by name alone) — then
  /// re-store the tree URI and proceed. Returns false when no persisted
  /// grant holds the folder. Never throws. Only ever adopts a tree that
  /// contains the shared folder; an unrelated persisted tree is never
  /// adopted, and no app-private fallback is involved.
  Future<bool> _tryRecoverGrant() async {
    try {
      final grants = await _invoke('listPersistedGrants');
      if (grants is! List) return false;
      final prefs = SharedPreferencesAsync();
      final storedDocId = await prefs.getString(keyFolderDocId);
      for (final raw in grants) {
        if (raw is! Map) continue;
        if (raw['read'] != true || raw['write'] != true) continue;
        final uri = raw['uri'] as String?;
        if (uri == null || uri.isEmpty) continue;
        final folder = await _resolveStoreFolder(uri, storedDocId);
        if (folder == null) continue;
        await prefs.setString(keyTreeUri, uri);
        await prefs.setBool(keySetup, true);
        final docId = folder['folderDocId'] as String?;
        if (docId != null && docId.isNotEmpty) {
          await prefs.setString(keyFolderDocId, docId);
        }
        _folderInfo = SharedFolderInfo(
          treeUri: folder['treeUri'] as String? ?? uri,
          folderUri: folder['folderUri'] as String? ?? '',
          parentName: folder['parentName'] as String? ?? 'Documents',
        );
        debugPrint('[gguf-shared] grant recovered from persisted grants');
        return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  /// Read-only D10 folder resolution (no creation): the folder info for
  /// the `.Sovereign_GGUFs` folder inside [treeUri], or null when the
  /// tree does not contain it. Never throws.
  Future<Map<Object?, Object?>?> _resolveStoreFolder(
    String treeUri,
    String? folderDocId,
  ) async {
    try {
      final result = await _invoke('resolveStoreFolder', {
        'treeUri': treeUri,
        if (folderDocId != null && folderDocId.isNotEmpty)
          'folderDocId': folderDocId,
      });
      if (result is Map<Object?, Object?>) return result;
      return null;
    } catch (_) {
      return null;
    }
  }

  /// True when setup completed but the grant is gone — the settings UI
  /// shows the reconnect prompt.
  Future<bool> isGrantLost() async {
    if (!await wasSetup()) return false;
    return !(await hasGrant());
  }

  // ---- setup flow (spec §10) ----

  /// Runs the first-run flow: system folder picker → persist the grant
  /// → create/adopt `.Sovereign_GGUFs` → store the tree URI. Returns
  /// the folder info, or null when the user cancels the picker.
  Future<SharedFolderInfo?> pickAndSetupFolder() async {
    final picked = await _invoke('pickTree') as String?;
    if (picked == null || picked.isEmpty) return null; // user cancelled
    final folder = await _ensureStoreFolder(picked);
    final prefs = SharedPreferencesAsync();
    await prefs.setString(keyTreeUri, picked);
    await prefs.setBool(keySetup, true);
    _folderInfo = folder;
    debugPrint('[gguf-shared] folder set up: ${folder.parentName}/$storeFolderName');
    return folder;
  }

  /// The folder in use, creating/adopting `.Sovereign_GGUFs` under the
  /// stored parent when needed. Throws [SharedGgufNotSetup] before setup
  /// and [SharedGgufGrantLost] when the grant is gone.
  Future<SharedFolderInfo> getFolderInfo() async {
    final cached = _folderInfo;
    if (cached != null) return cached;
    final treeUri = await _storedTreeUri();
    if (treeUri == null || treeUri.isEmpty) {
      throw const SharedGgufNotSetup();
    }
    final folder = await _ensureStoreFolder(treeUri);
    _folderInfo = folder;
    return folder;
  }

  Future<SharedFolderInfo> _ensureStoreFolder(String treeUri) async {
    final prefs = SharedPreferencesAsync();
    // D10: resolve by the stored document ID when one exists; the
    // channel falls back to the name lookup + adopt when the ID no
    // longer resolves, and returns the fresh ID to store.
    final folderDocId = await prefs.getString(keyFolderDocId);
    final result = await _invoke('ensureStoreFolder', {
      'treeUri': treeUri,
      if (folderDocId != null && folderDocId.isNotEmpty)
        'folderDocId': folderDocId,
    }) as Map<Object?, Object?>?;
    if (result == null) {
      throw const SharedGgufIoError('ensureStoreFolder returned nothing');
    }
    final returnedDocId = result['folderDocId'] as String?;
    if (returnedDocId != null && returnedDocId.isNotEmpty) {
      await prefs.setString(keyFolderDocId, returnedDocId);
    }
    return SharedFolderInfo(
      treeUri: result['treeUri'] as String? ?? treeUri,
      folderUri: result['folderUri'] as String? ?? '',
      parentName: result['parentName'] as String? ?? 'Documents',
    );
  }

  // ---- scanner (spec §5) ----

  /// Last scan result, or null when no scan has run yet.
  List<SharedModelInfo>? get lastScan => _lastScan;

  /// Enumerates `*.gguf` in the shared folder with header facts,
  /// index cross-checks, and stream-hashes for files the index does not
  /// cover (the hash is then cached in the index with `verified_at`).
  /// Unparseable files are returned with `recognized: false` and are
  /// never suggested or loaded.
  Future<List<SharedModelInfo>> scan() async {
    final folder = await getFolderInfo();
    var index = await _readIndex(folder.folderUri);
    final rawFiles = await _listFiles(folder.folderUri);
    final results = <SharedModelInfo>[];
    var indexChanged = false;

    for (final raw in rawFiles) {
      final name = raw['name'] as String? ?? '';
      if (!name.toLowerCase().endsWith('.gguf')) continue;
      final uri = raw['uri'] as String? ?? '';
      if (uri.isEmpty) continue;
      final bytes = raw['sizeBytes'] is num
          ? (raw['sizeBytes'] as num).toInt()
          : null;
      // `DocumentFile.lastModified()` returns 0 when the provider does
      // not know the mtime — that is "unknown", not the epoch.
      final lastModifiedMs = raw['lastModified'] is num
          ? (raw['lastModified'] as num).toInt()
          : null;
      final lastModified = lastModifiedMs != null && lastModifiedMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(lastModifiedMs, isUtc: true)
          : null;
      final entry = index.entryForFile(name);

      GgufHeader? header;
      try {
        final headerBytes = await _readHeaderBytes(uri);
        header = GgufHeaderParser.tryParse(headerBytes);
      } on SharedGgufGrantLost {
        rethrow;
      } catch (_) {
        header = null;
      }

      if (header == null) {
        // Unparseable: listed as unrecognized, never suggested or loaded.
        results.add(
          SharedModelInfo(
            file: name,
            uri: uri,
            recognized: false,
            bytes: bytes,
            sha256: entry?.sha256,
            lastModified: lastModified,
            verified: entry != null,
            source: entry != null
                ? SharedModelSource.indexOnly
                : SharedModelSource.headerOnly,
          ),
        );
        continue;
      }

      String? sha256 = entry?.sha256;
      var verified = entry != null;
      if (sha256 == null) {
        // No index entry: stream-hash (a 1–2 GB first-scan cost the spec
        // accepts) and cache the result in the index.
        try {
          sha256 = await _sha256File(uri);
          verified = true;
          index = index.merge(
            SharedGgufIndex(models: [
              SharedIndexEntry(
                file: name,
                sha256: sha256,
                name: header.name,
                quant: header.quant,
                paramsB: header.paramsB,
                bytes: bytes,
                addedBy: packageName,
                addedAt: DateTime.now().toUtc(),
                verifiedAt: DateTime.now().toUtc(),
              ),
            ]),
            updatedBy: packageName,
          );
          indexChanged = true;
        } catch (_) {
          verified = false;
        }
      }

      // Parameter count: header tensor sum first, then index, then the
      // catalog value for a hash match — recording which source was used.
      double? paramsB = header.paramsB;
      String? paramsSource = header.paramsB != null ? 'header' : null;
      final catalogMatch =
          sha256 == null ? null : _catalogBySha(sha256);
      if (paramsB == null && entry?.paramsB != null) {
        paramsB = entry!.paramsB;
        paramsSource = 'index';
      }
      if (paramsB == null && catalogMatch?.paramsB != null) {
        paramsB = catalogMatch!.paramsB;
        paramsSource = 'catalog';
      }

      results.add(
        SharedModelInfo(
          file: name,
          uri: uri,
          recognized: true,
          name: header.name ?? entry?.name ?? name,
          architecture: header.architecture,
          quant: header.quant ??
              entry?.quant ??
              catalogMatch?.quantization,
          paramsB: paramsB,
          paramsSource: paramsSource,
          bytes: bytes,
          sha256: sha256,
          lastModified: lastModified,
          verified: verified,
          source: entry != null
              ? SharedModelSource.both
              : SharedModelSource.headerOnly,
        ),
      );
    }

    if (indexChanged) {
      await _writeIndex(folder.folderUri, index);
    }
    _lastScan = results;
    _lastIndex = index;
    return results;
  }

  /// D12 rescan-rebuild: rebuilds `models.json` from a fresh folder
  /// scan. Verified entries whose hash still matches the scanned file
  /// are preserved verbatim (same `added_by` / `added_at` /
  /// `verified_at`); entries for files no longer in the folder, or whose
  /// hash no longer matches, are dropped; files the scan newly verifies
  /// gain a fresh entry. D13 leases on files still in the folder are
  /// carried over; leases on deleted files go with the file. A lost
  /// entry is metadata, never a lost model — the files themselves are
  /// untouched. Wired to the Settings "Rescan" action.
  Future<SharedGgufIndex> rebuildIndexFromScan() async {
    final folder = await getFolderInfo();
    final models = await scan();
    final old = _lastIndex ?? await _readIndex(folder.folderUri);
    final now = DateTime.now().toUtc();
    final rebuilt = <SharedIndexEntry>[];
    final keptLeases = <SharedModelLease>[];
    for (final model in models) {
      if (!model.recognized || !model.verified) continue;
      final sha = model.sha256;
      if (sha == null) continue;
      final kept = old.entryForFile(model.file);
      if (kept != null && kept.sha256 == sha) {
        rebuilt.add(kept);
      } else {
        rebuilt.add(
          SharedIndexEntry(
            file: model.file,
            sha256: sha,
            name: model.name,
            quant: model.quant,
            paramsB: model.paramsB,
            bytes: model.bytes,
            addedBy: packageName,
            addedAt: now,
            verifiedAt: now,
          ),
        );
      }
      keptLeases.addAll(old.leasesForFile(model.file));
    }
    final index = SharedGgufIndex(
      models: rebuilt,
      leases: keptLeases,
      updatedBy: packageName,
      updatedAt: now,
    );
    await _writeIndex(folder.folderUri, index);
    _lastIndex = index;
    return index;
  }

  // ---- suggester (spec §6) ----

  /// Device-fit suggestion over the last scan (scans first when empty).
  /// Never auto-downloads — the caller shows it and the user taps.
  Future<GgufSuggestion> suggest() async {
    await HardwareTierService.initialize();
    var totalRamGb = HardwareTierService.totalRamGb;
    if (totalRamGb <= 0) {
      // Host tests / non-Android dev machines: mirror
      // GgufModelService's non-Android high-tier assumption.
      totalRamGb = 8.0;
    }
    final device = GgufDeviceProfile(totalRamGb: totalRamGb);
    final present = _lastScan ??
        (await isSetup() ? await scan() : <SharedModelInfo>[]);
    return GgufFit.suggest(
      present: present,
      catalog: GgufModelService.catalog,
      device: device,
    );
  }

  // ---- downloads (spec §7) ----

  /// D14 missing-model scan: diffs the catalog against the shared-folder
  /// inventory (last scan + index) and lists catalog models that are
  /// absent, or present with the wrong size/hash (which counts as
  /// missing), with fit info from [GgufFit] and the suggester's
  /// recommendation flagged when it is missing. A catalog model counts
  /// as present only when a scanned file matches by SHA-256 (or the
  /// file is the one this model downloads as — the Hugging Face basename,
  /// or the `<id>.gguf` name of a migrated legacy file) AND the size
  /// matches the catalog `fileSizeBytes` where known. Lists only — downloads use the existing D6 flow and
  /// never start without a tap.
  Future<List<SharedMissingModel>> missingCatalogModels() async {
    await HardwareTierService.initialize();
    var totalRamGb = HardwareTierService.totalRamGb;
    if (totalRamGb <= 0) {
      // Host tests / non-Android dev machines: mirror
      // GgufModelService's non-Android high-tier assumption.
      totalRamGb = 8.0;
    }
    final device = GgufDeviceProfile(totalRamGb: totalRamGb);
    final present = _lastScan ??
        (await isSetup() ? await scan() : <SharedModelInfo>[]);
    final suggestion = GgufFit.suggest(
      present: present,
      catalog: GgufModelService.catalog,
      device: device,
    );
    final missing = <SharedMissingModel>[];
    for (final model in GgufModelService.catalog) {
      SharedModelInfo? match;
      if (model.sha256Hex != null) {
        for (final m in present) {
          if (m.recognized && m.sha256 == model.sha256Hex) {
            match = m;
            break;
          }
        }
      }
      if (match == null) {
        // The file this catalog model downloads as (the Hugging Face
        // basename, or the `<id>.gguf` name of a migrated legacy file):
        // a file under that name with the wrong hash is the model with
        // a wrong hash, not an absent model.
        final expectedName = sharedFileNameFor(model);
        for (final m in present) {
          if (m.recognized &&
              (m.file == expectedName || m.file == '${model.id}.gguf')) {
            match = m;
            break;
          }
        }
      }
      final paramsB = model.paramsB;
      final estimatedRam = paramsB == null
          ? 0.0
          : GgufFit.estimateRamGb(
              paramsB: paramsB,
              quant: model.quantization,
            );
      final fits = paramsB != null &&
          GgufFit.fits(
            paramsB: paramsB,
            quant: model.quantization,
            device: device,
          );
      final isRecommended =
          suggestion.source == GgufSuggestionSource.catalog &&
              suggestion.catalogModelId == model.id;
      if (match == null) {
        missing.add(
          SharedMissingModel(
            model: model,
            reason: SharedMissingReason.absent,
            estimatedRamGb: estimatedRam,
            fitsDevice: fits,
            isRecommended: isRecommended,
          ),
        );
        continue;
      }
      if (match.bytes != null && match.bytes != model.fileSizeBytes) {
        missing.add(
          SharedMissingModel(
            model: model,
            reason: SharedMissingReason.wrongSize,
            estimatedRamGb: estimatedRam,
            fitsDevice: fits,
            isRecommended: isRecommended,
          ),
        );
        continue;
      }
      if (model.sha256Hex != null &&
          match.sha256 != null &&
          match.sha256 != model.sha256Hex) {
        missing.add(
          SharedMissingModel(
            model: model,
            reason: SharedMissingReason.wrongHash,
            estimatedRamGb: estimatedRam,
            fitsDevice: fits,
            isRecommended: isRecommended,
          ),
        );
        continue;
      }
      // Present and correct — not missing.
    }
    return missing;
  }

  /// Download router: shared folder when set up (grant required),
  /// legacy app-private path only when the user never set the shared
  /// folder up. A lost grant returns false with [GgufModelService]
  /// .lastDownloadError set — it never silently downloads privately.
  Future<bool> downloadModel(
    GgufModelInfo model, {
    void Function(int downloaded, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (await isSetup()) {
      if (!await hasGrant()) {
        GgufModelService.lastDownloadError =
            'Shared model folder is no longer connected. Reconnect it in '
            'Settings → Deeper Chat → Shared model folder, then retry.';
        debugPrint('[gguf-shared] download refused: grant lost');
        return false;
      }
      return downloadModelToShared(
        model,
        onProgress: onProgress,
        isCancelled: isCancelled,
      );
    }
    return GgufModelService().downloadModel(
      model,
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
  }

  /// Downloads a catalog model into the shared folder: stream to a cache
  /// `.tmp`, verify SHA-256, copy in via ContentResolver, delete the
  /// cache copy, append the index entry. A tampered download is rejected
  /// with no file left behind; a cancelled one leaves no partial file
  /// in the shared folder.
  ///
  /// Wrapped in the [HeavyOpGuard] single slot (same as
  /// `GgufModelService.downloadModel`): a shared download must not
  /// rewrite a file while inference is loading it, and a second
  /// download while one is in flight is refused instead of opening a
  /// second writer. The router calls exactly one guarded download, so
  /// the slot is acquired once per transfer (no nesting).
  Future<bool> downloadModelToShared(
    GgufModelInfo model, {
    void Function(int downloaded, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    try {
      return await HeavyOpGuard.shared.runExclusive<bool>(
        'gguf-download',
        (guardToken) => _downloadModelToSharedGuarded(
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
      debugPrint('[gguf-shared] shared download rejected: $e');
      GgufModelService.lastDownloadError = e.toString();
      return false;
    }
  }

  /// The transfer itself, behind the [HeavyOpGuard] slot claimed by
  /// [downloadModelToShared].
  Future<bool> _downloadModelToSharedGuarded(
    GgufModelInfo model, {
    void Function(int downloaded, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    // D6/D14 free-space gate, before the temp file is created: the
    // download streams to the cache and then copies into the shared
    // folder, so it needs 2× the model size free. Blocked with the
    // existing `lastDownloadError` mechanism so the UI surfaces it.
    final blockMessage = await freeSpaceBlockMessage(model);
    if (blockMessage != null) {
      GgufModelService.lastDownloadError = blockMessage;
      debugPrint('[gguf-shared] download refused: $blockMessage');
      return false;
    }
    final folder = await getFolderInfo();
    final tmpDir = await getTemporaryDirectory();
    final tmpFile = File(p.join(tmpDir.path, 'gguf_shared_${model.id}.tmp'));
    try {
      if (tmpFile.existsSync()) await tmpFile.delete();
      final ok = await GgufModelService().downloadAndVerifyToTemp(
        model,
        tmpFile,
        onProgress: onProgress,
        isCancelled: isCancelled,
      );
      if (!ok) return false;

      final fileName = sharedFileNameFor(model);
      await _invoke('copyIntoStore', {
        'folderUri': folder.folderUri,
        'fileName': fileName,
        'sourcePath': tmpFile.path,
      });

      final now = DateTime.now().toUtc();
      final entry = SharedIndexEntry(
        file: fileName,
        sha256: model.sha256Hex!,
        name: model.name,
        sourceUrl: model.downloadUrl,
        paramsB: model.paramsB,
        quant: model.quantization,
        bytes: model.fileSizeBytes,
        addedBy: packageName,
        addedAt: now,
        verifiedAt: now,
      );
      var index = await _readIndex(folder.folderUri);
      index = index.merge(
        SharedGgufIndex(models: [entry]),
        updatedBy: packageName,
      );
      await _writeIndex(folder.folderUri, index);

      // Keep the legacy downloaded set in sync so the settings list and
      // the chatbot's availability check see the shared download.
      await GgufModelService().markModelDownloaded(model.id);
      _lastScan = null;
      debugPrint('[gguf-shared] downloaded ${model.id} into shared folder');
      return true;
    } catch (e) {
      debugPrint('[gguf-shared] shared download failed: $e');
      GgufModelService.lastDownloadError = e.toString();
      return false;
    } finally {
      if (tmpFile.existsSync()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
    }
  }

  /// D6/D14 free-space gate: a download needs [freeSpaceMultiplier]×
  /// the model size free (temp download + copy into the shared folder).
  /// Spec value — Glenn can change the 2× number; do not change it in
  /// a PR. Returns the block message naming the space needed and the
  /// space available, or null when the download may proceed (enough
  /// space, or the size/space could not be read — a failed stat must not
  /// brick downloads).
  static const int freeSpaceMultiplier = 2;

  @visibleForTesting
  Future<String?> freeSpaceBlockMessage(GgufModelInfo model) async {
    final free = await _freeSpaceBytes();
    if (free == null) return null;
    final needed = model.fileSizeBytes * freeSpaceMultiplier;
    if (free >= needed) return null;
    return 'Not enough free space to download ${model.name}: needs '
        '${_formatBytes(needed)} free (${_formatBytes(model.fileSizeBytes)} '
        '× $freeSpaceMultiplier for the download + copy), but only '
        '${_formatBytes(free)} is available.';
  }

  /// Free bytes on the binding volume for a download, or null when it
  /// cannot be read. The channel returns the smaller of the temp-dir and
  /// shared-folder volumes when they differ.
  Future<int?> _freeSpaceBytes() async {
    try {
      final free = await _invoke('freeSpaceBytes');
      if (free is int && free >= 0) return free;
      return null;
    } catch (_) {
      return null;
    }
  }

  static String _formatBytes(int bytes) {
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
    if (bytes >= mb) return '${(bytes / mb).round()} MB';
    return '$bytes B';
  }

  /// Shared-folder filename for a catalog model: the Hugging Face
  /// basename from its download URL (e.g. `Qwen3.5-0.8B-Q4_K_M.gguf`).
  @visibleForTesting
  static String sharedFileNameFor(GgufModelInfo model) {
    final segments = Uri.parse(model.downloadUrl).pathSegments;
    final last = segments.isEmpty ? '' : segments.last;
    if (last.isEmpty || last.contains('/') || last.contains('\\')) {
      return '${model.id}.gguf';
    }
    return last;
  }

  // ---- availability + fd loading (spec §8) ----

  /// True when [modelId] is usable from anywhere: a verified shared
  /// file (by catalog SHA-256, or the migrated `<id>.gguf` name) or the
  /// legacy app-private download. A lost grant falls through to the
  /// legacy check instead of throwing.
  ///
  /// Answered once per model id, not once per location: the shared
  /// scan is reduced to catalog ids by [modelIdsInScan] (PocketPal
  /// dedup rule — a kept download suppresses the stub for the same
  /// id), then the legacy set answers for anything the scan did not.
  Future<bool> isModelAvailable(String modelId) async {
    if (await isSetup()) {
      try {
        final models = _lastScan ?? await scan();
        if (modelIdsInScan(models).contains(modelId)) return true;
      } on SharedGgufGrantLost {
        // Grant lost: the shared folder cannot answer — fall through.
      } catch (_) {}
    }
    return GgufModelService().isModelDownloaded(modelId);
  }

  /// mtime of the shared file matching [modelId] (by catalog SHA-256 or
  /// the `<id>.gguf` name), from the last scan — null when the store is
  /// not set up, no scan has run, no file matches, or the grant is gone.
  /// Scans only when the cached scan was invalidated (a download or a
  /// migration nulls it), so the chatbot's per-message fingerprint read
  /// costs no I/O in the steady state and one cheap index-covered scan
  /// right after a re-download — exactly when the mtime matters. Never
  /// throws.
  Future<DateTime?> sharedModelModified(String modelId) async {
    try {
      if (!await isSetup()) return null;
      final models = _lastScan ?? await scan();
      final catalogModel = _catalogById(modelId);
      for (final m in models) {
        if (!m.recognized) continue;
        if (catalogModel?.sha256Hex != null &&
            m.sha256 == catalogModel!.sha256Hex) {
          return m.lastModified;
        }
        if (m.file == '$modelId.gguf') return m.lastModified;
      }
    } on SharedGgufGrantLost {
      return null;
    } catch (_) {
      return null;
    }
    return null;
  }

  // ---- model-id dedup (REA steal #7, PocketPal AI, MIT) ----
  //
  // Adapted from PocketPal AI (MIT License; Copyright (c) 2024 Asghar
  // Ghorbani) — src/store/ModelStore.ts (download dedup by model id):
  // PocketPal dedups its model list by the full model id
  // (author/repo/filename) so a kept download suppresses the stub for
  // the same id (no duplicate card, no re-download). Here the same rule
  // is keyed on the catalog model id: a scanned shared file resolves
  // to a catalog id by SHA-256 (primary — shared files keep the HF
  // basename) or by the legacy `<id>.gguf` filename, so one model id
  // yields one available record no matter which location holds it.
  //
  /// Catalog model ids present in a scan result: one id per model, no
  /// matter how many locations hold it. Only recognized + verified
  /// files count — an unparseable or unverified file is never an
  /// available model (same bar as [isModelAvailable]).
  static Set<String> modelIdsInScan(List<SharedModelInfo> scanned) {
    final ids = <String>{};
    for (final catalogModel in GgufModelService.catalog) {
      for (final scannedModel in scanned) {
        if (!scannedModel.recognized || !scannedModel.verified) continue;
        final bySha = catalogModel.sha256Hex != null &&
            scannedModel.sha256 == catalogModel.sha256Hex;
        final byLegacyName =
            scannedModel.file == '${catalogModel.id}.gguf';
        if (bySha || byLegacyName) {
          ids.add(catalogModel.id);
          break;
        }
      }
    }
    return ids;
  }

  /// Resolves a catalog model to an open fd path for the loader, or null
  /// when no shared file matches. Verifies SHA-256 before first load
  /// (spec D4 / §8): an index entry that already marks the file verified
  /// (with a matching catalog hash) is trusted; otherwise the file is
  /// stream-hashed and the index is updated on a match. A mismatch is
  /// refused — never loaded anyway.
  ///
  /// The caller owns the returned handle: close it with [closeModelFd]
  /// when the model is unloaded, or the fd leaks for the process life.
  Future<SharedFdHandle?> resolveSharedFd(String modelId) async {
    if (!await isSetup()) return null;
    final catalogModel = _catalogById(modelId);
    if (catalogModel == null || catalogModel.sha256Hex == null) return null;
    final models = _lastScan ?? await scan();
    SharedModelInfo? match;
    for (final m in models) {
      if (!m.recognized) continue;
      if (m.sha256 == catalogModel.sha256Hex) {
        match = m;
        break;
      }
      if (m.file == '$modelId.gguf') match = m;
    }
    if (match == null) return null;

    final expected = catalogModel.sha256Hex!;
    final folder = await getFolderInfo();
    var index = _lastIndex ?? await _readIndex(folder.folderUri);
    final indexEntry = index.entryForFile(match.file);
    final indexVerified = indexEntry != null &&
        indexEntry.sha256 == expected &&
        indexEntry.verifiedAt != null;
    if (!indexVerified) {
      final actual = await _sha256File(match.uri);
      if (actual != expected) {
        debugPrint(
          '[gguf-shared] refusing ${match.file}: hash mismatch '
          '(expected $expected, got $actual)',
        );
        return null;
      }
      index = index.merge(
        SharedGgufIndex(models: [
          SharedIndexEntry(
            file: match.file,
            sha256: actual,
            name: match.name,
            quant: match.quant,
            paramsB: match.paramsB,
            bytes: match.bytes,
            addedBy: packageName,
            addedAt: DateTime.now().toUtc(),
            verifiedAt: DateTime.now().toUtc(),
          ),
        ]),
        updatedBy: packageName,
      );
      await _writeIndex(folder.folderUri, index);
      _lastIndex = index;
    }
    final handle = await _openFd(match.uri);
    // D13: the fd opened — refresh this app's lease on the file.
    // Best-effort; a failed lease write never fails the load.
    await _refreshLease(match.file);
    return handle;
  }

  /// Opens an fd for a scanned model (the `loadSharedModel` path in
  /// `GgufInferenceService`). A file whose hash is unknown to any
  /// catalog — no catalog entry and no index entry carries it — loads
  /// only after explicit user confirmation naming the file and its hash
  /// (spec §11); the caller passes [userConfirmedUnknownHash] after
  /// showing that confirmation. Returns null on refusal.
  Future<SharedFdHandle?> openModelFdFor(
    SharedModelInfo model, {
    bool userConfirmedUnknownHash = false,
  }) async {
    if (!model.recognized) return null;
    final sha256 = model.sha256;
    if (sha256 == null) {
      debugPrint('[gguf-shared] refusing ${model.file}: no hash to show');
      return null;
    }
    final known = _catalogBySha(sha256) != null ||
        (_lastIndex?.entryForSha(sha256) != null);
    if (!known && !userConfirmedUnknownHash) {
      debugPrint(
        '[gguf-shared] refusing ${model.file}: hash $sha256 is unknown '
        'to any catalog and the user has not confirmed it',
      );
      return null;
    }
    if (!model.verified) {
      final actual = await _sha256File(model.uri);
      if (actual != sha256) {
        debugPrint('[gguf-shared] refusing ${model.file}: hash mismatch');
        return null;
      }
    }
    final handle = await _openFd(model.uri);
    // D13: the fd opened — refresh this app's lease on the file.
    // Best-effort; a failed lease write never fails the load.
    await _refreshLease(model.file);
    return handle;
  }

  /// Closes an fd opened by [resolveSharedFd] / [openModelFdFor].
  /// Never throws — unload must not fail because the fd is already gone.
  Future<void> closeModelFd(SharedFdHandle handle) async {
    try {
      await _invoke('closeModelFd', {'handle': handle.handle});
    } catch (_) {}
  }

  Future<SharedFdHandle> _openFd(String uri) async {
    final result = await _invoke('openModelFd', {'uri': uri})
        as Map<Object?, Object?>?;
    if (result == null) {
      throw const SharedGgufIoError('openModelFd returned nothing');
    }
    return SharedFdHandle(
      handle: result['handle'] as String? ?? '',
      fdPath: result['path'] as String? ?? '',
    );
  }

  // ---- deletion guard (spec D13) ----

  /// Writes/refreshes this app's lease on [file] in `models.json` (one
  /// lease per package + file, stamped with the open time). Leases are
  /// written on model open ONLY — never on scan or download.
  /// Best-effort: a failed lease write must never fail a model load.
  Future<void> _refreshLease(String file) async {
    try {
      final folder = await getFolderInfo();
      var index = await _readIndex(folder.folderUri);
      index = index.withLease(
        SharedModelLease(
          package: packageName,
          file: file,
          lastOpen: DateTime.now().toUtc(),
        ),
        updatedBy: packageName,
      );
      await _writeIndex(folder.folderUri, index);
      _lastIndex = index;
    } catch (_) {
      debugPrint('[gguf-shared] lease refresh failed for $file');
    }
  }

  /// Checks whether the shared file [file] (bare filename) may be
  /// deleted. A live lease — any package having opened the file within
  /// [leaseStaleAfter] — blocks deletion; the UI prompts naming the file
  /// and the leasing package. [SharedDeleteGuard.onlyCopy] is true when
  /// the file is the only copy of its catalog entry in the folder (same
  /// sha256 appearing once); an unknown sha256 counts as only-copy. A
  /// missing or corrupt `leases` array parses as empty, so the guard
  /// degrades to the only-copy confirmation, never a failure. Runs a
  /// fresh scan so the only-copy count is current.
  Future<SharedDeleteGuard> checkDeleteSharedModel(String file) async {
    final models = await scan();
    final index = _lastIndex ?? SharedGgufIndex.empty();
    String? liveLeasePackage;
    final now = DateTime.now().toUtc();
    for (final lease in index.leasesForFile(file)) {
      if (now.difference(lease.lastOpen) < leaseStaleAfter) {
        liveLeasePackage = lease.package;
        break;
      }
    }
    SharedModelInfo? match;
    for (final m in models) {
      if (m.file == file) match = m;
    }
    var onlyCopy = true;
    final sha = match?.sha256;
    if (sha != null) {
      var copies = 0;
      for (final m in models) {
        if (m.sha256 == sha) copies++;
      }
      onlyCopy = copies <= 1;
    }
    return SharedDeleteGuard(
      blockedByLease: liveLeasePackage != null,
      leasingPackage: liveLeasePackage,
      onlyCopy: onlyCopy,
    );
  }

  /// Deletes the shared file [file] (bare filename) under the D13
  /// guard. Without [userConfirmed], a live lease returns
  /// [SharedDeleteResult.blockedByLease] (naming the leasing package)
  /// and an only-copy file returns [SharedDeleteResult.needsConfirmation];
  /// the UI prompts and retries with `userConfirmed: true`. A confirmed
  /// delete removes the file's leases — live ones confirmed past, and
  /// stale ones — and its index entry. The migration failure cleanup
  /// (`deleteStoreFile` on a just-created copy) does not go through
  /// here and needs no guard. Throws [SharedGgufGrantLost] when the
  /// grant is gone; other failures return
  /// [SharedDeleteResult.failed].
  Future<SharedDeleteAttempt> deleteSharedModel(
    String file, {
    bool userConfirmed = false,
  }) async {
    if (!_isBareFileName(file)) {
      return const SharedDeleteAttempt(SharedDeleteResult.failed);
    }
    final guard = await checkDeleteSharedModel(file);
    if (guard.blockedByLease && !userConfirmed) {
      return SharedDeleteAttempt(
        SharedDeleteResult.blockedByLease,
        leasingPackage: guard.leasingPackage,
      );
    }
    if (guard.onlyCopy && !userConfirmed) {
      return const SharedDeleteAttempt(SharedDeleteResult.needsConfirmation);
    }
    try {
      final folder = await getFolderInfo();
      final uri = await _storeFileUri(folder.folderUri, file);
      if (uri == null) {
        return const SharedDeleteAttempt(SharedDeleteResult.notFound);
      }
      await _invoke('deleteStoreFile', {'uri': uri});
      var index = _lastIndex ?? await _readIndex(folder.folderUri);
      index = index.withoutLeasesForFile(file, updatedBy: packageName);
      index = index.withoutFile(file, updatedBy: packageName);
      await _writeIndex(folder.folderUri, index);
      _lastIndex = index;
      _lastScan = null;
      return const SharedDeleteAttempt(SharedDeleteResult.deleted);
    } on SharedGgufGrantLost {
      rethrow;
    } catch (_) {
      return const SharedDeleteAttempt(SharedDeleteResult.failed);
    }
  }

  static bool _isBareFileName(String name) {
    if (name.isEmpty) return false;
    if (name == '.' || name == '..') return false;
    if (name.contains('/') || name.contains('\\')) return false;
    return true;
  }

  // ---- migration (spec §9) ----

  /// Legacy `.gguf` files still in the app-private models dir.
  Future<List<File>> listLegacyModelFiles() =>
      GgufModelService().listLegacyModelFiles();

  /// Legacy files not yet moved (a moved marker is kept per path, so a
  /// moved file is never re-prompted).
  Future<List<File>> pendingMigrationFiles() async {
    final moved = await _movedLegacyPaths();
    final all = await listLegacyModelFiles();
    return all.where((f) => !moved.contains(f.path)).toList();
  }

  /// True when the migration prompt should be shown: pending files exist
  /// and the user has not declined for the current app version. A decline
  /// asks again only on the next app update, not every launch.
  Future<bool> shouldPromptMigration() async {
    final pending = await pendingMigrationFiles();
    if (pending.isEmpty) return false;
    final declinedVersion = await _declinedVersion();
    if (declinedVersion == null) return true;
    return declinedVersion != await _currentAppVersion();
  }

  /// Records a migration decline for the current app version.
  Future<void> declineMigration() async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString(keyDeclinedVersion, await _currentAppVersion());
  }

  /// Moves one legacy model into the shared folder: copy + verify +
  /// delete original, with an index entry. A file whose hash is already
  /// in the folder is skipped (delete original, mark moved) — never
  /// re-downloaded, never duplicated. Returns false when the copy could
  /// not be verified.
  Future<bool> migrateLegacyFile(File legacyFile) async {
    final folder = await getFolderInfo();
    final fileName = legacyFile.uri.pathSegments.last;
    if (fileName.isEmpty || fileName.contains('/')) return false;
    try {
      final legacySha =
          (await sha256.bind(legacyFile.openRead()).first).toString();
      var index = await _readIndex(folder.folderUri);
      final alreadyThere = index.entryForSha(legacySha);
      if (alreadyThere == null) {
        await _invoke('copyIntoStore', {
          'folderUri': folder.folderUri,
          'fileName': fileName,
          'sourcePath': legacyFile.path,
        });
        final copiedUri = await _storeFileUri(folder.folderUri, fileName);
        if (copiedUri == null) return false;
        final copiedSha = await _sha256File(copiedUri);
        if (copiedSha != legacySha) {
          // Copy corrupted in transit: remove it, keep the original.
          await _invoke('deleteStoreFile', {'uri': copiedUri});
          debugPrint('[gguf-shared] migration copy failed verification');
          return false;
        }
        final catalogMatch = _catalogBySha(legacySha);
        final now = DateTime.now().toUtc();
        index = index.merge(
          SharedGgufIndex(models: [
            SharedIndexEntry(
              file: fileName,
              sha256: legacySha,
              name: catalogMatch?.name ?? fileName,
              sourceUrl: catalogMatch?.downloadUrl,
              paramsB: catalogMatch?.paramsB,
              quant: catalogMatch?.quantization,
              bytes: await legacyFile.length(),
              addedBy: packageName,
              addedAt: now,
              verifiedAt: now,
            ),
          ]),
          updatedBy: packageName,
        );
        await _writeIndex(folder.folderUri, index);
        _lastIndex = index;
      }
      await legacyFile.delete();
      await _markLegacyMoved(legacyFile.path);
      _lastScan = null;
      debugPrint('[gguf-shared] migrated $fileName');
      return true;
    } on SharedGgufGrantLost {
      rethrow;
    } catch (e) {
      debugPrint('[gguf-shared] migration failed for $fileName: $e');
      return false;
    }
  }

  // ---- index + channel plumbing ----

  Future<SharedGgufIndex> _readIndex(String folderUri) async {
    try {
      final indexUri = await _storeFileUri(folderUri, indexFileName);
      if (indexUri == null) return SharedGgufIndex.empty();
      final raw = await _invoke('readTextFile', {'uri': indexUri}) as String?;
      if (raw == null) return SharedGgufIndex.empty();
      return SharedGgufIndex.parse(raw);
    } on SharedGgufGrantLost {
      rethrow;
    } catch (_) {
      // A corrupt or unreadable index is advisory — scan without it.
      return SharedGgufIndex.empty();
    }
  }

  /// D12 single-writer convention: the app that downloads (or migrates)
  /// a model writes the entry; every other app merges on read. There is
  /// no cross-process lock in the SAF API, so two apps writing at once
  /// is last-writer-wins — and `rebuildIndexFromScan()` recovers a lost
  /// entry from the folder. The Kotlin side publishes atomically
  /// (temp + rename, spec D7).
  Future<void> _writeIndex(String folderUri, SharedGgufIndex index) async {
    await _invoke('writeTextFile', {
      'folderUri': folderUri,
      'fileName': indexFileName,
      'content': index.toJsonString(),
    });
  }

  Future<List<Map<Object?, Object?>>> _listFiles(String folderUri) async {
    final raw = await _invoke('listStoreFiles', {'folderUri': folderUri});
    if (raw is! List) return [];
    return raw.whereType<Map<Object?, Object?>>().toList();
  }

  Future<String?> _storeFileUri(String folderUri, String fileName) async {
    final files = await _listFiles(folderUri);
    for (final file in files) {
      if (file['name'] == fileName) return file['uri'] as String?;
    }
    return null;
  }

  Future<Uint8List> _readHeaderBytes(String uri) async {
    final bytes = await _invoke('readHeaderBytes', {
      'uri': uri,
      'maxBytes': headerBytesToRead,
    });
    if (bytes is Uint8List) return bytes;
    if (bytes is List<int>) return Uint8List.fromList(bytes);
    throw const SharedGgufIoError('readHeaderBytes returned no bytes');
  }

  Future<String> _sha256File(String uri) async {
    final hex = await _invoke('sha256File', {'uri': uri}) as String?;
    if (hex == null || hex.isEmpty) {
      throw const SharedGgufIoError('sha256File returned nothing');
    }
    return hex.toLowerCase();
  }

  /// Invokes the native channel, mapping platform errors onto the
  /// service's typed exceptions. `MissingPluginException` (non-Android
  /// / unmocked host test) becomes [SharedGgufUnavailable].
  Future<dynamic> _invoke(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    try {
      return await _channel.invokeMethod(method, args);
    } on PlatformException catch (e) {
      if (e.code == 'grant-lost' || e.code == 'no-grant') {
        throw SharedGgufGrantLost(e.message ?? 'Shared folder grant lost');
      }
      throw SharedGgufIoError(e.message ?? e.code);
    } on MissingPluginException {
      throw const SharedGgufUnavailable();
    }
  }

  // ---- prefs + catalog helpers ----

  Future<Set<String>> _movedLegacyPaths() async {
    final prefs = SharedPreferencesAsync();
    final raw = await prefs.getString(keyMigrated);
    if (raw == null) return {};
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => e.toString()).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> _markLegacyMoved(String legacyPath) async {
    final prefs = SharedPreferencesAsync();
    final moved = await _movedLegacyPaths();
    moved.add(legacyPath);
    await prefs.setString(keyMigrated, jsonEncode(moved.toList()));
  }

  Future<String?> _declinedVersion() async {
    final prefs = SharedPreferencesAsync();
    return await prefs.getString(keyDeclinedVersion);
  }

  Future<String> _currentAppVersion() async {
    final cached = _appVersion;
    if (cached != null) return cached;
    try {
      final info = await PackageInfo.fromPlatform();
      _appVersion = info.version;
    } catch (_) {
      _appVersion = 'unknown';
    }
    return _appVersion!;
  }

  static GgufModelInfo? _catalogById(String id) {
    for (final model in GgufModelService.catalog) {
      if (model.id == id) return model;
    }
    return null;
  }

  static GgufModelInfo? _catalogBySha(String sha256) {
    for (final model in GgufModelService.catalog) {
      if (model.sha256Hex == sha256) return model;
    }
    return null;
  }
}
