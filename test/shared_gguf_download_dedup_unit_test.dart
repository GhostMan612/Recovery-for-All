// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/shared_gguf_download_dedup_unit_test.dart
//
// Download dedup by model id (REA steal #7, PocketPal AI, MIT) —
// unit level: `SharedGgufIndex.entryForModelId` (catalog SHA-256
// first, legacy `<id>.gguf` filename second) and
// `SharedGgufStoreService.modelIdsInScan` (one id per model, only
// recognized + verified files count). Pure Dart, no channel, no
// widget tree — deliberately kept in its own file so this half runs
// without compiling the app graph (see
// test/shared_gguf_download_dedup_test.dart for the widget half).

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/shared_gguf_index.dart';
import 'package:recovery_for_all/services/shared_gguf_models.dart';
import 'package:recovery_for_all/services/shared_gguf_store_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SharedGgufIndex.entryForModelId', () {
    const qwenSha =
        'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517';
    final otherSha = 'e' * 64;

    test('resolves by catalog SHA-256 first', () {
      final index = SharedGgufIndex(models: [
        SharedIndexEntry(
          file: 'Qwen3.5-0.8B-Q4_K_M.gguf',
          sha256: qwenSha,
          name: 'Qwen3.5 0.8B',
        ),
      ]);
      final entry = index.entryForModelId(
        'qwen35_08b',
        sha256Hex: qwenSha,
      );
      expect(entry, isNotNull);
      expect(entry!.file, 'Qwen3.5-0.8B-Q4_K_M.gguf');
    });

    test('falls back to the legacy <id>.gguf filename', () {
      final index = SharedGgufIndex(models: [
        SharedIndexEntry(
          file: 'gemma3_270m.gguf',
          sha256: otherSha,
          name: 'Gemma 3 270M',
        ),
      ]);
      final entry = index.entryForModelId('gemma3_270m');
      expect(entry, isNotNull);
      expect(entry!.file, 'gemma3_270m.gguf');
    });

    test('SHA-256 wins over the legacy filename when both exist', () {
      final index = SharedGgufIndex(models: [
        SharedIndexEntry(file: 'qwen35_08b.gguf', sha256: otherSha),
        SharedIndexEntry(
          file: 'Qwen3.5-0.8B-Q4_K_M.gguf',
          sha256: qwenSha,
        ),
      ]);
      final entry = index.entryForModelId(
        'qwen35_08b',
        sha256Hex: qwenSha,
      );
      expect(entry, isNotNull);
      expect(entry!.file, 'Qwen3.5-0.8B-Q4_K_M.gguf');
    });

    test('returns null when neither the hash nor the filename matches', () {
      final index = SharedGgufIndex(models: [
        SharedIndexEntry(file: 'something-else.gguf', sha256: otherSha),
      ]);
      expect(
        index.entryForModelId('qwen35_08b', sha256Hex: qwenSha),
        isNull,
      );
      expect(index.entryForModelId('missing_model'), isNull);
    });
  });

  group('SharedGgufStoreService.modelIdsInScan', () {
    const qwenSha =
        'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517';
    final otherSha = 'e' * 64;

    SharedModelInfo scanned({
      required String file,
      String? sha256,
      bool recognized = true,
      bool verified = true,
    }) =>
        SharedModelInfo(
          file: file,
          uri: 'content://fake/$file',
          recognized: recognized,
          sha256: sha256,
          verified: verified,
        );

    test('one id per model: shared copy by SHA-256 and legacy name collapse',
        () {
      final ids = SharedGgufStoreService.modelIdsInScan([
        scanned(file: 'Qwen3.5-0.8B-Q4_K_M.gguf', sha256: qwenSha),
        scanned(file: 'qwen35_08b.gguf', sha256: otherSha),
      ]);
      expect(ids, {'qwen35_08b'});
    });

    test('legacy <id>.gguf filename alone resolves the id', () {
      final ids = SharedGgufStoreService.modelIdsInScan([
        scanned(file: 'gemma3_270m.gguf'),
      ]);
      expect(ids, {'gemma3_270m'});
    });

    test('unrecognized, unverified, and unknown-hash files never count', () {
      final ids = SharedGgufStoreService.modelIdsInScan([
        scanned(
          file: 'Qwen3.5-0.8B-Q4_K_M.gguf',
          sha256: qwenSha,
          recognized: false,
        ),
        scanned(
          file: 'smollm2-1.7b-instruct-q4_k_m.gguf',
          sha256:
              'decd2598bc2c8ed08c19adc3c8fdd461ee19ed5708679d1c54ef54a5a30d4f33',
          verified: false,
        ),
        scanned(file: 'foreign-model.gguf', sha256: otherSha),
      ]);
      expect(ids, isEmpty);
    });

    test('empty scan yields an empty set', () {
      expect(SharedGgufStoreService.modelIdsInScan([]), isEmpty);
    });
  });
}
