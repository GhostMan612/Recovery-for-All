// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/shared_gguf_allowlist_test.dart
//
// Host tests for the curated GGUF model allowlist (REA steal #29):
// version present, entries mirror the suggester catalog, disabled
// entries are never suggested, unknown ids are rejected.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/gguf_model_service.dart';
import 'package:recovery_for_all/services/shared_gguf_models.dart';

void main() {
  group('GgufModelAllowlist', () {
    test('has a version', () {
      expect(GgufModelAllowlist.version, isNotEmpty);
    });

    test('every entry mirrors a catalog model', () {
      final catalogIds =
          GgufModelService.catalog.map((m) => m.id).toSet();
      for (final entry in GgufModelAllowlist.models) {
        expect(catalogIds, contains(entry.id),
            reason: 'allowlist entry ${entry.id} has no catalog model');
        final catalog =
            GgufModelService.catalog.firstWhere((m) => m.id == entry.id);
        expect(entry.name, catalog.name);
        expect(entry.downloadUrl, catalog.downloadUrl);
        expect(entry.sizeInBytes, catalog.fileSizeBytes);
        expect(entry.quantization, catalog.quantization);
        expect(entry.contextWindow, catalog.contextWindow);
        expect(entry.paramsB, catalog.paramsB);
        expect(entry.sha256Hex, catalog.sha256Hex);
      }
    });

    test('every catalog model is allowlisted', () {
      final allowlisted =
          GgufModelAllowlist.models.map((m) => m.id).toSet();
      for (final model in GgufModelService.catalog) {
        expect(allowlisted, contains(model.id),
            reason: 'catalog model ${model.id} is missing from the allowlist');
      }
    });

    test('byId / isAllowed / enabled', () {
      expect(GgufModelAllowlist.byId('gemma3_270m')?.name, 'Gemma 3 270M');
      expect(GgufModelAllowlist.byId('no_such_model'), isNull);
      expect(GgufModelAllowlist.isAllowed('gemma3_270m'), isTrue);
      expect(GgufModelAllowlist.isAllowed('no_such_model'), isFalse);
      expect(GgufModelAllowlist.enabled.length,
          GgufModelAllowlist.models.length);
      expect(GgufModelAllowlist.enabled.map((m) => m.id),
          containsAll(['gemma3_270m', 'qwen35_08b', 'smollm2_17b', 'phi4mini']));
    });

    test('no duplicate ids', () {
      final ids = GgufModelAllowlist.models.map((m) => m.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });
}
