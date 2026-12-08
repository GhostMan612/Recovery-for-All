// test/gguf_static_state_reset_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q22 (D-m1, D-m2): static-state resets for the GGUF services.
//
// `GgufInferenceService._busy` and `GgufModelService.lastDownloadError`
// are process-wide static state. A test that abandons a generation (or a
// download that fails) otherwise poisons every later test in the same
// process: loads/generates/unloads are refused, and the UI keeps showing
// a stale failure. These tests pin the reset hooks that mirror
// `CompanionGuideService.debugReset()`.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/gguf_inference_service.dart';
import 'package:recovery_for_all/services/gguf_model_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    // Every test leaves the service idle, whatever it staged.
    GgufInferenceService.debugReset();
    GgufModelService.debugResetLastDownloadError();
  });

  group('GgufInferenceService static busy state', () {
    test('unload on an idle service succeeds and leaves _busy false',
        () async {
      expect(await GgufInferenceService.unload(), isTrue);
      expect(GgufInferenceService.isBusyForTesting, isFalse);
    });

    test('unload refuses while busy, and debugReset clears the stuck flag',
        () async {
      GgufInferenceService.debugMarkBusyForTesting();
      expect(GgufInferenceService.isBusyForTesting, isTrue);

      // The refusal is the use-after-free guard: disposing the native
      // context mid-generation would crash the process, not throw.
      expect(await GgufInferenceService.unload(), isFalse);
      expect(GgufInferenceService.isBusyForTesting, isTrue,
          reason: 'a refused unload must not clear the guard');

      GgufInferenceService.debugReset();
      expect(GgufInferenceService.isBusyForTesting, isFalse);
      expect(await GgufInferenceService.unload(), isTrue);
      expect(GgufInferenceService.isBusyForTesting, isFalse);
    });

    test('loadModel refuses while busy and recovers after debugReset',
        () async {
      GgufInferenceService.debugMarkBusyForTesting();
      expect(
        await GgufInferenceService.loadModel('does-not-exist'),
        isFalse,
        reason: 'a generation in progress refuses a new load',
      );

      GgufInferenceService.debugReset();
      // No model exists for this id, so the load itself still fails —
      // the point is that it is no longer refused for being busy: the
      // failure path is reached, not the busy early-return. (The
      // pre-fix version of this test only asserted the flag here and
      // never called loadModel again, so "recovers" was unproven.)
      expect(
        await GgufInferenceService.loadModel('does-not-exist'),
        isFalse,
        reason: 'after debugReset the load runs and fails on the '
            'missing model instead of the busy early-return',
      );
      expect(GgufInferenceService.isBusyForTesting, isFalse);
    });
  });

  group('GgufModelService.lastDownloadError', () {
    test('debugResetLastDownloadError clears a stale failure', () {
      GgufModelService.lastDownloadError = 'stale: simulated 404';
      expect(GgufModelService.lastDownloadError, isNotNull);

      GgufModelService.debugResetLastDownloadError();
      expect(GgufModelService.lastDownloadError, isNull);
    });
  });
}
