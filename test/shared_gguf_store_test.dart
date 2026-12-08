// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/shared_gguf_store_test.dart
//
// Unit tests for the shared GGUF store (spec §5–§7, §13):
//   * GGUF header parse — valid v2/v3, truncated, bad magic → unrecognized
//   * Fit math — Moto G profile refuses 3B+, accepts 0.8B/1.7B
//   * Index merge — keyed by sha256, no-hash entries ignored, unknown
//     fields ignored, last-writer-wins
//   * Scan wiring — the store service against a mocked SAF channel
//
// No bytes leave the machine: headers are built in-test, the channel is
// mocked, and no download runs.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/gguf_fit.dart';
import 'package:recovery_for_all/services/gguf_header.dart';
import 'package:recovery_for_all/services/gguf_model_service.dart';
import 'package:recovery_for_all/services/shared_gguf_index.dart';
import 'package:recovery_for_all/services/shared_gguf_models.dart';
import 'package:recovery_for_all/services/shared_gguf_store_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---- GGUF header builder (test-only) ----

void _u32(BytesBuilder out, int value) {
  final data = ByteData(4)..setUint32(0, value, Endian.little);
  out.add(data.buffer.asUint8List());
}

void _u64(BytesBuilder out, int value) {
  final data = ByteData(8)..setUint64(0, value, Endian.little);
  out.add(data.buffer.asUint8List());
}

/// Minimal GGUF header: magic, version, tensor count, KV count, KV pairs
/// (`(key, typeCode, value)` — type 8 string, type 4 uint32), then one
/// tensor info per entry in [tensorDims].
Uint8List buildGguf({
  int version = 3,
  List<(String, int, Object)> kv = const [],
  List<List<int>> tensorDims = const [],
  bool badMagic = false,
  int? truncateTo,
}) {
  final out = BytesBuilder();
  out.add(badMagic
      ? [0x58, 0x58, 0x58, 0x58]
      : [0x47, 0x47, 0x55, 0x46]); // GGUF
  _u32(out, version);
  _u64(out, tensorDims.length);
  _u64(out, kv.length);
  for (final (key, type, value) in kv) {
    final keyBytes = utf8.encode(key);
    _u64(out, keyBytes.length);
    out.add(keyBytes);
    _u32(out, type);
    if (type == 8) {
      final valueBytes = utf8.encode(value as String);
      _u64(out, valueBytes.length);
      out.add(valueBytes);
    } else if (type == 4) {
      _u32(out, value as int);
    }
  }
  for (var i = 0; i < tensorDims.length; i++) {
    final name = 'tensor.$i.weight';
    final nameBytes = utf8.encode(name);
    _u64(out, nameBytes.length);
    out.add(nameBytes);
    _u32(out, tensorDims[i].length);
    for (final dim in tensorDims[i]) {
      _u64(out, dim);
    }
    _u32(out, 0); // type
    _u64(out, 0); // offset
  }
  final all = out.toBytes();
  if (truncateTo != null) {
    return Uint8List.sublistView(all, 0, truncateTo.clamp(0, all.length));
  }
  return all;
}

const _qwenKv = <(String, int, Object)>[
  ('general.name', 8, 'Qwen3.5 0.8B'),
  ('general.architecture', 8, 'qwen3'),
  ('general.file_type', 4, 15), // Q4_K_M
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GGUF header parse', () {
    test('valid v3 header: name, arch, quant, params from tensors', () {
      final bytes = buildGguf(
        kv: _qwenKv,
        tensorDims: [
          [800, 1000000], // 800,000,000 elements
          [1024, 1024], // 1,048,576 elements
        ],
      );
      final header = GgufHeaderParser.tryParse(bytes);
      expect(header, isNotNull);
      expect(header!.version, 3);
      expect(header.name, 'Qwen3.5 0.8B');
      expect(header.architecture, 'qwen3');
      expect(header.fileType, 15);
      expect(header.quant, 'Q4_K_M');
      expect(header.tensorWalkComplete, isTrue);
      expect(header.paramsB, closeTo(0.801048576, 1e-9));
    });

    test('valid v2 header parses the same way', () {
      final bytes = buildGguf(version: 2, kv: _qwenKv, tensorDims: [
        [1000, 1000],
      ]);
      final header = GgufHeaderParser.tryParse(bytes);
      expect(header, isNotNull);
      expect(header!.version, 2);
      expect(header.quant, 'Q4_K_M');
      expect(header.paramsB, closeTo(0.001, 1e-9));
    });

    test('bad magic is unrecognized', () {
      final bytes = buildGguf(kv: _qwenKv, badMagic: true);
      expect(GgufHeaderParser.tryParse(bytes), isNull);
    });

    test('unsupported version is unrecognized', () {
      final bytes = buildGguf(version: 1, kv: _qwenKv);
      expect(GgufHeaderParser.tryParse(bytes), isNull);
    });

    test('truncated KV section is unrecognized', () {
      final full = buildGguf(kv: _qwenKv, tensorDims: [
        [10],
      ]);
      // Cut inside the first KV pair's value.
      final cut = buildGguf(kv: _qwenKv, tensorDims: [
        [10],
      ], truncateTo: 40);
      expect(full.length, greaterThan(40));
      expect(GgufHeaderParser.tryParse(cut), isNull);
    });

    test('truncated tensor section parses with params unknown', () {
      final full = buildGguf(kv: _qwenKv, tensorDims: [
        [800, 1000000],
        [1024, 1024],
      ]);
      // Cut 10 bytes off the end — inside the last tensor info.
      final cut = Uint8List.sublistView(full, 0, full.length - 10);
      final header = GgufHeaderParser.tryParse(cut);
      expect(header, isNotNull);
      expect(header!.name, 'Qwen3.5 0.8B');
      expect(header.quant, 'Q4_K_M');
      expect(header.tensorWalkComplete, isFalse);
      expect(header.paramsB, isNull);
    });

    test('empty input is unrecognized', () {
      expect(GgufHeaderParser.tryParse(Uint8List(0)), isNull);
    });

    test('unknown file_type maps to null quant, parse still succeeds', () {
      final bytes = buildGguf(
        kv: const [
          ('general.name', 8, 'Mystery'),
          ('general.file_type', 4, 999),
        ],
        tensorDims: [
          [10],
        ],
      );
      final header = GgufHeaderParser.tryParse(bytes);
      expect(header, isNotNull);
      expect(header!.quant, isNull);
      expect(header.fileType, 999);
    });

    test('llama_ftype mapping covers the catalog quants', () {
      expect(GgufHeader.quantNameForFileType(0), 'F32');
      expect(GgufHeader.quantNameForFileType(1), 'F16');
      expect(GgufHeader.quantNameForFileType(7), 'Q8_0');
      expect(GgufHeader.quantNameForFileType(15), 'Q4_K_M');
      expect(GgufHeader.quantNameForFileType(18), 'Q6_K');
      expect(GgufHeader.quantNameForFileType(32), 'BF16');
      expect(GgufHeader.quantNameForFileType(1024), isNull);
      expect(GgufHeader.bitsPerWeightForQuant('Q4_K_M'), 4.85);
      expect(GgufHeader.bitsPerWeightForQuant('Q8_0'), 8.5);
      expect(GgufHeader.bitsPerWeightForQuant('NOPE'), isNull);
    });
  });

  group('fit math + suggester', () {
    const motoG = GgufDeviceProfile.motoG2025;

    test('weights rule of thumb: Q4_K_M is ~0.58 GB per 1B params', () {
      // Spec §6: "Q4_K_M ≈ 0.58 GB per 1B params". The parser's 4.85
      // bits/weight gives 0.606 GB — inside the rule-of-thumb band.
      expect(GgufFit.weightsGb(1.0, 'Q4_K_M'), inInclusiveRange(0.55, 0.65));
      expect(GgufFit.weightsGb(0.8, 'Q4_K_M'), inInclusiveRange(0.44, 0.52));
    });

    test('Moto G profile refuses 3B+ and accepts 0.8B/1.7B', () {
      expect(
        GgufFit.fits(paramsB: 0.8, quant: 'Q4_K_M', device: motoG),
        isTrue,
      );
      expect(
        GgufFit.fits(paramsB: 1.7, quant: 'Q4_K_M', device: motoG),
        isTrue,
      );
      expect(
        GgufFit.fits(paramsB: 3.0, quant: 'Q4_K_M', device: motoG),
        isFalse,
      );
      expect(
        GgufFit.fits(paramsB: 3.8, quant: 'Q4_K_M', device: motoG),
        isFalse,
      );
    });

    test('8 GB device accepts 3.8B', () {
      const device = GgufDeviceProfile(totalRamGb: 8.0, availableRamGb: 6.0);
      expect(
        GgufFit.fits(paramsB: 3.8, quant: 'Q4_K_M', device: device),
        isTrue,
      );
    });

    test('suggester prefers a verified model already present', () {
      final present = [
        const SharedModelInfo(
          file: 'Qwen3.5-0.8B-Q4_K_M.gguf',
          uri: 'content://x/Qwen3.5-0.8B-Q4_K_M.gguf',
          recognized: true,
          name: 'Qwen3.5 0.8B',
          quant: 'Q4_K_M',
          paramsB: 0.8,
          paramsSource: 'header',
          bytes: 530000000,
          verified: true,
          source: SharedModelSource.both,
        ),
      ];
      final suggestion = GgufFit.suggest(
        present: present,
        catalog: GgufModelService.catalog,
        device: motoG,
      );
      expect(suggestion.source, GgufSuggestionSource.present);
      expect(suggestion.sharedFile, 'Qwen3.5-0.8B-Q4_K_M.gguf');
      expect(suggestion.hasModel, isTrue);
    });

    test('suggester falls back to the smallest fitting catalog model', () {
      // Only a 3.8B model is present on a Moto G: over the cap, so the
      // suggester recommends downloading the smallest fitting catalog
      // model instead of naming the one that will OOM.
      final present = [
        const SharedModelInfo(
          file: 'microsoft_Phi-4-mini-instruct-Q4_K_M.gguf',
          uri: 'content://x/phi.gguf',
          recognized: true,
          name: 'Phi-4 Mini',
          quant: 'Q4_K_M',
          paramsB: 3.8,
          paramsSource: 'header',
          bytes: 2700000000,
          verified: true,
          source: SharedModelSource.both,
        ),
      ];
      final suggestion = GgufFit.suggest(
        present: present,
        catalog: GgufModelService.catalog,
        device: motoG,
      );
      expect(suggestion.source, GgufSuggestionSource.catalog);
      expect(suggestion.catalogModelId, 'gemma3_270m');
    });

    test('unrecognized files are never suggested', () {
      final present = [
        const SharedModelInfo(
          file: 'broken.gguf',
          uri: 'content://x/broken.gguf',
          recognized: false,
          bytes: 100,
        ),
      ];
      final suggestion = GgufFit.suggest(
        present: present,
        catalog: GgufModelService.catalog,
        device: motoG,
      );
      expect(suggestion.source, GgufSuggestionSource.catalog);
      expect(suggestion.sharedFile, isNull);
    });

    test('nothing fits: says so plainly instead of naming a model', () {
      const tiny = GgufDeviceProfile(totalRamGb: 0.5, availableRamGb: 0.3);
      final suggestion = GgufFit.suggest(
        present: const [],
        catalog: GgufModelService.catalog,
        device: tiny,
      );
      expect(suggestion.source, GgufSuggestionSource.none);
      expect(suggestion.hasModel, isFalse);
      expect(suggestion.reason, contains('No model fits'));
    });
  });

  group('models.json index', () {
    test('parses the spec shape; unknown fields ignored', () {
      final raw = '''
{
  "version": 1,
  "updated_at": "2026-12-06T12:00:00Z",
  "updated_by": "com.huntingdog",
  "models": [
    {
      "file": "qwen3.5-0.8b-q4_k_m.gguf",
      "name": "Qwen3.5 0.8B",
      "source_url": "https://huggingface.co/x",
      "sha256": "${'a' * 64}",
      "params_b": 0.8,
      "quant": "Q4_K_M",
      "bytes": 596000000,
      "added_by": "com.huntingdog",
      "added_at": "2026-12-06T12:00:00Z",
      "verified_at": "2026-12-06T12:00:00Z",
      "future_field": "ignored"
    }
  ],
  "future_top_level": true
}
''';
      final index = SharedGgufIndex.parse(raw);
      expect(index.models, hasLength(1));
      final entry = index.models.first;
      expect(entry.file, 'qwen3.5-0.8b-q4_k_m.gguf');
      expect(entry.sha256, 'a' * 64);
      expect(entry.paramsB, 0.8);
      expect(entry.quant, 'Q4_K_M');
      expect(entry.verifiedAt, isNotNull);
    });

    test('entries without a hash are ignored; path files are ignored', () {
      final raw = '''
{
  "version": 1,
  "models": [
    {"file": "no-hash.gguf", "name": "No Hash"},
    {"file": "../escape.gguf", "sha256": "${'b' * 64}"},
    {"file": "sub/dir.gguf", "sha256": "${'c' * 64}"},
    {"file": "good.gguf", "sha256": "${'d' * 64}"}
  ]
}
''';
      final index = SharedGgufIndex.parse(raw);
      expect(index.models, hasLength(1));
      expect(index.models.first.file, 'good.gguf');
    });

    test('malformed JSON yields an empty index, never a throw', () {
      expect(SharedGgufIndex.parse('not json').models, isEmpty);
      expect(SharedGgufIndex.parse('{"models": "nope"}').models, isEmpty);
      expect(SharedGgufIndex.parse('').models, isEmpty);
    });

    test('merge is keyed by sha256; later verified_at wins', () {
      final oldEntry = SharedIndexEntry(
        file: 'a.gguf',
        sha256: 'a' * 64,
        name: 'Old Name',
        verifiedAt: DateTime.utc(2026, 12, 1),
      );
      final newEntry = SharedIndexEntry(
        file: 'a.gguf',
        sha256: 'a' * 64,
        name: 'New Name',
        verifiedAt: DateTime.utc(2026, 12, 6),
      );
      final otherEntry = SharedIndexEntry(
        file: 'b.gguf',
        sha256: 'b' * 64,
        verifiedAt: DateTime.utc(2026, 12, 2),
      );
      final base = SharedGgufIndex(models: [oldEntry]);
      final merged = base.merge(
        SharedGgufIndex(models: [newEntry, otherEntry]),
        updatedBy: 'com.recoveryforall',
      );
      expect(merged.models, hasLength(2));
      expect(merged.entryForSha('a' * 64)!.name, 'New Name');
      expect(merged.entryForFile('b.gguf'), isNotNull);
      expect(merged.updatedBy, 'com.recoveryforall');
    });

    test('merge keeps the older entry when the incoming one is stale', () {
      final newer = SharedIndexEntry(
        file: 'a.gguf',
        sha256: 'a' * 64,
        name: 'Newer',
        verifiedAt: DateTime.utc(2026, 12, 6),
      );
      final stale = SharedIndexEntry(
        file: 'a.gguf',
        sha256: 'a' * 64,
        name: 'Stale',
        verifiedAt: DateTime.utc(2026, 12, 1),
      );
      final merged = SharedGgufIndex(models: [newer]).merge(
        SharedGgufIndex(models: [stale]),
        updatedBy: 'com.recoveryforall',
      );
      expect(merged.entryForSha('a' * 64)!.name, 'Newer');
    });

    test('serialize round-trips through parse', () {
      final index = SharedGgufIndex(
        updatedAt: DateTime.utc(2026, 12, 6, 12),
        updatedBy: 'com.recoveryforall',
        models: [
          SharedIndexEntry(
            file: 'q.gguf',
            sha256: 'e' * 64,
            name: 'Q',
            paramsB: 0.8,
            quant: 'Q4_K_M',
            bytes: 1,
            addedBy: 'com.recoveryforall',
            addedAt: DateTime.utc(2026, 12, 6),
            verifiedAt: DateTime.utc(2026, 12, 6),
          ),
        ],
      );
      final reparsed = SharedGgufIndex.parse(index.toJsonString());
      expect(reparsed.models, hasLength(1));
      expect(reparsed.models.first.file, 'q.gguf');
      expect(reparsed.models.first.sha256, 'e' * 64);
    });

    test('D13 leases parse; missing/corrupt leases yield no guard', () {
      final withLeases = SharedGgufIndex.parse(jsonEncode({
        'version': 1,
        'models': [],
        'leases': [
          {
            'package': 'com.huntingdog',
            'file': 'a.gguf',
            'last_open': '2026-12-06T12:00:00Z',
            'future_field': 'ignored',
          },
          // Unusable entries are skipped, not fatal.
          {
            'package': '',
            'file': 'b.gguf',
            'last_open': '2026-12-06T12:00:00Z',
          },
          {
            'package': 'com.x',
            'file': '../escape.gguf',
            'last_open': '2026-12-06T12:00:00Z',
          },
          {
            'package': 'com.x',
            'file': 'c.gguf',
            'last_open': 'not-a-date',
          },
        ],
      }));
      expect(withLeases.leases, hasLength(1));
      expect(withLeases.leases.first.package, 'com.huntingdog');
      expect(withLeases.leases.first.file, 'a.gguf');
      expect(
        SharedGgufIndex.parse('{"version":1,"models":[]}').leases,
        isEmpty,
      );
      expect(
        SharedGgufIndex.parse(
          '{"version":1,"models":[],"leases":"not-an-array"}',
        ).leases,
        isEmpty,
      );
      expect(
        SharedGgufIndex.parse(
          '{"version":1,"models":[],"leases":[42]}',
        ).leases,
        isEmpty,
      );
    });

    test('D13 withLease keeps one lease per (package, file)', () {
      // Not const: DateTime.utc is not a const constructor.
      final base = SharedGgufIndex(
        models: [],
        leases: [
          SharedModelLease(
            package: 'com.a',
            file: 'a.gguf',
            lastOpen: DateTime.utc(2026, 12, 1),
          ),
          SharedModelLease(
            package: 'com.b',
            file: 'a.gguf',
            lastOpen: DateTime.utc(2026, 12, 1),
          ),
        ],
      );
      final refreshed = base.withLease(
        SharedModelLease(
          package: 'com.a',
          file: 'a.gguf',
          lastOpen: DateTime.utc(2026, 12, 6),
        ),
        updatedBy: 'com.recoveryforall',
      );
      expect(refreshed.leases, hasLength(2));
      expect(
        refreshed
            .leasesForFile('a.gguf')
            .firstWhere((l) => l.package == 'com.a')
            .lastOpen,
        DateTime.utc(2026, 12, 6),
      );
      final dropped = refreshed.withoutLeasesForFile(
        'a.gguf',
        updatedBy: 'com.recoveryforall',
      );
      expect(dropped.leases, isEmpty);
      final noFile = refreshed.withoutFile(
        'a.gguf',
        updatedBy: 'com.recoveryforall',
      );
      expect(noFile.models, isEmpty);
    });

    test('D13 merge unions leases, later last_open wins', () {
      // Not const: DateTime.utc is not a const constructor.
      final base = SharedGgufIndex(
        models: [],
        leases: [
          SharedModelLease(
            package: 'com.a',
            file: 'a.gguf',
            lastOpen: DateTime.utc(2026, 12, 6),
          ),
        ],
      );
      final other = SharedGgufIndex(
        models: [],
        leases: [
          SharedModelLease(
            package: 'com.a',
            file: 'a.gguf',
            lastOpen: DateTime.utc(2026, 12, 1),
          ),
          SharedModelLease(
            package: 'com.b',
            file: 'a.gguf',
            lastOpen: DateTime.utc(2026, 12, 2),
          ),
        ],
      );
      final merged = base.merge(other, updatedBy: 'com.recoveryforall');
      expect(merged.leases, hasLength(2));
      expect(
        merged
            .leasesForFile('a.gguf')
            .firstWhere((l) => l.package == 'com.a')
            .lastOpen,
        DateTime.utc(2026, 12, 6),
      );
    });

    test('D13 leases serialize round-trip; empty leases omitted', () {
      // Not const: DateTime.utc is not a const constructor.
      final index = SharedGgufIndex(
        models: [],
        leases: [
          SharedModelLease(
            package: 'com.a',
            file: 'a.gguf',
            lastOpen: DateTime.utc(2026, 12, 6, 12),
          ),
        ],
      );
      final reparsed = SharedGgufIndex.parse(index.toJsonString());
      expect(reparsed.leases, hasLength(1));
      expect(reparsed.leases.first.file, 'a.gguf');
      expect(
        const SharedGgufIndex(models: []).toJsonString(),
        isNot(contains('leases')),
      );
    });
  });

  group('scan wiring (mocked SAF channel)', () {
    const channel = MethodChannel('com.recoveryforall/shared_gguf_store');
    const treeUri =
        'content://com.android.externalstorage.documents/tree/primary%3ADocuments';
    const folderUri = '$treeUri/document/primary%3ADocuments%2F.Sovereign_GGUFs';
    const qwenUri = '$folderUri/Qwen3.5-0.8B-Q4_K_M.gguf';
    const brokenUri = '$folderUri/broken.gguf';
    const qwenSha =
        'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517';

    final qwenHeader = buildGguf(
      kv: _qwenKv,
      tensorDims: [
        [800, 1000000],
      ],
    );
    // The catalog size for qwen35_08b (530 * 1024 * 1024): the mock
    // folder must agree with the catalog exactly, or the D14
    // missing-model scan counts qwen as wrong-size.
    const qwenSizeBytes = 530 * 1024 * 1024;
    final qwenIndexJson = jsonEncode({
      'version': 1,
      'updated_at': '2026-12-06T12:00:00Z',
      'updated_by': 'com.huntingdog',
      'models': [
        {
          'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
          'name': 'Qwen3.5 0.8B',
          'sha256': qwenSha,
          'params_b': 0.8,
          'quant': 'Q4_K_M',
          'bytes': qwenSizeBytes,
          'verified_at': '2026-12-06T12:00:00Z',
        },
      ],
    });

    final methodCalls = <String>[];

    // Per-test knobs for the D9–D13 paths. Each test resets them in
    // setUp; a test that needs different channel behaviour sets its knob
    // before acting.
    var servedIndexJson = qwenIndexJson;
    var servedGrants = <Map<String, Object>>[];
    Map<String, Object>? servedResolveFolder;
    var grantCheckResult = true;
    var servedFolderDocId = 'primary:Documents/.Sovereign_GGUFs';
    // D14 knobs: the folder listing (qwen present-and-correct by
    // default) and the free-space reading (10 GB by default).
    var servedFiles = <Map<String, Object>>[];
    var servedFreeSpaceBytes = 10 * 1024 * 1024 * 1024;
    final writtenIndexContents = <String>[];
    final ensureFolderArgs = <Map<Object?, Object?>>[];

    setUp(() {
      SharedPreferences.setMockInitialValues({
        SharedGgufStoreService.keyTreeUri: treeUri,
        SharedGgufStoreService.keySetup: true,
      });
      SharedGgufStoreService().resetForTest();
      methodCalls.clear();
      writtenIndexContents.clear();
      ensureFolderArgs.clear();
      servedIndexJson = qwenIndexJson;
      servedGrants = [];
      servedResolveFolder = null;
      grantCheckResult = true;
      servedFolderDocId = 'primary:Documents/.Sovereign_GGUFs';
      servedFiles = [
        {
          'name': 'Qwen3.5-0.8B-Q4_K_M.gguf',
          'uri': qwenUri,
          'sizeBytes': qwenSizeBytes,
          // A real mtime: the scan must carry it onto SharedModelInfo
          // (the chatbot fingerprint keys off it for shared-only
          // models). `broken.gguf` below keeps 0, which the channel
          // sends when the provider reports no mtime.
          'lastModified': 1780000000000,
        },
        {
          'name': 'broken.gguf',
          'uri': brokenUri,
          'sizeBytes': 100,
          'lastModified': 0,
        },
        {
          'name': 'models.json',
          'uri': '$folderUri/models.json',
          'sizeBytes': 10,
          'lastModified': 0,
        },
      ];
      servedFreeSpaceBytes = 10 * 1024 * 1024 * 1024;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        methodCalls.add(call.method);
        switch (call.method) {
          case 'checkGrant':
            return grantCheckResult;
          case 'ensureStoreFolder':
            ensureFolderArgs.add(
              Map<Object?, Object?>.from(call.arguments as Map),
            );
            return {
              'treeUri': treeUri,
              'folderUri': folderUri,
              'parentName': 'Documents',
              'folderDocId': servedFolderDocId,
            };
          case 'resolveStoreFolder':
            return servedResolveFolder;
          case 'listPersistedGrants':
            return servedGrants;
          case 'freeSpaceBytes':
            return servedFreeSpaceBytes;
          case 'listStoreFiles':
            return servedFiles;
          case 'readHeaderBytes':
            final uri = (call.arguments as Map)['uri'] as String;
            if (uri == qwenUri) return qwenHeader;
            return Uint8List.fromList([0x58, 0x58, 0x58, 0x58]);
          case 'readTextFile':
            return servedIndexJson;
          case 'sha256File':
            return qwenSha;
          case 'writeTextFile':
            writtenIndexContents.add(
              (call.arguments as Map)['content'] as String,
            );
            return '$folderUri/models.json';
          case 'openModelFd':
            return {'handle': 'h1', 'path': '/proc/self/fd/42'};
          case 'deleteStoreFile':
            return true;
          default:
            return null;
        }
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      SharedGgufStoreService().resetForTest();
    });

    test('scan cross-checks header + index; unparseable is unrecognized',
        () async {
      final store = SharedGgufStoreService();
      expect(await store.isSetup(), isTrue);
      final models = await store.scan();
      // models.json itself is not a .gguf and is skipped.
      expect(models, hasLength(2));

      final qwen = models.firstWhere(
        (m) => m.file == 'Qwen3.5-0.8B-Q4_K_M.gguf',
      );
      expect(qwen.recognized, isTrue);
      expect(qwen.verified, isTrue);
      expect(qwen.source, SharedModelSource.both);
      expect(qwen.name, 'Qwen3.5 0.8B');
      expect(qwen.quant, 'Q4_K_M');
      expect(qwen.sha256, qwenSha);
      expect(qwen.paramsB, closeTo(0.8, 1e-9));
      expect(qwen.paramsSource, 'header');
      // #113 follow-up: the channel mtime reaches SharedModelInfo, and
      // a 0 mtime (provider unknown) stays null instead of the epoch.
      expect(
        qwen.lastModified,
        DateTime.fromMillisecondsSinceEpoch(1780000000000, isUtc: true),
      );

      final broken = models.firstWhere((m) => m.file == 'broken.gguf');
      expect(broken.recognized, isFalse);
      expect(broken.verified, isFalse);
      expect(broken.lastModified, isNull);

      // The indexed file needed no stream-hash and no index rewrite.
      expect(methodCalls, isNot(contains('sha256File')));
      expect(methodCalls, isNot(contains('writeTextFile')));
    });

    test('suggester prefers the verified present model', () async {
      final store = SharedGgufStoreService();
      await store.scan();
      final suggestion = await store.suggest();
      expect(suggestion.source, GgufSuggestionSource.present);
      expect(suggestion.sharedFile, 'Qwen3.5-0.8B-Q4_K_M.gguf');
    });

    test('sharedModelModified returns the scanned mtime for a catalog model',
        () async {
      final store = SharedGgufStoreService();
      await store.scan();
      expect(
        await store.sharedModelModified('qwen35_08b'),
        DateTime.fromMillisecondsSinceEpoch(1780000000000, isUtc: true),
      );
      expect(await store.sharedModelModified('no_such_model'), isNull);
    });

    test('D11 stored grant still honored: no recovery needed', () async {
      expect(await SharedGgufStoreService().hasGrant(), isTrue);
      expect(methodCalls, isNot(contains('listPersistedGrants')));
    });

    test(
        'D11 grant-recovery: stored URI gone but persisted grant lists the folder',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(SharedGgufStoreService.keyTreeUri);
      servedGrants = [
        {'uri': treeUri, 'read': true, 'write': true},
      ];
      servedResolveFolder = {
        'treeUri': treeUri,
        'folderUri': folderUri,
        'parentName': 'Documents',
        'folderDocId': 'primary:Documents/.Sovereign_GGUFs',
      };
      final store = SharedGgufStoreService();
      expect(await store.hasGrant(), isTrue);
      expect(methodCalls, contains('listPersistedGrants'));
      expect(methodCalls, contains('resolveStoreFolder'));
      // Recovered: the tree URI is re-stored and setup is true again.
      expect(await store.isSetup(), isTrue);
      expect(
        prefs.getString(SharedGgufStoreService.keyTreeUri),
        treeUri,
      );
      expect(
        prefs.getString(SharedGgufStoreService.keyFolderDocId),
        'primary:Documents/.Sovereign_GGUFs',
      );
    });

    test('D11 no persisted grant: re-prompt path (grant lost)', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(SharedGgufStoreService.keyTreeUri);
      grantCheckResult = false;
      servedGrants = [];
      final store = SharedGgufStoreService();
      expect(await store.hasGrant(), isFalse);
      expect(await store.isGrantLost(), isTrue);
    });

    test('D11 recovery ignores a persisted grant with no shared folder',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(SharedGgufStoreService.keyTreeUri);
      servedGrants = [
        {'uri': treeUri, 'read': true, 'write': true},
      ];
      // resolveStoreFolder returns null: the tree holds no store folder.
      servedResolveFolder = null;
      final store = SharedGgufStoreService();
      expect(await store.hasGrant(), isFalse);
      expect(prefs.getString(SharedGgufStoreService.keyTreeUri), isNull);
    });

    test('D10 folder resolves by stored document ID; fresh ID adopted',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        SharedGgufStoreService.keyFolderDocId,
        'primary:Documents/.Sovereign_GGUFs',
      );
      final store = SharedGgufStoreService();
      final folder = await store.getFolderInfo();
      expect(folder.folderUri, folderUri);
      expect(ensureFolderArgs, hasLength(1));
      expect(
        ensureFolderArgs.first['folderDocId'],
        'primary:Documents/.Sovereign_GGUFs',
      );
      expect(
        prefs.getString(SharedGgufStoreService.keyFolderDocId),
        'primary:Documents/.Sovereign_GGUFs',
      );
    });

    test('D10 stale ID: channel adopts by name, fresh ID stored', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        SharedGgufStoreService.keyFolderDocId,
        'primary:Documents/.Sovereign_GGUFs-OLD',
      );
      servedFolderDocId = 'primary:Documents/.Sovereign_GGUFs';
      final store = SharedGgufStoreService();
      await store.getFolderInfo();
      expect(
        ensureFolderArgs.first['folderDocId'],
        'primary:Documents/.Sovereign_GGUFs-OLD',
      );
      expect(
        prefs.getString(SharedGgufStoreService.keyFolderDocId),
        'primary:Documents/.Sovereign_GGUFs',
      );
    });

    test(
        'D12 rebuildIndexFromScan preserves verified entries, drops stale ones',
        () async {
      servedIndexJson = jsonEncode({
        'version': 1,
        'updated_at': '2026-12-06T12:00:00Z',
        'updated_by': 'com.huntingdog',
        'models': [
          {
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'name': 'Qwen3.5 0.8B',
            'sha256': qwenSha,
            'params_b': 0.8,
            'quant': 'Q4_K_M',
            'bytes': qwenSizeBytes,
            'added_by': 'com.huntingdog',
            'verified_at': '2026-12-06T12:00:00Z',
          },
          {
            'file': 'gone.gguf',
            'sha256': 'f' * 64,
            'verified_at': '2026-12-06T12:00:00Z',
          },
        ],
        'leases': [
          {
            'package': 'com.huntingdog',
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'last_open': '2026-12-06T12:00:00Z',
          },
        ],
      });
      final store = SharedGgufStoreService();
      final rebuilt = await store.rebuildIndexFromScan();
      expect(rebuilt.models, hasLength(1));
      expect(rebuilt.models.first.file, 'Qwen3.5-0.8B-Q4_K_M.gguf');
      // Preserved verbatim: same writer, not rewritten as this app.
      expect(rebuilt.models.first.addedBy, 'com.huntingdog');
      // The sibling lease on the surviving file carries over.
      expect(rebuilt.leases, hasLength(1));
      expect(rebuilt.leases.first.package, 'com.huntingdog');
      expect(writtenIndexContents, hasLength(1));
      final written = SharedGgufIndex.parse(writtenIndexContents.last);
      expect(written.entryForFile('gone.gguf'), isNull);
      expect(
        written.entryForFile('Qwen3.5-0.8B-Q4_K_M.gguf'),
        isNotNull,
      );
    });

    test('D13 lease written on open; one lease per (package, file)',
        () async {
      const oldOpen = '2026-12-01T00:00:00Z';
      servedIndexJson = jsonEncode({
        'version': 1,
        'models': [
          {
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'name': 'Qwen3.5 0.8B',
            'sha256': qwenSha,
            'params_b': 0.8,
            'quant': 'Q4_K_M',
            'bytes': qwenSizeBytes,
            'verified_at': '2026-12-06T12:00:00Z',
          },
        ],
        'leases': [
          {
            'package': 'com.recoveryforall',
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'last_open': oldOpen,
          },
          {
            'package': 'com.huntingdog',
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'last_open': oldOpen,
          },
        ],
      });
      final store = SharedGgufStoreService();
      final handle = await store.resolveSharedFd('qwen35_08b');
      expect(handle, isNotNull);
      expect(handle!.fdPath, '/proc/self/fd/42');
      expect(writtenIndexContents, hasLength(1));
      final written = SharedGgufIndex.parse(writtenIndexContents.last);
      final ours = written.leases
          .where((l) => l.package == 'com.recoveryforall')
          .toList();
      expect(ours, hasLength(1));
      expect(ours.first.file, 'Qwen3.5-0.8B-Q4_K_M.gguf');
      expect(
        ours.first.lastOpen.isAfter(DateTime.utc(2026, 12, 1)),
        isTrue,
      );
      // The sibling app's lease survives the refresh.
      expect(
        written.leases.where((l) => l.package == 'com.huntingdog'),
        hasLength(1),
      );
    });

    test('D13 live lease blocks deletion and names the leasing package',
        () async {
      final liveOpen = DateTime.now().toUtc().toIso8601String();
      servedIndexJson = jsonEncode({
        'version': 1,
        'models': [
          {
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'sha256': qwenSha,
            'verified_at': '2026-12-06T12:00:00Z',
          },
        ],
        'leases': [
          {
            'package': 'com.huntingdog',
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'last_open': liveOpen,
          },
        ],
      });
      final store = SharedGgufStoreService();
      final attempt =
          await store.deleteSharedModel('Qwen3.5-0.8B-Q4_K_M.gguf');
      expect(attempt.result, SharedDeleteResult.blockedByLease);
      expect(attempt.leasingPackage, 'com.huntingdog');
      expect(methodCalls, isNot(contains('deleteStoreFile')));
    });

    test('D13 30-day-stale lease does not block and is removed on delete',
        () async {
      final staleOpen = DateTime.now()
          .toUtc()
          .subtract(const Duration(days: 31))
          .toIso8601String();
      servedIndexJson = jsonEncode({
        'version': 1,
        'models': [
          {
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'sha256': qwenSha,
            'verified_at': '2026-12-06T12:00:00Z',
          },
        ],
        'leases': [
          {
            'package': 'com.huntingdog',
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'last_open': staleOpen,
          },
        ],
      });
      final store = SharedGgufStoreService();
      final guard = await store
          .checkDeleteSharedModel('Qwen3.5-0.8B-Q4_K_M.gguf');
      expect(guard.blockedByLease, isFalse);
      expect(guard.leasingPackage, isNull);
      // Still the only copy, so confirmation is required.
      expect(guard.onlyCopy, isTrue);
      final attempt = await store.deleteSharedModel(
        'Qwen3.5-0.8B-Q4_K_M.gguf',
        userConfirmed: true,
      );
      expect(attempt.result, SharedDeleteResult.deleted);
      expect(methodCalls, contains('deleteStoreFile'));
      final written = SharedGgufIndex.parse(writtenIndexContents.last);
      expect(
        written.leasesForFile('Qwen3.5-0.8B-Q4_K_M.gguf'),
        isEmpty,
      );
      expect(written.entryForFile('Qwen3.5-0.8B-Q4_K_M.gguf'), isNull);
    });

    test('D13 only-copy file requires confirmation naming the file',
        () async {
      final store = SharedGgufStoreService();
      final attempt =
          await store.deleteSharedModel('Qwen3.5-0.8B-Q4_K_M.gguf');
      expect(attempt.result, SharedDeleteResult.needsConfirmation);
      expect(methodCalls, isNot(contains('deleteStoreFile')));
      final confirmed = await store.deleteSharedModel(
        'Qwen3.5-0.8B-Q4_K_M.gguf',
        userConfirmed: true,
      );
      expect(confirmed.result, SharedDeleteResult.deleted);
      expect(methodCalls, contains('deleteStoreFile'));
    });

    test('D13 missing/corrupt leases degrade to only-copy confirmation',
        () async {
      servedIndexJson = jsonEncode({
        'version': 1,
        'models': [
          {
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'sha256': qwenSha,
            'verified_at': '2026-12-06T12:00:00Z',
          },
        ],
        'leases': 'not-an-array',
      });
      final store = SharedGgufStoreService();
      final guard = await store
          .checkDeleteSharedModel('Qwen3.5-0.8B-Q4_K_M.gguf');
      expect(guard.blockedByLease, isFalse);
      expect(guard.onlyCopy, isTrue);
      final attempt = await store.deleteSharedModel(
        'Qwen3.5-0.8B-Q4_K_M.gguf',
        userConfirmed: true,
      );
      expect(attempt.result, SharedDeleteResult.deleted);
    });

    test('D14 present-and-correct model is not listed missing', () async {
      final store = SharedGgufStoreService();
      final missing = await store.missingCatalogModels();
      expect(
        missing.map((m) => m.model.id),
        isNot(contains('qwen35_08b')),
      );
      // The other catalog models are absent from the mock folder.
      expect(missing.map((m) => m.model.id), contains('gemma3_270m'));
    });

    test('D14 absent model is listed; recommendation highlighted when missing',
        () async {
      // Empty folder: nothing present, so the suggester recommends the
      // smallest fitting catalog model (gemma3_270m).
      servedFiles = [
        {
          'name': 'models.json',
          'uri': '$folderUri/models.json',
          'sizeBytes': 10,
          'lastModified': 0,
        },
      ];
      servedIndexJson = jsonEncode({
        'version': 1,
        'models': [],
      });
      final store = SharedGgufStoreService();
      final missing = await store.missingCatalogModels();
      expect(missing, hasLength(4));
      final gemma =
          missing.firstWhere((m) => m.model.id == 'gemma3_270m');
      expect(gemma.reason, SharedMissingReason.absent);
      expect(gemma.isRecommended, isTrue);
      expect(gemma.fitsDevice, isTrue);
      expect(gemma.estimatedRamGb, greaterThan(0));
      expect(
        missing
            .where((m) => m.model.id != 'gemma3_270m')
            .map((m) => m.isRecommended),
        everyElement(isFalse),
      );
    });

    test('D14 wrong-size file counts as missing', () async {
      servedFiles = [
        {
          'name': 'Qwen3.5-0.8B-Q4_K_M.gguf',
          'uri': qwenUri,
          'sizeBytes': 100,
          'lastModified': 0,
        },
        {
          'name': 'models.json',
          'uri': '$folderUri/models.json',
          'sizeBytes': 10,
          'lastModified': 0,
        },
      ];
      final store = SharedGgufStoreService();
      final missing = await store.missingCatalogModels();
      final qwen =
          missing.firstWhere((m) => m.model.id == 'qwen35_08b');
      expect(qwen.reason, SharedMissingReason.wrongSize);
    });

    test('D14 wrong-hash file counts as missing', () async {
      servedIndexJson = jsonEncode({
        'version': 1,
        'models': [
          {
            'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
            'sha256': 'c' * 64,
            'params_b': 0.8,
            'quant': 'Q4_K_M',
            'bytes': qwenSizeBytes,
            'verified_at': '2026-12-06T12:00:00Z',
          },
        ],
      });
      final store = SharedGgufStoreService();
      final missing = await store.missingCatalogModels();
      final qwen =
          missing.firstWhere((m) => m.model.id == 'qwen35_08b');
      expect(qwen.reason, SharedMissingReason.wrongHash);
    });

    test('D14 free-space gate blocks below 2x with needed/available',
        () async {
      servedFreeSpaceBytes = 100 * 1024 * 1024; // 100 MB free
      final store = SharedGgufStoreService();
      final qwen = GgufModelService.catalog
          .firstWhere((m) => m.id == 'qwen35_08b');
      expect(
        await store.downloadModelToShared(qwen),
        isFalse,
      );
      // Needed: 2 x 530 MB = ~1.0 GB; available: 100 MB.
      expect(GgufModelService.lastDownloadError, contains('1.0 GB'));
      expect(GgufModelService.lastDownloadError, contains('100 MB'));
      expect(methodCalls, isNot(contains('copyIntoStore')));
    });

    test('D14 free-space gate allows at/above 2x; unknown skips gate',
        () async {
      final store = SharedGgufStoreService();
      final qwen = GgufModelService.catalog
          .firstWhere((m) => m.id == 'qwen35_08b');
      // Exactly 2x the model size: allowed.
      servedFreeSpaceBytes = qwen.fileSizeBytes * 2;
      expect(await store.freeSpaceBlockMessage(qwen), isNull);
      // Above 2x: allowed.
      servedFreeSpaceBytes = qwen.fileSizeBytes * 3;
      expect(await store.freeSpaceBlockMessage(qwen), isNull);
      // Channel cannot read the volume (-1): gate skipped, not a block.
      servedFreeSpaceBytes = -1;
      expect(await store.freeSpaceBlockMessage(qwen), isNull);
      // Just under 2x: blocked.
      servedFreeSpaceBytes = qwen.fileSizeBytes * 2 - 1;
      expect(await store.freeSpaceBlockMessage(qwen), isNotNull);
    });
  });
}
