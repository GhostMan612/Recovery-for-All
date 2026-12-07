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
//   * Folder-itself grant — the picked tree IS `.Sovereign_GGUFs`
//     (folderUri == treeUri, adopted directly, never nested) vs a
//     picked parent (child adopted/created inside it); the native
//     branch itself is device-gated, this pins the Dart side of the
//     contract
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
  });

  group('scan wiring (mocked SAF channel)', () {
    const channel = MethodChannel('com.recoveryforall/shared_gguf_store');
    const treeUri =
        'content://com.android.externalstorage.documents/tree/primary%3A';
    const folderUri = '$treeUri/document/primary%3A.Sovereign_GGUFs';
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
          'bytes': 530000000,
          'verified_at': '2026-12-06T12:00:00Z',
        },
      ],
    });

    final methodCalls = <String>[];

    setUp(() {
      SharedPreferences.setMockInitialValues({
        SharedGgufStoreService.keyTreeUri: treeUri,
        SharedGgufStoreService.keySetup: true,
      });
      SharedGgufStoreService().resetForTest();
      methodCalls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        methodCalls.add(call.method);
        switch (call.method) {
          case 'ensureStoreFolder':
            return {
              'treeUri': treeUri,
              'folderUri': folderUri,
              'parentName': 'Internal storage',
            };
          case 'listStoreFiles':
            return [
              {
                'name': 'Qwen3.5-0.8B-Q4_K_M.gguf',
                'uri': qwenUri,
                'sizeBytes': 530000000,
                'lastModified': 0,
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
          case 'readHeaderBytes':
            final uri = (call.arguments as Map)['uri'] as String;
            if (uri == qwenUri) return qwenHeader;
            return Uint8List.fromList([0x58, 0x58, 0x58, 0x58]);
          case 'readTextFile':
            return qwenIndexJson;
          case 'sha256File':
            return qwenSha;
          case 'writeTextFile':
            return '$folderUri/models.json';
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

      final broken = models.firstWhere((m) => m.file == 'broken.gguf');
      expect(broken.recognized, isFalse);
      expect(broken.verified, isFalse);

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
  });

  group('folder-itself grant (mocked SAF channel)', () {
    const channel = MethodChannel('com.recoveryforall/shared_gguf_store');
    // The picked tree IS the store folder: the storage root cannot be
    // picked on Android 11+, so the user picks `.Sovereign_GGUFs`
    // itself and the native side adopts it directly (folderUri ==
    // treeUri) — never a nested `.Sovereign_GGUFs/.Sovereign_GGUFs`.
    // The native branch itself cannot run on host; this group pins the
    // Dart side of the contract: when the channel returns
    // folderUri == treeUri, setup persists and uses it as-is.
    const folderTreeUri =
        'content://com.android.externalstorage.documents/tree/primary%3A.Sovereign_GGUFs';
    const rootTreeUri =
        'content://com.android.externalstorage.documents/tree/primary%3A';
    const rootFolderUri = '$rootTreeUri/document/primary%3A.Sovereign_GGUFs';

    final ensureCalls = <String>[];
    final listCalls = <String>[];
    var pickedTreeUri = folderTreeUri;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SharedGgufStoreService().resetForTest();
      ensureCalls.clear();
      listCalls.clear();
      pickedTreeUri = folderTreeUri;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'pickTree':
            return pickedTreeUri;
          case 'ensureStoreFolder':
            final treeUri = (call.arguments as Map)['treeUri'] as String;
            ensureCalls.add(treeUri);
            if (treeUri == folderTreeUri) {
              // Folder-itself grant: the native side adopts the picked
              // tree directly — folderUri IS the tree URI.
              return {
                'treeUri': treeUri,
                'folderUri': treeUri,
                'parentName': 'Internal storage',
              };
            }
            return {
              'treeUri': treeUri,
              'folderUri': rootFolderUri,
              'parentName': 'Internal storage',
            };
          case 'listStoreFiles':
            listCalls.add(
              (call.arguments as Map)['folderUri'] as String,
            );
            return [];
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

    test('picking the folder itself adopts it directly, never nested',
        () async {
      final store = SharedGgufStoreService();
      final folder = await store.pickAndSetupFolder();
      expect(folder, isNotNull);
      expect(folder!.treeUri, folderTreeUri);
      expect(folder.folderUri, folderTreeUri);
      expect(folder.parentName, 'Internal storage');
      expect(
        folder.folderUri.contains('.Sovereign_GGUFs/.Sovereign_GGUFs'),
        isFalse,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(SharedGgufStoreService.keyTreeUri),
        folderTreeUri,
      );
      expect(prefs.getBool(SharedGgufStoreService.keySetup), isTrue);
      // The Dart side handed exactly the picked tree to the channel —
      // no nested child URI was ever constructed.
      expect(ensureCalls, [folderTreeUri]);
      // A rescan lists files under the adopted folder itself.
      expect(await store.scan(), isEmpty);
      expect(listCalls, isNotEmpty);
      expect(listCalls, everyElement(folderTreeUri));
    });

    test('picking a parent still adopts/creates the child inside it',
        () async {
      pickedTreeUri = rootTreeUri;
      final store = SharedGgufStoreService();
      final folder = await store.pickAndSetupFolder();
      expect(folder, isNotNull);
      expect(folder!.treeUri, rootTreeUri);
      expect(folder.folderUri, rootFolderUri);
      expect(folder.folderUri, isNot(folder.treeUri));
      expect(folder.parentName, 'Internal storage');
      expect(ensureCalls, [rootTreeUri]);
    });
  });
}
